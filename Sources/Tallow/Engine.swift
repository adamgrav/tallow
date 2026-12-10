import AppKit
import Observation
import TallowCore
import TallowDisplay

/// Keeps every display at the color the schedule asks for, unless someone has paused it.
@MainActor @Observable
final class Engine {
  var settings: Settings {
    didSet {
      Preferences.save(settings)
      update(over: 0.15)
    }
  }
  var enabled = true {
    didSet {
      applyGray()
      update(over: 1)
    }
  }
  private(set) var effect: Effect?
  private(set) var movieUntil: Date?
  private(set) var pausedUntil: Date?
  /// Which timed pause is on, so the popover can show it as chosen.
  private(set) var timedPause: TimedPause?
  private(set) var pausedApps: Set<String> = Preferences.pausedApps()
  /// The app someone was last using: clicking the menu bar doesn't change it.
  private(set) var lastApp: NSRunningApplication?
  /// Whether that app is full screen.
  private(set) var fullScreen = false
  /// Shortcuts another app already holds, so ours couldn't be registered.
  var takenShortcuts: [String] = []

  /// The color on screen now, which trails `target` while fading.
  private(set) var shown = ColorTemperature.neutral
  private(set) var target = Target(kelvin: ColorTemperature.neutral, phase: .day)

  @ObservationIgnored private var baselines: [Display: TransferTable] = [:]
  @ObservationIgnored private var fade: Fade?
  @ObservationIgnored private var timer: Timer?
  @ObservationIgnored private var observers: [NSObjectProtocol] = []
  /// Whether the appearance was last set for night; nil until it's next set.
  @ObservationIgnored private var appearanceNight: Bool?

  /// Fast transitions take this long; everything else fades quickly.
  static let fastTransition: TimeInterval = 20
  /// Changes this small aren't worth a fade.
  static let step = 1.0

  init(settings: Settings) {
    self.settings = settings
  }

  var schedule: Schedule { Schedule(settings: settings) }

  /// What stands between the schedule and the screen; TallowCore decides what that shows.
  var overrides: Overrides {
    Overrides(
      enabled: enabled, pausedUntil: pausedUntil,
      pausedApp: isPausedForLastApp
        ? lastApp.map { $0.localizedName ?? $0.bundleIdentifier ?? "" } : nil,
      fullScreen: settings.pauseInFullScreen && fullScreen, effect: effect,
      movieUntil: movieUntil)
  }

  var pauseReason: String? {
    switch overrides.pauseReason(at: .now) {
    case .off: "Off"
    case .until(let date): "Paused until \(date.clockTime)"
    case .app(let name): "Paused for \(name)"
    case .fullScreen: "Paused for full screen"
    case nil: nil
    }
  }

  var isPausedForLastApp: Bool {
    lastApp?.bundleIdentifier.map(pausedApps.contains) ?? false
  }

  /// The effect on screen: none while off or paused, so a pause shows true color.
  var shownEffect: Effect? { overrides.shownEffect(at: .now) }

  /// What the effect shows, for the popover's status line.
  var effectStatus: String? {
    guard enabled, let effect else { return nil }
    switch effect {
    case .darkroom: return "Darkroom"
    case .grayscale: return "Grayscale"
    case .movie: return movieUntil.map { "Movie until \($0.clockTime)" } ?? "Movie"
    }
  }

  /// Starts `effect`, or ends it if it's the one showing.
  func toggle(_ effect: Effect) {
    self.effect = self.effect == effect ? nil : effect
    movieUntil = self.effect == .movie ? .now.addingTimeInterval(Effect.movieLength) : nil
    applyGray()
    update(over: 1)
  }

  func start() {
    lastApp = NSWorkspace.shared.frontmostApplication
    fullScreen = Spaces.isFullScreenInFront
    applyGray()  // Ends a gray screen left behind by a crash.
    captureBaselines()
    observe()
    update(over: 2)
  }

  func stop() {
    timer?.invalidate()
    effect = nil
    applyGray()
    GammaTables.restore()
  }

  /// Pauses for an hour or until sunrise, or resumes with nil.
  func pause(_ kind: TimedPause?) {
    timedPause = kind
    switch kind {
    case .hour: pausedUntil = .now.addingTimeInterval(3600)
    case .sunrise: pausedUntil = nextSunrise()
    case nil: pausedUntil = nil
    }
    update(over: 1)
  }

  /// Pauses for an hour, or resumes if paused.
  func togglePause() {
    pause(pausedUntil == nil ? .hour : nil)
  }

  /// Warms (negative) or cools the color of the part of the day we're in.
  func nudge(by delta: Double) {
    settings.nudge(target.phase, by: delta)
  }

  func togglePauseForLastApp() {
    guard let id = lastApp?.bundleIdentifier else { return }
    if pausedApps.contains(id) { pausedApps.remove(id) } else { pausedApps.insert(id) }
    Preferences.savePausedApps(pausedApps)
    update(over: 1)
  }

