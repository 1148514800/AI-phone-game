#!/bin/bash
# Set GODOT, JAVA_HOME, ANDROID_HOME, GODOT_ANDROID_KEYSTORE_RELEASE_PATH,
# GODOT_ANDROID_KEYSTORE_RELEASE_USER and GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$here/../WhiteSail-3D-5.2.apk}"
scripts="$here/../tools"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
apk="$temp/WhiteSail.apk"
python3 "$here/prepare.py"
kit="$(dirname "$ANDROID_HOME")"
here="$(python3 "$scripts/link_build.py" prepare "$here/../tmp/harbor52" "$kit" --stock)"
"${GODOT:-godot}" --headless --path "$here" --import
"${GODOT:-godot}" --headless --path "$here" --export-release Android "$apk"
python3 "$scripts/link_build.py" verify "$apk"
python3 "$scripts/signature.py" "$JAVA_HOME/bin/java" "$ANDROID_HOME/build-tools/35.0.0/lib/apksigner.jar" "$apk"
"$ANDROID_HOME/build-tools/35.0.0/zipalign" -c -P 16 4 "$apk"
mkdir -p "$(dirname "$out")"
cp "$apk" "$out"
