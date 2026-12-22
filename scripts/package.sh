#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/privacy.py
bash Mac/build.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/image"
ditto --norsrc --noextattr --noacl "dist/VerseDeck Community.app" "$tmp/image/VerseDeck Community.app"
ln -s /Applications "$tmp/image/Applications"
codesign --verify --strict "$tmp/image/VerseDeck Community.app"
python3 scripts/privacy.py --app
hdiutil create -quiet -ov -volname "VerseDeck Community" -fs HFS+ -format UDZO -noanyowners -nospotlight \
  -srcfolder "$tmp/image" "dist/VerseDeck-1.0.0-arm64.dmg"
hdiutil verify -quiet "dist/VerseDeck-1.0.0-arm64.dmg"
python3 scripts/privacy.py --archive
(cd dist && shasum -a 256 VerseDeck-1.0.0-{arm64.dmg,source.zip} > SHA256SUMS)
