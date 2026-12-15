# Language support

[Back to the README](../README.md) · [Language routing](../Sources/Language.swift) · [Tests](../Tests/Checks.swift)

## Switch languages without editing code

Click the spoken language on the left. Search by its English name or Whisper code, for example `sv`, `de`, `es`, or `hi`. Choose the output on the right before starting.

| Input | Output | Primary line | Optional second line |
| --- | --- | --- | --- |
| Swedish | English | English translation | Swedish transcription |
| German | Original | German transcription | None |
| English | English | English transcription | None |

Tolka makes one language choice per session. It does not automatically detect switches between languages. The preview always shows the same scripted bilingual conversation.

## Add a native-language search term

The menu reads language IDs from whisper.cpp. It excludes the Cantonese token unavailable in the bundled medium model. [Whisper’s tokenizer](https://github.com/openai/whisper/blob/main/whisper/tokenizer.py) is the upstream vocabulary reference.

For example, to make “Svenska” find Swedish, add a lookup to `Language` and replace `matching` in [Language.swift](../Sources/Language.swift).

```swift
static let aliases = ["sv": ["Svenska"], "de": ["Deutsch"]]

static func matching(_ query: String) -> [Language] {
  let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
  return all.filter { language in
    q.isEmpty || language.name.localizedStandardContains(q)
      || language.code == q.lowercased()
      || (aliases[language.code] ?? []).contains { $0.localizedStandardContains(q) }
  }
}
```

Add `precondition(Language.matching("Svenska").contains(.swedish))` to the checks and run `make test`. This changes search while preserving the persisted code and model input.

## Support a new speech model

1. Verify the model’s vocabulary, supported tasks, licensing, and upstream checksum. An English-only checkpoint will break translation.
2. Update the [dependency manifest](../Scripts/dependencies.txt), resource copy in [build.sh](../Scripts/build.sh), and model filename in [Engine.swift](../Sources/Engine.swift) together. The current model is quantized multilingual medium.
3. Adjust the filter in `Language.all` to match the checkpoint. Update the count in the picker, tests, and README. A new display name alone cannot add recognition to a model.
4. Test natural speech, brief replies, and repeated voices in the new language. Measure latency on a real Mac and include the setup in your contribution.

## Translate into another target language

Whisper supports transcription and translation into English. Changing the spoken language code changes the **input**. To add another output language, connect a local text translator after speech recognition.

- Add a case to `CaptionMode`. The output menu iterates its cases. Update `Captions.target` and `Session.translated` so they display the chosen target and offer the original where appropriate.
- In `CaptionDecoder.process`, handle the new case before the English path. Call `model.decode(phrase.samples, language: code, english: false)` to get source text. Pass that text and the source and target codes to your translator. Preserve the phrase ID, time, speaker and final flag when calling `emit`.
- Inject the translator from `Session.start()`. Keep model work on the inference queue. For a slower backend, show a labeled source draft, then replace it with translated text when the turn ends.
- Extend the stub tests with source, target, fallback and cancellation cases. Check right-to-left text and long lines in both window sizes. Keep the default path offline.
