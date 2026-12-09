import Carbon.HIToolbox

/// System-wide shortcuts. Carbon's hot keys need no Accessibility permission, unlike watching
/// every key press, and they're what macOS still offers for exactly this.
@MainActor
final class HotKeys {
  struct Shortcut {
    var keys: String
    var keyCode: Int
    var action: @MainActor () -> Void
  }

  /// ⌃⌥⌘ on every shortcut: few apps claim it, and macOS refuses hot keys that use only ⌥.
  static let modifiers = UInt32(controlKey | optionKey | cmdKey)

  private var registered: [EventHotKeyRef] = []
  private var actions: [UInt32: @MainActor () -> Void] = [:]
  private var handler: EventHandlerRef?

  /// Registers `shortcuts` in place of any before, and returns the keys another app already holds.
  @discardableResult
  func register(_ shortcuts: [Shortcut]) -> [String] {
    unregister()
    installHandler()
    var taken: [String] = []
    for (index, shortcut) in shortcuts.enumerated() {
      let id = EventHotKeyID(signature: OSType(0x544C_4C57), id: UInt32(index))  // 'TLLW'
      var ref: EventHotKeyRef?
      let status = RegisterEventHotKey(
        UInt32(shortcut.keyCode), Self.modifiers, id, GetEventDispatcherTarget(), 0, &ref)
      if status == noErr, let ref {
        registered.append(ref)
        actions[id.id] = shortcut.action
      } else {
        taken.append(shortcut.keys)
      }
    }
    return taken
  }

  func unregister() {
    for ref in registered { UnregisterEventHotKey(ref) }
    registered = []
    actions = [:]
  }

  private func installHandler() {
    guard handler == nil else { return }
    var pressed = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetEventDispatcherTarget(),
      { _, event, context in
        var id = EventHotKeyID()
        GetEventParameter(
          event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
          MemoryLayout<EventHotKeyID>.size, nil, &id)
        guard let context else { return OSStatus(eventNotHandledErr) }
        let hotKeys = Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue()
        MainActor.assumeIsolated { hotKeys.actions[id.id]?() }
        return noErr
      }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
  }
}
