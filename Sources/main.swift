// RemoteCurtain: 检测到远程控制（VNC / 屏幕共享 / UU远程）时自动让本机物理屏幕黑屏，远程端画面不受影响。
// 黑屏方式：gamma 置零（默认，不依赖抓屏实现）或 遮罩窗口（sharingType=.none）。
// https://github.com/cxzl25/MacRemoteCurtain  ·  MIT License
import AppKit
import Carbon.HIToolbox

// MARK: - 本地化（系统首选语言为中文时显示中文，否则英文）
let zh = Locale.preferredLanguages.first?.hasPrefix("zh") ?? false
func L(_ zhText: String, _ en: String) -> String { zh ? zhText : en }

// MARK: - 配置
enum Method: String { case gamma, window }
enum Mode: String { case auto, on, off }
let defaults = UserDefaults.standard
defaults.register(defaults: [
  "mode": Mode.auto.rawValue, "method": Method.gamma.rawValue,
  "detectVNC": true, "detectUU": true, "offDelay": 6.0,
])
var mode: Mode { get { Mode(rawValue: defaults.string(forKey: "mode")!) ?? .auto } set { defaults.set(newValue.rawValue, forKey: "mode") } }
var blackMethod: Method { get { Method(rawValue: defaults.string(forKey: "method")!) ?? .gamma } set { defaults.set(newValue.rawValue, forKey: "method") } }
/// VNC 端口：与系统屏幕共享一致，按服务名查 /etc/services（launchd 的 com.apple.screensharing 用 SockServiceName=vnc-server）
var vncPorts: Set<Int> {
  var ports = Set<Int>()
  for name in ["vnc-server", "rfb"] {
    if let se = getservbyname(name, "tcp") { ports.insert(Int(UInt16(bigEndian: UInt16(truncatingIfNeeded: se.pointee.s_port)))) }
  }
  return ports.isEmpty ? [5900] : ports
}

// MARK: - 工具
func run(_ path: String, _ args: [String]) -> String {
  let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
  let out = Pipe(); p.standardOutput = out; p.standardError = FileHandle.nullDevice
  do { try p.run() } catch { return "" }
  let data = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
  return String(decoding: data, as: UTF8.self)
}

// MARK: - 检测
/// VNC：本机配置端口上存在 ESTABLISHED 的 TCP 连接（netstat 可看到 root 进程的连接，无需权限）
func vncActive() -> Bool {
  let ports = vncPorts; if ports.isEmpty { return false }
  for line in run("/usr/sbin/netstat", ["-an", "-p", "tcp"]).split(separator: "\n") where line.contains("ESTABLISHED") {
    let cols = line.split(separator: " ", omittingEmptySubsequences: true)
    guard cols.count >= 6, let dot = cols[3].lastIndex(of: "."), let port = Int(cols[3][cols[3].index(after: dot)...]) else { continue }
    if ports.contains(port) { return true }
  }
  return false
}
/// UU远程：被控端进程 UURemoteServer 持有 UDP 套接字（实测被控中 8~9 个，断开后 0）
func uuActive() -> Bool {
  let pids = run("/usr/bin/pgrep", ["-f", "UURemote.app/Contents/Helpers/UURemoteServer"]).split(separator: "\n")
  for pid in pids {
    let out = run("/usr/sbin/lsof", ["-nP", "-a", "-p", String(pid), "-i", "UDP"])
    if out.split(separator: "\n").count > 1 { return true }   // 第一行是表头
  }
  return false
}

