#!/bin/bash
# Builds build/real-matatu-simulator-<version>.apk, and the .aab for Google Play when the upload key is given.
# Usage: GODOT=... BUNDLETOOL=... [UPLOAD_KEY=key.keystore UPLOAD_PASS_FILE=password.txt] tools/build_android.sh
# It has no add-ons: no saving of replay videos, no earnings reminder. tools/build_gradle.sh makes the files for testers and players.
# Needs Godot 4.8 with its Android template, and an Android SDK with zipalign, apksigner and aapt2 on the PATH.
# TESTER=1 keeps the tester menu in and puts "tester" in the name. Never send such a file to the public release.
# Without the upload key the APK gets a throwaway key: fine for a try-out, but it cannot update an installed copy.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
E=$(sed -n 's/^version\/name="\(.*\)"/\1/p' export_presets.cfg | head -1)
[ "$V" = "$E" ] || { echo "Version differs: $V in project.godot, $E in export_presets.cfg"; exit 1; }
NAME=build/real-matatu-simulator-$V
W=$(mktemp -d); cp export_presets.cfg "$W/presets"
trap 'cp "$W/presets" export_presets.cfg; rm -rf "$W"' EXIT
if [ -n "${TESTER:-}" ]; then
	NAME=$NAME-tester
	sed -i 's#,scripts/tester/\*##; s/^version\/name=".*"/version\/name="'"$V"' tester"/' export_presets.cfg
elif [ "$(grep -c '^exclude_filter=.*scripts/tester/\*' export_presets.cfg)" != "$(grep -c '^exclude_filter=' export_presets.cfg)" ]; then
	echo "A public build must leave out scripts/tester/, see exclude_filter in export_presets.cfg"; exit 1
fi
rm -rf build; mkdir -p build; touch build/.gdignore
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release Android "$W/unsigned.apk"
[ -s "$W/unsigned.apk" ] || { echo "Godot made no APK"; exit 1; }
zipalign -f -p 4 "$W/unsigned.apk" "$W/aligned.apk"
if [ -n "${UPLOAD_KEY:-}" ]; then
	apksigner sign --ks "$UPLOAD_KEY" --ks-key-alias upload --ks-pass "file:$UPLOAD_PASS_FILE" --out "$NAME.apk" "$W/aligned.apk"
	tools/bundle.sh "$NAME.apk" "$NAME.aab"
else
	keytool -genkeypair -keystore "$W/try.keystore" -storepass throwaway -alias try -keyalg RSA -validity 30 -dname CN=try 2>/dev/null
	apksigner sign --ks "$W/try.keystore" --ks-pass pass:throwaway --out "$NAME.apk" "$W/aligned.apk"
	echo "No upload key: built a try-out APK only, no AAB."
fi
apksigner verify "$NAME.apk"
rm -f build/*.idsig
ls -l build
