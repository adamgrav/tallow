import CoreGraphics
import TallowCore

/// A connected display, by its Quartz ID.
public struct Display: Hashable, Sendable {
  public let id: CGDirectDisplayID

  public init(id: CGDirectDisplayID) { self.id = id }

  /// Displays that are on and drawing.
  public static func online() -> [Display] {
    var count: UInt32 = 0
    guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
    guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return [] }
    return ids.prefix(Int(count)).map(Display.init)
  }

  public var isBuiltin: Bool { CGDisplayIsBuiltin(id) != 0 }

  /// The primaries tints are worked out in: Display P3 for wide-gamut panels, sRGB otherwise.
  public var primaries: Primaries {
    CGDisplayCopyColorSpace(id).isWideGamutRGB ? .displayP3 : .sRGB
  }
}

/// The per-display transfer curves the window server applies after compositing.
public enum GammaTables {
  /// Puts every display back on the curve its ColorSync profile calibrates.
  public static func restore() {
    CGDisplayRestoreColorSyncSettings()
  }

  public static func read(_ display: Display) -> TransferTable? {
    let capacity = CGDisplayGammaTableCapacity(display.id)
    guard capacity >= 2 else { return nil }
    var red = [CGGammaValue](repeating: 0, count: Int(capacity))
    var green = red
    var blue = red
    var count: UInt32 = 0
    guard
      CGGetDisplayTransferByTable(display.id, capacity, &red, &green, &blue, &count) == .success,
      count >= 2
    else { return nil }
    let n = Int(count)
    return TransferTable(
      red: Array(red.prefix(n)), green: Array(green.prefix(n)), blue: Array(blue.prefix(n)))
  }

  /// Hands `table` to the window server. Success means it was accepted, not that it shows:
  /// some panels ignore tables, so read it back and, where it matters, ask someone to look.
  @discardableResult
  public static func write(_ table: TransferTable, to display: Display) -> Bool {
    CGSetDisplayTransferByTable(
      display.id, UInt32(table.count), table.red, table.green, table.blue) == .success
  }
}
