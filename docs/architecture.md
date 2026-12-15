# Audio, captions and session lifetime

[Back to the README](../README.md) · [Editable diagram](architecture.svg)

![Capture on the left, processing on the Mac in the middle and caption rendering on the right](architecture.svg)

## A phrase moving through Tolka

1. **Capture** — [Capture.swift](../Sources/Capture.swift) selects one source. A private, unmuted Core Audio process tap mixes Mac playback to mono. A temporary aggregate device exposes it to the input callback. The microphone path uses the default AVAudioEngine input. The callbacks copy sample frames before returning.
2. **Speech** — [Engine.swift](../Sources/Engine.swift) resamples the stream to 16 kHz. A serial audio queue runs Silero on recent history every 160 ms. A short lookback preserves the start of words. During sustained speech a draft is due about every 2.4 seconds. Pauses or the roughly 10.6-second limit finalize a phrase. These are scheduling thresholds. Inference and machine load add latency.
3. **Voices** — [Voices.swift](../Sources/Voices.swift) runs the ERes2Net model through sherpa-onnx. It compares normalized representations of speech against session averages. A strong match reuses the number. An unfamiliar voice with enough audio can start a new group. Ambiguous audio may be marked unclear. Only final turns update the groups. A mid-phrase comparison looks for changes of voice near quieter moments. Overlapping voices are not separated into independent streams.
4. **Words** — [Language.swift](../Sources/Language.swift) dispatches speech to Whisper on the inference queue. English translation appears first. A final, separate transcription pass supplies the original, even if the viewer currently hides that line. English input and original-only mode skip the second pass.
5. **Display** — [Session.swift](../Sources/Session.swift) returns results to the main queue. A session token rejects late results from an old run. Within a session, updating the last phrase ID revises one caption. A new ID appends a row. [Transcript.swift](../Sources/Transcript.swift) follows new lines unless the reader scrolls away.

## What survives a session?

| Data | Lifetime |
| --- | --- |
| Audio samples | Held in memory for detection and pending inference. Tolka writes no meeting audio files. |
| Voice comparisons | One tracker per session. Released as the session and its queued work finish. No names or cross-session voice database. |
| Caption history | Up to 180 turns in the window. Stop flushes pending speech and retains the text until clear, restart, close, or quit. |
| Copied text | The macOS clipboard is outside Tolka’s control. Closing the window does not erase it. |
| Preferences | UserDefaults stores display choices and the selected spoken language and output mode. |
| Models | The installed app contains the models. The source checkout also holds the verified build cache. |

Starting a session requests the selected audio source. The scripted preview has a separate timer and never starts capture. Network downloads occur in the build script. The application has no analytics, update checks, or cloud speech client.

## Dependency inventory

[The manifest](../Scripts/dependencies.txt) records the exact archive addresses and SHA-256 digests. Native libraries and weights stay out of version control.

| Component | Purpose | Where to check |
| --- | --- | --- |
| CMake 4.1.3 | Build tool only | [Kitware](https://github.com/Kitware/CMake/releases/tag/v4.1.3) |
| whisper.cpp 1.8.2 | Static C/C++ inference with embedded Metal shaders | [Source](https://github.com/ggml-org/whisper.cpp/tree/v1.8.2) · [Notice](../Licenses/whisper.cpp.txt) |
| Whisper medium Q5_0 | Multilingual speech model | [Weights](https://huggingface.co/ggerganov/whisper.cpp) · [Notice](../Licenses/Whisper.txt) |
| Silero VAD 5.1.2 | Speech detection | [Weights](https://huggingface.co/ggml-org/whisper-vad) · [Notice](../Licenses/Silero.txt) |
| ERes2Net VoxCeleb 16 kHz | Speaker embeddings | [Model source](https://www.modelscope.cn/models/iic/speech_eres2net_sv_en_voxceleb_16k/summary) · [3D-Speaker project notice](../Licenses/3D-Speaker.txt) |
| sherpa-onnx 1.12.29 | C interface for embeddings | [Release](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v1.12.29) · [Notice](../Licenses/sherpa-onnx.txt) |
| ONNX Runtime 1.20.1 | CPU execution of the speaker model | [Notice](../Licenses/ONNX-Runtime.txt) · [Third-party notices](../Licenses/ONNX-ThirdParty.txt) |

The Mac build extracts only the arm64 slices of the two runtime libraries into the application. Review model-specific terms separately before redistributing weights.
