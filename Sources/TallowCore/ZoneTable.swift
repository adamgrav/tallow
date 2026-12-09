/// The places the time zone database names for each zone, read from its `zone.tab` file, which
/// macOS ships in `/usr/share/zoneinfo`. A zone's principal city is a fair first guess at
/// where someone is, without asking them or the network.
public struct ZoneTable: Sendable {
  public private(set) var places: [String: Coordinate] = [:]

  /// Lines of tab-separated country code, coordinates and zone name; `#` starts a comment.
  public init(_ text: String) {
    for line in text.split(separator: "\n") where !line.hasPrefix("#") {
      let fields = line.split(separator: "\t")
      guard fields.count >= 3, let place = Self.coordinate(String(fields[1])) else { continue }
      places[String(fields[2])] = place
    }
  }

  /// The principal city of `zone`, such as Amsterdam for Europe/Amsterdam.
  public func guess(zone: String) -> (name: String, coordinate: Coordinate)? {
    guard let coordinate = places[zone], let city = zone.split(separator: "/").last else {
      return nil
    }
    return (city.replacingOccurrences(of: "_", with: " "), coordinate)
  }

  /// ISO 6709 as the database writes it: ±DDMM±DDDMM, or with seconds, ±DDMMSS±DDDMMSS.
  static func coordinate(_ s: String) -> Coordinate? {
    let split = s.dropFirst().firstIndex { $0 == "+" || $0 == "-" }
    guard let split else { return nil }
    let latitude = angle(String(s[..<split]), degreeDigits: 2)
    let longitude = angle(String(s[split...]), degreeDigits: 3)
    guard let latitude, let longitude else { return nil }
    return Coordinate(latitude: latitude, longitude: longitude)
  }

  private static func angle(_ s: String, degreeDigits: Int) -> Double? {
    guard let sign = s.first, sign == "+" || sign == "-" else { return nil }
    let digits = Array(s.dropFirst())
    guard digits.allSatisfy(\.isNumber),
      digits.count == degreeDigits + 2 || digits.count == degreeDigits + 4
    else { return nil }
    let part = { (from: Int, count: Int) in Double(String(digits[from..<from + count])) ?? 0 }
    let degrees = part(0, degreeDigits)
    let minutes = part(degreeDigits, 2)
    let seconds = digits.count == degreeDigits + 4 ? part(degreeDigits + 2, 2) : 0
    let value = degrees + minutes / 60 + seconds / 3600
    return sign == "-" ? -value : value
  }
}