// MARK: - 显示器
/// 屏幕共享「高性能模式」等会创建虚拟显示器（vendor = 'aapl' = 0x6161706C），它的内容就是推给远程的画面，
/// 不能遮挡/改 gamma；且高性能模式下物理屏离线，本机本来就看不到桌面。
let virtualVendor: UInt32 = 0x6161706C
func physicalDisplays() -> [CGDirectDisplayID] {
  var ids = [CGDirectDisplayID](repeating: 0, count: 16); var n: UInt32 = 0
  CGGetOnlineDisplayList(16, &ids, &n)
  // 镜像中的从屏也要包含：每块屏 gamma 独立，只改主屏的话镜像屏仍会显示画面（遮罩窗口方式只按 NSScreen 建窗，镜像屏自动跟随主屏）
  return ids.prefix(Int(n)).filter { CGDisplayVendorNumber($0) != virtualVendor }
}
func screenID(_ s: NSScreen) -> CGDirectDisplayID { (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0 }

// MARK: - 黑屏
final class Blackout {
  /// 写过 gamma 但读回仍非零的显示器（不支持 gamma），不再反复写入，避免干扰屏幕共享
  private var gammaUnsupported = Set<CGDirectDisplayID>()
  /// 黑屏前各显示器的 gamma 表（含 f.lux 等调色），退出黑屏时原样写回，避免色温被冲掉
  private var savedGamma: [CGDirectDisplayID: (r: [CGGammaValue], g: [CGGammaValue], b: [CGGammaValue])] = [:]
  private(set) var isOn = false
  private var wins: [NSWindow] = []
  private var activeMethod: Method = .gamma
  func set(_ on: Bool) {
    if on && isOn && activeMethod != blackMethod { set(false) }
    if on == isOn { if on { refresh() }; return }
    isOn = on
    if on { activeMethod = blackMethod; refresh() } else { restoreGamma(); wins.forEach { $0.orderOut(nil) }; wins = []; gammaUnsupported.removeAll() }
  }
  /// 周期调用：gamma 会被睡眠唤醒/插拔显示器重置，窗口需要保持置顶
  func refresh() {
    guard isOn else { return }
    switch activeMethod {
    case .gamma:
      for d in physicalDisplays() where !gammaUnsupported.contains(d) && !gammaIsZero(d) {
        if savedGamma[d] == nil { savedGamma[d] = readGamma(d) }   // 只在首次置零前保存
        CGSetDisplayTransferByFormula(d, 0, 0, 1, 0, 0, 1, 0, 0, 1)
        if !gammaIsZero(d) { gammaUnsupported.insert(d) }
      }
    case .window:
      if wins.count != targetScreens().count { buildWindows() }
      wins.forEach { $0.orderFrontRegardless() }
    }
  }
  func readGamma(_ d: CGDirectDisplayID) -> (r: [CGGammaValue], g: [CGGammaValue], b: [CGGammaValue])? {
    var r = [CGGammaValue](repeating: 0, count: 256), g = r, b = r; var cnt: UInt32 = 0
    guard CGGetDisplayTransferByTable(d, 256, &r, &g, &b, &cnt) == .success, cnt > 0 else { return nil }
    let m = Int(cnt); return (Array(r[..<m]), Array(g[..<m]), Array(b[..<m]))
  }
  /// 写回保存的 gamma 表；没有保存的（或写回失败）退回系统 ColorSync 默认
  func restoreGamma() {
    if savedGamma.isEmpty { CGDisplayRestoreColorSyncSettings(); return }
    let online = Set(physicalDisplays())
    for (d, t) in savedGamma where online.contains(d) {
      if CGSetDisplayTransferByTable(d, UInt32(t.r.count), t.r, t.g, t.b) != .success { CGDisplayRestoreColorSyncSettings() }
    }
    savedGamma.removeAll()
  }
  /// 读当前 gamma 表，判断是否仍为全零（f.lux 等调色软件会覆盖 gamma）
  func gammaIsZero(_ d: CGDirectDisplayID) -> Bool {
    var r = [CGGammaValue](repeating: 0, count: 256), g = r, b = r; var cnt: UInt32 = 0
    guard CGGetDisplayTransferByTable(d, 256, &r, &g, &b, &cnt) == .success, cnt > 0 else { return false }
    let m = Int(cnt)
    return r[..<m].allSatisfy { $0 < 0.001 } && g[..<m].allSatisfy { $0 < 0.001 } && b[..<m].allSatisfy { $0 < 0.001 }
  }
  func targetScreens() -> [NSScreen] { let p = Set(physicalDisplays()); return NSScreen.screens.filter { p.contains(screenID($0)) } }
  /// 显示器变化（插拔、进出高性能模式）时清掉不支持标记，重新判断
  func displaysChanged() { gammaUnsupported.removeAll(); if isOn && activeMethod == .window { buildWindows() } }
  func buildWindows() {
    wins.forEach { $0.orderOut(nil) }; wins = []
    for s in targetScreens() {
      let w = NSWindow(contentRect: s.frame, styleMask: .borderless, backing: .buffered, defer: false)
      w.backgroundColor = .black; w.isOpaque = true
      w.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)
      w.sharingType = .none; w.ignoresMouseEvents = true
      w.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
      w.setFrame(s.frame, display: true); w.orderFrontRegardless(); wins.append(w)
    }
  }
}

