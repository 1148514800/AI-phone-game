#!/bin/bash
# Set GODOT, JAVA_HOME, ANDROID_HOME, GODOT_ANDROID_KEYSTORE_RELEASE_PATH,
# GODOT_ANDROID_KEYSTORE_RELEASE_USER and GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$here/../WhiteSail-3D.apk}"
"${GODOT:-godot}" --headless --path "$here" --import
"${GODOT:-godot}" --headless --path "$here" --export-release Android "$out"
"$JAVA_HOME/bin/java" -jar "$ANDROID_HOME/build-tools/35.0.0/lib/apksigner.jar" verify --verbose "$out"
"$ANDROID_HOME/build-tools/35.0.0/zipalign" -c -P 16 4 "$out"
