# Prototype: the Guardian chat, on one screen

The whole app as one screen: your Guardian at the top, and an evening's
conversation with it. Tonight's reading is the Guardian's first line, and
the replies come from Apple's on-device model (Foundation Models, iOS 26).

Parked here, outside the app, while the direction is decided. Nothing in
`ios/` uses it.

## What is here

- `Sources/Chat/`: the screen, the conversation, the model, and the brief
  (the Guardian's standing instructions, kept in one place to be tuned).
  - Every message passes `SafetyCheck` first, together with the message
    before it. A flagged message never reaches the model and opens the
    grounding view instead.
  - Nothing is stored. The conversation ends with the app.
- `Tests/GuardianChatTests.swift`: 8 tests.
- `Sources/GuardianBriefs/`: a small executable that prints the brief for four
  sample birth dates as JSON.
- `wiring.patch`: the changes to the app's own files.
  - A DEBUG launch switch in `StillburnRoot`, which skips the offer.
  - The `GuardianBriefs` target in `Package.swift`.
  - Four snapshots in `StillburnSnapshots`.
- `lab/`: a harness that plays seven test evenings against a stand-in model
  through an OpenAI-compatible endpoint, plus one transcript.
  - The endpoint is read from `OPENAIROUTER_BASE_URL` and
    `OPENAIROUTER_API_KEY`.
  - A stand-in is far stronger than Apple's ~3B model, so the transcript only
    shows the voice's direction.
- `snapshots/`: the screen as it renders.

## Putting it back to try it

```bash
cp -R prototype/guardian-chat/Sources/Chat ios/StillburnKit/Sources/StillburnKit/
cp -R prototype/guardian-chat/Sources/GuardianBriefs ios/StillburnKit/Sources/
cp prototype/guardian-chat/Tests/GuardianChatTests.swift ios/StillburnKit/Tests/StillburnKitTests/
git apply prototype/guardian-chat/wiring.patch
```

Launch a Debug build with these arguments:

- `-sb.prototype.chat YES` shows the chat screen.
- Add `-sb.prototype.voice scripted` to get canned replies where the model is
  unavailable, such as the simulator on a Mac without Apple Intelligence.

## Open questions

- **The real voice** has not been heard. It needs an iPhone 15 Pro or newer
  with Apple Intelligence on.
- **Phones without the model:**
  - Their owners get only tonight's opening and a line saying why.
  - The choices:
    - leave them with the opening only;
    - fall back to a cloud model, which ends "nothing leaves the phone";
    - give them a written, guided exchange.
