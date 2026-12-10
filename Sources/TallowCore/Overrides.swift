import Foundation

/// Why the screen shows true color rather than the schedule's.
public enum PauseReason: Equatable, Sendable {
  case off
  /// A pause with an end, such as an hour from now or sunrise.
  case until(Date)
  /// The app in front, by name, which someone chose to pause for.
  case app(String)
  case fullScreen
}

/// What the displays should show at one moment.
public struct Screen: Equatable, Sendable {
  /// The color to fade to; Darkroom doesn't use it.
  public var kelvin: Double
  /// Red on black, from the transfer tables.
  public var darkroom: Bool
  /// Gray, from the Grayscale color filter.
  public var gray: Bool

  public init(kelvin: Double, darkroom: Bool = false, gray: Bool = false) {
    self.kelvin = kelvin
    self.darkroom = darkroom
    self.gray = gray
  }
}

/// What stands between the schedule and the screen: being off, a pause, an effect.
///
/// Times are compared with the moment asked about, so a pause or a film that has run out
/// counts as over even before anyone clears it.
public struct Overrides: Equatable, Sendable {
  public var enabled: Bool
  public var pausedUntil: Date?
  /// The app in front, when someone paused for it.
  public var pausedApp: String?
  /// Whether a full-screen app is in front and Tallow pauses for those.
  public var fullScreen: Bool
  public var effect: Effect?
  public var movieUntil: Date?

  public init(
    enabled: Bool = true, pausedUntil: Date? = nil, pausedApp: String? = nil,
    fullScreen: Bool = false, effect: Effect? = nil, movieUntil: Date? = nil
  ) {
    self.enabled = enabled
    self.pausedUntil = pausedUntil
    self.pausedApp = pausedApp
    self.fullScreen = fullScreen
    self.effect = effect
    self.movieUntil = movieUntil
  }

  /// The first reason to show true color, in the order the popover names them.
  public func pauseReason(at now: Date) -> PauseReason? {
    if !enabled { return .off }
    if let until = pausedUntil, until > now { return .until(until) }
    if let app = pausedApp { return .app(app) }
    if fullScreen { return .fullScreen }
    return nil
  }

  /// The effect on screen: none while off or paused, so a pause shows true color, and none
  /// once a film's time is up.
  public func shownEffect(at now: Date) -> Effect? {
    guard pauseReason(at: now) == nil, let effect else { return nil }
    if effect == .movie, let until = movieUntil, until <= now { return nil }
    return effect
  }

  /// What the displays should show while the schedule asks for `scheduled`.
  public func screen(scheduled: Double, at now: Date) -> Screen {
    if pauseReason(at: now) != nil { return Screen(kelvin: ColorTemperature.neutral) }
    let effect = shownEffect(at: now)
    let kelvin = effect == .movie ? max(scheduled, Effect.movieWarmest) : scheduled
    return Screen(kelvin: kelvin, darkroom: effect == .darkroom, gray: effect?.grays == true)
  }
}

/// Turning the Grayscale filter on and off without taking it from someone who turned it on
/// themselves. The filter is a setting that outlives Tallow, so who owns it is remembered too.
public enum GrayscaleOwner {
  public struct Step: Equatable, Sendable {
    /// What to set the filter to, or nil to leave it.
    public var set: Bool?
    /// Whether Tallow owns the filter afterwards.
    public var owned: Bool
  }

  /// The step from the filter's state to what the screen wants. A filter that's already on
  /// isn't taken over; one Tallow turned on, perhaps before a crash, is turned back off.
  public static func step(want: Bool, isOn: Bool, owned: Bool) -> Step {
    if want { return isOn ? Step(set: nil, owned: owned) : Step(set: true, owned: true) }
    return owned ? Step(set: false, owned: false) : Step(set: nil, owned: false)
  }
}

extension TransferTable {
  /// The table that puts `screen` on a display calibrated by this table, at `shown` while a
  /// fade passes through it.
  public func showing(_ screen: Screen, shown: Double, primaries: Primaries) -> TransferTable {
    if screen.darkroom { return darkroom() }
    return scaled(by: ColorTemperature.gains(kelvin: shown, primaries: primaries))
  }
}
