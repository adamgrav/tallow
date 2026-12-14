import Foundation

/// What someone chooses: three colors, when they wake, and where they are.
public struct Settings: Codable, Equatable, Sendable {
  public var daytime: Double = 6500
  public var sunset: Double = 3400
  public var bedtime: Double = 1900
  /// When they wake, in minutes after midnight.
  public var wake: Int = 8 * 60
  /// Wake an hour later on Saturday and Sunday.
  public var sleepInOnWeekends = false
  /// Change color at sunset and bedtime in one step, rather than fading with the sun.
  public var fastTransitions = false
  /// Show true color while the app in front is full screen, for films and games.
  public var pauseInFullScreen = false
  /// Switch the Mac to Dark at sunset and back to Light in the morning.
  public var darkAtNight = false
  /// Turn on and off, pause, and warm or cool the screen from the keyboard.
  public var shortcuts = true
  /// Without a place, the sun is taken to set at 19:00 and rise at 07:00.
  public var location: Coordinate?
  /// What the place is called, for showing; it doesn't affect the schedule.
  public var placeName: String?
  /// Where the place came from; a guess from the time zone follows the Mac when it moves.
  public var placeSource: PlaceSource?

  public init() {}

  /// Missing keys, and values that don't read as their type, keep their defaults: settings saved
  /// by an older Tallow still load, and one bad value doesn't cost the rest.
  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    func value<T: Decodable>(_ key: CodingKeys) -> T? {
      (try? c.decodeIfPresent(T.self, forKey: key)) ?? nil
    }
    let d = Settings()
    daytime = value(.daytime) ?? d.daytime
    sunset = value(.sunset) ?? d.sunset
    bedtime = value(.bedtime) ?? d.bedtime
    wake = value(.wake) ?? d.wake
    sleepInOnWeekends = value(.sleepInOnWeekends) ?? d.sleepInOnWeekends
    fastTransitions = value(.fastTransitions) ?? d.fastTransitions
    pauseInFullScreen = value(.pauseInFullScreen) ?? d.pauseInFullScreen
    shortcuts = value(.shortcuts) ?? d.shortcuts
    darkAtNight = value(.darkAtNight) ?? d.darkAtNight
    location = value(.location)
    placeName = value(.placeName)
    placeSource = value(.placeSource)
  }
}

extension Settings {
  /// The color chosen for a part of the day.
  public static func color(for phase: Phase) -> WritableKeyPath<Settings, Double> {
    switch phase {
    case .day: \.daytime
    case .sunset: \.sunset
    case .bedtime: \.bedtime
    }
  }

  /// Warms (negative) or cools the color of `phase` in steps of `delta`, within what a
  /// display can show.
  public mutating func nudge(_ phase: Phase, by delta: Double) {
    let key = Self.color(for: phase)
    let stepped = ((self[keyPath: key] + delta) / abs(delta)).rounded() * abs(delta)
    self[keyPath: key] = min(max(stepped, ColorTemperature.warmest), ColorTemperature.neutral)
  }
}

public enum PlaceSource: String, Codable, Sendable {
  /// The principal city of the Mac's time zone.
  case timeZone
  /// Found by name.
  case search
  /// Where the Mac is, from Location Services.
  case device
  /// Brought over from f.lux.
  case flux
}

public enum Phase: Equatable, Sendable {
  case day, sunset, bedtime
}

public struct Target: Equatable, Sendable {
  public var kelvin: Double
  public var phase: Phase

  public init(kelvin: Double, phase: Phase) {
    self.kelvin = kelvin
    self.phase = phase
  }
}

/// The color a screen should be at any moment: daytime while the sun is up, the sunset color
/// after it sets, and the bedtime color from a while before waking until waking.
public struct Schedule: Sendable {
  public var settings: Settings
  public var calendar: Calendar

  /// Bedtime starts this long before waking: eight hours' sleep and half an hour to wind down.
  public static let bedtimeLead: TimeInterval = 8.5 * 3600
  /// Slow transitions fade into bedtime over an hour and out of it over half an hour.
  static let bedtimeFade: TimeInterval = 3600
  static let wakeFade: TimeInterval = 1800
  /// Slow transitions fade from the daytime color as the sun goes from 3° above the horizon
  /// to 6° below it: civil twilight.
  static let dusk = (start: 3.0, end: -6.0)

  public init(settings: Settings, calendar: Calendar = .current) {
    self.settings = settings
    self.calendar = calendar
  }

