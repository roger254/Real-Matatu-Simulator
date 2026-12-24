#!/bin/bash
# Turns a signed APK into the .aab file Google Play wants, without Gradle.
# Usage: UPLOAD_KEY=key.keystore UPLOAD_PASS_FILE=password.txt BUNDLETOOL=bundletool.jar tools/bundle.sh game.apk game.aab
# Needs aapt2, java, zip and bundletool (github.com/google/bundletool/releases).
set -e
IN=$(realpath "$1"); OUT=$(realpath -m "$2")
: "${UPLOAD_KEY:?}" "${UPLOAD_PASS_FILE:?}" "${BUNDLETOOL:?}"
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
# Godot renames the themed icon file but leaves the old name in the resource table, which the converter rejects.
cp "$IN" "$W/in.apk"
mkdir -p "$W/fix/res/mipmap-anydpi-v26"
unzip -p "$IN" res/mipmap-anydpi-v26/icon.xml > "$W/fix/res/mipmap-anydpi-v26/themed_icon.xml"
(cd "$W/fix" && zip -q ../in.apk res/mipmap-anydpi-v26/themed_icon.xml)
aapt2 convert --output-format proto -o "$W/proto.apk" "$W/in.apk"
mkdir -p "$W/x" "$W/base/manifest" "$W/base/dex" "$W/base/root"
unzip -oq "$W/proto.apk" -d "$W/x"
cd "$W"
mv x/AndroidManifest.xml base/manifest/; mv x/resources.pb base/; mv x/*.dex base/dex/
for d in res lib assets; do mv "x/$d" base/; done
rm -rf x/META-INF
# Two providers share one authority in Godot's template; Android keeps only the first. Give the second its own (same length).
python3 -I - "$W/base/manifest/AndroidManifest.xml" <<'P'
import sys
p = sys.argv[1]; b = open(p, 'rb').read(); a = b'.fileprovider'; i = b.rfind(b'androidx.core.content.FileProvider'); j = b.find(b'androidx.startup.InitializationProvider')
assert 0 < i < j and b.count(a) >= 2
k = b.rfind(a)
open(p, 'wb').write(b[:k] + b'.androidxinit' + b[k+len(a):])
P
cp -r x/. base/root/ && rmdir --ignore-fail-on-non-empty base/root
(cd base && zip -qr ../base.zip .)
# Libraries stay uncompressed and aligned for phones with 16 KB memory pages.
echo '{"optimizations":{"uncompressNativeLibraries":{"enabled":true,"alignment":"PAGE_ALIGNMENT_16K"}},"compression":{"uncompressedGlob":["assets/**.ctex","assets/**.scn"]}}' > config.json
rm -f "$OUT"
java -jar "$BUNDLETOOL" build-bundle --modules=base.zip --config=config.json --output="$OUT"
jarsigner -sigalg SHA256withRSA -digestalg SHA-256 -keystore "$UPLOAD_KEY" -storepass:file "$UPLOAD_PASS_FILE" "$OUT" upload >/dev/null
java -jar "$BUNDLETOOL" validate --bundle="$OUT" >/dev/null && echo "Bundle OK: $OUT"
