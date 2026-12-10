import Foundation
import Testing

@testable import TallowCore

@Suite struct MenuIconTests {
  let zone = TimeZone(identifier: "Europe/Amsterdam")!

  /// No place, so the sun rises at 07:00, peaks at 13:00 and sets at 19:00.
  var schedule: Schedule {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return Schedule(settings: Settings(), calendar: calendar)
  }

  func at(_ time: String) -> Date {
    let f = DateFormatter()
    f.timeZone = zone
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.date(from: "2026-12-09 " + time)!
  }

  @Test func theCurveSpansTheDayFromSix() {
    let icon = MenuIcon(schedule, Overrides(), at: at("12:00"))
    #expect(icon.heights.count == MenuIcon.samples + 1)
    #expect(icon.heights.min() == 0)
    #expect(icon.heights.max() == 1)
    // Each end is 06:00, an hour before sunrise.
    #expect(abs(icon.heights.first! - icon.heights.last!) < 1e-9)
  }

  @Test func theDotSitsOnTheCurveForNow() {
    let noon = MenuIcon(schedule, Overrides(), at: at("13:10"))
    #expect(noon.now == 14)
    #expect(noon.heights[noon.now] == 1)
    let midnight = MenuIcon(schedule, Overrides(), at: at("01:00"))
    #expect(midnight.heights[midnight.now] == 0)
  }

  @Test func theDotStaysOnTheDayItsIn() {
    #expect(MenuIcon(schedule, Overrides(), at: at("06:00")).now == 0)
    #expect(MenuIcon(schedule, Overrides(), at: at("05:59")).now == MenuIcon.samples - 1)
  }

  @Test func theDotMovesEveryHalfHour() {
    #expect(MenuIcon.nextStep(after: at("12:10"), in: schedule) == at("12:30"))
    #expect(MenuIcon.nextStep(after: at("12:30"), in: schedule) == at("13:00"))
  }

  @Test func overridesChangeTheMark() {
    let now = at("21:00")
    let paused = Overrides(pausedUntil: now.addingTimeInterval(60), effect: .darkroom)
    #expect(MenuIcon(schedule, paused, at: now).hollow)
    #expect(!MenuIcon(schedule, paused, at: now).bold)
    let off = MenuIcon(schedule, Overrides(enabled: false), at: now)
    #expect(off.dimmed && !off.hollow)
    #expect(MenuIcon(schedule, Overrides(effect: .darkroom), at: now).bold)
    #expect(MenuIcon(schedule, Overrides(), at: now) == MenuIcon(schedule, Overrides(), at: now))
  }
}
