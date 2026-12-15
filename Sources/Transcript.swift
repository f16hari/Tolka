import SwiftUI

struct Turn: View {
  let line: Line
  let speakers: Bool
  let original: Bool
  let size: CGFloat
  var compact = false

  private var color: Color {
    let colors: [Color] = [
      .iris, .sea, Color(hex: 0xFFB788), Color(hex: 0xF59DCE), Color(hex: 0x8FCBFF),
      Color(hex: 0xCEDF92),
    ]
    guard speakers, let number = line.speaker else { return .mist }
    return colors[(number - 1) % colors.count]
  }
  var body: some View {
    HStack(alignment: .top, spacing: 15) {
      if !compact && speakers {
        ZStack {
          Circle().fill(color.opacity(0.13))
          Text(line.speaker.map(String.init) ?? "?").font(
            .system(size: 16, weight: .bold, design: .rounded)
          ).foregroundStyle(color)
        }.frame(width: 35, height: 35).accessibilityHidden(true)
      }
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 10) {
          if speakers {
            Text(line.speaker.map { "Speaker \($0)" } ?? "Unclear").foregroundStyle(color).font(
              .system(size: 14, weight: .semibold, design: .rounded))
          }
          Text(clockText(line.time)).monospacedDigit().foregroundStyle(Color.mist).font(
            .system(size: 12))
          if !line.final {
            Text("Draft").font(.caption.weight(.medium)).padding(.horizontal, 7).padding(
              .vertical, 2
            ).background(Color.rule, in: Capsule()).foregroundStyle(Color.mist)
          }
        }
        Text(line.text).font(.system(size: size, weight: .medium)).lineSpacing(3).fixedSize(
          horizontal: false, vertical: true)
        if original && !line.original.isEmpty {
          Text(line.original).font(.system(size: max(14, size * 0.77))).foregroundStyle(Color.mist)
            .fixedSize(horizontal: false, vertical: true)
        }
      }.frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
    }
  }
}

struct Transcript: View {
  @ObservedObject var s: Session
  let original: Bool
  let size: CGFloat
  var compact: Bool
  @State private var follow = true
  @State private var distance: CGFloat = 0
  var body: some View {
    ScrollViewReader { reader in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: compact ? 16 : 25) {
          ForEach(s.lines) { line in
            Turn(
              line: line, speakers: s.labelVoices, original: original, size: size, compact: compact)
          }
          Color.clear.frame(height: 1).id("bottom")
        }.padding(.horizontal, compact ? 20 : 32).padding(.top, compact ? 8 : 22).padding(
          .bottom, 1)
      }
      .onScrollGeometryChange(for: CGFloat.self) { g in
        g.contentSize.height - g.visibleRect.maxY
      } action: { _, gap in
        distance = gap
      }
      .onScrollPhaseChange { old, phase in
        if phase == .interacting || phase == .tracking { follow = false }
        if phase == .idle && old != .animating { follow = distance < 20 }
      }
      .onChange(of: s.revision, initial: true) { _, _ in
        if follow { reader.scrollTo("bottom", anchor: .bottom) }
      }
      .onChange(of: original) { _, _ in if follow { reader.scrollTo("bottom", anchor: .bottom) } }
      .onChange(of: size) { _, _ in if follow { reader.scrollTo("bottom", anchor: .bottom) } }
      .overlay(alignment: .bottom) {
        if !follow && distance > 20 {
          Button {
            follow = true
            reader.scrollTo("bottom", anchor: .bottom)
          } label: {
            Label("Jump to latest", systemImage: "arrow.down").font(.headline)
              .padding(.horizontal, 14).padding(.vertical, 8).foregroundStyle(Color.ink).background(
                Color.paper, in: Capsule())
          }.buttonStyle(Press()).padding(.bottom, 8)
        }
      }
    }
  }
}
