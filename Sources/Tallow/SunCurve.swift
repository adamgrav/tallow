import SwiftUI
import TallowCore

/// The sun's height over a day from 06:00, drawn in the color the screen will be at each hour.
struct SunCurve: View {
  let schedule: Schedule
  let now: Date

  private static let samples = 96

  var body: some View {
    Canvas { context, size in
      let points = curve(in: size)
      let horizon = points.horizonY
      var dashes = Path()
      dashes.move(to: CGPoint(x: 0, y: horizon))
      dashes.addLine(to: CGPoint(x: size.width, y: horizon))
      context.stroke(
        dashes, with: .color(.secondary.opacity(0.5)),
        style: StrokeStyle(lineWidth: 1, dash: [2, 4]))

      for (a, b) in zip(points.line, points.line.dropFirst()) {
        var segment = Path()
        segment.move(to: a.point)
        segment.addLine(to: b.point)
        context.stroke(
          segment, with: .color(screenColor(a.kelvin)),
          style: StrokeStyle(lineWidth: 3, lineCap: .round))
      }

      let dot = points.now
      context.fill(
        Path(ellipseIn: CGRect(x: dot.point.x - 13, y: dot.point.y - 13, width: 26, height: 26)),
        with: .color(screenColor(dot.kelvin).opacity(0.25)))
      context.fill(
        Path(ellipseIn: CGRect(x: dot.point.x - 5.5, y: dot.point.y - 5.5, width: 11, height: 11)),
        with: .color(screenColor(dot.kelvin)))
    }
    .accessibilityLabel("Today's sun, colored by how warm the screen will be")
  }

  /// The day starts at the 06:00 before `now`.
  var start: Date {
    let calendar = schedule.calendar
    let six = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: now) ?? now
    return six <= now ? six : calendar.date(byAdding: .day, value: -1, to: six) ?? six
  }

  private struct Sample {
    var point: CGPoint
    var kelvin: Double
  }

  private func curve(in size: CGSize) -> (line: [Sample], now: Sample, horizonY: CGFloat) {
    let start = self.start
    let span: TimeInterval = 24 * 3600
    let times = (0...Self.samples).map {
      start.addingTimeInterval(span * Double($0) / Double(Self.samples))
    }
    let heights = (times + [now]).map(elevation)
    let low = heights.min() ?? -1
    let high = max(heights.max() ?? 1, low + 1)
    let inset: CGFloat = 8
    let y = { (e: Double) in inset + (size.height - 2 * inset) * CGFloat((high - e) / (high - low))
    }
    let x = { (t: Date) in size.width * CGFloat(t.timeIntervalSince(start) / span) }
    let sample = { (t: Date, e: Double) in
      Sample(point: CGPoint(x: x(t), y: y(e)), kelvin: schedule.target(at: t).kelvin)
    }
    return (
      zip(times, heights).map(sample), sample(now, heights.last ?? 0),
      y(min(max(0, low), high))
    )
  }

  /// Elevation in degrees; without a place, a sun that rises at 07:00 and sets at 19:00.
  private func elevation(at date: Date) -> Double {
    if let place = schedule.settings.location { return Sun.elevation(at: date, at: place) }
    let parts = schedule.calendar.dateComponents([.hour, .minute], from: date)
    let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
    return 40 * sin((hours - 7) / 24 * 2 * .pi)
  }
}

/// The white a screen shows at `kelvin`.
func screenColor(_ kelvin: Double) -> Color {
  let g = ColorTemperature.gains(kelvin: kelvin, primaries: .displayP3)
  return Color(.displayP3, red: g.red, green: g.green, blue: g.blue)
}
