# Dispatch for Telegram

A native macOS menu bar composer for one broadcast channel. Open it with **Option + Command + D** when the Dock shortcut is disabled, or **Control + Option + Command + D** otherwise, write a post, then press **Command + Return** to publish. Return inserts a newline. Click the D to reopen a draft.

![Dispatch composer with a sample channel](docs/composer.png)

## Install

Requires macOS 14 or later on Apple silicon or Intel. Download [Dispatch-universal.zip](https://github.com/shubhxms/Dispatch/releases/latest/download/Dispatch-universal.zip), unzip it, drag Dispatch to Applications and open it. Look in the menu bar for the D with a right arrow.

Local builds use an ad hoc signature. macOS may block downloaded copies. If you trust the source, build locally using the steps below. The build script fetches a checksum-pinned copy of [Sparkle](https://sparkle-project.org/).

## Appearance and updates

In **Settings → General**, choose **System** to use your macOS accent and native control colors, or **Ember** for warm orange highlights. Both support **System**, **Light** and **Dark** appearance independently.

Users on 1.2.1 or earlier need to replace the app manually once. Save your draft and quit before replacing it. From 1.3 onward, use **Check for Updates** or enable optional daily checks. Sparkle checks the public GitHub release feed, verifies the signed feed and download, and asks before installing. Updates restart Dispatch. Save any draft first. The updater does not receive Telegram credentials or drafts.

## Connect once

1. Open [@BotFather](https://t.me/BotFather) in Telegram, send `/newbot` and follow the prompts. Keep the token private.
2. In your channel's administrator settings, add the bot and enable **Post Messages**. Turn off unnecessary permissions.
3. Paste the token into Dispatch. Enter the public @username or a private channel's numeric ID. For a private post link like `https://t.me/c/1234567890/42`, the ID is `-1001234567890`. An invitation link won't work.
4. Click **Verify and connect**. Dispatch checks the bot, channel type and posting permission. Check the displayed channel name before sending.

Use the gear to replace or disconnect a bot. Click the shortcut and press a letter or number with at least two modifiers. Escape cancels recording. The shortcut works while Dispatch is running.

The global shortcut opens the composer on the screen under the pointer, including over full-screen apps. Clicking the menu bar icon opens it beneath the icon. Press Escape to dismiss it.

## Spotlight

Open **Settings → General** and click **Add to Spotlight via Shortcuts**, then approve **Add Shortcut** in Shortcuts. Press Command + Space, search for **Send with Dispatch**, and press Return. The action opens Dispatch with your draft intact. Write your post and press Command + Return to publish. No token or message passes through Shortcuts. Opening Dispatch itself through Spotlight also opens the composer.

The bundled shortcut opens only the dispatchcomposer://compose URL. To regenerate it, run `plutil -convert binary1 -o build/unsigned.shortcut Spotlight.plist` then `shortcuts sign --mode anyone --input build/unsigned.shortcut --output "Send with Dispatch.shortcut"`.

## Posting

Paste links directly into the text. Choose a photo or use the clipboard button to paste an image. Dispatch sends one still JPEG, resized to at most 2560 pixels on its longest edge. The counter switches from 4096 for text to 1024 for a photo caption. Sending publishes immediately. If the network drops, check the channel before retrying.

The token and channel are stored together in macOS Keychain. Drafts stay in memory until sent or quit. Disconnect removes the saved connection. Revoke exposed tokens in BotFather. Dispatch talks directly to the [Telegram Bot API](https://core.telegram.org/bots/api) and has no analytics or Telegram polling. This is an independent client.

## Build and release

With recent Xcode Command Line Tools installed, run `./build.sh` from the project directory. Open `build/Dispatch.app`. The universal release archive is `build/Dispatch-universal.zip`. Ad hoc builds do not enable hardened runtime library validation because they have no Team ID. For Developer ID builds, set IDENTITY to your signing identity and notarize and staple the app before creating the final ZIP.

### Maintainer release checklist

1. Increment both version fields in Info.plist and run `./build.sh`. Keep the existing bundle ID, feed URL and update public key.
2. Run `./sign-release.sh` on the final archive. Sparkle signs the archive and feed together and may prompt for Keychain access. `Verify.swift` checks both signatures using only the embedded public key. Back up the signing key securely outside the repository. Losing it breaks the update chain.
3. Publish **both** `build/Dispatch-universal.zip` and `build/appcast.xml` on the same latest stable GitHub release, tagged with v followed by the short version. Re-sign after any change to either file.

Forks should configure their own feed URL, signing key, bundle identifier and release URL before distribution.
