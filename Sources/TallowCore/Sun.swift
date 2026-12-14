import Foundation

/// A place on Earth in degrees: north and east are positive.
public struct Coordinate: Codable, Equatable, Sendable {
  public var latitude: Double
  public var longitude: Double

  public init(latitude: Double, longitude: Double) {
    self.latitude = latitude
    self.longitude = longitude
  }
}

/// Where the sun is, from NOAA's solar position equations: good to a minute or so, which is
/// far finer than a screen needs.
public enum Sun {
  /// The sun's height above the horizon at sunrise and sunset: its top edge, with the
  /// atmosphere bending its light.
  public static let horizon = -0.833

  /// The angle of the sun's centre above the horizon, in degrees, without refraction.
  public static func elevation(at date: Date, at place: Coordinate) -> Double {
    let p = position(at: date)
    let minutes = date.timeIntervalSince1970.truncatingRemainder(dividingBy: 86_400) / 60
    let solarTime = (minutes + p.equationOfTime + 4 * place.longitude)
      .truncatingRemainder(dividingBy: 1440)
    let hourAngle = radians(solarTime / 4 - 180)
    let latitude = radians(place.latitude)
    let cosZenith =
      sin(latitude) * sin(p.declination) + cos(latitude) * cos(p.declination) * cos(hourAngle)
    return 90 - degrees(acos(min(max(cosZenith, -1), 1)))
  }

  /// When the sun is highest on the local day holding `date`.
  public static func noon(on date: Date, at place: Coordinate, calendar: Calendar) -> Date {
    let localNoon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
    let utcMidnight = (localNoon.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400
    let minutes = 720 - 4 * place.longitude - position(at: localNoon).equationOfTime
    var noon = Date(timeIntervalSince1970: utcMidnight + minutes * 60)
    // Far from Greenwich the UTC day can hold the neighbouring local day's noon.
    while noon.timeIntervalSince(localNoon) > 43_200 { noon.addTimeInterval(-86_400) }
    while localNoon.timeIntervalSince(noon) > 43_200 { noon.addTimeInterval(86_400) }
    return noon
  }

  /// The morning crossing can exist without an evening one as midnight sun begins.
  static func sunrise(before noon: Date, at place: Coordinate) -> Date? {
    let start = noon.addingTimeInterval(-43_200)
    guard elevation(at: start, at: place) < horizon else { return nil }
    return crossing({ elevation(at: $0, at: place) - horizon }, from: start, to: noon)
  }

  /// Both crossings on the local day holding `date`, or nil if either is missing.
  public static func riseAndSet(
    on date: Date, at place: Coordinate, calendar: Calendar
  ) -> (rise: Date, set: Date)? {
    let noon = noon(on: date, at: place, calendar: calendar)
    let above = { (t: Date) in elevation(at: t, at: place) - horizon }
    guard
      let rise = sunrise(before: noon, at: place),
      let set = crossing(above, from: noon, to: noon.addingTimeInterval(43_200))
    else { return nil }
    return (rise, set)
  }

  /// Where `f` changes sign between `a` and `b`, to within a second; nil if it doesn't.
  private static func crossing(_ f: (Date) -> Double, from a: Date, to b: Date) -> Date? {
    var (a, b) = (a, b)
    let fa = f(a)
    guard (fa < 0) != (f(b) < 0) else { return nil }
    while b.timeIntervalSince(a) > 1 {
      let mid = a.addingTimeInterval(b.timeIntervalSince(a) / 2)
      if (f(mid) < 0) == (fa < 0) { a = mid } else { b = mid }
    }
    return a
  }

  /// The sun's declination (radians) and the equation of time (minutes) at `date`.
  private static func position(at date: Date) -> (declination: Double, equationOfTime: Double) {
    let julianDay = date.timeIntervalSince1970 / 86_400 + 2_440_587.5
    let t = (julianDay - 2_451_545) / 36_525
    let meanLongitude = radians(
      (280.46646 + t * (36000.76983 + t * 0.0003032)).truncatingRemainder(dividingBy: 360))
    let anomaly = radians(357.52911 + t * (35999.05029 - 0.0001537 * t))
    let eccentricity = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)
    let centre =
      sin(anomaly) * (1.914602 - t * (0.004817 + 0.000014 * t))
      + sin(2 * anomaly) * (0.019993 - 0.000101 * t) + sin(3 * anomaly) * 0.000289
    let omega = radians(125.04 - 1934.136 * t)
    let apparentLongitude = meanLongitude + radians(centre - 0.00569 - 0.00478 * sin(omega))
    let meanObliquity = 23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60
    let obliquity = radians(meanObliquity + 0.00256 * cos(omega))
    let declination = asin(sin(obliquity) * sin(apparentLongitude))
    let y = pow(tan(obliquity / 2), 2)
    let equationOfTime =
      4
      * degrees(
        y * sin(2 * meanLongitude) - 2 * eccentricity * sin(anomaly) + 4 * eccentricity * y
          * sin(anomaly) * cos(2 * meanLongitude) - 0.5 * y * y * sin(4 * meanLongitude) - 1.25
          * eccentricity * eccentricity * sin(2 * anomaly))
    return (declination, equationOfTime)
  }
}

private func radians(_ d: Double) -> Double { d * .pi / 180 }
private func degrees(_ r: Double) -> Double { r * 180 / .pi }
