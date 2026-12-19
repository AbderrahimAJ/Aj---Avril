#!/usr/bin/env bash
# Generates the android/ folder (if missing), patches it for Music World, fetches packages.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ ! -d android ]; then
  tmp="$(mktemp -d)"
  flutter create --platforms=android --project-name music_world --org com.musicworld.app "$tmp/scaffold" >/dev/null
  cp -r "$tmp/scaffold/android" ./android
fi
python3 tools/patch_android.py
flutter pub get
