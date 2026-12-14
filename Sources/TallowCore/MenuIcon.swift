import Foundation

/// The same sky at dawn and dusk, independent of the screen's warmth and any overrides.
public struct Sky: Equatable, Sendable {
  /// From clear blue to vermilion as the sun approaches the horizon.
  public let sunset: Double
  /// From vermilion to indigo once the sun is below the horizon.
  public let night: Double

  public init(elevation: Double) {
    sunset = min(max((12 - elevation) / 11, 0), 1)
    night = min(max((-2 - elevation) / 10, 0), 1)
  }
}

/// Just the changes worth drawing at 18 points.
public struct MenuIcon: Equatable, Sendable {
  public enum Symbol: Sendable { case sun, horizon, moon, paused }
  public let symbol: Symbol
  public let dimmed: Bool
  public let bold: Bool

  public init(_ schedule: Schedule, _ overrides: Overrides, at date: Date) {
    let sky = Sky(elevation: schedule.elevation(at: date))
    let reason = overrides.pauseReason(at: date)
    dimmed = reason == .off
    bold = overrides.shownEffect(at: date) == .darkroom
    if reason != nil && !dimmed {
      symbol = .paused
    } else if sky.night >= 0.6 {
      symbol = .moon
    } else {
      symbol = sky.sunset >= 0.75 ? .horizon : .sun
    }
  }
}
