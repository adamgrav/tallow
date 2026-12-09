import Foundation

/// Something to show for a while in place of the usual color.
public enum Effect: String, CaseIterable, Sendable {
  /// Red on black: the screen in gray, inverted, through the red channel alone.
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
  public var grays: Bool { self != .movie }
}

extension TransferTable {
  /// Darkroom's curve: on a gray screen, black becomes the brightest red and white goes dark.
  public func darkroom() -> TransferTable {
    let off = [Float](repeating: 0, count: count)
    return TransferTable(red: red.reversed(), green: off, blue: off)
  }
}
