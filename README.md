# Companion

A one-screen iOS voice companion. Tap once, say something, get a short spoken
reply in a calm female voice. It remembers durable things about you across
sessions so you never have to re-explain who you are.

- **Speech-to-text:** on-device (`SFSpeechRecognizer`).
- **Reasoning:** Claude Sonnet 5, streamed.
- **Text-to-speech:** [Fish Audio](https://fish.audio) S1 when a key is
  configured; on-device `AVSpeechSynthesizer` (best available premium female
  voice) otherwise.
- **Memory:** two tiers. The rolling session transcript for follow-ups plus
  a durable local store of facts learned about you between sessions.
  Everything is on-device JSON; nothing syncs anywhere.
- **Barge-in:** speak over the reply and the app stops, cancels the in-flight
  Fish Audio call, and starts listening again.

## Setup

1. Get an **Anthropic API key** at [console.anthropic.com](https://console.anthropic.com/).
2. (Optional but recommended) Get a **Fish Audio API key** at
   [fish.audio/app/api-keys](https://fish.audio/app/api-keys) and pick a
   **voice `reference_id`** from their catalog — browse voices, filter to
   *Female* and something like *calm* or *warm*, then copy the voice's
   `reference_id`. Without a key **and** a `reference_id` the app falls back
   to the on-device system voice — perfectly usable, just less natural.
3. Open the app, tap the gear, paste in the keys and the `reference_id`.
   Both keys are stored in the iOS Keychain, never in plain storage.

## Build & install (Windows, no Mac)

Same pattern as the other apps in this repo. The developer has no Mac; the
whole toolchain runs from Windows plus a free GitHub Actions macOS runner.

### Option A — from a Mac (if you ever have one)

```bash
brew install xcodegen
xcodegen generate
open Companion.xcodeproj
# build to a device from Xcode
```

### Option B — Windows → GitHub Actions → AltStore

1. Push this repo to GitHub.
2. `.github/workflows/ios-build.yml` runs on **`macos-15`** (Xcode 16),
   installs XcodeGen from its GitHub release (Homebrew's XcodeGen bottle
   fails on the runner), generates `Companion.xcodeproj`, and builds an
   **unsigned** `.ipa`. No Apple credentials touch CI.
3. Download the `Companion-unsigned-ipa` artifact from the workflow run.
4. Install **[AltServer for Windows](https://altstore.io/)**, connect the
   iPhone by USB, and sideload the `.ipa` from **AltStore** on the phone.
5. Apps installed via a free Apple ID expire after 7 days — AltServer can
   re-sign over Wi-Fi, or reconnect via USB weekly. A $99/yr Apple Developer
   account removes this limit.

## What leaves this device

This app is not fully local — say so plainly:

- The **on-device dictation** stays on the phone (`requiresOnDeviceRecognition`
  is set whenever the locale supports it).
- Every reply is a **Claude API call** — the question, the rolling session
  transcript (~10 turns), and the fact list are sent to Anthropic.
- When Fish Audio TTS is configured, the reply text and your chosen
  `reference_id` are sent to Fish Audio to synthesize audio.
- **Nothing else leaves.** No accounts, no analytics, no sync. The fact
  store lives at `Application Support/memory.json` inside the app sandbox.

## Design notes

- One screen. No navigation stack. Settings and Memories are sheets.
- Answers are one to three spoken sentences. The system prompt enforces
  that; markdown / bullets / headings are explicitly forbidden.
- Sentence-level streaming: Claude's tokens are buffered into complete
  sentences, then handed to Fish Audio a sentence at a time — playback of
  sentence N runs while sentence N+1 is being synthesized. First-audio
  latency after "…" is roughly one short REST round-trip.
- After each turn a background call asks Claude whether the exchange
  contains one new durable fact worth remembering. If yes, it's appended to
  the local fact store. Never blocks anything the user hears.
