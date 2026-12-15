import Foundation

private func unitVector(_ v: [Float]) -> [Float]? {
  let magnitude = sqrt(v.reduce(Float(0)) { $0 + $1 * $1 })
  guard magnitude > 1e-8, magnitude.isFinite else { return nil }
  return v.map { $0 / magnitude }
}

func similarity(_ a: [Float], _ b: [Float]) -> Float {
  zip(a, b).reduce(Float(0)) { $0 + $1.0 * $1.1 }
}

final class VoiceModel {
  private let extractor: OpaquePointer
  private let dimension: Int
  init(resources: URL) throws {
    let path = resources.appendingPathComponent("voice.onnx").path
    guard FileManager.default.isReadableFile(atPath: path) else {
      throw CaptionError("Speaker model unavailable.")
    }
    let handle = path.withCString { file in
      "cpu".withCString { cpu in
        var config = SherpaOnnxSpeakerEmbeddingExtractorConfig(
          model: file, num_threads: 1, debug: 0, provider: cpu)
        return SherpaOnnxCreateSpeakerEmbeddingExtractor(&config)
      }
    }
    guard let handle else { throw CaptionError("Speaker model unavailable.") }
    extractor = handle
    dimension = Int(SherpaOnnxSpeakerEmbeddingExtractorDim(handle))
  }
  deinit { SherpaOnnxDestroySpeakerEmbeddingExtractor(extractor) }

  func embedding(_ frames: [Float]) -> [Float]? {
    guard frames.count >= 11200,
      let stream = SherpaOnnxSpeakerEmbeddingExtractorCreateStream(extractor)
    else { return nil }
    defer { SherpaOnnxDestroyOnlineStream(stream) }
    SherpaOnnxOnlineStreamAcceptWaveform(stream, 16000, frames, Int32(frames.count))
    SherpaOnnxOnlineStreamInputFinished(stream)
    guard SherpaOnnxSpeakerEmbeddingExtractorIsReady(extractor, stream) != 0,
      let vector = SherpaOnnxSpeakerEmbeddingExtractorComputeEmbedding(extractor, stream)
    else { return nil }
    defer { SherpaOnnxSpeakerEmbeddingExtractorDestroyEmbedding(vector) }
    return unitVector(Array(UnsafeBufferPointer(start: vector, count: dimension)))
  }
}

// A tracker belongs to one Segmenter. Only final turns update its in-memory centroids.
final class SpeakerTracker {
  private struct Speaker {
    var vector: [Float]
    var turns: Int
  }
  private var speakers = [Speaker]()
  private let model: VoiceModel
  private var previous: Int?
  init(model: VoiceModel) { self.model = model }

  private func trimmed(_ frames: [Float]) -> [Float] {
    let peak = frames.reduce(Float(0)) { max($0, abs($1)) }
    let threshold = max(0.00015, peak * 0.025)
    guard let start = frames.firstIndex(where: { abs($0) > threshold }),
      let end = frames.lastIndex(where: { abs($0) > threshold })
    else { return [] }
    return Array(frames[max(0, start - 400)..<min(frames.count, end + 401)])
  }

  func label(_ frames: [Float], final: Bool) -> Int? {
    let audio = trimmed(frames)
    guard audio.count >= 12800, let vector = model.embedding(audio) else { return nil }
    let ranked = speakers.indices.map { ($0, similarity(vector, speakers[$0].vector)) }.sorted {
      $0.1 > $1.1
    }
    let short = audio.count < 22400
    if let (index, score) = ranked.first {
      let runnerUp = ranked.count > 1 ? ranked[1].1 : -1
      if score >= (short ? 0.39 : 0.41) || (index == previous && score >= 0.35) {
        guard score - runnerUp > 0.045 else { return nil }
        if final {
          if !short && score >= 0.45 && score - runnerUp > 0.10 {
            let weight = Float(min(speakers[index].turns, 6))
            let combined = zip(speakers[index].vector, vector).map { $0 * weight + $1 }
            if let mean = unitVector(combined) {
              speakers[index].vector = mean
              speakers[index].turns += 1
            }
          }
          previous = index
        }
        return index + 1
      }
      if short || score > 0.36 { return nil }
    }
    guard !short else { return nil }
    let number = speakers.count + 1
    if final {
      previous = speakers.count
      speakers.append(Speaker(vector: vector, turns: 1))
    }
    return number
  }

  // Test a change of voice even when nobody left a full VAD pause.
  // Probe at a local energy minimum so a boundary is less likely to cut a word.
  func boundary(in frames: [Float]) -> Int? {
    let center = frames.count - 25600
    guard center >= 24000 else { return nil }
    let search = max(22400, center - 5600)...(center + 5600)
    var split = center
    var best = Float.infinity
    for i in stride(from: search.lowerBound, through: search.upperBound, by: 320) {
      let energy = frames[(i - 640)..<(i + 640)].reduce(Float(0)) { $0 + $1 * $1 }
      let cost = (energy + 0.000001) * (1 + Float(abs(i - center)) / 5600)
      if cost < best {
        best = cost
        split = i
      }
    }
    let left = trimmed(Array(frames[max(0, split - 42400)..<split]))
    let right = trimmed(Array(frames[split...]))
    guard left.count >= 18000, right.count >= 16000,
      let a = model.embedding(left), let b = model.embedding(right)
    else { return nil }
    let score = similarity(a, b)
    guard score < 0.29 else { return nil }
    let power = right.reduce(Float(0)) { $0 + $1 * $1 } / Float(right.count)
    guard score < 0.17 || best < power * 100 else { return nil }
    // A mixed window can already look like the next person. Refine the
    // change using a short valley beyond the initial comparison window.
    var refined = split
    var valley = Float.infinity
    let last = min(frames.count - 11840, split + 12800)
    for i in stride(from: split - 960, through: last, by: 160) {
      let energy = frames[(i - 560)..<(i + 560)].reduce(Float(0)) { $0 + $1 * $1 }
      let cost = (energy + 0.0000001) * (1 + Float(abs(i - split)) / 24000)
      if cost < valley {
        valley = cost
        refined = i
      }
    }
    return refined
  }
}
