import AppKit
import TallowCore

extension MenuIcon {
  /// A template so the system tints the sun and its reflection together.
  var image: NSImage {
    let icon = self
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
      NSColor.black.setFill()
      let bar = { (x: Double, y: Double, w: Double, h: Double) in
        NSBezierPath(
          roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: 0.75, yRadius: 0.75
        ).fill()
      }
      switch icon.symbol {
      case .paused:
        bar(5, 2, 3, 7)
        bar(10, 2, 3, 7)
      case .moon:
        NSBezierPath(ovalIn: NSRect(x: 4, y: 0, width: 10, height: 10)).fill()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.compositingOperation = .clear
        NSBezierPath(ovalIn: NSRect(x: 7, y: -1, width: 9, height: 9)).fill()
        NSGraphicsContext.restoreGraphicsState()
      case .sun, .horizon:
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: 0, y: 0, width: 18, height: 10).clip()
        let top = icon.symbol == .sun ? 0.5 : 4.0
        NSBezierPath(ovalIn: NSRect(x: 3, y: top, width: 12, height: 12)).fill()
        NSGraphicsContext.restoreGraphicsState()
      }
      let weight = icon.bold ? 2.5 : 1.5
      bar(1, 11.5, 16, weight)
      bar(5, 14.5, 8, weight)
      return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Tallow"
    return image
  }
}
