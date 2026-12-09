import Testing

@testable import TallowCore

@Suite struct ColorTemperatureTests {
  @Test func neutralLeavesTheScreenUntouched() {
    for primaries in [Primaries.sRGB, .displayP3] {
      let g = ColorTemperature.gains(kelvin: 6500, primaries: primaries)
      #expect(abs(g.red - 1) < 1e-4)
      #expect(abs(g.green - 1) < 1e-4)
      #expect(abs(g.blue - 1) < 1e-4)
    }
  }

  // f.lux 42.5 set this table on a built-in XDR (Display P3) panel at 3900 K.
  @Test func matchesFluxOnDisplayP3() {
    let g = ColorTemperature.gains(kelvin: 3900, primaries: .displayP3)
    #expect(g.red == 1)
    #expect(abs(g.green - 0.847) < 0.002)
    #expect(abs(g.blue - 0.668) < 0.002)
  }

  @Test func warmerMeansLessBlueAndGreen() {
    var previous = ColorTemperature.gains(kelvin: 6500)
    for kelvin in stride(from: 6400.0, through: 1000, by: -100) {
      let g = ColorTemperature.gains(kelvin: kelvin)
      #expect(g.red == 1)
      #expect(g.green <= previous.green)
      #expect(g.blue <= previous.blue)
      previous = g
    }
  }

  @Test func clampsOutsideTheRange() {
    #expect(ColorTemperature.gains(kelvin: 9000) == ColorTemperature.gains(kelvin: 6500))
    #expect(ColorTemperature.gains(kelvin: 500) == ColorTemperature.gains(kelvin: 1000))
  }

  @Test func interpolatesInMireds() {
    let mid = ColorTemperature.interpolate(from: 6500, to: 1900, fraction: 0.5)
    let expected: Double = 1_000_000 / ((1_000_000 / 6500 + 1_000_000 / 1900) / 2)
    #expect(abs(mid - expected) < 1e-9)
    #expect(ColorTemperature.interpolate(from: 6500, to: 1900, fraction: 0) == 6500)
    #expect(ColorTemperature.interpolate(from: 6500, to: 1900, fraction: 1) == 1900)
  }
}