  public func target(at date: Date) -> Target {
    let night = nightFraction(at: date)
    let bed = bedtimeFraction(at: date)
    let sun = ColorTemperature.interpolate(
      from: settings.daytime, to: settings.sunset, fraction: night)
    let kelvin = ColorTemperature.interpolate(from: sun, to: settings.bedtime, fraction: bed)
    let phase: Phase = bed >= 0.5 ? .bedtime : night >= 0.5 ? .sunset : .day
    return Target(kelvin: kelvin, phase: phase)
  }

  /// The first wake after `date`.
  public func nextWake(after date: Date) -> Date {
    let today = wake(on: date)
    return today > date ? today : wake(on: day(after: date, by: 1))
  }

  /// A nearby sunrise for a pause. Only use the 07:00 fallback without a location.
  /// During polar day or night there may be no sunrise for weeks.
  public func nextSunrise(after date: Date) -> Date? {
    guard let place = settings.location else {
      return calendar.nextDate(
        after: date, matching: DateComponents(hour: 7), matchingPolicy: .nextTime)
    }
    for offset in 0...2 {
      let noon = Sun.noon(on: day(after: date, by: offset), at: place, calendar: calendar)
      if noon > date, let rise = Sun.sunrise(before: noon, at: place), rise > date {
        return rise
      }
    }
    return nil
  }

  /// When the bedtime color starts before the next wake.
  public func bedtimeStart(after date: Date) -> Date {
    nextWake(after: date).addingTimeInterval(-Self.bedtimeLead)
  }

  /// 0 by day, 1 at night.
  func nightFraction(at date: Date) -> Double {
    guard let place = settings.location else { return clockNightFraction(at: date) }
    let elevation = Sun.elevation(at: date, at: place)
    if settings.fastTransitions { return elevation < Sun.horizon ? 1 : 0 }
    return smoothstep((Self.dusk.start - elevation) / (Self.dusk.start - Self.dusk.end))
  }

  /// 0 when awake, 1 in bedtime.
  func bedtimeFraction(at date: Date) -> Double {
    let start = bedtimeStart(after: date)
    let sinceWake = date.timeIntervalSince(previousWake(atOrBefore: date))
    if settings.fastTransitions { return date >= start ? 1 : 0 }
    let fadingIn = date >= start ? date.timeIntervalSince(start) / Self.bedtimeFade : 0
    let fadingOut = 1 - sinceWake / Self.wakeFade
    return smoothstep(max(fadingIn, fadingOut))
  }

  /// Sunset at 19:00 and sunrise at 07:00, each over an hour when fading.
  private func clockNightFraction(at date: Date) -> Double {
    let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
    let hours =
      Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
    if settings.fastTransitions { return hours >= 19 || hours < 7 ? 1 : 0 }
    let evening = hours - 18.5
    let morning = 7.5 - hours
    return smoothstep(max(evening, morning))
  }

  private func wake(on date: Date) -> Date {
    let midnight = calendar.startOfDay(for: date)
    let sleepIn = settings.sleepInOnWeekends && calendar.isDateInWeekend(midnight) ? 60 : 0
    return calendar.date(byAdding: .minute, value: settings.wake + sleepIn, to: midnight)
      ?? midnight
  }

  private func previousWake(atOrBefore date: Date) -> Date {
    let today = wake(on: date)
    return today <= date ? today : wake(on: day(after: date, by: -1))
  }

  private func day(after date: Date, by days: Int) -> Date {
    calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: date)) ?? date
  }
}

/// Clamped to 0...1 and eased, so fades start and finish gently.
private func smoothstep(_ x: Double) -> Double {
  let t = min(max(x, 0), 1)
  return t * t * (3 - 2 * t)
}

extension Schedule {
  /// The 06:00 on or before `date`, where the popover's sun curve starts.
  public func dayStart(for date: Date) -> Date {
    let six = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: date) ?? date
    return six <= date ? six : calendar.date(byAdding: .day, value: -1, to: six) ?? six
  }

  /// Whether the sun is climbing: before noon, so a night that's still dark after waking is
  /// morning rather than evening.
  public func sunIsRising(at date: Date) -> Bool {
    elevation(at: date.addingTimeInterval(600)) > elevation(at: date)
  }

  /// The sun's elevation in degrees; without a place, a sun that rises at 07:00 and sets at 19:00.
  public func elevation(at date: Date) -> Double {
    if let place = settings.location { return Sun.elevation(at: date, at: place) }
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
    return 40 * sin((hours - 7) / 24 * 2 * .pi)
  }
}
