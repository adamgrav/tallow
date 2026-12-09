import Darwin

/// The Grayscale color filter in Accessibility settings.
///
/// WindowServer's older gray switch still answers but no longer changes the screen, so this
/// goes through the setting itself. Like any setting, it stays on after the process that set it
/// exits, so whoever turns it on must turn it off. Looked up at run time; without it, nothing
/// turns gray.
public enum Grayscale {
  private typealias Set = @convention(c) (Bool) -> Void
  private typealias Get = @convention(c) () -> Bool

  /// Opened once and never closed; the handle is only ever read.
  nonisolated(unsafe) private static let framework = dlopen(
    "/System/Library/PrivateFrameworks/UniversalAccess.framework/UniversalAccess", RTLD_LAZY)

  public static var isOn: Bool {
    symbol("UAGrayscaleIsEnabled").map { unsafeBitCast($0, to: Get.self)() } ?? false
  }

  public static func set(_ on: Bool) {
    guard let pointer = symbol("UAGrayscaleSetEnabled") else { return }
    unsafeBitCast(pointer, to: Set.self)(on)
  }

  private static func symbol(_ name: String) -> UnsafeMutableRawPointer? {
    framework.flatMap { dlsym($0, name) }
  }
}
