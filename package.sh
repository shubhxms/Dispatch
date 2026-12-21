#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=build/Dispatch.app
framework="$app/Contents/Frameworks/Sparkle.framework"
if [[ -n "${IDENTITY:-}" && "$IDENTITY" != "-" ]]; then
    for child in "$framework"/Versions/B/XPCServices/*.xpc "$framework"/Versions/B/Updater.app "$framework"/Versions/B/Autoupdate "$framework" "$app"; do
        codesign --force --timestamp --options runtime --preserve-metadata=entitlements --sign "$IDENTITY" "$child"
    done
else
    # Ad hoc builds have no Team ID, so hardened library validation
    # cannot load the separately signed Sparkle framework.
    codesign --force --sign - "$app"
fi
codesign --verify --deep --strict "$app"
ditto -c -k --norsrc --keepParent "$app" build/Dispatch-universal.zip
