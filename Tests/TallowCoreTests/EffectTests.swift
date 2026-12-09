import Testing

@testable import TallowCore

@Suite struct EffectTests {
  @Test func darkroomInvertsIntoRed() {
    let table = TransferTable(red: [0, 0.5, 0.9], green: [0, 0.5, 1], blue: [0, 0.4, 1])
      .darkroom()
    #expect(table.red == [0.9, 0.5, 0])
    #expect(table.green == [0, 0, 0])
    #expect(table.blue == [0, 0, 0])
  }

  @Test func onlyGrayscaleGrays() {
    #expect(!Effect.darkroom.grays)
    #expect(Effect.grayscale.grays)
    #expect(!Effect.movie.grays)
  }
}
