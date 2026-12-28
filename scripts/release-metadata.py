#!/usr/bin/env python3
"""Validate metadata, optionally emit an honest local release manifest. No upload."""
import argparse, hashlib, json, plistlib, re, subprocess
from pathlib import Path

def require(condition, message):
    # Distribution checks must also run with PYTHONOPTIMIZE/-O enabled.
    if not condition:
        raise SystemExit(message)

root = Path(__file__).resolve().parent.parent
p = argparse.ArgumentParser()
p.add_argument('--artifact', type=Path)
p.add_argument('--tag')
p.add_argument('--prepare-bundle', action='store_true')
p.add_argument('--channel', choices=['developer-preview','stable','prerelease'], default='developer-preview')
a = p.parse_args()
info = plistlib.loads((root / 'Resources/Info.plist').read_bytes())
version, build = info['CFBundleShortVersionString'], info['CFBundleVersion']
require(re.fullmatch(r'\d+\.\d+\.\d+', version), 'Version must be major.minor.patch')
require(re.fullmatch(r'[1-9]\d*', build), 'Build must be a positive integer')
require(info['CFBundleIdentifier'] == 'dev.newtv1.mac', 'Unexpected bundle identifier')
if a.tag: require(a.tag == 'v' + version, 'Release tag does not match Info.plist')
app = root / 'dist/Newtv1.app'
resources = app / 'Contents/Resources'
if a.prepare_bundle or a.artifact:
    if a.artifact:
        packaged = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
        for key in ['CFBundleShortVersionString', 'CFBundleVersion', 'CFBundleIdentifier']:
            require(packaged[key] == info[key], 'Packaged metadata mismatch: ' + key)
    entitlements = plistlib.loads((root / 'Resources/Newtv1.entitlements').read_bytes())
    require(entitlements == {'com.apple.security.device.audio-input': True,
                             'com.apple.security.automation.apple-events': True}, 'Review unexpected entitlements')
    key = root / 'Resources/UpdateKey.pub'
    public = resources / 'UpdateKey.pub'
    if key.exists():
        require(key.stat().st_size == 32, 'Expected a raw Ed25519 public key')
        if a.prepare_bundle: public.write_bytes(key.read_bytes())
        require(public.read_bytes() == key.read_bytes(), 'Publisher key mismatch')
    elif a.prepare_bundle:
        public.unlink(missing_ok=True)
    else:
        require(not public.exists(), 'Unexpected publisher key')
    helpers = {}
    for name in ('Newtv1BrowserHost', 'Newtv1ScreenReader'):
        path = app / 'Contents/MacOS' / name
        helpers[name] = dict(version=version, build=int(build), sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    index = resources / 'HelperVersions.json'
    if a.prepare_bundle: index.write_text(json.dumps(helpers, sort_keys=True, indent=2) + '\n')
    require(json.loads(index.read_text()) == helpers, 'Stale helper metadata')
if a.artifact:
    artifact = a.artifact.resolve()
    app = root / 'dist/Newtv1.app'
    subprocess.run(['codesign', '--verify', '--deep', '--strict', str(app)], check=True)
    actual = subprocess.check_output(['codesign', '-d', '--entitlements', ':-', str(app)], stderr=subprocess.PIPE)
    require(plistlib.loads(actual) == entitlements, 'Signed entitlements mismatch')
    binary = app / 'Contents/MacOS/Newtv1'
    architectures = subprocess.check_output(['lipo', '-archs', str(binary)], text=True).strip()
    expected_arch = 'universal' if set(architectures.split()) == {'arm64', 'x86_64'} else architectures
    require(artifact.name == f'Newtv1-{version}-{expected_arch}.dmg', 'Artifact filename mismatch')
    digest = hashlib.sha256(artifact.read_bytes()).hexdigest()
    require(artifact.with_suffix('.dmg.sha256').read_text().split()[0] == digest, 'Checksum mismatch')
    signature = subprocess.run(['codesign', '-dv', str(app)], capture_output=True, text=True, check=True).stderr
    manifest = dict(schemaVersion=1, version=version, build=int(build), commit=subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(), workingTreeDirty=bool(subprocess.check_output(['git','status','--porcelain','--untracked-files=normal','--','Sources','Resources','scripts','Package.swift','browser-extension','Tests','CHANGELOG.md'],cwd=root,text=True).strip()), architectures=architectures.split(), artifact=artifact.name, bytes=artifact.stat().st_size, sha256=digest, signing='ad-hoc' if 'Signature=adhoc' in signature else 'signed-not-independently-assessed', notarization='not-verified', channel=a.channel, helpers=helpers)
    if a.channel != 'developer-preview':
        require(a.tag and not manifest['workingTreeDirty'] and public.exists(), 'Tagged clean sources and publisher key required')
        require('Authority=Developer ID Application:' in subprocess.run(['codesign','-dvvv',str(app)], capture_output=True,text=True,check=True).stderr, 'Developer ID required')
        subprocess.run(['xcrun','stapler','validate',str(artifact)], check=True)
        manifest['notarization'] = 'staple-validated'
    output = artifact.with_suffix('.manifest.json')
    output.write_text(json.dumps(manifest,indent=2)+'\n')
    notes = (root / 'CHANGELOG.md').read_text().split('## ')[1]
    require(notes.startswith(version + ' (' + build + ')'), 'Missing changelog for build')
    artifact.with_suffix('.notes.md').write_text('## ' + notes)
    print(output)
print(f'Metadata valid: {version} ({build})')
