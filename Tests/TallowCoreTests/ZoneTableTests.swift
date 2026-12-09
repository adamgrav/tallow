import Foundation
import Testing

@testable import TallowCore

@Suite struct ZoneTableTests {
  let table = ZoneTable(
    """
    # tzdb timezone descriptions
    NL\t+5222+00454\tEurope/Amsterdam
    US\t+415100-0873900\tAmerica/Chicago\tCentral (most areas)
    AR\t-3436-05827\tAmerica/Argentina/Buenos_Aires\tBuenos Aires (BA, CF)
    XX\tnonsense\tNowhere/Broken
    """)

  @Test func readsMinutesAndSeconds() throws {
    let amsterdam = try #require(table.places["Europe/Amsterdam"])
    #expect(abs(amsterdam.latitude - (52 + 22.0 / 60)) < 1e-9)
    #expect(abs(amsterdam.longitude - (4 + 54.0 / 60)) < 1e-9)
    let chicago = try #require(table.places["America/Chicago"])
    #expect(abs(chicago.latitude - (41 + 51.0 / 60)) < 1e-9)
    #expect(abs(chicago.longitude + (87 + 39.0 / 60)) < 1e-9)
  }

  @Test func namesTheCity() throws {
    let guess = try #require(table.guess(zone: "America/Argentina/Buenos_Aires"))
    #expect(guess.name == "Buenos Aires")
    #expect(guess.coordinate.latitude < 0 && guess.coordinate.longitude < 0)
  }

  @Test func skipsWhatItCannotRead() {
    #expect(table.places["Nowhere/Broken"] == nil)
    #expect(table.guess(zone: "Mars/Olympus_Mons") == nil)
  }
}

@Suite struct SystemZoneTableTests {
  @Test func readsTheTableMacOSShips() throws {
    guard let text = try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8)
    else { return }
    let table = ZoneTable(text)
    #expect(table.places.count > 300)
    let amsterdam = try #require(table.guess(zone: "Europe/Amsterdam"))
    #expect(abs(amsterdam.coordinate.latitude - 52.37) < 0.01)
    #expect(abs(amsterdam.coordinate.longitude - 4.9) < 0.01)
  }
}
