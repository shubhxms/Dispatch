#!/bin/bash
set -eu
cd "$(dirname "$0")"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
dir=$(mktemp -d build/feed.XXXXXX)
cp build/Dispatch-universal.zip "$dir/"
build/sparkle/bin/generate_appcast --account app.sav1tr.dispatch.telegram.updates \
    --download-url-prefix "https://github.com/shubhxms/Dispatch/releases/download/v$version/" "$dir"
cp "$dir/appcast.xml" build/appcast.xml
swift -module-cache-path build/cache Verify.swift
