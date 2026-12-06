#!/bin/sh
# Builds the Android debug APK: build/android/stc-zombies.apk (preset "Android" in export_presets.cfg).
# Needs, once per PC: Java 17 and the Android SDK (platform-tools, build-tools), with their paths in
# Godot's Editor Settings > Export > Android (java_sdk_path, android_sdk_path), and a debug keystore
# (Godot makes one when the editor starts with Java set up).
# Usage: sh tools/build_android.sh [path-to-godot-console-exe]
# Install on a phone plugged in by USB (USB debugging on):
#   "$LOCALAPPDATA/Android/Sdk/platform-tools/adb" install -r build/android/stc-zombies.apk
G="${1:-godot}"
mkdir -p build/android
"$G" --headless --path . --export-debug "Android" build/android/stc-zombies.apk 2>&1 | grep -E "ERROR|Signed|DONE \]" 
ls -la build/android/stc-zombies.apk
