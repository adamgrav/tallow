import Foundation
import Testing

@testable import TallowCore

@Suite struct MenuIconTests {
  // Without a place, the sun rises at 07:00, peaks at 13:00 and sets at 19:00.
  let schedule = Schedule(settings: Settings(), calendar: Calendar(identifier: .gregorian))

  func at(_ hour: Int, _ minute: Int = 0) -> Date {
    schedule.calendar.date(
      from: DateComponents(year: 2026, month: 12, day: 9, hour: hour, minute: minute))!
  }

  @Test func theSkyHoldsItsColorAtTheHorizon() {
    #expect(Sky(elevation: 90) == Sky(elevation: 12))
    #expect(Sky(elevation: -90) == Sky(elevation: -12))
    let sunset = Sky(elevation: Sun.horizon)
    #expect(sunset.sunset == 1 && sunset.night == 0)
    #expect(Sky(elevation: 1) == sunset)
    #expect(Sky(elevation: -2) == sunset)
    #expect(Sky(elevation: 6.5).sunset == 0.5)
    #expect(Sky(elevation: -7).night == 0.5)
  }

  @Test func theMarkFollowsTheSunInBothDirections() {
    for hour in [6, 20, 0] {
      #expect(MenuIcon(schedule, Overrides(), at: at(hour)).symbol == .moon)
    }
    for hour in [7, 19] {
      #expect(MenuIcon(schedule, Overrides(), at: at(hour)).symbol == .horizon)
    }
    for hour in [8, 13, 18] {
      #expect(MenuIcon(schedule, Overrides(), at: at(hour)).symbol == .sun)
    }
  }

  @Test func changingTheColorsDoesNotChangeTheSky() {
    var warm = schedule
    warm.settings.daytime = 1900
    warm.settings.fastTransitions = true
    let now = at(13)
    #expect(MenuIcon(schedule, Overrides(), at: now) == MenuIcon(warm, Overrides(), at: now))
  }

  @Test func overridesChangeTheMark() {
    let now = at(21)
    let paused = Overrides(pausedUntil: now.addingTimeInterval(60), effect: .darkroom)
    #expect(MenuIcon(schedule, paused, at: now).symbol == .paused)
    #expect(!MenuIcon(schedule, paused, at: now).bold)
    #expect(MenuIcon(schedule, paused, at: at(21, 1)).symbol == .moon)
    let off = MenuIcon(schedule, Overrides(enabled: false), at: now)
    #expect(off.dimmed && off.symbol == .moon)
    #expect(MenuIcon(schedule, Overrides(effect: .darkroom), at: now).bold)
  }
}
