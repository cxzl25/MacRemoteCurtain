// 生成 Resources/AppIcon.icns：显示器 + 帘子。用法：swift scripts/make-icon.swift
import AppKit

func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
  CGColor(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
func linear(_ ctx: CGContext, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
  let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: nil)!
  ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

func draw(size S: Int) -> NSBitmapImageRep {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: S, pixelsHigh: S, bitsPerSample: 8, samplesPerPixel: 4,
                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
  let k = CGFloat(S) / 1024; ctx.scaleBy(x: k, y: k)   // 以 1024 坐标系作画，原点左下

  // 1. macOS 风格圆角底板（824×824，圆角 185），深蓝渐变 + 阴影
  let base = CGRect(x: 100, y: 100, width: 824, height: 824)
  let basePath = CGPath(roundedRect: base, cornerWidth: 185, cornerHeight: 185, transform: nil)
  ctx.saveGState()
  ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: c(0x000000, 0.35))
  ctx.addPath(basePath); ctx.setFillColor(c(0x1B2340)); ctx.fillPath()
  ctx.restoreGState()
  ctx.saveGState(); ctx.addPath(basePath); ctx.clip()
  linear(ctx, [c(0x2C3A66), c(0x121830)], from: CGPoint(x: 512, y: 924), to: CGPoint(x: 512, y: 100))
  ctx.restoreGState()

  // 2. 显示器支架
  ctx.setFillColor(c(0xB9C2D6))
  ctx.addPath(CGPath(roundedRect: CGRect(x: 462, y: 262, width: 100, height: 92), cornerWidth: 10, cornerHeight: 10, transform: nil)); ctx.fillPath()
  ctx.setFillColor(c(0xD6DCE8))
  ctx.addPath(CGPath(roundedRect: CGRect(x: 372, y: 236, width: 280, height: 34), cornerWidth: 17, cornerHeight: 17, transform: nil)); ctx.fillPath()

  // 3. 显示器外框 + 黑色屏幕
  let bezel = CGRect(x: 212, y: 340, width: 600, height: 420)
  ctx.saveGState(); ctx.addPath(CGPath(roundedRect: bezel, cornerWidth: 40, cornerHeight: 40, transform: nil)); ctx.clip()
  linear(ctx, [c(0xEEF1F7), c(0xC3CADB)], from: CGPoint(x: 512, y: 760), to: CGPoint(x: 512, y: 340))
  ctx.restoreGState()
  let screen = bezel.insetBy(dx: 26, dy: 26)
  let screenPath = CGPath(roundedRect: screen, cornerWidth: 18, cornerHeight: 18, transform: nil)
  ctx.addPath(screenPath); ctx.setFillColor(c(0x05070C)); ctx.fillPath()

  // 4. 帘子：顶部横杆 + 左右两片带褶皱的帘子，几乎合拢，中间留一道细缝
  ctx.saveGState(); ctx.addPath(screenPath); ctx.clip()
  let top = screen.maxY, bottom = screen.minY, mid = screen.midX, gap: CGFloat = 10
  for side in [-1.0, 1.0] as [CGFloat] {
    let outer = side < 0 ? screen.minX : screen.maxX
    let inner = mid + side * gap
    // 帘子轮廓：上沿平直，内侧边缘向下略收，下摆微微外摆
    let p = CGMutablePath()
    p.move(to: CGPoint(x: outer, y: top))
    p.addLine(to: CGPoint(x: inner, y: top))
    p.addCurve(to: CGPoint(x: inner + side * 6, y: bottom),
               control1: CGPoint(x: inner + side * 14, y: top - 140), control2: CGPoint(x: inner - side * 4, y: bottom + 120))
    p.addLine(to: CGPoint(x: outer, y: bottom))
    p.closeSubpath()
    ctx.saveGState(); ctx.addPath(p); ctx.clip()
    linear(ctx, [c(0x9E1F3D), c(0x6A0F26)], from: CGPoint(x: mid, y: top), to: CGPoint(x: mid, y: bottom))
    // 褶皱：竖向明暗条纹
    let folds = 4, w = abs(inner - outer) / CGFloat(folds)
    for i in 0..<folds {
      let x0 = min(outer, inner) + CGFloat(i) * w
      linear(ctx, [c(0x000000, 0.0), c(0x000000, 0.28), c(0xFFFFFF, 0.10), c(0x000000, 0.0)],
             from: CGPoint(x: x0, y: 0), to: CGPoint(x: x0 + w, y: 0))
      ctx.setBlendMode(.normal)
    }
    ctx.restoreGState()
  }
  // 横杆阴影
  linear(ctx, [c(0x000000, 0.45), c(0x000000, 0)], from: CGPoint(x: 0, y: top), to: CGPoint(x: 0, y: top - 40))
  ctx.restoreGState()
  // 横杆（略超出屏幕）
  ctx.saveGState()
  let rod = CGRect(x: screen.minX - 8, y: top - 6, width: screen.width + 16, height: 18)
  ctx.addPath(CGPath(roundedRect: rod, cornerWidth: 9, cornerHeight: 9, transform: nil)); ctx.clip()
  linear(ctx, [c(0xF2D27A), c(0xB8892E)], from: CGPoint(x: 0, y: rod.maxY), to: CGPoint(x: 0, y: rod.minY))
  ctx.restoreGState()

  // 5. 右上角远程信号（三道弧）
  ctx.setStrokeColor(c(0x7FD3FF)); ctx.setLineCap(.round)
  let o = CGPoint(x: 742, y: 782)
  for (i, r) in [30.0, 60.0, 90.0].enumerated() {
    ctx.setLineWidth(19); ctx.setAlpha(1 - CGFloat(i) * 0.18)
    ctx.addArc(center: o, radius: r, startAngle: .pi * 0.06, endAngle: .pi * 0.44, clockwise: false); ctx.strokePath()
  }
  ctx.setAlpha(1); ctx.setFillColor(c(0x7FD3FF))
  ctx.fillEllipse(in: CGRect(x: o.x - 12, y: o.y - 12, width: 24, height: 24))
  return rep
}

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent("build/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
    try draw(size: base * scale).representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
  }
}
try draw(size: 1024).representation(using: .png, properties: [:])!.write(to: root.appendingPathComponent("build/AppIcon-1024.png"))
try draw(size: 256).representation(using: .png, properties: [:])!.write(to: root.appendingPathComponent("Resources/AppIcon.png"))
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try p.run(); p.waitUntilExit()
print("wrote Resources/AppIcon.icns")
