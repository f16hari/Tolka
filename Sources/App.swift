import SwiftUI

#if !TESTING
  @main
  struct Tolka: App {
    @StateObject private var session = Session()
    var body: some Scene {
      Window("Tolka", id: "main") {
        Captions(s: session)
          .onDisappear {
            session.close()
            session.clear()
          }
      }
      .defaultSize(width: 792, height: 556)
      .windowResizability(.contentMinSize)
      .windowStyle(.hiddenTitleBar)
      .commands {
        CommandGroup(replacing: .newItem) {}
        CommandMenu("Captions") {
          Button(session.running ? "Stop captions" : "Start captions") {
            session.running ? session.stop() : session.start()
          }.keyboardShortcut(.return, modifiers: .command).disabled(session.finishing)
          Button("Clear captions") { session.confirmClear = true }
            .keyboardShortcut("k").disabled(session.busy || session.lines.isEmpty)
        }
      }
    }
  }
#endif

struct Captions: View {
  @ObservedObject var s: Session
  @AppStorage("showOriginal") private var original = true
  @AppStorage("captionSize") private var size = 22.0
  @AppStorage("alwaysOnTop") private var pinned = true
  @State private var choosingLanguage = false
  @State private var preferences = false
  @State private var compact = false
  @State private var fullFrame: NSRect?
  @State private var copied = false
  @State private var window: NSWindow?
  init(s: Session, compact: Bool = false) {
    self.s = s
    _compact = State(initialValue: compact)
  }

  private var reading: Bool { !s.lines.isEmpty }
  private var available: Bool { !s.busy && !reading }
  private var target: String { s.translated ? "English" : "Original" }

  var body: some View {
    VStack(spacing: 0) {
      header
      if !s.error.isEmpty || s.status == "No audio detected" { notice }
      if reading {
        if !compact { sessionBar }
        Transcript(s: s, original: original, size: size, compact: compact).id(compact)
      } else if compact {
        HStack {
          Text(s.busy ? s.status : "\(s.spoken.name) → \(target)").font(.title3.bold())
          Spacer()
          primary
        }.padding(.horizontal, 22).frame(maxHeight: .infinity)
      } else {
        welcome
      }
      if !compact { controls }
    }
    .foregroundStyle(Color.paper)
    .background(Color.ink)
    .preferredColorScheme(.dark)
    .ignoresSafeArea(.container, edges: .top)
    .frame(minWidth: compact ? 490 : 646, minHeight: compact ? 170 : 435)
    .background(
      WindowReader { w in
        window = w
        w.level = pinned ? .floating : .normal
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        w.backgroundColor = NSColor(Color.ink)
      }
    )
    .alert("Clear these captions?", isPresented: $s.confirmClear) {
      Button("Cancel", role: .cancel) {}
      Button("Clear", role: .destructive) { s.clear() }
    } message: {
      Text("Tolka keeps no saved copy of this session.")
    }
  }

  private func toggleCompact() {
    guard let w = window else { return }
    if !compact { fullFrame = w.frame }
    compact.toggle()
    let mini = compact
    DispatchQueue.main.async {
      var next = fullFrame ?? w.frame
      if mini {
        next.size.width = min(660, next.width)
        next.origin.y = next.maxY - 240
        next.size.height = 240
      }
      w.setFrame(w.constrainFrameRect(next, to: w.screen), display: true, animate: false)
    }
  }

  private var header: some View {
    HStack(spacing: 7) {
      if !compact {
        Mark()
        Text("Tolka").font(.system(size: 22, weight: .bold, design: .rounded)).tracking(-0.6)
      }
      if reading || s.busy {
        HStack(spacing: 8) {
          if s.running && !s.demo { AudioMeter(volume: s.level) }
          Text(s.status).fontWeight(.medium)
          TimelineView(.periodic(from: Date(), by: 1)) { moment in
            Text(clockText((s.running ? moment.date : s.ended).timeIntervalSince(s.started)))
              .monospacedDigit().foregroundStyle(Color.mist)
          }
        }.font(.system(size: 13)).foregroundStyle(s.running ? Color.sea : Color.mist).padding(
          .leading, compact ? 0 : 14)
      } else if !compact {
        Label("On device", systemImage: "lock.fill").font(.system(size: 12, weight: .medium))
          .foregroundStyle(Color.mist).padding(.leading, 12).help(
            "Audio and speaker matching stay on your Mac.")
      }
      Spacer(minLength: 0)
      if compact && reading {
        if s.running {
          Tool(symbol: "stop.fill", help: "Stop captions", selected: true, tint: .coral) {
            s.stop()
          }
        } else {
          Tool(symbol: "play.fill", help: "Start a new session", selected: true) { s.start() }
            .disabled(s.finishing)
        }
      }
      Tool(
        symbol: pinned ? "pin.fill" : "pin",
        help: pinned ? "Unpin window" : "Keep above other windows", selected: pinned
      ) {
        pinned.toggle()
        window?.level = pinned ? .floating : .normal
      }
      Tool(
        symbol: compact
          ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left",
        help: compact ? "Expand window" : "Compact window"
      ) { toggleCompact() }
      .keyboardShortcut("m", modifiers: [.command, .shift])
      Tool(symbol: "slider.horizontal.3", help: "Caption settings", selected: preferences) {
        preferences.toggle()
      }
      .keyboardShortcut(",", modifiers: .command)
      .popover(isPresented: $preferences, arrowEdge: .bottom) { settings }
    }.padding(.leading, 84).padding(.trailing, 18).frame(height: compact ? 54 : 66)
  }

