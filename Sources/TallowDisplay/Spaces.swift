import Darwin

/// Whether the space in front belongs to a full-screen app.
///
/// macOS has no public way to ask: on a display with a notch, a full-screen window is no
/// bigger than a zoomed one. WindowServer's own space calls answer it directly; they're looked
/// up at run time, so if a future macOS drops them, nothing is taken as full screen.
public enum Spaces {
  private typealias MainConnection = @convention(c) () -> Int32
  private typealias ActiveSpace = @convention(c) (Int32) -> UInt64
  private typealias SpaceType = @convention(c) (Int32, UInt64) -> Int32

  /// The type WindowServer gives a full-screen app's space; an ordinary desktop is 0.
  private static let fullScreenType: Int32 = 4

  public static var isFullScreenInFront: Bool {
    guard let connection = symbol("CGSMainConnectionID", as: MainConnection.self),
      let activeSpace = symbol("CGSGetActiveSpace", as: ActiveSpace.self),
      let spaceType = symbol("CGSSpaceGetType", as: SpaceType.self)
    else { return false }
    let cid = connection()
    return spaceType(cid, activeSpace(cid)) == fullScreenType
  }

  private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
    guard let pointer = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
    return unsafeBitCast(pointer, to: type)
  }
}
