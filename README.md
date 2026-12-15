<div align="center">

<img src="docs/icon.png" width="112" alt="Tolka icon">

# Tolka

**Follow meetings in English, with live captions on your Mac.**

See the original words under each translation and keep track of who’s speaking, even with headphones on.

[![License: MIT](https://img.shields.io/badge/license-MIT-6366F1.svg)](LICENSE)
![Platform: macOS 15+](https://img.shields.io/badge/platform-macOS%2015%2B-10B981.svg)
![Built with SwiftUI](https://img.shields.io/badge/built%20with-SwiftUI-F05138.svg)
![Apple silicon: arm64](https://img.shields.io/badge/Apple%20silicon-arm64-47848F.svg)

<img src="docs/preview.png" alt="Tolka displaying English captions, Swedish originals and two numbered speakers in a sample conversation" width="860">

</div>

---

## Why?

Someone asks, *“Kan du skicka rapporten till mig före lunch?”* You catch “report” and “lunch”,
but was that **before** lunch or **after**? By the time you look up *före*, the meeting has moved on.

**Tolka** puts “Can you send me the report **before lunch**?” above the Swedish sentence.
You can answer the question now and pick up a new word along the way.

## Features

| | |
|---|---|
| 🎧 **Meeting audio** | Caption Teams, Zoom or browser calls directly from Mac audio, even when you’re wearing headphones. |
| 🎙️ **In the room** | Switch to the default microphone for face-to-face conversations. |
| 🌍 **99 spoken languages** | Search for the language you hear. Translate it into English or read captions in the same language. |
| 💬 **Bilingual captions** | Keep the original sentence under the translation, or hide it with one click. |
| 👥 **Speaker diarization** | Follow returning voices by colour and number, such as **Speaker 1** and **Speaker 2**. |
| 📌 **Compact mode** | Pin a small caption window above your call and adjust the text size. |
| ⏱️ **Catch up** | Scroll back through timestamped lines, copy the conversation or jump to the latest words. |
| 🔒 **Offline after setup** | Speech recognition, translation and speaker matching run on your Mac. No account, API key or meeting bot required. |

## Install

You’ll need an **Apple silicon Mac** running **macOS 15 or later** and **Xcode 16+** or equivalent
Command Line Tools with Swift 6 and the macOS 15 SDK. If you need the tools, run
`xcode-select --install` first.

```bash
git clone https://github.com/f16hari/Tolka.git
cd Tolka
make install
```

The installer downloads about 700 MB, checks the [SHA-256 digests](Scripts/dependencies.txt),
builds the app and installs it in `~/Applications`. Allow roughly 3 GB of free space.
You won’t need Homebrew or administrator access.

Open **Tolka** from Spotlight with <kbd>⌘</kbd>+<kbd>Space</kbd>, or launch it from Terminal.

```bash
open "$HOME/Applications/Tolka.app"
```

Prefer a [source ZIP](https://github.com/f16hari/Tolka/archive/refs/heads/main.zip)?
Extract it, open Terminal in the extracted folder and run `make install`.

### Update

Quit Tolka and move the old copy out of `~/Applications`. The installer won’t overwrite it.
Run the update from your cloned folder.

```bash
git pull --ff-only
make install
```

macOS may ask for audio permission again after a rebuild.

### Uninstall

Quit Tolka and move `~/Applications/Tolka.app` to Trash. The source folder contains the
`.build` cache. You can delete that folder too if you no longer need the code.

## Usage

1. Open Tolka and click **Preview a conversation** to try a silent example without granting audio access.
2. Close the preview. Click **Swedish** to pick the spoken language, then **English** for translation or **Original** for transcription.
3. Choose **Mac audio** for a call or **Microphone** for the room. Leave **Speakers** on for anonymous labels.
4. Click **Start captions** and allow access when macOS asks. The first words take a few seconds. A **Draft** can change as the speaker continues.
5. Click **Stop captions** to finish the last phrase. Copy anything you want to keep before starting again.

<p align="center"><img src="docs/compact.png" width="660" alt="Compact mode with English and Swedish captions for two speakers"></p>

| Action | How |
|---|---|
| Start or stop captions | <kbd>⌘</kbd>+<kbd>Return</kbd> |
| Switch between compact and full size | <kbd>⇧</kbd>+<kbd>⌘</kbd>+<kbd>M</kbd> |
| Change text size or pinning | <kbd>⌘</kbd>+<kbd>,</kbd> |
| Clear a stopped session | <kbd>⌘</kbd>+<kbd>K</kbd> and confirm |
| Show or hide the second line | Click **Original** above the captions |
| Copy recent captions | Click the copy icon in the full window |
| Resume automatic scrolling | Click **Jump to latest** |

> Share just the presentation window to keep captions off your shared screen.

## How it works

![Mac audio or microphone input passes through speech detection, optional voice grouping and Whisper before SwiftUI renders captions](docs/architecture.svg)

- **Core Audio** captures playback from your Mac. **AVAudioEngine** handles microphone input.
- **Silero VAD** finds speech and pauses. With **Speakers** on, **ERes2Net** compares voices within the session.
- **Whisper** translates speech into English. Once a phrase ends, a second pass adds the original sentence.
- **SwiftUI** updates each draft in place, keeping the timestamp and speaker label beside the words.

```text
Sources/
├── App.swift          # Window, menus and keyboard shortcuts
├── Capture.swift      # Mac audio and microphone
├── Engine.swift       # Resampling, speech detection and Whisper
├── Voices.swift       # Speaker changes and anonymous labels
├── Language.swift     # Language search and translation modes
├── Session.swift      # Session state and silent preview
├── Transcript.swift   # Caption rows and scrolling
└── Design.swift       # Waveform, controls and language picker
```

See the [architecture guide](docs/architecture.md) for the processing queues, model versions and data flow.

## Privacy & security

- **Mac audio includes every playing app.** Pause unrelated media. Your own microphone is usually absent from this feed.
- **Audio stays on your Mac.** Tolka writes no meeting recordings or transcript files. It remembers your display and language preferences.
- **Speaker labels reset each session.** The app compares voices without assigning names or keeping a voice database.
- **The window holds up to 180 recent turns.** Clearing, restarting or closing it removes them. Text you copy may remain on the system clipboard or sync to other devices.

Check that participants and your workplace are comfortable with transcription and speaker matching.
Please report security concerns [privately](SECURITY.md).

## Troubleshooting

<details>
<summary><b>I can hear the meeting, but Tolka says “No audio detected”</b></summary>

Check that you selected **Mac audio** on the [start screen](docs/home.png). Open
**System Settings → Privacy & Security → Screen & System Audio Recording**, enable Tolka,
then quit and reopen it. The setting name varies by macOS version.
</details>

<details>
<summary><b>People in the room are missing from the captions</b></summary>

Stop captions and choose **New session → Microphone**. Check **Privacy & Security → Microphone**
and the default input in **System Settings → Sound**.
</details>

<details>
<summary><b>I can’t change the spoken language or input</b></summary>

Copy any lines you need, stop captions and choose **New session**. Set the input, language
and speaker option before starting again.
</details>

<details>
<summary><b>Two people have the same speaker number</b></summary>

Similar voices, short replies and overlapping speech can confuse speaker matching.
Labels are estimates. If they’re distracting, turn off **Speakers** before the next session.
</details>

<details>
<summary><b>A download fails verification</b></summary>

Check your connection and retry. If the error persists, compare the upstream release with
the [pinned digest](Scripts/dependencies.txt) and open an issue. Keep verification enabled.
</details>

## FAQ

**Can I translate into a language other than English?** Whisper translates into English.
Choose **Original** to transcribe any supported input in its own language. The
[language guide](docs/languages.md) explains how to add another translation backend.

**Does Tolka join the meeting?** No. It listens to audio playing on your Mac, so you can use
it with a desktop client or a browser.

**Is it an Electron app?** No. Tolka is a native macOS app built with Swift and SwiftUI.
It uses Metal when available and can run inference on the CPU.

**How accurate is it?** Quality varies with the language, background noise and speakers.
Double-check names, numbers and technical terms. Choose the spoken language that best matches the conversation.

## Contributing

Issues and pull requests are welcome. Run the developer commands from the project folder.

```bash
make run          # Build and launch without installing
make test         # Check language routing, session state, audio processing and models
make screenshots  # Render the scripted preview on a logged-in Mac
xcrun swift Scripts/Preview.swift  # Rebuild the README banner
```

Start with the [contributor guide](CONTRIBUTING.md) or try [adding a language search alias](docs/languages.md#add-a-native-language-search-term).
Use synthetic examples in screenshots and bug reports.

## License

[MIT](LICENSE) for Tolka’s code and artwork. The models and libraries have [separate notices](Licenses/).

---

<sub>Built with <a href="https://github.com/openai/whisper">Whisper</a>,
<a href="https://github.com/ggml-org/whisper.cpp">whisper.cpp</a>,
<a href="https://github.com/snakers4/silero-vad">Silero VAD</a>,
<a href="https://github.com/modelscope/3D-Speaker">3D-Speaker</a>,
<a href="https://github.com/k2-fsa/sherpa-onnx">sherpa-onnx</a> and
<a href="https://github.com/microsoft/onnxruntime">ONNX Runtime</a>.</sub>
