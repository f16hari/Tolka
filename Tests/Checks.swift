import Foundation

private final class Stub: SpeechDecoder {
  var calls: [String] = []
  func decode(_ frames: [Float], language: String, english: Bool) throws -> String {
    calls.append(language)
    return english ? "Translation" : "Transcript"
  }
}

@main
struct Checks {
  @MainActor static func main() throws {
    let session = Session()
    if CommandLine.arguments[1] == "screenshots" {
      try render("home", session: session)
      session.preview()
      session.lines = Session.preview
      session.started = Date().addingTimeInterval(-9)
      try render("captions", session: session)
      try render("compact", session: session, width: 660, height: 240, compact: true)
      session.close()
      return
    }
    let base = URL(fileURLWithPath: CommandLine.arguments[2])
    precondition(Language.all.count == 99 && Set(Language.all.map(\.code)).count == 99)
    precondition(Language.matching("sv").contains(.swedish))
    precondition(clockText(3662) == "1:01:02")
    for (code, mode, count) in [
      ("sv", CaptionMode.english, 2), ("en", .english, 1), ("de", .original, 1),
      ("hi", .english, 2),
    ] {
      let stub = Stub()
      let decoder = CaptionDecoder(model: stub, code: code, mode: mode)
      var seen = [Line]()
      try decoder.process(Phrase(id: 2, time: 4, samples: [], speaker: 3, final: true)) {
        seen.append($0)
      }
      precondition(seen.count == count && stub.calls == Array(repeating: code, count: count))
      precondition(
        seen.last?.speaker == 3 && seen.last?.text == (count == 2 ? "Translation" : "Transcript"))
      try decoder.process(Phrase(id: 3, time: 6, samples: [], speaker: 3, final: false)) {
        seen.append($0)
      }
      precondition(seen.count == count + 1 && seen.last?.original == "")
    }
    session.preview()
    precondition(session.demo && session.lines.count == 1)
    session.stop()
    session.clear()
    precondition(!session.busy && session.lines.isEmpty && !session.demo)
    for rate in [8000, 16000, 44100, 48000] {
      var r = Resampler()
      var n = 0
      for i in stride(from: 0, to: rate, by: 128) {
        let v = r.convert(Array(repeating: 0.25, count: min(128, rate - i)), from: Double(rate))
        precondition(v.allSatisfy { abs($0 - 0.25) < 0.0001 })
        n += v.count
      }
      precondition(abs(n - 16000) <= 1)
    }
    let model = try Translator(resources: base)
    let voices = try VoiceModel(resources: base)
    let tracker = SpeakerTracker(model: voices)
    let detector = try Detector(resources: base)
    let seg = Segmenter(detector: detector, tracker: tracker) { _ in
      preconditionFailure("Silence produced captions")
    }
    seg.append([Float](repeating: 0, count: 144000), rate: 48000)
    seg.flush()
    precondition(tracker.label([Float](repeating: 0, count: 16000), final: true) == nil)
    if let file = ProcessInfo.processInfo.environment["TOLKA_TEST_AUDIO"] {
      let pcm = try Data(contentsOf: URL(fileURLWithPath: file)).withUnsafeBytes {
        Array($0.bindMemory(to: Float.self))
      }
      var replies = [Phrase]()
      let speech = Segmenter(detector: detector, tracker: tracker) { replies.append($0) }
      for i in stride(from: 0, to: pcm.count, by: 512) {
        speech.append(Array(pcm[i..<min(i + 512, pcm.count)]), rate: 16000)
      }
      speech.flush()
      let turns = replies.filter(\.final)
      precondition(turns.map(\.speaker) == [1, 2, 1])
      let english = try model.decode(turns[0].samples, language: "sv", english: true)
      precondition(english.lowercased().contains("report"))
      print("Passed optional speech fixture")
    }
    print("Passed language routing, session, resampling, silence and bundled model checks")
  }
}
