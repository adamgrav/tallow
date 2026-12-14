import Foundation
import Testing

@testable import TallowCore

@Suite struct ScheduleTests {
  let zone = TimeZone(identifier: "Europe/Amsterdam")!

  var calendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = zone
    return c
  }

  func schedule(_ change: (inout Settings) -> Void = { _ in }) -> Schedule {
    var s = Settings()
    s.location = Coordinate(latitude: 52.3676, longitude: 4.9041)
    change(&s)
    return Schedule(settings: s, calendar: calendar)
  }

  /// Wednesday 9 December 2026 unless another day is given.
  func at(_ time: String, day: String = "2026-12-09") -> Date {
    let f = DateFormatter()
    f.timeZone = zone
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.date(from: "\(day) \(time)")!
  }

  @Test func followsTheDay() {
    let s = schedule()
    #expect(s.target(at: at("13:00")) == Target(kelvin: 6500, phase: .day))
    #expect(s.target(at: at("18:30")) == Target(kelvin: 3400, phase: .sunset))
    #expect(s.target(at: at("23:00")) == Target(kelvin: 3400, phase: .sunset))
    #expect(s.target(at: at("01:00")) == Target(kelvin: 1900, phase: .bedtime))
    #expect(s.target(at: at("07:59")) == Target(kelvin: 1900, phase: .bedtime))
    #expect(s.target(at: at("10:30")) == Target(kelvin: 6500, phase: .day))
  }

  @Test func fadesIntoBedtimeSlowly() {
    let s = schedule()
    #expect(s.bedtimeStart(after: at("20:00")) == at("23:30"))
    let fading = s.target(at: at("23:50")).kelvin
    #expect(fading < 3400 && fading > 1900)
  }

  @Test func fadesAtSunsetSlowly() {
    let s = schedule()
    // A low December sun is in twilight from about 16:10 to 17:15.
    let samples = stride(from: 0, through: 150, by: 10).map {
      s.target(at: at("15:30").addingTimeInterval(Double($0) * 60)).kelvin
    }
    #expect(samples.first == 6500)
    #expect(samples.last == 3400)
    #expect(zip(samples, samples.dropFirst()).allSatisfy { $0 >= $1 })
    #expect(samples.contains { $0 < 6500 && $0 > 3400 })
  }

  @Test func fastTransitionsStep() {
    let s = schedule { $0.fastTransitions = true }
    #expect(s.target(at: at("23:31")).kelvin == 1900)
    #expect(s.target(at: at("16:40")).kelvin == 3400)
    #expect(s.target(at: at("16:20")).kelvin == 6500)
    // Awake before a December sunrise: still the sunset color.
    #expect(s.target(at: at("08:35")) == Target(kelvin: 3400, phase: .sunset))
  }

  @Test func sleepsInOnWeekends() {
    let saturday = "2026-12-12"
    #expect(schedule().target(at: at("08:30", day: saturday)).phase != .bedtime)
    let late = schedule { $0.sleepInOnWeekends = true }
    #expect(late.target(at: at("08:30", day: saturday)) == Target(kelvin: 1900, phase: .bedtime))
    #expect(late.nextWake(after: at("23:00", day: "2026-12-11")) == at("09:00", day: saturday))
  }

  @Test func knowsMorningFromEvening() {
    #expect(schedule().sunIsRising(at: at("07:00")))
    #expect(!schedule().sunIsRising(at: at("18:00")))
    let clock = schedule { $0.location = nil }
    #expect(clock.sunIsRising(at: at("06:00")))
    #expect(!clock.sunIsRising(at: at("20:00")))
  }

  @Test func usesTheClockWithoutAPlace() {
    let s = schedule { $0.location = nil }
    #expect(s.target(at: at("12:00")).kelvin == 6500)
    #expect(s.target(at: at("20:00")).kelvin == 3400)
    #expect(s.nextSunrise(after: at("06:59")) == at("07:00"))
    #expect(s.nextSunrise(after: at("07:00")) == at("07:00", day: "2026-12-10"))
  }

  @Test func sunriseMovesToTomorrowOnlyAfterTodaysCrossing() throws {
    let s = schedule()
    let rise = try #require(s.nextSunrise(after: at("07:00")))
    #expect(rise > at("08:30") && rise < at("09:00"))
    let next = try #require(s.nextSunrise(after: rise))
    #expect(calendar.isDate(next, inSameDayAs: at("09:00", day: "2026-12-10")))
  }

  @Test func lastSunriseBeforeMidnightSunNeedsNoMatchingSunset() throws {
    let s = schedule { $0.location = Coordinate(latitude: 69.6492, longitude: 18.9553) }
    let midnight = at("00:00", day: "2026-05-18")
    let rise = try #require(s.nextSunrise(after: midnight))
    #expect(rise > midnight && rise < midnight.addingTimeInterval(3600))
    #expect(s.nextSunrise(after: rise) == nil)
  }

  @Test func theSkyStillFollowsTheSunWhenItNeverCrossesTheHorizon() {
    let s = schedule { $0.location = Coordinate(latitude: 69.6492, longitude: 18.9553) }
    let summer = at("00:45", day: "2026-06-21")
    let winter = at("00:45", day: "2026-12-21")
    #expect(s.nextSunrise(after: summer) == nil)
    #expect(s.nextSunrise(after: winter) == nil)
    #expect(Sky(elevation: s.elevation(at: summer)).night == 0)
    #expect(MenuIcon(s, Overrides(), at: winter).symbol == .moon)
    #expect(MenuIcon(s, Overrides(), at: at("12:00", day: "2026-12-21")).symbol == .horizon)
    #expect(MenuIcon(s, Overrides(), at: at("12:00", day: "2026-06-21")).symbol == .sun)
  }
}

@Suite struct SettingsTests {
  @Test func missingKeysKeepTheirDefaults() throws {
    let saved = Data(#"{"sunset": 3900, "wake": 420}"#.utf8)
    let settings = try JSONDecoder().decode(Settings.self, from: saved)
    #expect(settings.sunset == 3900)
    #expect(settings.wake == 420)
    #expect(settings.bedtime == Settings().bedtime)
    #expect(settings.location == nil)
  }

  @Test func aBadValueKeepsItsDefaultAndTheRest() throws {
    let saved = Data(
      #"{"sunset": "warm", "wake": 420, "location": {"latitude": "north"}, "placeName": "Home"}"#
        .utf8)
    let settings = try JSONDecoder().decode(Settings.self, from: saved)
    #expect(settings.sunset == Settings().sunset)
    #expect(settings.wake == 420)
    #expect(settings.location == nil)
    #expect(settings.placeName == "Home")
  }

  @Test func roundTrips() throws {
    var settings = Settings()
    settings.location = Coordinate(latitude: 1, longitude: 2)
    settings.placeName = "Somewhere"
    settings.fastTransitions = true
    let data = try JSONEncoder().encode(settings)
    #expect(try JSONDecoder().decode(Settings.self, from: data) == settings)
  }
}
