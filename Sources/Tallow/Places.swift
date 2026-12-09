import CoreLocation
import Foundation
import MapKit
import TallowCore

/// Where someone is: guessed from the Mac's time zone, which needs no permission or network,
/// or asked of Location Services.
enum Places {
  /// The principal city of the Mac's time zone, from the table macOS ships.
  static func guessFromTimeZone(_ zone: TimeZone = .current) -> (
    name: String, coordinate: Coordinate
  )? {
    guard let text = try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8)
    else { return nil }
    return ZoneTable(text).guess(zone: zone.identifier)
  }

  /// Sets the place to the time zone's guess, when someone hasn't chosen one.
  static func guessIfUnchosen(_ settings: inout Settings) {
    guard settings.location == nil || settings.placeSource == .timeZone,
      let guess = guessFromTimeZone()
    else { return }
    settings.location = guess.coordinate
    settings.placeName = guess.name
    settings.placeSource = .timeZone
  }
}

/// One fix from Location Services, to the nearest few kilometres: all a sunset needs.
@MainActor
final class DeviceLocator: NSObject, CLLocationManagerDelegate {
  enum Failure: LocalizedError {
    case denied

    var errorDescription: String? {
      "Tallow isn't allowed to use Location Services. Allow it in System Settings › Privacy & Security › Location Services."
    }
  }

  private let manager = CLLocationManager()
  private var waiting: CheckedContinuation<CLLocation, Error>?

  override init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
  }

  /// Where the Mac is, and what the place is called.
  func locate() async throws -> (name: String?, coordinate: Coordinate) {
    let location = try await withCheckedThrowingContinuation { continuation in
      waiting = continuation
      switch manager.authorizationStatus {
      case .notDetermined: manager.requestWhenInUseAuthorization()
      case .denied, .restricted: finish(.failure(Failure.denied))
      default: manager.requestLocation()
      }
    }
    let name = try? await MKReverseGeocodingRequest(location: location)?.mapItems.first?
      .addressRepresentations?.cityName
    return (
      name,
      Coordinate(
        latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    )
  }

  private func finish(_ result: Result<CLLocation, Error>) {
    waiting?.resume(with: result)
    waiting = nil
  }

  nonisolated func locationManagerDidChangeAuthorization(_: CLLocationManager) {
    MainActor.assumeIsolated {
      guard waiting != nil else { return }
      switch self.manager.authorizationStatus {
      case .notDetermined: break
      case .denied, .restricted: finish(.failure(Failure.denied))
      default: self.manager.requestLocation()
      }
    }
  }

  nonisolated func locationManager(
    _ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]
  ) {
    MainActor.assumeIsolated {
      if let location = locations.last { finish(.success(location)) }
    }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    MainActor.assumeIsolated { finish(.failure(error)) }
  }
}

extension Date {
  /// The time of day as the Mac's clock shows it, with two-digit hours: 08:37, or 08:37 AM.
  var clockTime: String {
    formatted(.dateTime.hour(.twoDigits(amPM: .abbreviated)).minute(.twoDigits))
  }
}
