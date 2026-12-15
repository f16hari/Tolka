import AVFoundation
import SwiftUI

struct Line: Identifiable {
  let id: Int
  let speaker: Int?
  let time: Double
  var text: String
  var original: String
  var final: Bool
}

final class Session: ObservableObject {
  @Published var confirmClear = false
  @Published var labelVoices = true
  @Published var lines = [Line]()
  @Published var status = "Ready"
  @Published var running = false
  @Published var source = Source.mac
  @Published var level: Float = 0
  @Published var error = ""
  @Published var revision = 0
  @Published var demo = false
  @Published var finishing = false
  let capture = Capture()
  let audio = DispatchQueue(label: "tolka.audio", qos: .userInitiated)
  let worker = DispatchQueue(label: "tolka.translate", qos: .userInitiated)
  private var translator: Translator?
  private var pipeline: Segmenter?
  private var token = UUID()
  private var lastSound = Date()
  private var timer: Timer?
  @Published var language = Language.saved {
    didSet { UserDefaults.standard.set(language.code, forKey: "inputLanguage") }
  }
  @Published var output = CaptionMode.saved {
    didSet { UserDefaults.standard.set(output.rawValue, forKey: "captionMode") }
  }
  @Published var started = Date()
  @Published var ended = Date()
  var busy: Bool { running || finishing }
  var spoken: Language { demo ? .swedish : language }
  var translated: Bool { demo || (language.code != "en" && output == .english) }
  var sourceLabel: String { demo ? "Preview" : source.rawValue }

  func clear() {
    guard !busy else { return }
    lines = []
    status = "Ready"
    demo = false
    error = ""
  }

  // The sample is a scripted, silent UI preview. It never requests capture.
  static let preview: [Line] = [
    Line(
      id: 0, speaker: 1, time: 0, text: "Can you send me the report before lunch?",
      original: "Kan du skicka rapporten till mig före lunch?", final: true),
    Line(
      id: 1, speaker: 2, time: 4, text: "Of course. I’ll send it in an hour.",
      original: "Självklart. Jag skickar den om en timme.", final: true),
    Line(
      id: 2, speaker: 1, time: 8, text: "Great, thanks! See you tomorrow.",
      original: "Toppen, tack! Vi ses i morgon.", final: true),
  ]

  func preview() {
    guard !busy else { return }
    clear()
    demo = true
    started = Date()
    running = true
    status = "Preview"
    lines = [Self.preview[0]]
    revision += 1
    timer = Timer.scheduledTimer(withTimeInterval: 3.8, repeats: true) { [weak self] timer in
      guard let self, self.running && self.demo else {
        timer.invalidate()
        return
      }
      if self.lines.count == Self.preview.count {
        self.stop()
        return
      }
      self.lines.append(Self.preview[self.lines.count])
      self.revision += 1
    }
  }

  func start() {
    guard !running && !finishing else { return }
    let key = UUID()
    token = key
    demo = false
    lines = []
    started = Date()
    error = ""
    running = true
    status = "Preparing…"
    guard let url = Bundle.main.resourceURL else {
      fail(key, "Open Tolka from the app bundle to load its models.")
      return
    }
    let useVoices = labelVoices
    let input = language.code
    let mode = output
    worker.async { [self] in
      do {
        if translator == nil { translator = try Translator(resources: url) }
        guard let model = translator else { throw CaptionError("Translation engine unavailable.") }
        let detector = try Detector(resources: url)
        let decoder = CaptionDecoder(model: model, code: input, mode: mode)
        let voices = useVoices ? try SpeakerTracker(model: VoiceModel(resources: url)) : nil
        let segmenter = Segmenter(detector: detector, tracker: voices) { [weak self] phrase in
          self?.worker.async {
            do {
              try decoder.process(phrase) { line in
                DispatchQueue.main.async { self?.display(key, line) }
              }
            } catch { DispatchQueue.main.async { self?.fail(key, error.localizedDescription) } }
          }
        }
        segmenter.onLevel = { [weak self] volume, speech in
          DispatchQueue.main.async {
            guard let self, self.token == key, self.running else { return }
            self.level = volume
            if volume > 0.04 { self.lastSound = Date() }
            self.status =
              speech
              ? "Hearing speech"
              : Date().timeIntervalSince(self.lastSound) > 10 ? "No audio detected" : "Listening"
          }
        }
        DispatchQueue.main.async {
          guard key == self.token, self.running else { return }
          self.pipeline = segmenter
          self.connect(key, segmenter)
        }
      } catch { DispatchQueue.main.async { self.fail(key, error.localizedDescription) } }
    }
  }

  private func connect(_ key: UUID, _ segmenter: Segmenter) {
    let sink: AudioSink = { [audio] frames, rate in
      audio.async { segmenter.append(frames, rate: rate) }
    }
    if !demo && source == .microphone
      && AVCaptureDevice.authorizationStatus(for: .audio) != .authorized
    {
      AVCaptureDevice.requestAccess(for: .audio) { granted in
        DispatchQueue.main.async {
          guard self.token == key && self.running else { return }
          if granted {
            self.connect(key, segmenter)
          } else {
            self.fail(key, "Allow Tolka in System Settings → Privacy & Security → Microphone.")
          }
        }
      }
      return
    }
    do {
      if source == .mac { try capture.startMac(sink) } else { try capture.startMic(sink) }
      lines = []
      status = "Listening"
      lastSound = Date()
      started = lastSound
    } catch { fail(key, error.localizedDescription) }
  }
  private func display(_ key: UUID, _ line: Line) {
    guard key == token else { return }
    if line.text.isEmpty {
      if lines.last?.id == line.id { lines.removeLast() }
      revision += 1
      return
    }
    if lines.last?.id == line.id { lines[lines.count - 1] = line } else { lines.append(line) }
    if lines.count > 180 { lines.removeFirst() }
    revision += 1
  }
  private func fail(_ key: UUID, _ message: String) {
    guard key == token else { return }
    close()
    error = message
    status = "Couldn’t start"
  }
  func close() {
    token = UUID()
    timer?.invalidate()
    timer = nil
    capture.stop()
    pipeline = nil
    running = false
    finishing = false
    level = 0
  }
  func stop() {
    guard running else { return }
    ended = Date()
    timer?.invalidate()
    timer = nil
    capture.stop()
    running = false
    level = 0
    if demo {
      status = "Preview ended"
      return
    }
    guard let segmenter = pipeline else {
      close()
      status = "Ready"
      return
    }
    pipeline = nil
    finishing = true
    status = "Finishing…"
    let key = token
    audio.async {
      segmenter.flush()
      self.worker.async {
        DispatchQueue.main.async {
          guard self.token == key else { return }
          self.finishing = false
          self.status = "Stopped"
        }
      }
    }
  }
}
