#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=build/Dispatch.app
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
archive=build/sparkle.tar.xz
if [[ ! -f "$archive" ]]; then
  curl --fail --location --retry 3 https://github.com/sparkle-project/Sparkle/releases/download/2.11.0/Sparkle-2.11.0.tar.xz -o "$archive.tmp"
  mv "$archive.tmp" "$archive"
fi
echo "34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e  $archive" | shasum -a 256 -c -
mkdir -p build/sparkle "$app/Contents/Frameworks"
tar -xf "$archive" -C build/sparkle Sparkle.framework bin LICENSE
ditto build/sparkle/Sparkle.framework "$app/Contents/Frameworks/Sparkle.framework"
cp build/sparkle/LICENSE "$app/Contents/Resources/Sparkle-LICENSE"
swiftc -module-cache-path build/cache Mark.swift Artwork.swift -o build/artwork
build/artwork
cp "Send with Dispatch.shortcut" "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
for arch in arm64 x86_64; do
  swiftc -module-cache-path build/cache -F build/sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks -parse-as-library -Osize -target "$arch-apple-macos14.0" Dispatch.swift Placement.swift Telegram.swift Mark.swift ComposerStyle.swift -o "build/$arch"
done
lipo -create build/arm64 build/x86_64 -output "$app/Contents/MacOS/Dispatch"
./package.sh