  /// The next sunrise, or 07:00 without a place.
  func nextSunrise() -> Date {
    let calendar = Calendar.current
    for offset in 0...2 {
      let day = calendar.date(byAdding: .day, value: offset, to: .now) ?? .now
      if let place = settings.location {
        if let sun = Sun.riseAndSet(on: day, at: place, calendar: calendar), sun.rise > .now {
          return sun.rise
        }
      } else if let seven = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: day),
        seven > .now
      {
        return seven
      }
    }
    return Date.now.addingTimeInterval(12 * 3600)
  }

  // MARK: Driving the displays

  private var screen: Screen { overrides.screen(scheduled: target.kelvin, at: .now) }

  /// Ends a pause or a film whose time is up.
  private func expire() {
    if let until = pausedUntil, until <= .now {
      pausedUntil = nil
      timedPause = nil
    }
    if let until = movieUntil, until <= .now {
      movieUntil = nil
      effect = nil
    }
  }

  /// Dark from sunset, Light from the morning. It changes only when day turns to night or back,
  /// so someone who switches by hand keeps their choice until then.
  private func followAppearance() {
    guard enabled, settings.darkAtNight else {
      appearanceNight = nil
      return
    }
    let night = target.phase != .day
    guard night != appearanceNight else { return }
    appearanceNight = night
    if Appearance.isDark != night { Appearance.set(dark: night) }
  }

  /// Turns the screen gray for the effect, or back if Tallow grayed it.
  private func applyGray() {
    let step = GrayscaleOwner.step(
      want: screen.gray, isOn: Grayscale.isOn, owned: Preferences.grayscaleOwned)
    if let on = step.set { Grayscale.set(on) }
    if step.owned != Preferences.grayscaleOwned { Preferences.grayscaleOwned = step.owned }
  }

  /// Recomputes the target and fades to it over `duration`.
  private func update(over duration: TimeInterval) {
    target = schedule.target(at: .now)
    expire()
    followAppearance()
    let to = screen.kelvin
    if abs(to - shown) < Self.step {
      fade = nil
      settle()
    } else {
      fade = Fade(from: shown, to: to, start: .now, duration: duration)
      advance()
    }
  }

  /// One frame of a fade.
  private func advance() {
    guard let f = fade else { return settle() }
    let progress = min(Date.now.timeIntervalSince(f.start) / max(f.duration, 0.001), 1)
    shown = ColorTemperature.interpolate(from: f.from, to: f.to, fraction: progress)
    write()
    if progress >= 1 {
      fade = nil
      settle()
    } else {
      arm(after: 1.0 / 30)
    }
  }

  /// Between fades: check the schedule twice a minute, and that nothing reset the tables.
  private func settle() {
    applyGray()
    if !verify() { write() }
    arm(after: 30)
  }

  private func tick() {
    if fade != nil { return advance() }
    let before = target.phase
    target = schedule.target(at: .now)
    expire()
    followAppearance()
    if abs(screen.kelvin - shown) < Self.step { return settle() }
    let stepped = settings.fastTransitions && target.phase != before
    update(over: stepped ? Self.fastTransition : 2)
  }

  private func arm(after seconds: TimeInterval) {
    timer?.invalidate()
    let t = Timer(timeInterval: seconds, repeats: false) { _ in
      MainActor.assumeIsolated { self.tick() }
    }
    t.tolerance = seconds > 1 ? 5 : 0
    RunLoop.main.add(t, forMode: .common)
    timer = t
  }

  private func tables() -> [(Display, TransferTable)] {
    let screen = screen
    return baselines.map { display, base in
      (display, base.showing(screen, shown: shown, primaries: display.primaries))
    }
  }

  private func write() {
    for (display, table) in tables() { GammaTables.write(table, to: display) }
  }

  /// Whether every display still shows what was written.
  private func verify() -> Bool {
    tables().allSatisfy { display, table in
      GammaTables.read(display).map { table.distance(to: $0) <= 0.005 } ?? false
    }
  }

  /// The calibration curve of each display, read with no tint applied.
  private func captureBaselines() {
    GammaTables.restore()
    baselines = Dictionary(
      uniqueKeysWithValues: Display.online().compactMap { display in
        GammaTables.read(display).map { (display, $0) }
      })
  }

  private func observe() {
    let workspace = NSWorkspace.shared.notificationCenter
    // Sendable, as the notification centers ask: they run on the main queue and step onto the
    // main actor before touching the engine.
    let rewrite: @Sendable (Notification) -> Void = { [weak self] _ in
      MainActor.assumeIsolated {
        self?.write()
        self?.update(over: 1)
      }
    }
    let recalibrate: @Sendable (Notification) -> Void = { [weak self] _ in
      MainActor.assumeIsolated {
        self?.captureBaselines()
        self?.write()
      }
    }
    observers = [
      workspace.addObserver(
        forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: rewrite),
      workspace.addObserver(
        forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main, using: rewrite),
      workspace.addObserver(
        forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main,
        using: rewrite),
      workspace.addObserver(
        forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
      ) {
        [weak self] note in
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        MainActor.assumeIsolated {
          guard let self, let app, app.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return
          }
          self.lastApp = app
          self.fullScreen = Spaces.isFullScreenInFront
          self.update(over: 1)
        }
      },
      // Entering or leaving full screen moves to another space without changing apps.
      workspace.addObserver(
        forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated {
          guard let self, self.fullScreen != Spaces.isFullScreenInFront else { return }
          self.fullScreen.toggle()
          self.update(over: 1)
        }
      },
      NotificationCenter.default.addObserver(
        forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main,
        using: recalibrate),
      // A guessed place follows the Mac to a new time zone.
      NotificationCenter.default.addObserver(
        forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated {
          guard let self else { return }
          var settings = self.settings
          Places.guessIfUnchosen(&settings)
          if settings != self.settings { self.settings = settings }
        }
      },
    ]
    // ColorSync posts these when a display's profile changes.
    for name in ["CMDeviceProfilesNotification", "CMDefaultDeviceProfileNotification"] {
      observers.append(
        DistributedNotificationCenter.default().addObserver(
          forName: Notification.Name(name), object: nil, queue: .main, using: recalibrate))
    }
  }

  enum TimedPause {
    case hour, sunrise
  }

  private struct Fade {
    var from: Double
    var to: Double
    var start: Date
    var duration: TimeInterval
  }
}
