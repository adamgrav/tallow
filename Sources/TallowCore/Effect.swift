import Foundation

/// Something to show for a while in place of the usual color.
public enum Effect: String, CaseIterable, Sendable {
  /// Red on black: the screen inverted, through the red channel alone.
  ///
  /// The red channel stands in for brightness because nothing can mix the channels first.
  /// Accessibility's color filters apply after the transfer tables, so the Grayscale filter
  /// would turn this red back into gray; its Red/Black filter is never applied on the Mac.
  case darkroom
  /// A gentler color for a film, which keeps shadows and skies.
  case movie
  /// The screen in gray, still warmed by the schedule.
  case grayscale

  /// How long Movie lasts.
  public static let movieLength: TimeInterval = 2.5 * 3600
  /// Movie's color is no warmer than this.
  public static let movieWarmest = 4500.0

  /// Whether the effect turns the screen gray.
  public var grays: Bool { self == .grayscale }
}

extension TransferTable {
  /// Darkroom's curve: black becomes the brightest red and white goes dark.
  public func darkroom() -> TransferTable {
    let off = [Float](repeating: 0, count: count)
    return TransferTable(red: red.reversed(), green: off, blue: off)
  }
}
