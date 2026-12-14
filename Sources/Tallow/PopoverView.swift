import SwiftUI
import TallowCore

/// What the menu-bar icon opens: the color now, today's sun, and ways to pause.
struct PopoverView: View {
  @Bindable var engine: Engine
  var openSettings: () -> Void
  var quit: () -> Void

  static let ember = Color(red: 0.88, green: 0.54, blue: 0.29)

  var body: some View {
    TimelineView(.periodic(from: .now, by: 60)) { context in
      let sunrise = engine.schedule.nextSunrise(after: context.date)
      VStack(alignment: .leading, spacing: 16) {
        header(at: context.date, sunrise: sunrise)
        VStack(spacing: 6) {
          SunCurve(schedule: engine.schedule, now: context.date)
            .frame(height: 68)
          HStack {
            ForEach(["06", "12", "18", "00", "06"].indices, id: \.self) { i in
              if i > 0 { Spacer() }
              Text(["06", "12", "18", "00", "06"][i])
            }
          }
          .font(.caption2)
          .foregroundStyle(.secondary)
          .monospacedDigit()
        }
        warmth
        pause(sunrise: sunrise)
        effects
        Divider()
        HStack {
          Button("Settings…", action: openSettings)
            .buttonStyle(.plain)
          Spacer()
          Button("Quit Tallow", action: quit)
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .font(.callout)
      }
      .padding([.horizontal, .bottom], 20)
      .frame(width: 340)
    }
  }

  private func header(at date: Date, sunrise: Date?) -> some View {
    let scene = Seascape(sky: Sky(elevation: engine.schedule.elevation(at: date)))
    return HStack(alignment: .top) {
      VStack(alignment: .leading, spacing: 4) {
        let label = status(sunrise: sunrise)
        Text(label)
          .help(label)
          .font(.callout)
          .fontWeight(.medium)
          .lineLimit(1)
          .minimumScaleFactor(0.85)
          .frame(maxWidth: 190, alignment: .leading)
        Readout(engine: engine, ink: scene.ink)
      }
      Spacer()
      Toggle("Tallow", isOn: $engine.enabled)
        .toggleStyle(.switch)
        .labelsHidden()
        .tint(scene.sky.night < 0.2 ? Color(red: 0.35, green: 0.12, blue: 0.19) : Self.ember)
    }
    .foregroundStyle(scene.ink)
    .padding(20)
    .frame(width: 340, height: 150, alignment: .top)
    .background(scene.equatable())
    .background(scene.air)
    .padding(.horizontal, -20)
  }

  private var warmth: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text("\(phaseName) color")
        Spacer()
        Text(String(Int(phaseKelvin.wrappedValue.rounded())) + "K")
          .foregroundStyle(.secondary)
          .monospacedDigit()
      }
      .font(.callout)
      WarmthSlider(kelvin: phaseKelvin, label: "\(phaseName) color")
    }
  }

  private func pause(sunrise: Date?) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Pause")
        .font(.callout)
        .foregroundStyle(.secondary)
      // A chosen pause shows as chosen, like an effect; clicking it again resumes.
      HStack(spacing: 8) {
        choice("For an hour", on: engine.timedPause == .hour) {
          engine.pause(engine.timedPause == .hour ? nil : .hour)
        }
        choice("Until sunrise", on: engine.timedPause == .sunrise) {
          engine.pause(engine.timedPause == .sunrise ? nil : .sunrise)
        }
        .disabled(sunrise == nil && engine.timedPause != .sunrise)
        if let app = engine.lastApp?.localizedName {
          choice("For \(app)", on: engine.isPausedForLastApp) {
            engine.togglePauseForLastApp()
          }
          .layoutPriority(-1)
          .help("For \(app)")
        }
      }
      .disabled(!engine.enabled)
    }
  }

  private func choice(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
    Choice(title: title, on: on, action: action)
  }

  private var phaseName: String {
    switch engine.target.phase {
    case .day: "Daytime"
    case .sunset: "Sunset"
    case .bedtime: "Bedtime"
    }
  }

  /// The slider edits the color of the part of the day we're in, as f.lux's does.
  private var phaseKelvin: Binding<Double> {
    $engine.settings[dynamicMember: Settings.color(for: engine.target.phase)]
  }

  private var effects: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Effects")
        .font(.callout)
        .foregroundStyle(.secondary)
      HStack(spacing: 8) {
        ForEach(Effect.allCases, id: \.self) { effect in
          choice(effect.name, on: engine.effect == effect) { engine.toggle(effect) }
        }
      }
      .disabled(!engine.enabled)
    }
  }

  private func status(sunrise: Date?) -> String {
    if let reason = engine.pauseReason { return reason }
    if let effect = engine.effectStatus { return effect }
    let time = { (d: Date) in d.clockTime }
    let schedule = engine.schedule
    switch engine.target.phase {
    case .day:
      if let place = schedule.settings.location,
        let sun = Sun.riseAndSet(on: .now, at: place, calendar: schedule.calendar), sun.set > .now
      {
        return "Daytime · sunset at \(time(sun.set))"
      }
      return "Daytime"
    case .sunset:
      // Waking before the sun comes back to the sunset color until it rises.
      if schedule.sunIsRising(at: .now) {
        guard let sunrise, schedule.calendar.isDate(sunrise, inSameDayAs: .now) else {
          return "No sunrise today"
        }
        return "Sunrise at \(time(sunrise))"
      }
      // Bedtime fades in over an hour and takes over halfway, so it can have begun already.
      let bedtime = schedule.bedtimeStart(after: .now)
      return bedtime > .now ? "Sunset · bedtime at \(time(bedtime))" : "Sunset · fading to bedtime"
    case .bedtime: return "Bedtime · waking at \(time(schedule.nextWake(after: .now)))"
    }
  }
}

/// Only the readout follows the frame-by-frame temperature during a fade.
private struct Readout: View {
  let engine: Engine
  let ink: Color

  var body: some View {
    // Darkroom shows no color temperature, so the readout says what's on screen instead.
    HStack(alignment: .firstTextBaseline, spacing: engine.shownEffect == .darkroom ? 8 : 2) {
      if engine.shownEffect == .darkroom {
        Text("Red")
          .font(.system(size: 52, weight: .light))
        Text("on black")
          .font(.system(size: 19))
          .foregroundStyle(ink.opacity(0.8))
      } else {
        Text(String(Int(engine.shown.rounded())))
          .font(.system(size: 52, weight: .light))
          .contentTransition(.numericText())
        Text("K")
          .font(.system(size: 26))
          .foregroundStyle(ink.opacity(0.8))
      }
    }
    .monospacedDigit()
  }
}

extension Effect {
  var name: String {
    switch self {
    case .darkroom: "Darkroom"
    case .movie: "Movie"
    case .grayscale: "Grayscale"
    }
  }
}

/// A capsule that's lit while its choice is on. Both states share one button style, so lighting
/// one doesn't change its width and shift its neighbors.
private struct Choice: View {
  var title: String
  var on: Bool
  var action: () -> Void
  @Environment(\.isEnabled) private var isEnabled

  var body: some View {
    Button(action: action) {
      if on {
        Text(title).foregroundStyle(.white.opacity(isEnabled ? 1 : 0.5))
      } else {
        Text(title)
      }
    }
    .lineLimit(1)
    .buttonStyle(.glass)
    .tint(on ? PopoverView.ember : nil)
    .buttonBorderShape(.capsule)
    .controlSize(.large)
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}
