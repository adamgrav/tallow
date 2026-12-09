/// A display's transfer curve: for each channel, the encoded output for evenly spaced inputs.
public struct TransferTable: Equatable, Sendable {
  public var red: [Float]
  public var green: [Float]
  public var blue: [Float]

  public init(red: [Float], green: [Float], blue: [Float]) {
    precondition(red.count == green.count && green.count == blue.count && red.count >= 2)
    self.red = red
    self.green = green
    self.blue = blue
  }

  /// A straight line from 0 to 1: a display with no calibration curve.
  public static func identity(count: Int) -> TransferTable {
    let ramp = (0..<count).map { Float($0) / Float(count - 1) }
    return TransferTable(red: ramp, green: ramp, blue: ramp)
  }

  public var count: Int { red.count }

  /// This curve with each channel scaled: a tint laid over the display's calibration.
  public func scaled(by gains: Gains) -> TransferTable {
    TransferTable(
      red: red.map { $0 * Float(gains.red) },
      green: green.map { $0 * Float(gains.green) },
      blue: blue.map { $0 * Float(gains.blue) })
  }

  /// The largest difference between any two entries; tables of different sizes never match.
  public func distance(to other: TransferTable) -> Float {
    guard count == other.count else { return .infinity }
    var worst: Float = 0
    for i in 0..<count {
      worst = max(
        worst, abs(red[i] - other.red[i]), abs(green[i] - other.green[i]),
        abs(blue[i] - other.blue[i]))
    }
    return worst
  }
}
