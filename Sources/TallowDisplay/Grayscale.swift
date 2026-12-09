import Darwin

/// WindowServer's gray switch, the one behind the Grayscale color filter in Accessibility.
///
/// Unlike transfer tables, it stays on after the process that set it exits, so whoever turns it
/// on must turn it off. Looked up at run time; without it, nothing turns gray.
public enum Grayscale {
  private typealias Set = @convention(c) (Bool) -> Void
  private typealias Get = @convention(c) () -> Bool

  public static var isAvailable: Bool { symbol("CGDisplayForceToGray") != nil }

  public static var isOn: Bool {
    symbol("CGDisplayUsesForceToGray").map { unsafeBitCast($0, to: Get.self)() } ?? false
  }

  public static func set(_ on: Bool) {
    guard let pointer = symbol("CGDisplayForceToGray") else { return }
    unsafeBitCast(pointer, to: Set.self)(on)
  }

  private static func symbol(_ name: String) -> UnsafeMutableRawPointer? {
    dlsym(UnsafeMutableRawPointer(bitPattern: -2), name)
  }
}
