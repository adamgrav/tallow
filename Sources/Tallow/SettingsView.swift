import CoreLocation
import MapKit
import ServiceManagement
import SwiftUI
import TallowCore

/// The settings window's own state: what's typed and what's going on.
@MainActor @Observable
final class SettingsModel {
  var place = ""
  var placeMessage: String?
  var searching = false
  var openAtLogin = SMAppService.mainApp.status == .enabled
  var loginMessage: String?
}

/// The whole day at a glance, the three colors, and when and where.
struct SettingsView: View {
  @Bindable var engine: Engine
  @Bindable var model: SettingsModel

  var body: some View {
    TimelineView(.periodic(from: .now, by: 60)) { context in
      VStack(alignment: .leading, spacing: 20) {
        day(now: context.date)
        colors
        HStack(alignment: .top, spacing: 32) {
          when
          switches
        }
      }
      .padding(.horizontal, 24)
      .padding(.bottom, 24)
      .padding(.top, 8)
      .frame(width: 640)
    }
    .onAppear { model.place = engine.settings.placeName ?? "" }
  }

  // MARK: The day

  private func day(now: Date) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      SunCurve(schedule: engine.schedule, now: now)
        .frame(height: 150)
      HStack {
        ForEach(0..<9) { i in
          if i > 0 { Spacer() }
          Text(String(format: "%02d", (6 + 3 * i) % 24))
        }
      }
      .font(.caption2)
      .foregroundStyle(.secondary)
      .monospacedDigit()
      Text(events(now: now))
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.top, 4)
    }
  }

  private func events(now: Date) -> String {
    let schedule = engine.schedule
    let time = { (d: Date) in d.clockTime }
    var parts: [String] = []
    if let place = engine.settings.location {
      if let sun = Sun.riseAndSet(on: now, at: place, calendar: schedule.calendar) {
        parts += ["Sunrise \(time(sun.rise))", "Sunset \(time(sun.set))"]
      } else {
        parts.append(
          Sun.elevation(at: now, at: place) > 0
            ? "The sun doesn't set today" : "The sun doesn't rise today")
      }
    } else {
      parts.append("No place set: sunset is taken as 19:00")
    }
    parts.append("Bedtime \(time(schedule.bedtimeStart(after: now)))")
    return parts.joined(separator: "  ·  ")
  }

  // MARK: Colors

  private var colors: some View {
    HStack(spacing: 16) {
      card("Daytime", $engine.settings.daytime)
      card("Sunset", $engine.settings.sunset)
      card("Bedtime", $engine.settings.bedtime)
    }
  }

  private func card(_ name: String, _ kelvin: Binding<Double>) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(name)
        .font(.callout)
        .foregroundStyle(.secondary)
      Text(String(Int(kelvin.wrappedValue)) + "K")
        .font(.system(size: 26, weight: .light))
        .monospacedDigit()
        .contentTransition(.numericText())
      WarmthSlider(kelvin: kelvin, label: "\(name) color")
        .padding(.top, 4)
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.1)))
  }

  // MARK: When and where

  private var when: some View {
    VStack(alignment: .leading, spacing: 12) {
      row("Wake up at") {
        DatePicker("Wake up at", selection: wake, displayedComponents: .hourAndMinute)
          .labelsHidden()
          .datePickerStyle(.stepperField)
      }
      row("Sleep in on weekends") {
        Toggle("Sleep in on weekends", isOn: $engine.settings.sleepInOnWeekends)
          .toggleStyle(.switch)
          .labelsHidden()
          .tint(PopoverView.ember)
      }
      VStack(alignment: .trailing, spacing: 6) {
        row("Location") {
          HStack(spacing: 6) {
            Button("Use my location", systemImage: "location", action: locate)
              .labelStyle(.iconOnly)
              .buttonStyle(.plain)
              .foregroundStyle(PopoverView.ember)
              .help("Use my location")
            TextField("City or address", text: $model.place)
              .textFieldStyle(.roundedBorder)
              .frame(width: 170)
              .onSubmit(search)
              .onChange(of: model.place) {
                if !model.searching { model.placeMessage = nil }
              }
          }
          .disabled(model.searching)
        }
        // One line, so the rows below don't move as the message changes.
        Text(placeCaption)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
          .truncationMode(.middle)
          .help(placeCaption)
      }
      row("Transitions") {
        Picker("Transitions", selection: $engine.settings.fastTransitions) {
          Text("With the sun").tag(false)
          Text("20 seconds").tag(true)
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .frame(width: 170)
      }
    }
    .frame(maxWidth: .infinity)
  }

  private var shortcutList: some View {
    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
      ForEach(
        [
          ("⌃⌥⌘T", "Turn on or off"), ("⌃⌥⌘P", "Pause for an hour"), ("⌃⌥⌘D", "Darkroom"),
          ("⌃⌥⌘↓", "Warmer"), ("⌃⌥⌘↑", "Cooler"),
        ], id: \.0
      ) { keys, action in
        GridRow {
          Text(keys).monospaced()
          Text(engine.takenShortcuts.contains(keys) ? "\(action): taken by another app" : action)
        }
      }
    }
    .font(.caption)
    .foregroundStyle(.secondary)
  }

  private var switches: some View {
    VStack(alignment: .leading, spacing: 12) {
      row("Open at login") {
        Toggle("Open at login", isOn: $model.openAtLogin)
          .onChange(of: model.openAtLogin) { _, on in setOpenAtLogin(on) }
      }
      if let loginMessage = model.loginMessage {
        Text(loginMessage)
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      row("Dark mode at night") {
        Toggle("Dark mode at night", isOn: $engine.settings.darkAtNight)
      }
      row("Pause in full-screen apps") {
        Toggle("Pause in full-screen apps", isOn: $engine.settings.pauseInFullScreen)
      }
      row("Keyboard shortcuts") {
        Toggle("Keyboard shortcuts", isOn: $engine.settings.shortcuts)
      }
      if engine.settings.shortcuts {
        shortcutList
      }
    }
    .toggleStyle(.switch)
    .labelsHidden()
    .tint(PopoverView.ember)
    .frame(maxWidth: .infinity)
  }

  private func row(_ label: String, @ViewBuilder control: () -> some View) -> some View {
    HStack {
      Text(label)
      Spacer()
      control()
    }
    .frame(minHeight: 28)
  }

  // MARK: Actions

  /// The wake time as today's date at that time, for the picker.
  private var wake: Binding<Date> {
    let calendar = Calendar.current
    return Binding(
      get: {
        calendar.date(
          byAdding: .minute, value: engine.settings.wake, to: calendar.startOfDay(for: .now))
          ?? .now
      },
      set: { date in
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        engine.settings.wake = (parts.hour ?? 8) * 60 + (parts.minute ?? 0)
      })
  }

  /// What's going on with the place, or where it came from.
  private var placeCaption: String {
    if let message = model.placeMessage { return message }
    let typed = model.place.trimmingCharacters(in: .whitespaces)
    if !typed.isEmpty, typed != (engine.settings.placeName ?? "") {
      return "Press Return to look up \(typed)"
    }
    return placeDescription
  }

  /// Where the place came from, and its coordinates.
  private var placeDescription: String {
    guard let c = engine.settings.location else { return "None: sunset is taken as 19:00" }
    let coordinates = String(
      format: "%.2f°%@, %.2f°%@", abs(c.latitude), c.latitude >= 0 ? "N" : "S",
      abs(c.longitude), c.longitude >= 0 ? "E" : "W")
    switch engine.settings.placeSource {
    case .timeZone: return "From your time zone · \(coordinates)"
    case .device: return "From Location Services · \(coordinates)"
    default: return coordinates
    }
  }

  private func choose(_ coordinate: Coordinate, name: String?, from source: PlaceSource) {
    engine.settings.location = coordinate
    engine.settings.placeName = name
    engine.settings.placeSource = source
    model.place = name ?? ""
    model.placeMessage = nil
  }

  private func locate() {
    let model = model
    model.searching = true
    model.placeMessage =
      CLLocationManager().authorizationStatus == .notDetermined
      ? "Waiting for you to allow Location Services…" : "Finding your location…"
    Task {
      defer { model.searching = false }
      do {
        let found = try await DeviceLocator().locate()
        choose(found.coordinate, name: found.name, from: .device)
      } catch {
        model.placeMessage = error.localizedDescription
      }
    }
  }

  private func search() {
    let query = model.place.trimmingCharacters(in: .whitespaces)
    guard !query.isEmpty, let request = MKGeocodingRequest(addressString: query) else { return }
    let model = model
    model.searching = true
    model.placeMessage = "Looking up \(query)…"
    Task {
      defer { model.searching = false }
      do {
        guard let item = try await request.mapItems.first else {
          model.placeMessage = "Couldn't find \(query)"
          return
        }
        let coordinate = item.location.coordinate
        choose(
          Coordinate(latitude: coordinate.latitude, longitude: coordinate.longitude),
          name: item.name ?? query, from: .search)
      } catch {
        model.placeMessage = "Couldn't look up \(query): \(error.localizedDescription)"
      }
    }
  }

  private func setOpenAtLogin(_ on: Bool) {
    // Also called when a failure below puts the switch back: nothing to do then.
    guard on != (SMAppService.mainApp.status == .enabled) else { return }
    do {
      if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
      model.loginMessage =
        SMAppService.mainApp.status == .requiresApproval
        ? "Allow Tallow in System Settings › General › Login Items" : nil
    } catch {
      model.loginMessage = "Couldn't change: \(error.localizedDescription)"
      model.openAtLogin = SMAppService.mainApp.status == .enabled
    }
  }
}
