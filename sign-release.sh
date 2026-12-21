#!/bin/bash
set -eu
cd "$(dirname "$0")"
account=app.sav1tr.dispatch.telegram.updates
archive=build/Dispatch-universal.zip
plist=build/Dispatch.app/Contents/Info.plist
version=$(plutil -extract CFBundleShortVersionString raw "$plist")
number=$(plutil -extract CFBundleVersion raw "$plist")
tool=build/sparkle/bin/sign_update
signature=$("$tool" --account "$account" -p "$archive")

length=$(stat -f %z "$archive")
cat > build/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel>
<title>Dispatch</title>
<sparkle:bundleIdentifier>app.sav1tr.dispatch.telegram</sparkle:bundleIdentifier>
<item>
<title>Dispatch $version</title>
<sparkle:version>$number</sparkle:version>
<sparkle:shortVersionString>$version</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
<enclosure url="https://github.com/shubhxms/Dispatch/releases/download/v$version/Dispatch-universal.zip" sparkle:edSignature="$signature" length="$length" type="application/octet-stream"/>
</item>
</channel>
</rss>
XML
"$tool" --account "$account" build/appcast.xml
swift -module-cache-path build/cache Verify.swift
