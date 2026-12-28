#!/bin/bash
# Explicitly invoked only; no credentials on the command line or in artifacts.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$#" != 2 ]]; then
    echo "Usage: bash scripts/notarize-dmg.sh dist/INSTALLER.dmg KEYCHAIN_PROFILE" >&2
    exit 1
fi
artifact="$1"
profile="$2"
test -f "$artifact"
codesign --verify --deep --strict dist/Newtv1.app
signature="$(codesign -dv --verbose=4 dist/Newtv1.app 2>&1)"
if ! printf '%s\n' "$signature" | grep -q '^Authority=Developer ID Application:'; then
    echo "A Developer ID Application signature is required. Ad hoc builds cannot be notarized." >&2
    exit 1
fi
for binary in dist/Newtv1.app/Contents/MacOS/Newtv1 dist/Newtv1.app/Contents/MacOS/Newtv1BrowserHost dist/Newtv1.app/Contents/MacOS/Newtv1ScreenReader; do
    codesign -dv --verbose=4 "$binary" 2>&1 | grep -q 'flags=.*runtime' || { echo "Hardened runtime missing: $binary" >&2; exit 1; }
done
python3 scripts/release-metadata.py --artifact "$artifact"
codesign --verify --strict "$artifact"
mountpoint="$(mktemp -d)"
trap 'rmdir "$mountpoint"' EXIT
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mountpoint" "$artifact"
trap 'hdiutil detach "$mountpoint" -quiet && rmdir "$mountpoint"' EXIT
diff -qr dist/Newtv1.app "$mountpoint/Newtv1.app"
hdiutil detach "$mountpoint" -quiet
trap 'rmdir "$mountpoint"' EXIT
xcrun notarytool submit "$artifact" --keychain-profile "$profile" --wait
xcrun stapler staple "$artifact"
xcrun stapler validate "$artifact"
spctl --assess --type open --context context:primary-signature --verbose=2 "$artifact"
artifact_dir="$(dirname "$artifact")"
artifact_name="$(basename "$artifact")"
(cd "$artifact_dir" && shasum -a 256 "$artifact_name" > "$artifact_name.sha256")
python3 scripts/release-metadata.py --artifact "$artifact"
echo "Notarization and stapling passed. Manifest deliberately remains not-verified until independently assessed."
