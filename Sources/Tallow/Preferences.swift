import Foundation
import TallowCore

/// Settings in the user's defaults, seeded on first launch from f.lux if it was set up, with
/// the place guessed from the time zone until someone chooses one.
enum Preferences {
  private static var defaults: UserDefaults { .standard }

  static func load() -> Settings {
    if let stored = defaults.dictionary(forKey: "settings"),
      let data = try? PropertyListSerialization.data(
        fromPropertyList: stored, format: .binary, options: 0),
      var settings = try? PropertyListDecoder().decode(Settings.self, from: data)
    {
      Places.guessIfUnchosen(&settings)
      return settings
    }
    var settings = importFlux() ?? Settings()
    Places.guessIfUnchosen(&settings)
    save(settings)
    return settings
  }

  static func save(_ settings: Settings) {
    // A dictionary rather than encoded data, so `defaults read` shows it.
    guard let data = try? PropertyListEncoder().encode(settings),
      let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
    else { return }
    defaults.set(plist, forKey: "settings")
  }

  /// Whether Tallow turned the screen gray and hasn't yet turned it back; it outlives a crash.
  static var grayscaleOwned: Bool {
    get { defaults.bool(forKey: "grayscaleOwned") }
    set { defaults.set(newValue, forKey: "grayscaleOwned") }
  }

  static func pausedApps() -> Set<String> {
    Set(defaults.stringArray(forKey: "pausedApps") ?? [])
  }

  static func savePausedApps(_ apps: Set<String>) {
    defaults.set(apps.sorted(), forKey: "pausedApps")
  }

  /// f.lux's colors, wake time and place, where it has them.
  static func importFlux() -> Settings? {
    guard let flux = UserDefaults(suiteName: "org.herf.Flux"),
      flux.object(forKey: "wakeTime") != nil
    else { return nil }
    var settings = Settings()
    let kelvin = { (key: String) -> Double? in
      let value = flux.integer(forKey: key)
      return value >= 1000 ? Double(value) : nil
    }
    settings.daytime = kelvin("dayColorTemp") ?? settings.daytime
    settings.sunset = kelvin("nightColorTemp") ?? settings.sunset
    settings.bedtime = kelvin("lateColorTemp") ?? settings.bedtime
    let wake = flux.integer(forKey: "wakeTime")
    if (0..<24 * 60).contains(wake) { settings.wake = wake }
    if let parts = flux.string(forKey: "location")?.split(separator: ",").compactMap({
      Double($0.trimmingCharacters(in: .whitespaces))
    }), parts.count == 2, abs(parts[0]) <= 90, abs(parts[1]) <= 180 {
      settings.location = Coordinate(latitude: parts[0], longitude: parts[1])
      settings.placeName = flux.string(forKey: "locationTextField")
      settings.placeSource = .flux
    }
    return settings
  }
}
