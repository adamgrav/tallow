import Foundation

/// What the menu-bar icon shows: the popover's sun curve in small, with a dot on it for now.
///
/// The dot moves in half-hour steps, so the icon redraws at most twice an hour.
public struct MenuIcon: Equatable, Sendable {
  /// Points along the curve after the first, one every `step` from 06:00.
  public static let samples = 48
  public static let step: TimeInterval = 24 * 3600 / Double(samples)

  /// The sun's height at each point, from 0 at the day's lowest to 1 at its highest.
  public var heights: [Double]
  /// The point the dot sits on: the step now falls in, and never the last point, which is the
  /// next day's start.
  public var now: Int
  /// Paused: the dot as a ring.
  public var hollow: Bool
  /// Off: the icon dimmed.
  public var dimmed: Bool
  /// Darkroom: a heavier line and dot.
  public var bold: Bool

  public init(
    heights: [Double], now: Int, hollow: Bool = false, dimmed: Bool = false, bold: Bool = false
  ) {
    self.heights = heights
    self.now = now
    self.hollow = hollow
    self.dimmed = dimmed
    self.bold = bold
  }

  public init(_ schedule: Schedule, _ overrides: Overrides, at date: Date) {
    let start = schedule.dayStart(for: date)
    let elevations = (0...Self.samples).map {
      schedule.elevation(at: start.addingTimeInterval(Double($0) * Self.step))
    }
    let low = elevations.min() ?? -1
    let high = max(elevations.max() ?? 1, low + 1)
    let reason = overrides.pauseReason(at: date)
    self.init(
      heights: elevations.map { ($0 - low) / (high - low) },
      now: min(max(Int(date.timeIntervalSince(start) / Self.step), 0), Self.samples - 1),
      hollow: reason != nil && reason != .off, dimmed: reason == .off,
      bold: overrides.shownEffect(at: date) == .darkroom)
  }

  /// When the dot next moves on.
  public static func nextStep(after date: Date, in schedule: Schedule) -> Date {
    let start = schedule.dayStart(for: date)
    let steps = (date.timeIntervalSince(start) / step).rounded(.down) + 1
    return start.addingTimeInterval(steps * step)
  }
}
