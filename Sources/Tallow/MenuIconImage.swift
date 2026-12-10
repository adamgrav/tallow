import AppKit
import TallowCore

extension MenuIcon {
  /// An 18-point template image, so the menu bar tints it for light and dark. The curve keeps
  /// clear of the edges by the dot's width, so the dot is whole at either end of the day.
  var image: NSImage {
    let icon = self
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
      let point = { (i: Int) in
        NSPoint(
          x: 2.5 + 13 * Double(i) / Double(MenuIcon.samples), y: 3.5 + 11 * (1 - icon.heights[i]))
      }
      let line = NSBezierPath()
      line.move(to: point(0))
      for i in 1...MenuIcon.samples { line.line(to: point(i)) }
      line.lineWidth = icon.bold ? 2.2 : 1.5
      line.lineCapStyle = .round
      line.lineJoinStyle = .round
      NSColor.black.set()
      line.stroke()

      let dot = point(icon.now)
      let radius = icon.hollow ? 2.0 : icon.bold ? 2.6 : 2.3
      let disc = NSBezierPath(
        ovalIn: NSRect(x: dot.x - radius, y: dot.y - radius, width: 2 * radius, height: 2 * radius))
      // Clear the line a point around the dot, so the dot stands apart from it.
      let gap = radius + 1
      NSGraphicsContext.current?.compositingOperation = .clear
      NSBezierPath(
        ovalIn: NSRect(x: dot.x - gap, y: dot.y - gap, width: 2 * gap, height: 2 * gap)
      ).fill()
      NSGraphicsContext.current?.compositingOperation = .sourceOver
      if icon.hollow {
        disc.lineWidth = 1.3
        disc.stroke()
      } else {
        disc.fill()
      }
      return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Tallow"
    return image
  }
}
