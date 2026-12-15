import SwiftUI

extension Color {
  init(hex: Int) {
    self.init(
      red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
      blue: Double(hex & 255) / 255)
  }
  static let ink = Color(hex: 0x10121E)
  static let deck = Color(hex: 0x1D2132)
  static let paper = Color(hex: 0xF5F6FF)
  static let mist = Color(hex: 0xADB3CB)
  static let iris = Color(hex: 0xBEACFF)
  static let sea = Color(hex: 0x6CE6D1)
  static let coral = Color(hex: 0xFFA399)
  static let rule = Color.white.opacity(0.095)
}

struct Press: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @Environment(\.isEnabled) var enabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.contentShape(Rectangle()).opacity(enabled ? 1 : 0.55)
      .brightness(configuration.isPressed ? -0.10 : 0)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
      .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
  }
}

struct Tool: View {
  let symbol: String
  let help: String
  var selected = false
  var tint = Color.iris
  let action: () -> Void
  @State private var hovered = false
  var body: some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: 15, weight: .medium))
        .foregroundStyle(selected ? tint : hovered ? .paper : .mist)
        .frame(width: 34, height: 34)
        .background(
          selected ? tint.opacity(0.13) : Color.white.opacity(hovered ? 0.09 : 0),
          in: RoundedRectangle(cornerRadius: 10))
    }.buttonStyle(Press()).onHover { hovered = $0 }.help(help).accessibilityLabel(help)
  }
}

struct Mark: View {
  var body: some View {
    HStack(spacing: 2) {
      ForEach(0..<5, id: \.self) { i in
        Capsule().frame(width: 4.2, height: [10, 23, 11, 18, 10][i])
          .offset(y: [0, 2, 0, -2, -3][i])
      }
    }.foregroundStyle(
      LinearGradient(
        colors: [.iris, Color(hex: 0x8FA6FF), .sea], startPoint: .leading, endPoint: .trailing)
    )
    .rotationEffect(.degrees(-5)).accessibilityHidden(true)
  }
}

// One family of paths drifts apart like two audio signals and rejoins in the middle.
struct Ribbon: View {
  var level: Float
  var listening: Bool
  @Environment(\.accessibilityReduceMotion) private var reduced
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 24, paused: !listening || reduced)) { tick in
      let phase =
        listening && !reduced
        ? tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 120) * Double.pi
          / 3 : 0
      let amplitude = listening ? 0.3 + Double(level) * 0.95 : 1
      Canvas { ctx, size in
        let w = size.width
        let h = size.height
        let gradient = Gradient(colors: [
          .iris.opacity(0), Color(hex: 0xC497FF), Color(hex: 0x9582FF), Color(hex: 0x78ACFF), .sea,
          .sea.opacity(0),
        ])
        let shader = GraphicsContext.Shading.linearGradient(
          gradient, startPoint: .zero, endPoint: CGPoint(x: w, y: 0))
        for i in 0...32 {
          let k = Double(i) / 32
          var path = Path()
          for j in 0...240 {
            let t = Double(j) / 240
            let bell = pow(sin(.pi * t), 2)
            let v = t * 11.6 + k * 3.1 + phase
            let y =
              sin(v) * 0.68 + cos(16 * t - k * 4.4 - phase) * 0.29 + sin(t * 26 + k * 1.7 + phase)
              * 0.19
            let point = CGPoint(x: w * t, y: h * (0.5 + y * bell * 0.42 * amplitude))
            if j == 0 { path.move(to: point) } else { path.addLine(to: point) }
          }
          ctx.opacity = 0.23 + abs(k - 0.5) * 0.91
          ctx.stroke(path, with: shader, lineWidth: i % 8 == 0 ? 1.65 : 0.92)
        }
      }
    }.accessibilityHidden(true)
  }
}

struct AudioMeter: View {
  let volume: Float
  var body: some View {
    HStack(spacing: 3) {
      ForEach(0..<5, id: \.self) { i in
        Capsule().frame(width: 3, height: 4 + CGFloat(volume) * [10, 18, 13, 16, 8][i])
      }
    }.foregroundStyle(Color.sea).animation(.easeOut(duration: 0.13), value: volume)
      .accessibilityHidden(true)
  }
}

struct LanguagePicker: View {
  @Binding var language: Language
  @State private var query = ""
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Spoken language").font(.headline)
      TextField("Search 99 languages", text: $query).textFieldStyle(.roundedBorder)
      let matches = Language.matching(query)
      if matches.isEmpty {
        Text("No matching language").foregroundStyle(.secondary)
        Spacer()
      } else {
        ScrollView {
          LazyVStack(spacing: 2) {
            ForEach(matches) { item in
              Button {
                language = item
                dismiss()
              } label: {
                HStack {
                  Text(item.name)
                  Spacer()
                  if item == language { Image(systemName: "checkmark").foregroundStyle(Color.sea) }
                }.padding(8).background(
                  item == language ? Color.white.opacity(0.09) : .clear,
                  in: RoundedRectangle(cornerRadius: 7))
              }.buttonStyle(Press())
            }
          }
        }.id(query)
      }
    }.padding(16).frame(width: 268, height: 335).preferredColorScheme(.dark)
  }
}
