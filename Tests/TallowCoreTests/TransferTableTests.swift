import Testing

@testable import TallowCore

@Suite struct TransferTableTests {
  @Test func identityRunsFromZeroToOne() {
    let table = TransferTable.identity(count: 1024)
    #expect(table.red.first == 0)
    #expect(table.blue.last == 1)
    #expect(table.green[512] == Float(512) / 1023)
  }

  @Test func scalingKeepsTheCalibrationShape() {
    let calibrated = TransferTable(red: [0, 0.3, 0.9], green: [0, 0.5, 1], blue: [0, 0.4, 0.8])
    let tinted = calibrated.scaled(by: Gains(red: 1, green: 0.5, blue: 0.25))
    #expect(tinted.red == [0, 0.3, 0.9])
    #expect(tinted.green == [0, 0.25, 0.5])
    #expect(tinted.blue == [0, 0.1, 0.2])
  }

  @Test func distanceIsTheWorstEntry() {
    let a = TransferTable.identity(count: 3)
    var b = a
    b.green[1] += 0.01
    #expect(abs(a.distance(to: b) - 0.01) < 1e-6)
    #expect(a.distance(to: .identity(count: 4)) == .infinity)
  }
}
