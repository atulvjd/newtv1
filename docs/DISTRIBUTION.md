# Distribution and updates

For a local preview use NEWTV1_SIGN_IDENTITY=- bash scripts/build-app.sh release, then bash scripts/build-dmg.sh --skip-build. Record macOS, Swift, Python and Node versions on a clean checkout. The DMG tools use scripts/dmg-requirements.txt. Timestamps and signatures can differ across builds.

## Publisher setup

1. Provision a Developer ID Application identity with private key in Keychain, a notarytool Keychain profile and a separately controlled Ed25519 seed. Place only the 32-byte raw public key in Resources/UpdateKey.pub before building. Distribute this initial trusted app directly. Without this key the app only reads release listings.
2. Increment both version and build and add a matching CHANGELOG.md entry. Set NEWTV1_SIGN_IDENTITY to the identity fingerprint for both scripts. Build from clean sources. Signed resources include HelperVersions.json with each nested executable hash.
3. With upload authorization run bash scripts/notarize-dmg.sh dist/INSTALLER.dmg PROFILE. Check the staple, Gatekeeper result and checksum. This uploads to Apple.
4. Run python3 scripts/release-metadata.py --artifact dist/INSTALLER.dmg --tag vVERSION --channel stable or use prerelease. Verify the Git tag references the intended commit. Feed the raw seed via protected standard input to swift scripts/sign-update.swift dist/NAME.manifest.json. Verify independently. Publish the unchanged DMG, manifest, adjacent .manifest.json.sig, checksum and notes together only when authorized.
5. Test both channels on a previous trusted installation. Check mismatched key, wrong architecture, modified image, older build and cancelled downloads. The verifier currently accepts single-architecture images only.

## Framework decision

[Sparkle setup](https://sparkle-project.org/documentation/) and [publishing](https://sparkle-project.org/documentation/publishing/) describe embedded update components, signed enclosures and appcast generation. Sparkle is a candidate for unattended replacement when nested signing, helper installation and a hosted appcast can be tested. The preview preserves the existing SwiftPM packaging and drag-install DMG. CryptoKit verifies detached Ed25519 signatures over GitHub manifest bytes, including the installer digest. Installation requires Finder. Release listings and notes remain informational. No live signed feed or key rotation has been verified.
