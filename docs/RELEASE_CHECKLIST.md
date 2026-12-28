# Release checklist

- [ ] Phase 1 complete; this foundation preview is not production-ready.
- [ ] Clean-source release build and all regression suites pass.
- [ ] Hardware/manual acceptance matrix completed or preview blockers disclosed.
- [ ] CHANGELOG and implementation evidence match actual behavior.
- [ ] Version/build unique and packaged metadata matches source.
- [ ] Run `python3 scripts/release-metadata.py --tag vVERSION` before creating a tag.
- [ ] DMG signature, mount/layout and checksum verified; generated manifest reviewed.
- [ ] Developer ID identity installed and selected with NEWTV1_SIGN_IDENTITY.
- [ ] Both nested helpers and app use hardened runtime/timestamps.
- [ ] Store notary credentials in a Keychain profile outside repository.
- [ ] Explicitly invoke `bash scripts/notarize-dmg.sh dist/INSTALLER.dmg PROFILE`.
- [ ] Staple and Gatekeeper checks pass; independently record notarization evidence.
- [ ] Signed channel verified end to end with a trusted previous installation. See DISTRIBUTION.md.
- [ ] Obtain authorization before committing, pushing, tagging or publishing this milestone.

Developer build: `bash scripts/build-app.sh release`; installer: `bash scripts/build-dmg.sh --skip-build`. Manifest includes commit and dirty-tree status; it is metadata, not a reproducibility guarantee or signing attestation. Notary submission uploads an artifact to Apple and is never invoked by ordinary CI/build.
