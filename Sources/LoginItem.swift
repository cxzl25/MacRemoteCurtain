// 开机启动（默认关闭，只在用户勾选菜单项时注册）
// macOS 13+：SMAppService.mainApp（会弹出系统的「已添加登录项」通知）；失败或更早系统：~/Library/LaunchAgents
import Foundation
import ServiceManagement

enum LoginItem {
  static let label = "io.github.cxzl25.RemoteCurtain"
  static var agentURL: URL { URL(fileURLWithPath: NSHomeDirectory() + "/Library/LaunchAgents/\(label).plist") }

  /// 只在 app 位于「应用程序」时允许开启：否则登录项会记下 dmg / build 目录这种临时路径，下次开机找不到
  static var appInApplications: Bool {
    let p = Bundle.main.bundlePath
    return p.hasPrefix("/Applications/") || p.hasPrefix(NSHomeDirectory() + "/Applications/")
  }

  /// 每次都从系统读：用户可能在「系统设置 → 登录项」里关掉
  static var isEnabled: Bool {
    if #available(macOS 13, *) {
      let s = SMAppService.mainApp.status
      if s == .enabled || s == .requiresApproval { return true }
    }
    return FileManager.default.fileExists(atPath: agentURL.path)
  }

  static func set(_ on: Bool) throws {
    if #available(macOS 13, *) {
      do {
        if on { try SMAppService.mainApp.register() } else if SMAppService.mainApp.status != .notRegistered { try SMAppService.mainApp.unregister() }
        if on { return }                     // 注册成功就不用 LaunchAgent
      } catch {
        if !on { /* 继续清理 LaunchAgent */ } // 注册失败（如 ad-hoc 签名不被接受）：退回 LaunchAgent
      }
    }
    if on { try writeAgent() } else { try? FileManager.default.removeItem(at: agentURL) }
  }

  private static func writeAgent() throws {
    let plist: [String: Any] = [
      "Label": label,
      "ProgramArguments": ["/usr/bin/open", "-a", Bundle.main.bundlePath],   // 经 LaunchServices 启动，和双击打开一致
      "RunAtLoad": true,
      "LimitLoadToSessionType": "Aqua",
    ]
    try FileManager.default.createDirectory(at: agentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: agentURL)
  }
}
