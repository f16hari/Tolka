import AVFoundation
import CoreAudio
import Foundation

enum Source: String, CaseIterable {
  case mac = "Mac audio"
  case microphone = "Microphone"
  var symbol: String { self == .mac ? "speaker.wave.2.fill" : "mic.fill" }
  var explanation: String {
    self == .mac
      ? "Caption all Mac audio, including calls through headphones."
      : "Use the default microphone for conversations in the room."
  }
  var privacyPanel: String { self == .mac ? "Privacy_AudioCapture" : "Privacy_Microphone" }
}

typealias AudioSink = ([Float], Double) -> Void

final class Capture {
  private var device: AudioDeviceID = 0
  private var tap: AudioObjectID = 0
  private var io: AudioDeviceIOProcID?
  private var engine: AVAudioEngine?
  private let queue = DispatchQueue(label: "tolka.device", qos: .userInitiated)

  func startMac(_ sink: @escaping AudioSink) throws {
    func check(_ code: OSStatus) throws {
      if code != noErr {
        throw CaptionError(
          "Mac audio couldn’t start (\(code)). Allow system audio for Tolka in Privacy & Security, then reopen the app."
        )
      }
    }
    let desc = CATapDescription(monoGlobalTapButExcludeProcesses: [])
    desc.name = "Tolka • Mac audio"
    desc.isPrivate = true
    desc.muteBehavior = .unmuted
    let uid = UUID()
    desc.uuid = uid
    try check(AudioHardwareCreateProcessTap(desc, &tap))
    let config: [String: Any] = [
      kAudioAggregateDeviceNameKey: "Tolka input",
      kAudioAggregateDeviceUIDKey: UUID().uuidString,
      kAudioAggregateDeviceIsPrivateKey: true,
      kAudioAggregateDeviceIsStackedKey: false,
      kAudioAggregateDeviceTapAutoStartKey: true,
      kAudioAggregateDeviceTapListKey: [
        [kAudioSubTapUIDKey: uid.uuidString, kAudioSubTapDriftCompensationKey: true]
          as [String: Any]
      ],
    ]
    try check(AudioHardwareCreateAggregateDevice(config as CFDictionary, &device))
    var address = AudioObjectPropertyAddress(
      mSelector: kAudioTapPropertyFormat, mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain)
    var format = AudioStreamBasicDescription()
    var size = UInt32(MemoryLayout.size(ofValue: format))
    try check(AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &format))
    let rate = format.mSampleRate
    guard rate > 0, format.mFormatID == kAudioFormatLinearPCM,
      format.mBitsPerChannel == 32, format.mFormatFlags & kAudioFormatFlagIsFloat != 0
    else { throw CaptionError("Unsupported audio format. Try another Mac output device.") }
    try check(
      AudioDeviceCreateIOProcIDWithBlock(&io, device, queue) { _, input, _, _, _ in
        let buffer = input.pointee.mBuffers
        guard let raw = buffer.mData, buffer.mDataByteSize > 0 else { return }
        let samples = UnsafeBufferPointer(
          start: raw.assumingMemoryBound(to: Float.self), count: Int(buffer.mDataByteSize) / 4)
        let channels = max(1, Int(buffer.mNumberChannels))
        if channels == 1 {
          sink(Array(samples), rate)
        } else {
          sink(stride(from: 0, to: samples.count, by: channels).map { samples[$0] }, rate)
        }
      })
    try check(AudioDeviceStart(device, io))
  }

  func startMic(_ sink: @escaping AudioSink) throws {
    let engine = AVAudioEngine()
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    let rate = format.sampleRate
    guard rate > 0, format.channelCount > 0, format.commonFormat == .pcmFormatFloat32 else {
      throw CaptionError("Choose a working input in System Settings → Sound and try again.")
    }
    input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
      guard let channel = buffer.floatChannelData?[0] else { return }
      sink(Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength))), rate)
    }
    self.engine = engine
    try engine.start()
  }
  func stop() {
    if let engine {
      engine.stop()
      engine.inputNode.removeTap(onBus: 0)
      self.engine = nil
    }
    if let io {
      AudioDeviceStop(device, io)
      AudioDeviceDestroyIOProcID(device, io)
      self.io = nil
    }
    if device != 0 {
      AudioHardwareDestroyAggregateDevice(device)
      device = 0
    }
    if tap != 0 {
      AudioHardwareDestroyProcessTap(tap)
      tap = 0
    }
  }
  deinit { stop() }
}
