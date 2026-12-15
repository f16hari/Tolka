import Foundation

struct Language: Identifiable, Hashable {
  let code: String
  let name: String
  var id: String { code }
  static let swedish = Language(code: "sv", name: "Swedish")
  // Whisper medium has 99 language tokens. The final "yue" token is large-v3 only.
  static let all: [Language] = (0...whisper_lang_max_id()).compactMap { id -> Language? in
    guard let short = whisper_lang_str(id), let full = whisper_lang_str_full(id) else { return nil }
    let code = String(cString: short)
    guard code != "yue" else { return nil }
    let overrides = ["my": "Burmese", "nn": "Norwegian Nynorsk", "mi": "Māori"]
    return Language(code: code, name: overrides[code] ?? String(cString: full).capitalized)
  }.sorted { $0.name < $1.name }
  static var saved: Language {
    all.first { $0.code == UserDefaults.standard.string(forKey: "inputLanguage") } ?? .swedish
  }
  static func matching(_ query: String) -> [Language] {
    let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return all.filter {
      q.isEmpty || $0.name.localizedStandardContains(q) || $0.code == q.lowercased()
    }
  }
}

enum CaptionMode: String, CaseIterable {
  case english = "English"
  case original = "Original"
  static var saved: CaptionMode {
    CaptionMode(rawValue: UserDefaults.standard.string(forKey: "captionMode") ?? "") ?? .english
  }
}

protocol SpeechDecoder {
  func decode(_ frames: [Float], language: String, english: Bool) throws -> String
}

// This runs on the serial inference queue. Publish English before the slower second pass.
struct CaptionDecoder {
  let model: SpeechDecoder
  let code: String
  let mode: CaptionMode

  func process(_ phrase: Phrase, emit: (Line) -> Void) throws {
    let translate = mode == .english && code != "en"
    let primary = try model.decode(phrase.samples, language: code, english: translate)
    var line = Line(
      id: phrase.id, speaker: phrase.speaker, time: phrase.time, text: primary, original: "",
      final: phrase.final)
    if !primary.isEmpty || phrase.final { emit(line) }
    if translate && phrase.final && !primary.isEmpty {
      line.original = try model.decode(phrase.samples, language: code, english: false)
      emit(line)
    }
  }
}

func clockText(_ value: Double) -> String {
  let seconds = max(0, Int(value))
  if seconds >= 3600 {
    return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
  }
  return String(format: "%02d:%02d", seconds / 60, seconds % 60)
}
