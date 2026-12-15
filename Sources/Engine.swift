import Foundation
import Metal

struct CaptionError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

final class Translator: SpeechDecoder {
  private let model: OpaquePointer
  init(resources: URL) throws {
    whisper_log_set({ _, _, _ in }, nil)
    var options = whisper_context_default_params()
    options.use_gpu = MTLCreateSystemDefaultDevice() != nil
    options.flash_attn = true
    guard
      let ctx = whisper_init_from_file_with_params(
        resources.appendingPathComponent("medium.bin").path, options)
    else {
      throw CaptionError(
        "Couldn’t load the translation model. Keep the app and its resources together.")
    }
    model = ctx
  }
  deinit { whisper_free(model) }

  func decode(_ frames: [Float], language: String, english: Bool) throws -> String {
    var p = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
    p.n_threads = 4
    p.greedy.best_of = 1
    p.no_context = true
    p.no_timestamps = true
    p.print_progress = false
    p.print_timestamps = false
    p.single_segment = true
    p.translate = english
    p.suppress_nst = true
    p.temperature_inc = 0
    p.max_tokens = Int32(min(110, 14 + frames.count / 1500))
    p.audio_ctx = Int32(max(384, ((frames.count / 320 + 150 + 63) / 64) * 64))
    let status = language.withCString { language in
      p.language = language
      return whisper_full(model, p, frames, Int32(frames.count))
    }
    guard status == 0 else {
      throw CaptionError("Translation failed. Stop and start captions to retry.")
    }
    var result = ""
    for i in 0..<whisper_full_n_segments(model) {
      if let text = whisper_full_get_segment_text(model, i) { result += String(cString: text) }
    }
    return result.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

final class Detector {
  let vad: OpaquePointer
  init(resources: URL) throws {
    var options = whisper_vad_default_context_params()
    options.use_gpu = false
    options.n_threads = 1
    guard
      let ctx = whisper_vad_init_from_file_with_params(
        resources.appendingPathComponent("vad.bin").path, options)
    else {
      throw CaptionError("Couldn’t load speech detection.")
    }
    vad = ctx
  }
  deinit { whisper_vad_free(vad) }
  func isSpeech(_ window: [Float]) -> Bool {
    guard whisper_vad_detect_speech(vad, window, Int32(window.count)),
      let ptr = whisper_vad_probs(vad)
    else { return false }
    let count = Int(whisper_vad_n_probs(vad))
    let recent = UnsafeBufferPointer(start: ptr, count: count).suffix(5)
    return recent.filter { $0 > 0.42 }.count >= 2
  }
}

struct Phrase {
  let id: Int
  let time: Double
  let samples: [Float]
  let speaker: Int?
  let final: Bool
}

// The resampling phase survives callback boundaries, including 44.1 kHz input.
struct Resampler {
  var remaining = 0.0
  var subtotal = 0.0
  var rate = 0.0
  mutating func convert(_ input: [Float], from hz: Double) -> [Float] {
    if hz == 16000 {
      rate = hz
      return input
    }
    guard hz > 0 else { return [] }
    let stride = hz / 16000
    if rate != hz {
      remaining = stride
      subtotal = 0
      rate = hz
    }
    var out: [Float] = []
    out.reserveCapacity(Int(Double(input.count) / stride) + 1)
    for x in input {
      var weight = 1.0
      while weight >= remaining {
        subtotal += Double(x) * remaining
        out.append(Float(subtotal / stride))
        weight -= remaining
        remaining = stride
        subtotal = 0
      }
      subtotal += Double(x) * weight
      remaining -= weight
    }
    return out
  }
}

// Operates on a separate serial queue from Whisper so inference never blocks capture.
final class Segmenter {
  let detector: Detector
  let tracker: SpeakerTracker?
  private var nextProbe = 51200
  private var resampler = Resampler()
  private var incoming = [Float]()
  private var history = [Float]()
  private var speech = [Float]()
  private var elapsed = 0
  private var lastPreview = 0
  private var voiced = 0
  private var quiet = 0
  private var sequence = 0
  private let step = 2560
  var onPhrase: (Phrase) -> Void
  var onLevel: (Float, Bool) -> Void = { _, _ in }
  init(detector: Detector, tracker: SpeakerTracker? = nil, onPhrase: @escaping (Phrase) -> Void) {
    self.detector = detector
    self.tracker = tracker
    self.onPhrase = onPhrase
  }
  func append(_ audio: [Float], rate: Double) {
    incoming += resampler.convert(audio, from: rate)
    while incoming.count >= step {
      let frame = Array(incoming.prefix(step))
      incoming.removeFirst(step)
      elapsed += step
      history += frame
      if history.count > step * 6 { history.removeFirst(step) }
      let rms = sqrt(frame.reduce(Float(0)) { $0 + $1 * $1 } / Float(step))
      let active = rms > 0.00015 && detector.isSpeech(history)
      onLevel(min(1, sqrt(rms) * 4), active)
      if active {
        if speech.isEmpty { speech = Array(history.dropLast(step).suffix(2 * step)) }
        voiced += 1
        quiet = 0
      } else {
        quiet += 1
      }
      guard !speech.isEmpty else { continue }
      speech += frame
      if let tracker, speech.count >= nextProbe, quiet == 0 {
        nextProbe = speech.count + 10240
        if let split = tracker.boundary(in: speech) {
          let remainder = Array(speech[split...])
          speech.removeLast(remainder.count)
          elapsed -= remainder.count
          finishPhrase()
          elapsed += remainder.count
          speech = remainder
          voiced = remainder.count / step
        }
      }
      if quiet >= (tracker == nil ? 4 : 3) || (speech.count >= 96000 && quiet >= 2)
        || speech.count >= 168960
      {
        finishPhrase()
      } else if voiced >= 2 && speech.count - lastPreview >= 38400 && quiet == 0 {
        emit(false)
        lastPreview = speech.count
      }
    }
  }
  private func emit(_ final: Bool) {
    var audio = speech
    let peak = audio.reduce(Float(0)) { max($0, abs($1)) }
    if peak > 0 && peak < 0.4 {
      let gain = min(15, 0.65 / peak)
      audio = audio.map { $0 * gain }
    }
    if audio.count < 24000 { audio += Array(repeating: 0, count: 24000 - audio.count) }
    onPhrase(
      Phrase(
        id: sequence, time: Double(elapsed - speech.count) / 16000, samples: audio,
        speaker: tracker?.label(speech, final: final), final: final))
  }
  private func finishPhrase() {
    if voiced >= 2 { emit(true) }
    speech.removeAll(keepingCapacity: true)
    lastPreview = 0
    voiced = 0
    quiet = 0
    nextProbe = 51200
    sequence += 1
  }
  func flush() {
    append([Float](repeating: 0, count: 5 * step), rate: 16000)
    if !speech.isEmpty { finishPhrase() }
  }
}
