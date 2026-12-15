<div align="center">
  <img src="docs/icon.png" width="108" alt="Tolka waveform icon">
  <h1>Tolka</h1>
  <p><strong>Follow a meeting in English. Read the original language alongside it.</strong></p>
  <p>Native macOS · Apple silicon · 99 spoken language options · Offline after setup</p>
  <p><a href="#install">Install</a> &nbsp; · &nbsp; <a href="#first-call">First call</a> &nbsp; · &nbsp; <a href="#how-it-works">Architecture</a> &nbsp; · &nbsp; <a href="docs/languages.md">Extend languages</a> &nbsp; · &nbsp; <a href="CONTRIBUTING.md">Contribute</a></p>
  <img src="docs/captions.png" width="792" alt="Tolka showing an English translation with Swedish originals, two speakers and timestamps in a scripted preview">
</div>

Tolka started with a Swedish team meeting. You hear a question, catch most of the words, and miss the one that tells you whether a report is due **before** lunch or **after** it. Tolka keeps the translation and the original together so you can check that word without leaving the call.

- **Listen through headphones.** Select Mac audio for a Teams, Zoom, or browser call. Choose Microphone when you’re in the room.
- **See who spoke.** Optional speaker matching gives a returning voice the same color and number. Labels start over each session.
- **Keep the call in view.** Pin the caption window, shrink it to a strip, change the text size, or scroll back and jump to the latest line.
- **Work offline.** The app runs on your Mac without an account, API key, or meeting bot.

## Install

You need an **Apple silicon Mac**, **macOS 15 or later**, and **Xcode 16 or newer** or equivalent Command Line Tools with Swift 6 and the macOS 15 SDK. The first build fetches about 700 MB. Allow roughly 3 GB of free space for the build and installed app.

Open Terminal. If you need the developer tools, run `xcode-select --install` and finish the installer first. Then run the commands below.

If you [download the source ZIP](https://github.com/f16hari/Tolka/archive/refs/heads/main.zip), extract it, open Terminal in the folder containing this README, and skip the first two commands.

```sh
git clone https://github.com/f16hari/Tolka.git
cd Tolka
make install
open "$HOME/Applications/Tolka.app"
```

The installer verifies [pinned downloads](Scripts/dependencies.txt) with SHA-256, builds the native engine, and signs the app locally. It needs no administrator privileges or Homebrew. For a test run without installing, use `make run`.

<details>
<summary>Updates, removal, and build details</summary>

Quit Tolka and move the previous copy out of `~/Applications` before running `make install` again. The installer refuses to overwrite an existing app. macOS may request audio permissions again after a rebuild.

To remove Tolka, quit it and move the app to Trash. The source folder’s hidden `.build` directory holds downloads and intermediate files. You can remove the source folder once you have installed the app. Your installed copy contains the models it needs.

This is a source distribution. A locally signed app is intended for its build machine. See the [release checklist](CONTRIBUTING.md#before-a-release) before distributing binaries.
</details>

## First call

![The Tolka home window with Swedish and English selectors, Mac audio, speaker matching, and Start captions](docs/home.png)

1. Choose **Preview a conversation** to explore the controls. This silent, scripted example uses no microphone or Mac audio. Close the preview when you’re ready.
2. Click **Swedish** to search for the language being spoken. Choose **English** for translation or **Original** for captions in the same language. English input uses transcription.
3. Select the input and set **Speakers** before starting. Mac audio includes **all playing apps**. It normally omits your own microphone, so mute unrelated media.
4. Click **Start captions**. Grant the requested permission for your chosen source. Expect a short delay while speech accumulates. A **Draft** may change as more words arrive.
5. Click **Stop captions** to finish the last phrase. Copy anything you need before clearing, restarting, or closing the window.

> **Using Tolka with others**  
> Check that participants and your workplace are comfortable with live transcription and optional speaker matching. When sharing your screen, share the meeting or presentation window if you want to keep captions private.

### Keep the captions beside your meeting

<p align="center"><img src="docs/compact.png" width="660" alt="Compact mode with two short bilingual turns and an accessible stop button"></p>

| Control | What it does |
| --- | --- |
| ⌘ Return | Start or stop the session |
| ⇧ ⌘ M | Switch between the full window and compact captions |
| ⌘ , | Change text size, original text visibility, and pinning |
| ⌘ K | Clear a stopped session after confirmation |
| Original | Show or hide the second line of a translation |
| Copy | Copy retained captions, speaker labels when enabled, and elapsed times |
| Jump to latest | Resume automatic scrolling after reading earlier lines |

## How it works

![Mac audio or microphone passes through speech detection, optional voice grouping and Whisper before SwiftUI renders captions](docs/architecture.svg)

[Capture](Sources/Capture.swift) sends mono samples to the [speech segmenter](Sources/Engine.swift). It resamples to 16 kHz, uses Silero to find speech, and asks the optional [speaker tracker](Sources/Voices.swift) to check for changes of voice. A separate serial worker calls [Whisper](https://github.com/openai/whisper) through [whisper.cpp](https://github.com/ggml-org/whisper.cpp). SwiftUI replaces each draft in place and adds original text when the final pass finishes.

**What stays on the Mac** — Tolka holds audio buffers, temporary voice comparisons, and up to 180 recent caption turns in memory. It writes no meeting recordings or transcript files. It remembers display and language preferences. Copying sends text to the system clipboard, where other software or clipboard sync may retain it. See [data flow and dependencies](docs/architecture.md).

**What to double-check** — Short replies, similar voices, and interruptions can cause missed or incorrect labels. A number is a voice estimate, never a verified identity. Names, numbers, and technical terms are worth checking against the audio. Recognition quality varies by language. The language picker lists model options, not a quality guarantee.

## Troubleshooting

| Symptom | Try this |
| --- | --- |
| I hear the call but see no audio | Select Mac audio. Check **System Settings → Privacy & Security → Screen & System Audio Recording** for Tolka, then quit and reopen it. The setting name varies by macOS version. |
| People in the room are missing | Stop and start a new session with **Microphone**. Check **Privacy & Security → Microphone** and the default input under Sound. |
| The language selector is unavailable | Stop captions, then choose **New session**. Copy needed lines first. |
| Speakers merge or split | Treat labels as approximate. Disable **Speakers** before starting when people talk over each other frequently. |
| A download fails verification | Check the network and retry. Compare the upstream release with the pinned digest before updating it. Keep verification enabled. |
| Another target language is missing | Whisper translates into English. Follow the [language guide](docs/languages.md) to add another translation backend. |

## Build on Tolka

```sh
make build        # creates .build/Tolka.app
make test         # checks languages, session state, audio processing and model loading
make screenshots  # renders the scripted example into docs/ on a logged-in Mac
```

Start with [the contributor guide](CONTRIBUTING.md) for a code map, local checks and a release checklist. The [language guide](docs/languages.md) walks through adding a search alias, switching the speech model, and extending translation targets. Private reports belong in the [security process](SECURITY.md).

## License and credits

Tolka’s original code and artwork use the [MIT license](LICENSE). The models and libraries have [separate notices](Licenses/). Built with [Whisper](https://github.com/openai/whisper), [whisper.cpp](https://github.com/ggml-org/whisper.cpp), [Silero VAD](https://github.com/snakers4/silero-vad), [3D-Speaker](https://github.com/modelscope/3D-Speaker), [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx), and [ONNX Runtime](https://github.com/microsoft/onnxruntime).