  private var notice: some View {
    HStack(spacing: 10) {
      Image(systemName: "exclamationmark.triangle")
      Text(
        s.error.isEmpty
          ? "No sound yet. If audio is playing, check access in Privacy & Security." : s.error
      ).fixedSize(horizontal: false, vertical: true)
      Spacer()
      Button("Open settings") {
        if let url = URL(
          string: "x-apple.systempreferences:com.apple.preference.security?" + s.source.privacyPanel
        ) {
          NSWorkspace.shared.open(url)
        }
      }
    }.padding(12).background(Color.coral.opacity(0.13)).foregroundStyle(Color.coral)
  }

  private var welcome: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 0)
      Ribbon(level: s.level, listening: s.running).frame(
        minHeight: 84, idealHeight: 145, maxHeight: 170
      )
      .padding(.horizontal, 16).padding(.bottom, 10)
      HStack(spacing: 16) {
        Button {
          choosingLanguage = true
        } label: {
          HStack(spacing: 9) {
            Text(s.spoken.name)
            Image(systemName: "chevron.down").font(.system(size: 15, weight: .bold))
              .foregroundStyle(Color.mist)
          }.padding(.vertical, 6)
        }.buttonStyle(Press()).popover(isPresented: $choosingLanguage) {
          LanguagePicker(language: $s.language)
        }
        .help("Choose the language people speak")
        Image(systemName: "arrow.right").font(.system(size: 26, weight: .medium)).foregroundStyle(
          Color.mist)
        Menu {
          ForEach(CaptionMode.allCases, id: \.self) { mode in
            Button {
              s.output = mode
            } label: {
              if mode == s.output {
                Label(mode.rawValue, systemImage: "checkmark")
              } else {
                Text(mode.rawValue)
              }
            }
          }
        } label: {
          HStack(spacing: 9) {
            Text(target)
            Image(systemName: "chevron.down").font(.system(size: 15, weight: .bold))
          }.foregroundStyle(Color.iris)
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
          .help("Translate into English or transcribe in the spoken language")
      }.font(.system(size: 36, weight: .semibold, design: .rounded)).lineLimit(1)
        .minimumScaleFactor(0.6)
        .disabled(s.busy).padding(.horizontal, 24)
      Text(
        s.busy
          ? (s.status == "Preparing…"
            ? "Preparing the local models…" : "Listening for \(s.spoken.name) speech…")
          : s.source.explanation
      )
      .font(.system(size: 15)).foregroundStyle(Color.mist).multilineTextAlignment(.center)
      .padding(.horizontal, 16).padding(.top, 10)
      if !s.busy {
        Button {
          s.preview()
        } label: {
          Label("Preview a conversation", systemImage: "play.circle").font(
            .system(size: 14, weight: .medium)
          )
          .padding(.horizontal, 14).padding(.vertical, 9).background(
            Color.white.opacity(0.065), in: Capsule())
        }.buttonStyle(Press()).padding(.top, 22).help(
          "View sample captions without accessing audio")
      }
      Spacer(minLength: 12)
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var sessionBar: some View {
    HStack(spacing: 10) {
      Text(s.spoken.name)
      Image(systemName: "arrow.right").foregroundStyle(Color.mist)
      Text(target).foregroundStyle(Color.iris)
      Spacer()
      if s.translated {
        Button {
          original.toggle()
        } label: {
          Label("Original", systemImage: original ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(original ? Color.sea : Color.mist)
        }.buttonStyle(Press()).help("Show original text below each translation")
      }
      Tool(
        symbol: copied ? "checkmark" : "doc.on.doc",
        help: copied ? "Copied" : "Copy visible caption history"
      ) { copyText() }
      Tool(symbol: "trash", help: "Clear captions") { s.confirmClear = true }.disabled(s.busy)
    }.font(.system(size: 14, weight: .medium)).padding(.horizontal, 28).padding(.bottom, 9)
      .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }
  }

  private func copyText() {
    let text = s.lines.map { line in
      let person = s.labelVoices ? (line.speaker.map { "Speaker \($0)  " } ?? "Unclear  ") : ""
      return clockText(line.time) + "  " + person + line.text
        + (original && !line.original.isEmpty ? "\n" + line.original : "")
    }.joined(separator: "\n\n")
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    copied = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
  }

  private var settings: some View {
    VStack(alignment: .leading, spacing: 17) {
      Text("Caption settings").font(.title3.bold())
      HStack {
        Text("Text size")
        Spacer()
        Text("\(Int(size)) pt").monospacedDigit().foregroundStyle(Color.mist)
      }
      HStack {
        Text("A").font(.system(size: 13))
        Slider(value: $size, in: 16...38, step: 1).accessibilityLabel("Caption size")
        Text("A").font(.system(size: 24))
      }
      Divider()
      Toggle("Show original text", isOn: $original)
      Toggle("Keep window on top", isOn: $pinned).onChange(of: pinned) { _, value in
        window?.level = value ? .floating : .normal
      }
      Text("Speaker labels are estimates. Voice matching resets with each new session.").font(
        .callout
      ).foregroundStyle(Color.mist).fixedSize(horizontal: false, vertical: true)
    }.toggleStyle(.switch).tint(Color.iris).frame(width: 268).padding(20).preferredColorScheme(
      .dark)
  }

  private var primary: some View {
    Button {
      if s.running { s.stop() } else { s.start() }
    } label: {
      HStack(spacing: 9) {
        Image(systemName: s.running ? "stop.fill" : "play.fill").font(
          .system(size: 13, weight: .bold))
        Text(
          s.finishing
            ? "Finishing…"
            : s.running ? (s.demo ? "End preview" : "Stop captions") : "Start captions"
        )
        .font(.system(size: 15, weight: .bold, design: .rounded))
      }.frame(width: 166, height: 46).foregroundStyle(Color.ink)
        .background(s.running ? Color.coral : Color.iris, in: RoundedRectangle(cornerRadius: 15))
    }.buttonStyle(Press()).disabled(s.finishing).help("Start or stop captions  ⌘↩")
  }

  private var controls: some View {
    HStack(spacing: 18) {
      if reading && !s.busy {
        Button {
          if s.demo { s.clear() } else { s.confirmClear = true }
        } label: {
          Label(s.demo ? "Close preview" : "New session", systemImage: "chevron.left").font(
            .headline)
        }.buttonStyle(Press())
        Spacer()
        if !s.demo {
          Text("Restarting clears these captions.").font(.callout).foregroundStyle(Color.mist)
        } else {
          Text("Next · \(s.source.rawValue) · \(s.language.name)").font(.callout).foregroundStyle(
            Color.mist
          ).lineLimit(1)
        }
      } else {
        Menu {
          ForEach(Source.allCases, id: \.self) { source in
            Button {
              s.source = source
              s.error = ""
            } label: {
              Label(source.rawValue, systemImage: s.source == source ? "checkmark" : source.symbol)
            }
          }
        } label: {
          HStack(spacing: 10) {
            Image(systemName: s.demo ? "play.rectangle" : s.source.symbol).foregroundStyle(
              Color.sea)
            Text(s.sourceLabel).font(.system(size: 15, weight: .semibold))
            if available {
              Image(systemName: "chevron.up.chevron.down").font(.caption.bold()).foregroundStyle(
                Color.mist)
            }
          }.frame(height: 42)
        }.menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).fixedSize().disabled(
          !available
        )
        .help("Choose Mac playback or the default microphone")
        Color.rule.frame(width: 1, height: 26)
        Button {
          if available { s.labelVoices.toggle() }
        } label: {
          HStack(spacing: 10) {
            Image(systemName: "person.2.fill").foregroundStyle(
              s.labelVoices ? Color.iris : Color.mist)
            Text("Speakers").font(.system(size: 14, weight: .medium))
            Capsule().fill(s.labelVoices ? Color.iris : Color.white.opacity(0.25))
              .frame(width: 35, height: 21)
              .overlay(alignment: s.labelVoices ? .trailing : .leading) {
                Circle().fill(s.labelVoices ? Color.ink : Color.paper).frame(width: 15, height: 15)
                  .padding(3)
              }
          }.frame(height: 40)
        }.buttonStyle(Press()).disabled(!available)
          .accessibilityValue(s.labelVoices ? "On" : "Off")
          .help("Label similar voices for this session. Set before starting.")
        Spacer()
      }
      primary
    }.padding(.leading, 23).padding(.trailing, 12).frame(height: 72)
      .background(Color.deck, in: RoundedRectangle(cornerRadius: 23))
      .overlay(RoundedRectangle(cornerRadius: 23).stroke(Color.rule))
      .padding(.horizontal, 20).padding(.bottom, 19).padding(.top, 10)
  }
}

struct WindowReader: NSViewRepresentable {
  let found: (NSWindow) -> Void
  func makeNSView(context: Context) -> NSView {
    let view = NSView()
    DispatchQueue.main.async { if let w = view.window { found(w) } }
    return view
  }
  func updateNSView(_ view: NSView, context: Context) {}
}
