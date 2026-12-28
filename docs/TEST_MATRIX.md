# Test matrix

| Layer | Scenario | Evidence/status |
|---|---|---|
| Baseline | Core contracts | 67 groups / 1,074 assertions passed before changes |
| Unit | Session replaced, cancelled, duplicate final, empty text, continuous re-arm | New VoiceRequestLifecycle regression group |
| Regression | Command/workflow/model/browser/speech endpoint contracts | Full runner required after changes; status file records result |
| Browser | DOM stale state, privacy, mutation replay, media expiry | Existing Node suites required |
| Build | All Swift package targets | Release script required |
| Metadata | Semver, build, tag match, bundle identity, stale packaged metadata | Nine isolated Python tests passed, also exercising Python optimization mode |
| Artifact | Architecture, checksum, mounted bundle/layout | Validator and DMG script; final local results in status file |
| Distribution | Developer ID/runtime, notary, staple, Gatekeeper | Blocked: no signing identity; script refusal test possible |
| CI | Fresh macOS runner | Workflow added; remote run not yet performed |
| Manual | PTT release, pauses, dictation, continuous callbacks | Pending live validation |
| Hardware | Built-in/USB/Bluetooth, disconnect, sleep/wake, noise/accents | Pending, not inferred from endpoint unit tests |
| UI | Black notch, keyboard, multiple displays/fullscreen | Existing historical checks only; new milestone not manually verified |
| Performance | Idle CPU/RSS, startup, latency, success/crash rates | Not measured; no target achievement claimed |

Additional automated coverage includes cancellation during authorization, capture and transcription, input changes, native and cloud permission differences, newer versions, invalid signatures, changed content, rollback, wrong channel and wrong architecture. Release fixtures reject modified helpers, extra entitlements and malformed publisher keys. See VOICE_ACCEPTANCE.md for manual steps. A test of the state machine does not exercise a physical microphone or the OS notification delivery path.
