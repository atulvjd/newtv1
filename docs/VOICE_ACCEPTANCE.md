# Voice acceptance for 0.14.2

All live rows are pending. Use Start voice check for capture-only tests and a harmless local command for dispatch checks. Record OS build, input type, mode, expected and observed counts, and elapsed times. Exclude recordings, transcripts and credentials from shared evidence.

| Scenario | Expected result |
|---|---|
| Hold Option-Space, pause mid-sentence, resume, release | No early dispatch. Exactly one request on release. |
| Tap Start, speak and pause for the configured interval | One capture. A silent start ends without dispatch. |
| Continuous mode, two distinct wake requests | Two captures without repeats. |
| Correct a transcript, then cancel | No action until explicit submission. |
| Dictate into a disposable document | Text inserted once without command execution. |
| Disconnect USB or switch Bluetooth input during speech | No dispatch. Start again with the selected input. |
| Sleep while listening, authorizing or transcribing | No automatic restart or late submission after wake. |
| Revoke microphone or native speech permission | Capture stops or process exits. Restore in Settings and retry manually. |
| Provider unavailable | Local commands still work. Failed cloud requests give guidance without replay. |
| Repeat with noise, different accents, and configured cloud transcription | Compare endpoint behavior and note false starts. |
| Inspect recent diagnostics, clear, relaunch | Only mode, outcome and duration in that log. Cleared entries stay absent. |

The app retains a separate last transcript for correction. Review the Tasks page and permission panes with keyboard navigation and VoiceOver. Verify hardware-black hover on both internal and external displays.
