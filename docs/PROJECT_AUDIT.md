# Initial engineering audit

Baseline: commit 026597d, version 0.13.2 (25), main. Historical report verified against sources. Tracked tree initially clean; untracked video/PDF outputs belong to the user and are preserved. No tags or CI workflows observed. Package targets: Newtv1Core, app, browser host, setup helper, screen reader and CoreChecks. macOS minimum 13; screenshot capture requires newer OS as checked in implementation.

## Evidence and priorities

| Severity | Finding / evidence | Resolution or dependency |
|---|---|---|
| High | Release version 0.13.2/build 25 reused across multiple installer commits; Info.plist | Introduce distinct 0.14.0/26 preview; validate metadata, tags, artifact name/checksum |
| High | No valid signing identities (`security find-identity`); current app ad hoc | Prepare runtime/helper signing and notarization script; Developer ID + notary credentials needed |
| High | Speech controller used `delivered` Boolean; cloud callbacks lacked outer-session checks | Extract lifecycle with per-session acceptance, duplicate claim and cancellation tests |
| High | AppModel 1,283 lines; Automation 704 lines | Incremental extraction; lifecycle first; task/undo services pending |
| Medium | No .github/workflows directory | Add credential-free macOS build/regression CI; not yet remotely run |
| Medium | Update center trusts same-channel GitHub digest; no signed feed | Keep manual installation; independent signing/feed evaluation pending |
| Medium | Native commands sometimes report dispatch, not semantic verification | Universal evidence lifecycle pending; do not claim autonomous completion |
| Medium | KeychainStore uses deprecated SecTrustedApplication/SecAccess | Characterize migration before changing credential ACL behavior |
| Medium | Screen/DOM sharing and accounts require real setup | Preserve previews, review and stale-state checks; live validation pending |

## Existing boundaries inspected

Browser manifest 0.4.0: activeTab, scripting, nativeMessaging. Keychain stores provider credentials. Screen preview is explicit and expires; OCR runs in a helper. CommandParser/WorkflowResolver validate typed commands and cycles. Fresh low-risk plans have a deterministic allowlist; shell generation is rejected. Scheduled/resumed reviews remain. Speech endpoint bounded at three minutes, idle capture at twelve seconds; finalization uses bounded fallback. SingleAppSession prevents duplicate app processes. No arbitrary plugin runtime exists.

## Baseline verification

Release CoreChecks: 67 groups, 1,074 assertions, zero failures. Browser DOM and media suites passed. These ran against the pre-change release executables. Fresh-source build and post-change results are recorded in IMPLEMENTATION_STATUS.md. No live microphone, Bluetooth, permission revocation or cross-device performance measurement has passed in this milestone.