// MARK: - 菜单栏
/// 菜单栏帘子图标（18×18pt 模板图）。state: 0 = 拉开，1 = 合上，2 = 拉开+暂停
func curtainGlyph(state: Int, scale: CGFloat = 1) -> NSImage {
  let S: CGFloat = 18
  let img = NSImage(size: NSSize(width: S * scale, height: S * scale), flipped: false) { _ in
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: scale, y: scale)
    ctx.setFillColor(NSColor.black.cgColor); ctx.setStrokeColor(NSColor.black.cgColor)
    // 横杆（两端小圆头）
    ctx.addPath(CGPath(roundedRect: CGRect(x: 1.2, y: 15.0, width: 15.6, height: 1.7), cornerWidth: 0.85, cornerHeight: 0.85, transform: nil)); ctx.fillPath()
    let top: CGFloat = 14.6, bottom: CGFloat = 1.6, mid: CGFloat = 9, L: CGFloat = 2.0, R: CGFloat = 16.0
    if state == 1 {
      // 合上：两片帘子，中缝 0.9pt，下摆波浪
      for side in [-1.0, 1.0] as [CGFloat] {
        let outer = side < 0 ? L : R, inner = mid + side * 0.45
        let p = CGMutablePath()
        p.move(to: CGPoint(x: outer, y: top)); p.addLine(to: CGPoint(x: inner, y: top))
        p.addLine(to: CGPoint(x: inner, y: bottom + 0.6))
        // 波浪下摆：3 个小弧
        let n = 3, seg = (outer - inner) / CGFloat(n)
        for i in 0..<n {
          let x0 = inner + seg * CGFloat(i), x1 = x0 + seg
          p.addQuadCurve(to: CGPoint(x: x1, y: bottom + 0.6), control: CGPoint(x: (x0 + x1) / 2, y: bottom - 0.9))
        }
        p.addLine(to: CGPoint(x: outer, y: top)); p.closeSubpath()
        ctx.addPath(p); ctx.fillPath()
        ctx.setBlendMode(.clear); ctx.setLineWidth(0.75)
        for i in 1...2 {
          let x = inner + (outer - inner) * CGFloat(i) / 3
          ctx.move(to: CGPoint(x: x, y: top - 1.4)); ctx.addLine(to: CGPoint(x: x, y: bottom + 1.6)); ctx.strokePath()
        }
        ctx.setBlendMode(.normal)
      }
    } else {
      // 拉开：每片在 y=6.2 处被束起（沙漏形），下摆张开
      let tieY: CGFloat = 6.2
      for side in [-1.0, 1.0] as [CGFloat] {
        let outer = side < 0 ? L : R
        let xTop = outer - side * 4.4, xTie = outer - side * 1.3, xBot = outer - side * 2.9
        let p = CGMutablePath()
        p.move(to: CGPoint(x: outer, y: top)); p.addLine(to: CGPoint(x: xTop, y: top))
        p.addCurve(to: CGPoint(x: xTie, y: tieY), control1: CGPoint(x: xTop, y: top - 4), control2: CGPoint(x: xTie, y: tieY + 2.5))
        p.addCurve(to: CGPoint(x: xBot, y: bottom), control1: CGPoint(x: xTie, y: tieY - 1.5), control2: CGPoint(x: xBot, y: bottom + 2))
        p.addLine(to: CGPoint(x: outer, y: bottom)); p.closeSubpath()
        ctx.addPath(p); ctx.fillPath()
        // 束带：镂空一道
        ctx.setBlendMode(.clear); ctx.setLineWidth(0.8)
        ctx.move(to: CGPoint(x: outer, y: tieY + 0.2)); ctx.addLine(to: CGPoint(x: xTie - side * 0.6, y: tieY + 0.2)); ctx.strokePath()
        ctx.setBlendMode(.normal)
      }
      if state == 2 {
        for x in [7.3, 9.9] as [CGFloat] {
          ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: 5.2, width: 1.5, height: 6.2), cornerWidth: 0.6, cornerHeight: 0.6, transform: nil)); ctx.fillPath()
        }
      }
    }
    return true
  }
  img.isTemplate = true
  return img
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  let blackout = Blackout()
  var remote = (vnc: false, uu: false)
  var lastSeen = Date.distantPast
  /// 快捷键 ⌃⌥⌘B 退出黑屏后置为 true；远程全部断开后自动清除（下次远程连接照常黑屏），再按一次也可恢复
  var paused = false
  var hotKeyRef: EventHotKeyRef?
  let queue = DispatchQueue(label: "detect")

  func applicationDidFinishLaunching(_ n: Notification) {
    let menu = NSMenu(); menu.delegate = self; item.menu = menu
    NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
      self?.blackout.displaysChanged()
    }
    registerHotKey()
    tick(); Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
    // 黑屏期间高频守护：gamma 被 f.lux 等覆盖时 0.1s 内重新置零；窗口方式则保持置顶
    Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.blackout.refresh() }
  }
  func applicationWillTerminate(_ n: Notification) { blackout.set(false) }

  /// 全局快捷键 ⌃⌥⌘B（Carbon RegisterEventHotKey，不需要辅助功能权限）
  func registerHotKey() {
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), { _, _, ctx in
      let me = Unmanaged<App>.fromOpaque(ctx!).takeUnretainedValue()
      DispatchQueue.main.async { me.hotKeyPressed() }
      return noErr
    }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    RegisterEventHotKey(UInt32(kVK_ANSI_B), UInt32(cmdKey | optionKey | controlKey),
                        EventHotKeyID(signature: OSType(0x424C4B53), id: 1), GetApplicationEventTarget(), 0, &hotKeyRef)
  }
  /// 黑屏中：立即退出黑屏（「立即黑屏」切回「自动」，「自动」则暂停到本次远程断开）；已暂停：再按恢复
  func hotKeyPressed() {
    if blackout.isOn {
      if mode == .on { mode = .auto }
      paused = true
    } else {
      paused = false
    }
    apply(remote)
  }

  func tick() {
    let dv = defaults.bool(forKey: "detectVNC"), du = defaults.bool(forKey: "detectUU")
    queue.async {
      let r = (vnc: dv && vncActive(), uu: du && uuActive())
      DispatchQueue.main.async { self.apply(r) }
    }
  }
  func apply(_ r: (vnc: Bool, uu: Bool)) {
    remote = r
    if r.vnc || r.uu { lastSeen = Date() }
    let want: Bool
    switch mode {
    case .on: want = true
    case .off: want = false
    case .auto: want = Date().timeIntervalSince(lastSeen) < defaults.double(forKey: "offDelay")  // 断开后延迟恢复，防抖
    }
    if mode == .auto && !want { paused = false }   // 远程都断开了，暂停自动失效
    let wantFinal = want && !paused
    blackout.set(wantFinal)
    let src = [r.vnc ? "VNC" : nil, r.uu ? "UU" : nil].compactMap { $0 }.joined(separator: "+")
    // 菜单栏小图标：帘子拉开 = 未黑屏，合上 = 黑屏中，拉开+暂停 = 已暂停（模板图，自动适配深浅色）
    item.button?.image = curtainGlyph(state: blackout.isOn ? 1 : (paused ? 2 : 0)); item.button?.title = ""
    item.button?.toolTip = "RemoteCurtain" + (src.isEmpty ? "" : " · " + src)
  }

  // 每次打开菜单时重建
  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    let st = [remote.vnc ? L("VNC 已连接", "VNC connected") : nil, remote.uu ? L("UU远程 已连接", "UU Remote connected") : nil].compactMap { $0 }
    menu.addItem(withTitle: L("状态：", "Status: ") + (st.isEmpty ? L("无远程连接", "no remote session") : st.joined(separator: L("，", ", "))) + (blackout.isOn ? L(" · 黑屏中", " · blacked out") : ""), action: nil, keyEquivalent: "")
    if paused { menu.addItem(withTitle: L("已暂停黑屏（远程断开后自动恢复，或再按 ⌃⌥⌘B）", "Paused (resumes after the remote session ends, or press ⌃⌥⌘B)"), action: nil, keyEquivalent: "") }
    menu.addItem(withTitle: L("快捷键 ⌃⌥⌘B：退出黑屏 / 恢复", "Hotkey ⌃⌥⌘B: exit blackout / resume"), action: nil, keyEquivalent: "")
    let phys = physicalDisplays().count
    if phys == 0 { menu.addItem(withTitle: L("当前无物理屏在线（如高性能模式），无需遮挡", "No physical display online (e.g. High Performance mode), nothing to cover"), action: nil, keyEquivalent: "") }
    menu.addItem(.separator())
    for (m, t) in [(Mode.auto, L("自动（检测到远程时黑屏）", "Auto (black out during remote sessions)")), (.on, L("立即黑屏", "Black out now")), (.off, L("关闭", "Off"))] {
      let i = menu.addItem(withTitle: t, action: #selector(setMode(_:)), keyEquivalent: ""); i.target = self; i.representedObject = m.rawValue; i.state = mode == m ? .on : .off
    }
    menu.addItem(.separator())
    // macOS 12 及以下的屏幕共享不跳过 sharingType=.none 窗口（Intel macOS 12.7 实测），遮罩方式远程端也会变黑
    let oldOS = ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 13
    let windowTitle = L("方式：遮罩窗口", "Method: overlay window") + (oldOS ? L("（本系统的屏幕共享不支持）", " (not supported by Screen Sharing on this macOS)") : "")
    for (m, t) in [(Method.gamma, L("方式：gamma 置零（推荐）", "Method: gamma (recommended)")), (.window, windowTitle)] {
      let i = menu.addItem(withTitle: t, action: #selector(setMethod(_:)), keyEquivalent: ""); i.target = self; i.representedObject = m.rawValue; i.state = blackMethod == m ? .on : .off
    }
    menu.addItem(.separator())
    let ports = vncPorts.sorted().map(String.init).joined(separator: ",")
    for (k, t) in [("detectVNC", L("检测 VNC（端口 \(ports)，来自 /etc/services）", "Detect VNC (port \(ports), from /etc/services)")), ("detectUU", L("检测 UU远程", "Detect UU Remote"))] {
      let i = menu.addItem(withTitle: t, action: #selector(toggle(_:)), keyEquivalent: ""); i.target = self; i.representedObject = k; i.state = defaults.bool(forKey: k) ? .on : .off
    }
    menu.addItem(.separator())
    let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    menu.addItem(withTitle: L("项目主页（v\(ver)）…", "Project page (v\(ver))…"), action: #selector(openHome), keyEquivalent: "").target = self
    menu.addItem(withTitle: L("退出（恢复屏幕）", "Quit (restore screen)"), action: #selector(quit), keyEquivalent: "q").target = self
  }
  @objc func setMode(_ s: NSMenuItem) { mode = Mode(rawValue: s.representedObject as! String)!; paused = false; tick() }
  @objc func setMethod(_ s: NSMenuItem) { blackMethod = Method(rawValue: s.representedObject as! String)!; if blackout.isOn { blackout.set(true) } }
  @objc func toggle(_ s: NSMenuItem) { let k = s.representedObject as! String; defaults.set(!defaults.bool(forKey: k), forKey: k); tick() }
  @objc func openHome() { NSWorkspace.shared.open(URL(string: "https://github.com/cxzl25/MacRemoteCurtain")!) }
  @objc func quit() { blackout.set(false); NSApp.terminate(nil) }
}

for s in [SIGINT, SIGTERM, SIGHUP] { signal(s) { _ in CGDisplayRestoreColorSyncSettings(); exit(0) } }
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = App(); app.delegate = delegate
app.run()
