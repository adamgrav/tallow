import AppKit
import Carbon.HIToolbox
import SwiftUI
import TallowCore
import TallowDisplay

/// A menu-bar icon that opens the popover; the engine does the rest.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
  let engine = Engine(settings: Preferences.load())
  private var statusItem: NSStatusItem?
  private let popover = NSPopover()
  private var settingsWindow: NSWindow?
  /// Whether the shortcuts are registered; nil before the first time.
  private var shortcutsOn: Bool?

  func applicationDidFinishLaunching(_ notification: Notification) {
    // Quit and logout restore the displays below; so does a plain `kill`. Handled on the main
    // queue rather than in a signal handler, so stopping can turn a gray screen back.
    signal(SIGTERM, SIG_IGN)
    terminate.setEventHandler { [engine] in
      engine.stop()
      exit(0)
    }
    terminate.resume()

    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    item.button?.target = self
    item.button?.action = #selector(toggle)
    statusItem = item

    popover.behavior = .transient
    popover.hasFullSizeContent = true
    popover.appearance = NSAppearance(named: .darkAqua)
    popover.delegate = self
    engine.start()
    followIcon()
    followShortcutsSetting()
  }

  private let hotKeys = HotKeys()
  private let terminate = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)

  /// The shortcuts, and what the settings window lists.
  static func shortcuts(for engine: Engine) -> [HotKeys.Shortcut] {
    [
      .init(keys: "⌃⌥⌘T", keyCode: kVK_ANSI_T) { engine.enabled.toggle() },
      .init(keys: "⌃⌥⌘P", keyCode: kVK_ANSI_P) { engine.togglePause() },
      .init(keys: "⌃⌥⌘D", keyCode: kVK_ANSI_D) { engine.toggle(.darkroom) },
      .init(keys: "⌃⌥⌘↓", keyCode: kVK_DownArrow) { engine.nudge(by: -100) },
      .init(keys: "⌃⌥⌘↑", keyCode: kVK_UpArrow) { engine.nudge(by: 100) },
    ]
  }

  private func applyShortcuts(_ on: Bool) {
    if on {
      engine.takenShortcuts = hotKeys.register(Self.shortcuts(for: engine))
    } else {
      hotKeys.unregister()
      engine.takenShortcuts = []
    }
  }

  /// Registers or drops the shortcuts whenever the setting changes. Observation reports one
  /// change at a time, so this re-arms itself; and it reports a change to any setting, so this
  /// acts only when this one flips.
  private func followShortcutsSetting() {
    let on = withObservationTracking {
      engine.settings.shortcuts
    } onChange: { [weak self] in
      Task { @MainActor in self?.followShortcutsSetting() }
    }
    guard on != shortcutsOn else { return }
    shortcutsOn = on
    applyShortcuts(on)
  }

  /// The engine checks the sky on its schedule tick, so the icon needs no timer of its own.
  private func followIcon() {
    let icon = withObservationTracking {
      engine.menuIcon
    } onChange: { [weak self] in
      Task { @MainActor in self?.followIcon() }
    }
    statusItem?.button?.image = icon.image
    statusItem?.button?.appearsDisabled = icon.dimmed
  }

  func applicationWillTerminate(_ notification: Notification) {
    engine.stop()
  }

  @objc private func toggle() {
    guard let button = statusItem?.button else { return }
    if popover.isShown { return popover.performClose(nil) }
    // Built on opening and dropped on closing, so an idle Tallow holds no view.
    let host = NSHostingController(
      rootView: PopoverView(
        engine: engine, openSettings: { [weak self] in self?.openSettings() },
        quit: { NSApp.terminate(nil) }))
    // Full-size content positions the arrow using the view's initial frame.
    host.view.setFrameSize(host.view.fittingSize)
    popover.contentViewController = host
    // Active, so the popover's controls draw as usable rather than dimmed.
    NSApp.activate()
    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    // Re-anchor once AppKit has added the popover's safe area.
    popover.positioningRect = button.bounds
    // Activating alone can leave the popover's window not key, and its controls dimmed until
    // the first click.
    host.view.window?.makeKey()
  }

  func popoverDidClose(_ notification: Notification) {
    popover.contentViewController = nil
  }

  /// Like the popover, the settings window's views exist only while it's open.
  func windowWillClose(_ notification: Notification) {
    settingsWindow = nil
  }

  private func openSettings() {
    popover.performClose(nil)
    if settingsWindow == nil {
      let window = NSWindow(
        contentViewController: NSHostingController(
          rootView: SettingsView(engine: engine, model: SettingsModel())))
      window.title = "Tallow"
      window.styleMask = [.titled, .closable, .fullSizeContentView]
      window.titlebarAppearsTransparent = true
      window.appearance = NSAppearance(named: .darkAqua)
      window.isReleasedWhenClosed = false
      window.center()
      window.delegate = self
      settingsWindow = window
    }
    NSApp.activate()
    settingsWindow?.makeKeyAndOrderFront(nil)
    // Otherwise the wake-time field takes focus and opens with its hour selected.
    DispatchQueue.main.async { [weak self] in self?.settingsWindow?.makeFirstResponder(nil) }
  }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// A menu-bar app, unless launched with `-visible YES` (`just run-visible`): then it has a Dock
// icon and is listed among running apps, so tools that drive apps can find it. Arguments
// aren't saved, so the next plain launch is a menu-bar app again.
app.setActivationPolicy(UserDefaults.standard.bool(forKey: "visible") ? .regular : .accessory)
app.run()
