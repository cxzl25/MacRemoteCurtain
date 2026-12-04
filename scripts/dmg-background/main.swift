// 生成 dmg 安装窗口背景：Resources/dmg-background.png（660×400）和 @2x，合并为 Resources/dmg-background.tiff
// 用法：xcrun swiftc scripts/dmg-background/main.swift -o build/dmgbg && build/dmgbg
import AppKit

let W: CGFloat = 660, H: CGFloat = 400
// 图标中心位置（与 scripts/package-dmg.sh 中 Finder 的 icon position 一致，Finder 坐标原点在左上）
let appX: CGFloat = 170, appsX: CGFloat = 490, iconY: CGFloat = 160

func render(scale: CGFloat) -> NSBitmapImageRep {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale), bitsPerSample: 8, samplesPerPixel: 4,
                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  rep.size = NSSize(width: W, height: H)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  let ctx = NSGraphicsContext.current!.cgContext
  // 背景：浅色渐变（Finder 图标下的文件名是黑字，深色背景上看不清）
  let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                     colors: [NSColor(red: 0.97, green: 0.97, blue: 0.99, alpha: 1).cgColor, NSColor(red: 0.87, green: 0.89, blue: 0.94, alpha: 1).cgColor] as CFArray, locations: nil)!
  ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0), options: [])
  // 箭头（app → Applications），y 轴翻转：Finder 的 iconY 是自上而下
  let y = H - iconY
  let x0 = appX + 78, x1 = appsX - 78
  ctx.setStrokeColor(NSColor(red: 0.17, green: 0.23, blue: 0.40, alpha: 0.45).cgColor); ctx.setLineWidth(4); ctx.setLineCap(.round)
  ctx.setLineDash(phase: 0, lengths: [2, 12])
  ctx.move(to: CGPoint(x: x0, y: y)); ctx.addLine(to: CGPoint(x: x1 - 10, y: y)); ctx.strokePath()
  ctx.setLineDash(phase: 0, lengths: [])
  ctx.setFillColor(NSColor(red: 0.17, green: 0.23, blue: 0.40, alpha: 0.7).cgColor)
  ctx.move(to: CGPoint(x: x1 + 6, y: y)); ctx.addLine(to: CGPoint(x: x1 - 16, y: y + 13)); ctx.addLine(to: CGPoint(x: x1 - 16, y: y - 13)); ctx.closePath(); ctx.fillPath()
  // 文字
  let para = NSMutableParagraphStyle(); para.alignment = .center
  func text(_ s: String, size: CGFloat, alpha: CGFloat, y: CGFloat, weight: NSFont.Weight) {
    NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                               .foregroundColor: NSColor(red: 0.10, green: 0.13, blue: 0.24, alpha: alpha), .paragraphStyle: para])
      .draw(in: NSRect(x: 0, y: y, width: W, height: size + 8))
  }
  text("Drag RemoteCurtain to Applications to install", size: 15, alpha: 0.9, y: 108, weight: .medium)
  text("拖到「应用程序」即可安装", size: 13, alpha: 0.65, y: 84, weight: .regular)
  text("First launch: right-click → Open  ·  首次打开请右键 → 打开", size: 11, alpha: 0.5, y: 54, weight: .regular)
  NSGraphicsContext.restoreGraphicsState()
  return rep
}
for (scale, name) in [(1.0, "dmg-background.png"), (2.0, "dmg-background@2x.png")] as [(CGFloat, String)] {
  try! render(scale: scale).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "build/" + name))
}
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/tiffutil")
p.arguments = ["-cathidpicheck", "build/dmg-background.png", "build/dmg-background@2x.png", "-out", "Resources/dmg-background.tiff"]
try! p.run(); p.waitUntilExit()
print("wrote Resources/dmg-background.tiff")
