# Board State Companion — Closed Test Bug & Feedback Tracker

- **Current Closed Test Build:** `1.0.0+3`
- **Target Batch Update:** `1.0.0+4` (bundle all tester fixes together before rolling out & applying for Production)
- **Play Console Closed Testing Target:** 12+ opted-in testers active continuously for 14 days

---

## Summary Table

| ID | Status | Priority | Area | Summary | Reported By |
| --- | --- | --- | --- | --- | --- |
| `BUG-001` | Open | High | Command Input / Soft Keyboard | Typed token command text box does not follow / lift above the soft keyboard when expanded | Founder (internal) |
| `UX-001` | Implemented (for `1.0.0+4`) | High | Voice Recognition & Speed (Tier 1) | Fix `"511 Goblin"` digit-collapse misparses, score STT alternates, add contextual vocabulary hints, pre-warm STT, shorten pause delay, and add Hold-to-Talk | Founder (internal) |

---

## Detailed Reports

### `BUG-001` — Typed token command text box does not follow the soft keyboard when expanded
- **Status:** Open
- **Priority:** High
- **Reported:** 2026-12-03 (build `1.0.0+3`)
- **Area:** Bottom command bar / Typed command input
  - `lib/presentation/widgets/voice_command_bar.dart` (`_VoiceCommandBarState`)
  - `lib/presentation/board_screen.dart` (`Scaffold`)
  - `android/app/src/main/AndroidManifest.xml`
- **Description:**
  When opening the keyboard toggle in the bottom command bar to type a token command, the text input bar does not move up cleanly with / follow the expanding soft keyboard.
- **Technical Pointers for `1.0.0+4` Batch Fix:**
  1. **Bottom padding / IME insets (`lib/presentation/widgets/voice_command_bar.dart`, lines 76–81):** Container padding currently uses `12 + MediaQuery.paddingOf(context).bottom` without factoring in `MediaQuery.viewInsetsOf(context).bottom` (if ancestor Scaffold/edge-to-edge insets don't push the bar above the IME cleanly).
  2. **Auto-focus when toggled (`lib/presentation/widgets/voice_command_bar.dart`, lines 172–203):** `TextField` (`voice-phrase-input`) does not currently request focus/open cleanly via a `FocusNode` / `autofocus: true` when `_showTextEntry` toggles `true`.
  3. **Keyboard resize behavior (`lib/presentation/board_screen.dart` & `android/app/src/main/AndroidManifest.xml` line 31):** `MainActivity` sets `android:windowSoftInputMode="adjustResize"`. Verify how `Scaffold` + `SafeArea` + Android edge-to-edge IME insets interact on physical Android devices (and make sure shrinking vertical space during keyboard display doesn't trigger card/header overflows).

### `UX-001` — Voice Recognition & Speed Improvements (Tier 1, penned for `1.0.0+4`)
- **Status:** Implemented in working tree (ready for testing; queued for `1.0.0+4` release build)
- **Priority:** High
- **Reported:** 2026-12-04 (build `1.0.0+3`)
- **Area:** Voice parser, STT pipeline & bottom mic control
  - `lib/application/voice_command_parser.dart`
  - `lib/services/voice/speech_service.dart`
  - `lib/presentation/board_screen.dart`
  - `lib/presentation/widgets/voice_command_bar.dart`
- **Changes Implemented:**
  1. **Bulletproof Number + P/T Extraction:** Stripped conversational filler prefixes/fillers (`"can you"`, `"make me"`, `"me"`, `"us"`, `"some"`) and compact multipliers (`"5x"`, `"5×"`), and handled collapsed/split digit patterns including `"make 5 1/1 goblins"`, `"make 511 goblins"`, `"make a 511 goblin"`, `"make 51/1 goblins"`, `"make 51 1 goblins"`, `"make 5 11 goblins"`, and leading-digit safety stripping on known MTG presets so Goblins never become `"511 Goblin"`.
  2. **MTG Alternate Scoring:** `VoiceController` now evaluates and scores all speech recognizer `alternates`, strongly favoring known MTG token presets with zero digits in the token name over digit-contaminated candidates.
  3. **Android 13+ Contextual Vocabulary Biasing:** Passed curated `kMtgVoiceContextualPhrases` plus user custom voice alias targets into `SpeechListenOptions(contextualPhrases: ...)` on supported devices.
  4. **Faster Recognition & Execution:** Added silent `warmUp()` on `BoardScreen` startup when mic permission is already granted, lowered `pauseFor` to `1300ms` (with `finalTimeout: 600ms`), added `850ms` smart partial-result auto-commit for high-confidence MTG commands, and added **Hold-to-Talk** (`startHoldToTalk` / `finishHoldToTalk`, showing `Release to Apply`) on the `Voice` button alongside tap-to-toggle.

---

## Future Backlog (v1.2+)

### `TIER-2` — Custom Offline Speech Engine (Optional Later Upgrade)
- **Target:** v1.2+ (evaluate only after Tier 1 is field-tested during closed testing)
- **Idea:** Evaluate embedding an offline streaming ASR engine (such as **Sherpa-ONNX** with hotword biasing or **Vosk** grammar constraints) so MTG token nouns and `P/T` ratios receive direct acoustic decoder biasing without relying on platform cloud/OS STT weights.
- **Tradeoff:** Adds ~30–60 MB app/model footprint and native Android packaging maintenance, deferred until Tier 1 real-world metrics justify it.

---

## Template for New Tester Feedback

Copy this block for each new bug or UX suggestion from closed testers:

```markdown
### `BUG-00X` / `UX-00X` — Short Title
- **Status:** Open
- **Priority:** High / Medium / Low
- **Reported:** YYYY-MM-DD by <Tester / Device Model & Android Version>
- **Area:** <Screen / Feature>
- **Steps to Reproduce / Notes:**
  1. ...
  2. ...
- **Expected Behavior:**
  ...
```

---

## Play Console Production Questionnaire Notes

> Fill this out as testers report issues and fixes are shipped in `1.0.0+4`—Google asks for this summary when unlocking Production access after day 14.

- **How testers were recruited & engaged:** (e.g., friends / LGS playgroup / personal Android devices on the closed test track)
- **Key feedback collected during the 14-day test:**
  - `BUG-001`: Typed command text box visibility/positioning when the Android soft keyboard expands.
  - `UX-001`: Voice recognition speed and digit-collapse mishearings (e.g., `"5 1/1 goblins"` -> `"511 Goblin"`).
  - *(Add tester feedback items here)*
- **Changes implemented before Production (`1.0.0+4`):**
  - `UX-001` (pending `1.0.0+4` bundle): Tier 1 voice accuracy (`"511 Goblin"`/alternate scoring/contextual hints) and latency improvements (pre-warm, shorter pause, partial auto-commit, hold-to-talk).
  - *(Summarize remaining fixes shipped in `1.0.0+4` once verified)*
