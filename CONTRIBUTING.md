# Contributing to Tolka

If you want to make a first change, try adding a search alias in the [language guide](docs/languages.md) or improving an empty state. A useful bug report includes your macOS version, Mac chip, chosen input, language pair, speaker setting, and steps to reproduce with a synthetic example.

Please keep other people’s speech out of issues, pull requests, fixtures, and screenshots. Use **Preview a conversation** for UI work. See [SECURITY.md](SECURITY.md) for private reports.

## Get a working build

Use a native Apple silicon terminal and the tools listed in [Install](README.md#install). Run these commands from the repository root.

```sh
make run
make test
```

The first build downloads and verifies the native sources, build tool, runtime and model weights. Later builds reuse those files. `TOLKA_BUILD_DIR` changes the cache and build location. `TOLKA_INSTALL_DIR` changes the destination of `make install`.

| For this change | Start here |
| --- | --- |
| Window, settings, compact view | [App.swift](Sources/App.swift) |
| Colors, motion, audio visualization, language search | [Design.swift](Sources/Design.swift) |
| Caption rows and follow behavior | [Transcript.swift](Sources/Transcript.swift) |
| Session lifecycle and scripted preview | [Session.swift](Sources/Session.swift) |
| Audio access and teardown | [Capture.swift](Sources/Capture.swift) |
| Whisper, resampling, speech detection | [Engine.swift](Sources/Engine.swift) |
| Speaker matching and changes of voice | [Voices.swift](Sources/Voices.swift) |
| Language registry and inference policy | [Language.swift](Sources/Language.swift) |

## Check your change

1. Format edited files with `xcrun swift-format format --in-place Sources/*.swift Tests/*.swift`. Keep unrelated edits out of your diff.
2. Run `make test`. The [checks](Tests/Checks.swift) use a stub to verify language routing and real bundled models for initialization, silence handling, and short-input behavior.
3. For an optional end-to-end check, set `TOLKA_TEST_AUDIO` to an absolute path to a synthetic mono 16 kHz float32 little-endian PCM file. The fixture should contain three clear turns from voices A, B, then A, separated by 0.8 seconds of silence. The first turn should ask in Swedish for a report before lunch. The test checks the label order and the English word “report”. Keep the file outside the repository.
4. For audio changes, try both permission paths, a denied permission, silence, an interrupted turn, stop during setup, and two consecutive sessions. Check that the input releases and that earlier captions do not reappear.
5. For UI changes, run `make screenshots` on a logged-in Mac and inspect the three images in [docs](docs/). Also try keyboard navigation, Reduce Motion, long phrases, the smallest window, and the largest caption size.

When changing a dependency, confirm the release and its digest against the upstream source. Update [the manifest](Scripts/dependencies.txt), [inventory](docs/architecture.md), notices and tests together. Never commit model files or build products.

## Before a release

- Verify an extracted source archive with `make test` and install to an empty destination. Check the lowest advertised macOS version on a real Mac and confirm the hosted CI result.
- Review licensing for the project, model weights, transitive libraries, and artwork. Carry required notices into every distribution.
- Review the [privacy notes](docs/architecture.md) and check that the README matches what people see.
- Enable a private security reporting channel. Include the supported platform, changes, known limitations, and source archive checksum in release notes.
- For public Mac binaries, arrange a Developer ID signing identity, hardened runtime, notarization, stapling, and a clean-machine launch test. The developer build uses ad hoc signing only. See [Apple’s distribution guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).
