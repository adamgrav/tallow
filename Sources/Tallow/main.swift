import AppKit
import SwiftUI
import TallowDisplay

/// A menu-bar icon that opens the popover; the engine does the rest.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
  let engine = Engine(settings: Preferences.load())
  private var statusItem: NSStatusItem?
  private let popover = NSPopover()
  private var settingsWindow: NSWindow?

  func applicationDidFinishLaunching(_ notification: Notification) {
    // Quit and logout restore the displays below; so does a plain `kill`.
    signal(SIGTERM) { _ in
      GammaTables.restore()
      exit(0)
    }

    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    item.button?.image = NSImage(
      systemSymbolName: "sun.horizon", accessibilityDescription: "Tallow")
    item.button?.target = self
    item.button?.action = #selector(toggle)
    statusItem = item

    popover.behavior = .transient
    popover.appearance = NSAppearance(named: .darkAqua)
    popover.delegate = self
    engine.start()
  }

  func applicationWillTerminate(_ notification: Notification) {
    engine.stop()
  }

  @objc private func toggle() {
    guard let button = statusItem?.button else { return }
    if popover.isShown { return popover.performClose(nil) }
    // Built on opening and dropped on closing, so an idle Tallow holds no view.
    popover.contentViewController = NSHostingController(
      rootView: PopoverView(
        engine: engine, openSettings: { [weak self] in self?.openSettings() },
        quit: { NSApp.terminate(nil) }))
    // Active, so the popover's controls draw as usable rather than dimmed.
    NSApp.activate()
    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
  }

  func popoverDidClose(_ notification: Notification) {
    popover.contentViewController = nil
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
      // Like the popover, the window's views exist only while it's open.
      NotificationCenter.default.addObserver(
        forName: NSWindow.willCloseNotification, object: window, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.settingsWindow = nil }
      }
      settingsWindow = window
    }
    NSApp.activate()
    settingsWindow?.makeKeyAndOrderFront(nil)
  }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
