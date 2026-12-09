import AppKit
import SwiftUI
import TallowDisplay

/// A menu-bar icon that opens the popover; the engine does the rest.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
  let engine = Engine(settings: Preferences.load())
  private var statusItem: NSStatusItem?
  private let popover = NSPopover()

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
      rootView: PopoverView(engine: engine, quit: { NSApp.terminate(nil) }))
    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
  }

  func popoverDidClose(_ notification: Notification) {
    popover.contentViewController = nil
  }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
