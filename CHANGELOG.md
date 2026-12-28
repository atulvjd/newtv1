# Changelog

## 0.14.2 (28) - unreleased foundation preview

- Share one-time screen and Mac control prompts across entry points.
- Avoid repeat Calendar requests after denial and show the last folder access outcome.
- Reset held-key state on voice failure and show the configured pause in Voice check.
- Includes the voice, task and update changes from the 0.14.1 local preview.

## 0.14.1 (27) - unreleased foundation preview

- Cancel interrupted voice requests and report recent outcomes locally.
- Extend permission checks to Finder automation, browser sessions and folder guidance.
- Add stable and preview update checks with publisher signature enforcement.
- Separate task, undo, workflow, history and provider services.
- Improve task search, diagnostics and settings accessibility.
- Bind helper metadata and entitlements to the packaged build.

## 0.14.0 (26) - unreleased foundation preview

- Extract voice request lifecycle and bind cloud callbacks to the active recording session.
- Preserve terminal no-speech feedback when recording stops and session callbacks are invalidated.
- Test duplicate submission, cancellation, replacement sessions and continuous re-arm.
- Add release metadata/tag/checksum validation and developer-preview artifact manifests.
- Add six isolated release-metadata tests, including stale package and optimized-Python rejection paths.
- Prepare hardened-runtime nested signing and an explicitly invoked notarization gate.
- Add credential-free macOS CI and persistent engineering audit/status documentation.

Phase 1 remains in progress. Not notarized; live hardware validation pending. Nothing in this entry authorizes publication.
