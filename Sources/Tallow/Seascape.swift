import SwiftUI
import TallowCore

/// Countermatter's Tallow print, composed around the temperature on the left.
/// The print fills the 340 × 150 header. Only the water's color continues below it.
struct Seascape: View, Equatable {
  let sky: Sky

  var air: Color {
    let orange = (251.0, 76.0, 34.0)
    return sky.night > 0
      ? blend(orange, (41, 23, 67), sky.night)
      : blend((154, 210, 229), orange, sky.sunset)
  }

  private var sea: Color {
    let dusk = (28.0, 25.0, 35.0)
    return sky.night > 0
      ? blend(dusk, (17, 13, 35), sky.night)
      : blend((18, 34, 46), dusk, sky.sunset)
  }

  private var gold: Color { blend((255, 205, 77), (249, 226, 194), sky.night) }

  /// Switch ink while the sky is darkening, keeping even the small status legible.
  var ink: Color {
    if sky.night < 0.06 { return Color(red: 0.19, green: 0.06, blue: 0.12) }
    if sky.night < 0.183 { return .black }
    if sky.night < 0.26 { return .white }
    return Color(red: 1, green: 0.94, blue: 0.8)
  }

  private typealias RGB = (Double, Double, Double)

  private func blend(_ a: RGB, _ b: RGB, _ t: Double) -> Color {
    let mix = { (x: Double, y: Double) in (x + (y - x) * t) / 255 }
    return Color(red: mix(a.0, b.0), green: mix(a.1, b.1), blue: mix(a.2, b.2))
  }

  var body: some View {
    Canvas(opaque: true) { context, size in
      let x = 233 + 17 * sky.sunset + 14 * sky.night
      let y = 70 + 29 * (sky.sunset - sky.night)
      context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(air))
      skyDetails(in: context)
      let disc = { (x: Double, y: Double, r: Double) in
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
      }
      var sun = context
      sun.clip(to: disc(x, y, 39))
      // Slide the shadow in from the rim so the crescent never starts as a hole.
      if sky.night > 0.29 {
        let offset = 1 + 2.82 * (1 - sky.night)
        sun.clip(to: disc(x + 21 * offset, y - 15 * offset, 38), options: .inverse)
      }
      sun.fill(Path(CGRect(origin: .zero, size: size)), with: .color(gold))
      var stripes = Path()
      for i in 0..<20 {
        let t = Double(i)
        stripes.addRect(CGRect(x: x - 39, y: 107 - 2.5 * t, width: 78, height: 2 - 0.09 * t))
      }
      sun.fill(stripes, with: .color(air))
      water(in: context, reflection: x)
    }
    .clipped()
    .overlay(alignment: .bottom) { waterFade }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  /// Fade the strokes into solid water at the header edge, then into the popover behind the
  /// sun curve. Leave more of the moon's reflection visible at night.
  private var waterFade: some View {
    let above = 28 - 10 * sky.night
    let below = 74 + 16 * sky.night
    let edge = above / (above + below)
    let color = sea
    return LinearGradient(
      stops: [
        .init(color: color.opacity(0), location: 0),
        .init(color: color, location: edge),
        .init(color: color.opacity(0.36 + 0.12 * sky.night), location: edge + 0.42 * (1 - edge)),
        .init(color: color.opacity(0), location: 1),
      ],
      startPoint: .top, endPoint: .bottom
    )
    .frame(height: above + below)
    .offset(y: below)
  }

  private func skyDetails(in context: GraphicsContext) {
    if sky.night < 0.5 {
      var birds = Path()
      for (x, y) in [(201.0, 16.0), (210.0, 12.0), (219.0, 19.0)] {
        birds.move(to: CGPoint(x: x - 4, y: y - 1))
        birds.addQuadCurve(to: CGPoint(x: x, y: y + 2), control: CGPoint(x: x - 1, y: y - 1))
        birds.addQuadCurve(to: CGPoint(x: x + 4, y: y - 3), control: CGPoint(x: x + 1, y: y - 2))
      }
      context.stroke(birds, with: .color(sea.opacity(1 - 2 * sky.night)), lineWidth: 0.9)
    }
    guard sky.night > 0 else { return }
    // A fixed constellation. Fainter stars appear later.
    for i in 0..<42 {
      let x = 183 + (i * 47) % 152
      let y = 5 + (i * i * 19 + 7 * i) % 99
      if x > 255 && y < 50 || x < 216 && y < 95 { continue }
      let light = min(1, max(0, sky.night * 2 - Double(i % 7) / 5))
      let d = i.isMultiple(of: 5) ? 1.8 : 1.0
      let star = CGRect(x: Double(x), y: Double(y), width: d, height: d)
      var point = Path(ellipseIn: star)
      if i.isMultiple(of: 10) {
        point.addEllipse(in: star.insetBy(dx: -1.6, dy: 0.6))
        point.addEllipse(in: star.insetBy(dx: 0.6, dy: -1.6))
      }
      context.fill(point, with: .color(gold.opacity(light)))
    }
  }

  private func water(in context: GraphicsContext, reflection x: Double) {
    context.fill(Path(CGRect(x: 0, y: 109, width: 340, height: 41)), with: .color(sea))
    var lines = Path()
    var light = Path()
    for i in 1...20 {
      let t = Double(i) / 21
      let y = 109 + 41 * pow(t, 1.45)
      let width = (68 - 30 * t) * (0.9 + 0.1 * sin(82 * t))
      let shift = 3 * sin(37 * t + sky.night * 4)
      let h = 0.4 + t
      lines.addRect(CGRect(x: 0, y: y, width: 340, height: h))
      light.addRect(CGRect(x: x + shift - width / 2, y: y, width: width, height: h))
    }
    context.fill(lines, with: .color(air))
    context.fill(light, with: .color(gold))

    // The headland interrupts the horizontal strokes of the water.
    var coast = Path()
    for i in 0...13 {
      let t = Double(i)
      coast.move(to: CGPoint(x: 0, y: 112 + t * 3.2))
      coast.addCurve(
        to: CGPoint(x: 199 - 5 * t, y: 151 + 2 * t),
        control1: CGPoint(x: 59, y: 108 + 4 * t),
        control2: CGPoint(x: 98 - 3 * t, y: 143 + t))
      if i == 0 {
        coast.addLine(to: CGPoint(x: 0, y: 151))
        context.fill(coast, with: .color(sea))
      }
    }
    context.stroke(coast, with: .color(air), lineWidth: 0.65)
  }
}
