#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app="$PWD/dist/VerseDeck Community.app"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
out="$tmp/VerseDeck.app/Contents"
mkdir -p "$out/MacOS" "$out/Resources" "$PWD/dist"
swiftc -target arm64-apple-macos14.0 -file-prefix-map "$PWD"=. -parse-as-library Mac/*.swift -o "$out/MacOS/VerseDeck"
cat > "$out/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>VerseDeck</string>
<key>CFBundleIdentifier</key><string>studio.versedeck.community</string>
<key>CFBundleName</key><string>VerseDeck</string>
<key>CFBundleIconFile</key><string>VerseDeck.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>17</string>
<key>NSMicrophoneUsageDescription</key><string>录制本人的参考音色，仅用于本机说唱换声。</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
mkdir "$out/Resources/Engine"
cp -X engine/{ace.py,align.py,deck.py,fetch_models.py,produce.py,setup.sh,build_ace.sh,story.txt,seed.patch,venv.lock,voice.lock} Mac/Artists.json "$out/Resources/Engine/"
cp -X engine/LICENSE-GPL-3.0 "$out/Resources/Engine/"
cp -X LICENSE NOTICE.md Mac/English.json "$out/Resources/"
plutil -insert LSMinimumSystemVersion -string 14.0 "$out/Info.plist"
swift scripts/Icon.swift "$tmp/Icon.png"
icons="$tmp/VerseDeck.iconset"
mkdir "$icons"
for n in 16 32 128 256 512; do
 sips -z "$n" "$n" "$tmp/Icon.png" --out "$icons/icon_${n}x$n.png" >/dev/null
 sips -z "$((n*2))" "$((n*2))" "$tmp/Icon.png" --out "$icons/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$out/Resources/VerseDeck.icns"
codesign -fs - "$tmp/VerseDeck.app"
if [[ -e "$app" ]]; then mv "$app" "$tmp/previous.app"; fi
mv "$tmp/VerseDeck.app" "$app"
codesign --verify --strict "$app"
