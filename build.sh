#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=build/Dispatch.app
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
swiftc -module-cache-path build/cache Mark.swift Artwork.swift -o build/artwork
build/artwork
cp "Send with Dispatch.shortcut" "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
for arch in arm64 x86_64; do
  swiftc -module-cache-path build/cache -parse-as-library -Osize -target "$arch-apple-macos14.0" Dispatch.swift Placement.swift Telegram.swift Mark.swift ComposerStyle.swift -o "build/$arch"
done
lipo -create build/arm64 build/x86_64 -output "$app/Contents/MacOS/Dispatch"
codesign --force --options runtime --sign "${IDENTITY:--}" "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --keepParent "$app" build/Dispatch-universal.zip
