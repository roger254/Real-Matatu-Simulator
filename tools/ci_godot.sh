#!/bin/bash
# Gets the Godot version the game uses and checks the download. Used by the GitHub workflows.
# Usage: tools/ci_godot.sh DIR [templates|gradle]    puts DIR/godot in place, and the Android export template if asked
# "gradle" adds the Android project that tools/build_gradle.sh needs
set -euo pipefail
DIR=$1; WANT=${2:-}
VERSION=4.8
URL=https://github.com/godotengine/godot/releases/download/$VERSION-stable
ENGINE=Godot_v$VERSION-stable_linux.x86_64.zip
TEMPLATES=Godot_v$VERSION-stable_export_templates.tpz
mkdir -p "$DIR"; cd "$DIR"

get() {
	curl -fsSL --retry 3 -O "$URL/$1"
	echo "$2  $1" | sha512sum -c -
}

if [ ! -x godot ]; then
	get "$ENGINE" 3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b
	unzip -q "$ENGINE"; mv "${ENGINE%.zip}" godot; rm "$ENGINE"
fi
LAST=templates/android_release.apk
[ "$WANT" != gradle ] || LAST=templates/android_source.zip
if [ -n "$WANT" ] && [ ! -f "$LAST" ]; then
	get "$TEMPLATES" 1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307
	unzip -qo "$TEMPLATES" templates/version.txt templates/android_release.apk templates/android_debug.apk $([ "$WANT" != gradle ] || echo templates/android_source.zip); rm "$TEMPLATES"
fi
