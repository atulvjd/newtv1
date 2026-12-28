# Implementation status

Phase 1 remains in acceptance testing. The current preview is 0.14.2 (28) on base 026597d with uncommitted changes. Prior preview results are retained below.

| Area | State | Evidence and remaining checks |
|---|---|---|
| Voice | Implemented, partially verified | Core tests cover interruptions, stale sessions, duplicate delivery and bounds. Physical device and wake checks are pending. |
| Diagnostics | Implemented | In-memory outcomes and durations, latest 12 only. Live review pending. |
| Permissions | Implemented, manual review pending | PermissionHealth covers voice, control, screen, camera, Calendar, notifications, Finder, browser and scoped file outcomes. System prompts still depend on app identity. |
| Architecture | Incremental extraction | ApplicationServices.swift separates task creation, command dispatch, workflow teaching, undo, credentials and restart state. AppModel still coordinates side effects. |
| Updates | Locally tested, distribution blocked | CryptoKit fixtures cover signatures, version ordering, rollback, channel, architecture and payload integrity. No production key, live signed channel or unattended installation. |
| Interface | Implemented, live checks pending | Tasks search and empty state, voice diagnostics, permission loading and settings controls. Hardware-black notch unchanged. |
| Packaging | Local preview | Signed helper inventory, entitlement checks, generated notes and manifest. Nine release tests passed. |
| Publishing | Blocked | No valid signing identities. No upload, notarization, tag, push or commit. |

A temporary Swift harness compiled the extracted service declarations against the release core. It passed workflow identity preservation, duplicate and cycle rejection, task history bounds, cancellation of unfinished jobs on restart and reverse undo consumed once. This check used synthetic data. It does not prove an in-place user settings upgrade. The update signer passed type checking. No remote CI or runtime performance results are available.

See [manual test matrix](VOICE_ACCEPTANCE.md) and [distribution setup](DISTRIBUTION.md). Next verify voice behavior and upgrades on a test Mac, then verify Developer ID distribution and a signed release against an older trusted build. Phases 2–8 remain gated.

## Local evidence for 0.14.2

- bash scripts/build-app.sh release passed with 70 groups, 1,119 assertions and zero failures. Both Node browser suites passed. No automated group was intentionally skipped.
- python3 -m unittest discover -s Tests/Release passed all nine tests. Shell syntax and git diff --check passed.
- bash scripts/build-dmg.sh --skip-build passed image verification, read-only mount, signed app comparison, helper inventory, entitlement and 720×440 Finder layout checks.
- dist/Newtv1-0.14.2-arm64.dmg contains 5,664,359 bytes. Independent shasum -a 256 matched eb935a2e8b5699b70d723fc789135a5b33a8876863a83c0681c2ebb3a416e65a.
- dist/Newtv1.app is ad hoc signed. Both helper inventory entries carry build 28. The adjacent manifest, notes and checksum were generated from the working tree. Base commit 026597d7140e74f841e2f51e9f667c27f7af59fd does not include these changes.
- The original baseline passed 67 groups and 1,074 assertions. The first preview passed 68 groups and 1,092 assertions. Earlier local previews 0.14.0 and 0.14.1 have been superseded.
- Command Line Tools linker path warnings remain. No live microphone, visual acceptance, application launch, user settings migration or production signing pass is claimed.
