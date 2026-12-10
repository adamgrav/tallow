import Foundation
import Testing

@testable import TallowCore

@Suite struct OverridesTests {
  let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
  var hourLater: Date { now.addingTimeInterval(3600) }
  var hourAgo: Date { now.addingTimeInterval(-3600) }

  // MARK: Pauses

  @Test func nothingInTheWayFollowsTheSchedule() {
    let overrides = Overrides()
    #expect(overrides.pauseReason(at: now) == nil)
    #expect(overrides.screen(scheduled: 2700, at: now) == Screen(kelvin: 2700))
  }

  @Test func reasonsComeInTheOrderThePopoverNamesThem() {
    var overrides = Overrides(
      enabled: false, pausedUntil: hourLater, pausedApp: "Safari", fullScreen: true)
    #expect(overrides.pauseReason(at: now) == .off)
    overrides.enabled = true
    #expect(overrides.pauseReason(at: now) == .until(hourLater))
    overrides.pausedUntil = nil
    #expect(overrides.pauseReason(at: now) == .app("Safari"))
    overrides.pausedApp = nil
    #expect(overrides.pauseReason(at: now) == .fullScreen)
  }

  @Test func aPauseThatHasRunOutIsOver() {
    let overrides = Overrides(pausedUntil: hourAgo)
    #expect(overrides.pauseReason(at: now) == nil)
    #expect(Overrides(pausedUntil: now).pauseReason(at: now) == nil)
  }

  @Test(arguments: [
    Overrides(enabled: false), Overrides(pausedUntil: Date.distantFuture),
    Overrides(pausedApp: "Safari"), Overrides(fullScreen: true),
  ])
  func everyPauseShowsTrueColor(paused: Overrides) {
    #expect(paused.screen(scheduled: 1900, at: now) == Screen(kelvin: ColorTemperature.neutral))
  }

  // MARK: Effects

  @Test func darkroomIsRedOnBlackAndNotGray() {
    let screen = Overrides(effect: .darkroom).screen(scheduled: 2700, at: now)
    #expect(screen.darkroom)
    #expect(!screen.gray)
  }

  @Test func grayscaleGraysAndKeepsTheSchedulesWarmth() {
    let screen = Overrides(effect: .grayscale).screen(scheduled: 2700, at: now)
    #expect(screen == Screen(kelvin: 2700, gray: true))
  }

  @Test func movieIsNoWarmerThanItsFloor() {
    let movie = Overrides(effect: .movie, movieUntil: hourLater)
    #expect(movie.screen(scheduled: 1900, at: now).kelvin == Effect.movieWarmest)
    #expect(movie.screen(scheduled: 6500, at: now).kelvin == 6500)
  }

  @Test func movieEndsWhenItsTimeIsUp() {
    let movie = Overrides(effect: .movie, movieUntil: hourAgo)
    #expect(movie.shownEffect(at: now) == nil)
    #expect(movie.screen(scheduled: 1900, at: now).kelvin == 1900)
  }

  /// Darkroom and Grayscale once stayed on through a pause while the popover said "Paused".
  @Test(arguments: [Effect.darkroom, .grayscale, .movie])
  func aPauseHidesEveryEffect(effect: Effect) {
    let paused = [
      Overrides(enabled: false, effect: effect, movieUntil: Date.distantFuture),
      Overrides(pausedUntil: hourLater, effect: effect, movieUntil: Date.distantFuture),
      Overrides(pausedApp: "TV", effect: effect, movieUntil: Date.distantFuture),
      Overrides(fullScreen: true, effect: effect, movieUntil: Date.distantFuture),
    ]
    for overrides in paused {
      #expect(overrides.shownEffect(at: now) == nil)
      let screen = overrides.screen(scheduled: 1900, at: now)
      #expect(screen == Screen(kelvin: ColorTemperature.neutral))
    }
  }

  @Test func anEffectReturnsWhenThePauseEnds() {
    let overrides = Overrides(pausedUntil: hourLater, effect: .darkroom)
    #expect(!overrides.screen(scheduled: 2700, at: now).darkroom)
    #expect(overrides.screen(scheduled: 2700, at: hourLater).darkroom)
  }

  // MARK: Tables

  @Test func darkroomsTableIgnoresTheFade() {
    let base = TransferTable.identity(count: 3)
    let table = base.showing(
      Screen(kelvin: 2700, darkroom: true), shown: 4000, primaries: .displayP3)
    #expect(table == base.darkroom())
  }

  @Test func otherwiseTheTableTintsAtTheColorShown() {
    let base = TransferTable.identity(count: 3)
    let table = base.showing(Screen(kelvin: 2700), shown: 4000, primaries: .sRGB)
    #expect(table == base.scaled(by: ColorTemperature.gains(kelvin: 4000, primaries: .sRGB)))
  }

  // MARK: The Grayscale filter

  @Test func turningGrayTakesOwnership() {
    #expect(
      GrayscaleOwner.step(want: true, isOn: false, owned: false)
        == .init(set: true, owned: true))
  }

  @Test func someoneElsesFilterIsLeftAlone() {
    #expect(
      GrayscaleOwner.step(want: true, isOn: true, owned: false)
        == .init(set: nil, owned: false))
    #expect(
      GrayscaleOwner.step(want: false, isOn: true, owned: false)
        == .init(set: nil, owned: false))
  }

  /// Also how the launch after a crash turns off a filter Tallow left on.
  @Test func tallowsFilterIsTurnedBackOff() {
    #expect(
      GrayscaleOwner.step(want: false, isOn: true, owned: true)
        == .init(set: false, owned: false))
  }

  @Test func stayingGrayChangesNothing() {
    #expect(
      GrayscaleOwner.step(want: true, isOn: true, owned: true)
        == .init(set: nil, owned: true))
  }
}
