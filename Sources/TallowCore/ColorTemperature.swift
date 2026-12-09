import simd

/// Per-channel multipliers for a display's transfer curve; the brightest channel is 1.
public struct Gains: Equatable, Sendable {
  public var red: Double
  public var green: Double
  public var blue: Double

  public init(red: Double, green: Double, blue: Double) {
    self.red = red
    self.green = green
    self.blue = blue
  }

  public static let identity = Gains(red: 1, green: 1, blue: 1)
}

/// The chromaticities of a display's primaries, with a D65 white.
public struct Primaries: Sendable {
  public var red: SIMD2<Double>
  public var green: SIMD2<Double>
  public var blue: SIMD2<Double>

  public init(red: SIMD2<Double>, green: SIMD2<Double>, blue: SIMD2<Double>) {
    self.red = red
    self.green = green
    self.blue = blue
  }

  public static let sRGB = Primaries(
    red: [0.640, 0.330], green: [0.300, 0.600], blue: [0.150, 0.060])
  public static let displayP3 = Primaries(
    red: [0.680, 0.320], green: [0.265, 0.690], blue: [0.150, 0.060])

  /// Linear RGB to CIE XYZ, scaled so RGB (1, 1, 1) is D65 with Y = 1.
  var rgbToXYZ: simd_double3x3 {
    let primaries = simd_double3x3(columns: (xyz(red), xyz(green), xyz(blue)))
    let scale = primaries.inverse * xyz(ColorTemperature.d65)
    return simd_double3x3(
      columns: (
        primaries.columns.0 * scale.x,
        primaries.columns.1 * scale.y,
        primaries.columns.2 * scale.z
      ))
  }
}

/// XYZ with Y = 1 for a chromaticity.
private func xyz(_ c: SIMD2<Double>) -> SIMD3<Double> {
  SIMD3(c.x / c.y, 1, (1 - c.x - c.y) / c.y)
}

public enum ColorTemperature {
  /// The daytime white: no tint.
  public static let neutral = 6500.0
  /// The warmest white Tallow draws.
  public static let warmest = 1000.0

  static let d65 = SIMD2<Double>(0.3127, 0.3290)

  /// The white a screen shows at `kelvin`, as a CIE 1931 chromaticity.
  ///
  /// Follows the black-body curve (Krystek's 1985 approximation, valid from 1000 K)
  /// and bends onto D65 between 4000 K and 6500 K, so that 6500 K leaves the screen
  /// untouched. D65 sits a little off the black-body curve, toward green.
  public static func white(kelvin: Double) -> SIMD2<Double> {
    let t = min(max(kelvin, warmest), neutral)
    let blend = min(max((mired(4000) - mired(t)) / (mired(4000) - mired(neutral)), 0), 1)
    return planck(t) + (d65 - planck(neutral)) * blend
  }

  /// The gains that turn a display's white into the white at `kelvin`.
  ///
  /// The transfer curve holds encoded values, so linear gains are raised to 1 / `gamma`.
  public static func gains(
    kelvin: Double, primaries: Primaries = .displayP3, gamma: Double = 2.2
  ) -> Gains {
    let linear = primaries.rgbToXYZ.inverse * xyz(white(kelvin: kelvin))
    let clamped = simd_max(linear, .zero) / linear.max()
    let encoded = clamped.map { pow($0, 1 / gamma) }
    return Gains(red: encoded[0], green: encoded[1], blue: encoded[2])
  }

  /// Micro reciprocal degrees: equal steps look like equal changes in warmth.
  public static func mired(_ kelvin: Double) -> Double { 1_000_000 / kelvin }

  /// The temperature `fraction` of the way from `from` to `to`, stepped evenly in mireds.
  public static func interpolate(from: Double, to: Double, fraction: Double) -> Double {
    if fraction <= 0 { return from }
    if fraction >= 1 { return to }
    return 1_000_000 / (mired(from) + (mired(to) - mired(from)) * fraction)
  }

  /// Krystek, "An algorithm to calculate correlated colour temperature" (1985).
  static func planck(_ t: Double) -> SIMD2<Double> {
    let u =
      (0.860117757 + 1.54118254e-4 * t + 1.28641212e-7 * t * t)
      / (1 + 8.42420235e-4 * t + 7.08145163e-7 * t * t)
    let v =
      (0.317398726 + 4.22806245e-5 * t + 4.20481691e-8 * t * t)
      / (1 - 2.89741816e-5 * t + 1.61456053e-7 * t * t)
    let d = 2 * u - 8 * v + 4
    return SIMD2(3 * u / d, 2 * v / d)
  }
}

extension SIMD3 where Scalar == Double {
  fileprivate func map(_ f: (Double) -> Double) -> SIMD3<Double> { SIMD3(f(x), f(y), f(z)) }
}
