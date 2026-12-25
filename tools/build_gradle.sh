#!/bin/bash
# Builds the Android app with Gradle, which add-ons such as purchases need. tools/build_android.sh is the build without it.
# Makes build/gradle/real-matatu-simulator-<version>.apk and .aab from the same Android preset.
# Usage: GODOT=... ANDROID_SOURCE=android_source.zip [UPLOAD_KEY=key.keystore UPLOAD_PASS_FILE=password.txt] tools/build_gradle.sh [apk]
# "apk" leaves out the AAB.
# Needs Godot 4.8 with android_source.zip from its export templates, an Android SDK, Java 17 and the internet (dl.google.com).
# Without the upload key both files get a throwaway key: fine for a try-out, but Google Play refuses them.
# X86=1 also adds the x86_64 library, for an emulator, and the tester menu, which then tries out the add-on for videos and notices.
# TESTER=1 keeps the tester menu in and puts "tester" in the name. Never send such a file to the public release.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
E=$(sed -n 's/^version\/name="\(.*\)"/\1/p' export_presets.cfg | head -1)
[ "$V" = "$E" ] || { echo "Version differs: $V in project.godot, $E in export_presets.cfg"; exit 1; }
NAME=build/gradle/real-matatu-simulator-$V
W=$(mktemp -d)
cp export_presets.cfg "$W/presets"
# The preset is changed only while this runs, so there is one place for the version, the icons and the permissions.
trap 'cp "$W/presets" export_presets.cfg; rm -rf "${W:?}"' EXIT
if [ -n "${TESTER:-}" ]; then
	NAME=$NAME-tester
	sed -i 's#,scripts/tester/\*##; s/^version\/name=".*"/version\/name="'"$V"' tester"/' export_presets.cfg
elif [ -n "${X86:-}" ]; then
	sed -i 's#,scripts/tester/\*##; s/^gradle_build\/use_gradle_build=false/&\ncommand_line\/extra_args="-- --try-phone"/' export_presets.cfg
elif [ "$(grep -c '^exclude_filter=.*scripts/tester/\*' export_presets.cfg)" != "$(grep -c '^exclude_filter=' export_presets.cfg)" ]; then
	echo "A public build must leave out scripts/tester/, see exclude_filter in export_presets.cfg"; exit 1
fi
cp export_presets.cfg "$W/ready"
rm -rf build/gradle android/build; mkdir -p build/gradle android/build; touch build/.gdignore android/build/.gdignore
unzip -q "${ANDROID_SOURCE:?}" -d android/build
cp "$(dirname "$ANDROID_SOURCE")/version.txt" android/.build_version
chmod +x android/build/gradlew
mkdir -p android/build/src/main/java/com/theangrybot254/shop
cp addons/matatu_shop/java/*.java android/build/src/main/java/com/theangrybot254/shop/

# The APK packs its libraries as today's does. Google Play wants them unpacked in the AAB.
export_as() { # number of the format (0 APK, 1 AAB), pack the libraries, file
	sed -e 's/^gradle_build\/use_gradle_build=false/gradle_build\/use_gradle_build=true\ngradle_build\/export_format='"$1"'\ngradle_build\/compress_native_libraries='"$2"'/' \
		-e "s/^architectures\/x86_64=false/architectures\/x86_64=$([ -n "${X86:-}" ] && echo true || echo false)/" "$W/ready" > export_presets.cfg
	grep -q '^gradle_build/use_gradle_build=true' export_presets.cfg || { echo "The preset has no Gradle switch to turn on"; exit 1; }
	"$GODOT" --headless --path . --export-release Android "$3"
	[ -s "$3" ] || { echo "Godot made no $3"; exit 1; }
}

"$GODOT" --headless --path . --import
export_as 0 true "$W/unsigned.apk"
[ "${1:-}" = apk ] || export_as 1 false "$W/unsigned.aab"
if [ -z "${UPLOAD_KEY:-}" ]; then
	UPLOAD_KEY=$W/try.keystore; UPLOAD_PASS_FILE=$W/try.pass
	printf throwaway > "$UPLOAD_PASS_FILE"
	keytool -genkeypair -keystore "$UPLOAD_KEY" -storepass throwaway -alias upload -keyalg RSA -validity 30 -dname CN=try 2>/dev/null
	echo "No upload key: these are try-outs, not for Google Play."
fi
zipalign -f -P 16 4 "$W/unsigned.apk" "$W/aligned.apk"
apksigner sign --ks "$UPLOAD_KEY" --ks-key-alias upload --ks-pass "file:$UPLOAD_PASS_FILE" --out "$NAME.apk" "$W/aligned.apk"
apksigner verify "$NAME.apk"
if [ -s "$W/unsigned.aab" ]; then
	cp "$W/unsigned.aab" "$NAME.aab"
	jarsigner -sigalg SHA256withRSA -digestalg SHA-256 -keystore "$UPLOAD_KEY" -storepass:file "$UPLOAD_PASS_FILE" "$NAME.aab" upload >/dev/null
fi
rm -f build/gradle/*.idsig
ls -l build/gradle
