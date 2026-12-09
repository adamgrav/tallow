import Darwin

/// The Mac's Light or Dark appearance, the same setting System Settings changes.
///
/// WindowServer's own call needs no permission, where asking System Events would prompt to
/// control it. Looked up at run time; without it, the appearance is left alone.
public enum Appearance {
  private typealias Set = @convention(c) (Bool) -> Void
  private typealias Get = @convention(c) () -> Bool

  /// Opened once and never closed; the handle is only ever read.
  nonisolated(unsafe) private static let framework = dlopen(
    "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)

  public static var isDark: Bool? {
    symbol("SLSGetAppearanceThemeLegacy").map { unsafeBitCast($0, to: Get.self)() }
  }

  public static func set(dark: Bool) {
    guard let pointer = symbol("SLSSetAppearanceThemeLegacy") else { return }
    unsafeBitCast(pointer, to: Set.self)(dark)
  }

  private static func symbol(_ name: String) -> UnsafeMutableRawPointer? {
    framework.flatMap { dlsym($0, name) }
  }
}
