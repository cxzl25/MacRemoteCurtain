// 菜单栏帘子图标（app 与 scripts/menubar-preview/main.swift 共用）
import AppKit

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
