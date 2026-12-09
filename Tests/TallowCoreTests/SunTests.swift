import Foundation
import Testing

@testable import TallowCore

@Suite struct SunTests {
  let amsterdam = Coordinate(latitude: 52.3676, longitude: 4.9041)
  let sydney = Coordinate(latitude: -33.8688, longitude: 151.2093)
  let tromso = Coordinate(latitude: 69.6492, longitude: 18.9553)

  func calendar(_ zone: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: zone)!
    return c
  }

  func date(_ s: String, _ zone: String) -> Date {
    let f = DateFormatter()
    f.calendar = calendar(zone)
    f.timeZone = TimeZone(identifier: zone)!
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.date(from: s)!
  }

  func expectNear(_ a: Date, _ b: Date, minutes: Double) {
    #expect(
      abs(a.timeIntervalSince(b)) <= minutes * 60, "\(a) is not within \(minutes) min of \(b)")
  }

  @Test func winterSolsticeInAmsterdam() throws {
    let cal = calendar("Europe/Amsterdam")
    let day = date("2026-12-21 12:00", "Europe/Amsterdam")
    let noon = Sun.noon(on: day, at: amsterdam, calendar: cal)
    expectNear(noon, date("2026-12-21 12:38", "Europe/Amsterdam"), minutes: 2)
    // The sun's centre at noon sits 90° - latitude - 23.44° up.
    #expect(abs(Sun.elevation(at: noon, at: amsterdam) - 14.19) < 0.2)
    let sun = try #require(Sun.riseAndSet(on: day, at: amsterdam, calendar: cal))
    expectNear(sun.rise, date("2026-12-21 08:48", "Europe/Amsterdam"), minutes: 3)
    expectNear(sun.set, date("2026-12-21 16:29", "Europe/Amsterdam"), minutes: 3)
  }

  @Test func summerSolsticeInSydneyFarFromGreenwich() throws {
    let cal = calendar("Australia/Sydney")
    let day = date("2026-12-21 09:00", "Australia/Sydney")
    let sun = try #require(Sun.riseAndSet(on: day, at: sydney, calendar: cal))
    expectNear(sun.rise, date("2026-12-21 05:41", "Australia/Sydney"), minutes: 3)
    expectNear(sun.set, date("2026-12-21 20:05", "Australia/Sydney"), minutes: 3)
  }

  @Test func equinoxNoonOnTheEquatorIsOverhead() {
    let noon = Sun.noon(
      on: date("2026-03-20 12:00", "UTC"), at: Coordinate(latitude: 0, longitude: 0),
      calendar: calendar("UTC"))
    #expect(Sun.elevation(at: noon, at: Coordinate(latitude: 0, longitude: 0)) > 89.5)
  }

  @Test func noSunriseInPolarNightOrSunsetInMidnightSun() {
    let cal = calendar("Europe/Oslo")
    #expect(
      Sun.riseAndSet(on: date("2026-12-21 12:00", "Europe/Oslo"), at: tromso, calendar: cal) == nil)
    #expect(
      Sun.riseAndSet(on: date("2026-06-21 12:00", "Europe/Oslo"), at: tromso, calendar: cal) == nil)
  }
}
