import Testing

@testable import TallowCore

@Suite struct NudgeTests {
  @Test func stepsTheColorOfThePhase() {
    var settings = Settings()
    settings.sunset = 3420
    settings.nudge(.sunset, by: -100)
    #expect(settings.sunset == 3300)
    settings.nudge(.bedtime, by: 100)
    #expect(settings.bedtime == 2000)
    #expect(settings.daytime == 6500)
  }

  @Test func staysWithinWhatADisplayCanShow() {
    var settings = Settings()
    settings.nudge(.day, by: 100)
    #expect(settings.daytime == 6500)
    settings.bedtime = 1050
    settings.nudge(.bedtime, by: -100)
    #expect(settings.bedtime == 1000)
  }
}
