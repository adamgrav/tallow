import SwiftUI
import TallowCore

/// A slider whose track shows the screen's color at each temperature, warmest on the left.
struct WarmthSlider: View {
  @Binding var kelvin: Double
  var range: ClosedRange<Double> = 1000...6500
  var label: String

  private static let thumb: CGFloat = 22
  private static let step = 50.0

  var body: some View {
    GeometryReader { geometry in
      let travel = geometry.size.width - Self.thumb
      ZStack(alignment: .leading) {
        Capsule()
          .fill(track)
          .overlay(Capsule().strokeBorder(.white.opacity(0.15)))
          .frame(height: 6)
          .padding(.horizontal, Self.thumb / 2)
        Circle()
          .fill(.white)
          .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
          .frame(width: Self.thumb, height: Self.thumb)
          .offset(x: travel * fraction)
      }
      .frame(maxHeight: .infinity)
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0).onChanged { drag in
          let x = (drag.location.x - Self.thumb / 2) / max(travel, 1)
          set(range.lowerBound + Double(min(max(x, 0), 1)) * (range.upperBound - range.lowerBound))
        })
    }
    .frame(height: Self.thumb)
    .accessibilityElement()
    .accessibilityLabel(label)
    .accessibilityValue("\(Int(kelvin)) kelvin")
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: set(kelvin + 100)
      case .decrement: set(kelvin - 100)
      @unknown default: break
      }
    }
  }

  private var fraction: CGFloat {
    CGFloat((kelvin - range.lowerBound) / (range.upperBound - range.lowerBound))
  }

  private var track: LinearGradient {
    let stops = stride(from: range.lowerBound, through: range.upperBound, by: 500).map {
      Gradient.Stop(
        color: screenColor($0),
        location: ($0 - range.lowerBound) / (range.upperBound - range.lowerBound))
    }
    return LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing)
  }

  private func set(_ value: Double) {
    let rounded = (value / Self.step).rounded() * Self.step
    let clamped = min(max(rounded, range.lowerBound), range.upperBound)
    if clamped != kelvin { kelvin = clamped }
  }
}
