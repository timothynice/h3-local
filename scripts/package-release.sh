#!/bin/bash
# Package the committed, signed app for the established website download route.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="release/Stud0Gen.app"
test -x "$APP/Contents/MacOS/Stud0Gen"
# Source archives come from HEAD, so refuse to ship bytes from a different tree.
if [[ -n "$(git status --porcelain --untracked-files=all)" ]]; then
  echo 'Commit all tracked and untracked source changes before packaging a release.' >&2
  exit 1
fi
revision="$(git rev-parse HEAD)"
app_revision="$(/usr/libexec/PlistBuddy -c 'Print :Stud0GenSourceRevision' "$APP/Contents/Info.plist")"
if [[ "$app_revision" != "$revision" ]]; then
  echo 'The app was built from a different source revision. Rebuild the committed tree before packaging.' >&2
  exit 1
fi
notarize() {
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json
  else
    : "${NOTARY_KEY_PATH:?Set an existing notary profile or API key path}"
    : "${NOTARY_KEY_ID:?Set key ID}"
    : "${NOTARY_ISSUER:?Set issuer ID}"
    xcrun notarytool submit "$1" --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER" --wait --output-format json
  fi
}
codesign --verify --deep --strict "$APP"
ditto -c -k --keepParent "$APP" release/Stud0Gen-notary.zip
notarize release/Stud0Gen-notary.zip > release/Stud0Gen-app-notary.json
python3 - <<'PY'
import json
assert json.load(open('release/Stud0Gen-app-notary.json'))['status']=='Accepted'
PY
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
mkdir -p release/Stud0Gen-DMG
# The staging folder is owned by this packaging script; no user data lives here.
rm -rf release/Stud0Gen-DMG/Stud0Gen.app
cp -R "$APP" release/Stud0Gen-DMG/
ln -sfn /Applications release/Stud0Gen-DMG/Applications
hdiutil create -volname Stud0Gen -srcfolder release/Stud0Gen-DMG -ov -format UDZO release/Stud0Gen.dmg
codesign --force --timestamp --sign 'Developer ID Application: Timothy Nice (B7VLZJMQAL)' release/Stud0Gen.dmg
notarize release/Stud0Gen.dmg > release/Stud0Gen-dmg-notary.json
python3 - <<'PY'
import json
assert json.load(open('release/Stud0Gen-dmg-notary.json'))['status']=='Accepted'
PY
xcrun stapler staple release/Stud0Gen.dmg
xcrun stapler validate release/Stud0Gen.dmg
spctl --assess --type open --context context:primary-signature --verbose=2 release/Stud0Gen.dmg
# Build a source archive from the exact committed tree plus unmodified FFmpeg source.
git archive --format=zip --prefix=Stud0Gen-Source/ HEAD -o release/Stud0Gen-Sources.zip
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile
source=Path('vendor/ffmpeg-8.0.1.tar.xz')
assert source.is_file(), 'Exact corresponding FFmpeg source is required'
with ZipFile('release/Stud0Gen-Sources.zip','a') as z:
 z.write(source,'Stud0Gen-Source/vendor/ffmpeg-8.0.1.tar.xz')
PY
mkdir -p website/public/downloads
cp release/Stud0Gen.dmg release/Stud0Gen-Sources.zip website/public/downloads/
(cd website/public/downloads && shasum -a 256 Stud0Gen.dmg Stud0Gen-Sources.zip > SHA256SUMS.txt)
