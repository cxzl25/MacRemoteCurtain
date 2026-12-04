// 生成 docs/images/menubar-icons.png：菜单栏图标三种状态 × 浅色/深色菜单栏
// 用法：xcrun swiftc Sources/Glyph.swift scripts/menubar-preview/main.swift -o build/preview && build/preview
import AppKit

let states: [(Int, String, String)] = [(0, "Idle", "未黑屏"), (1, "Blacked out", "黑屏中"), (2, "Paused", "已暂停")]
let scale: CGFloat = 2                       // 按 @2x 出图，README 里以一半宽度显示
let colW: CGFloat = 240, rowH: CGFloat = 150, labelH: CGFloat = 56
let W = colW * CGFloat(states.count), H = rowH * 2 + labelH
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale), bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: W, height: H)
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

func tinted(_ g: NSImage, _ color: NSColor) -> NSImage {
  NSImage(size: g.size, flipped: false) { r in g.draw(in: r); color.set(); r.fill(using: .sourceAtop); return true }
}
NSColor.white.setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
let rows: [(NSColor, NSColor, String)] = [(NSColor(white: 0.94, alpha: 1), .black, "Light"), (NSColor(white: 0.17, alpha: 1), .white, "Dark")]
for (r, (bg, fg, _)) in rows.enumerated() {
  let y = H - CGFloat(r + 1) * rowH
  bg.setFill(); NSRect(x: 0, y: y, width: W, height: rowH).fill()
  for (i, (state, _, _)) in states.enumerated() {
    let x0 = CGFloat(i) * colW
    let big = tinted(curtainGlyph(state: state, scale: 4), fg)            // 放大 4 倍：72pt
    big.draw(in: NSRect(x: x0 + 50, y: y + (rowH - 72) / 2, width: 72, height: 72))
    let real = tinted(curtainGlyph(state: state, scale: 1), fg)           // 实际大小：18pt
    real.draw(in: NSRect(x: x0 + 160, y: y + (rowH - 18) / 2, width: 18, height: 18))
  }
}
// 列之间的分隔线
NSColor(white: 0.5, alpha: 0.25).setFill()
for i in 1..<states.count { NSRect(x: CGFloat(i) * colW, y: labelH, width: 1, height: rowH * 2).fill() }
// 底部标签
let para = NSMutableParagraphStyle(); para.alignment = .center
for (i, (_, en, zh)) in states.enumerated() {
  let attr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 17, weight: .medium), .foregroundColor: NSColor(white: 0.15, alpha: 1), .paragraphStyle: para]
  NSAttributedString(string: "\(en) · \(zh)", attributes: attr).draw(in: NSRect(x: CGFloat(i) * colW, y: 16, width: colW, height: 26))
}
let out = URL(fileURLWithPath: "docs/images/menubar-icons.png")
try! rep.representation(using: .png, properties: [:])!.write(to: out)
print("wrote \(out.path)")
