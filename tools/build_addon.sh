#!/bin/bash
# Builds addons/matatu_phone/matatu_phone.aar from its Java files. Run it after changing anything in addons/matatu_phone/android/.
# Usage: ANDROID_JAR=android.jar GODOT_JAR=classes.jar tools/build_addon.sh
#   ANDROID_JAR  from an Android SDK: platforms/android-34/android.jar, or newer
#   GODOT_JAR    classes.jar out of org.godotengine:godot (Maven Central), the same version as the game
set -euo pipefail
cd "$(dirname "$0")/../addons/matatu_phone"
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
mkdir -p "$W/classes" "$W/aar"
find android/java -name '*.java' | sort > "$W/sources"
javac -nowarn -Xlint:-options --release 8 -cp "${ANDROID_JAR:?}:${GODOT_JAR:?}" -d "$W/classes" "@$W/sources"
cp -r android/AndroidManifest.xml android/proguard.txt android/res "$W/aar/"
: > "$W/aar/R.txt"
# Fixed dates and order, so the same source gives the same file.
python3 -I - "$W/classes" "$W/aar" matatu_phone.aar <<'P'
import os, sys, zipfile
def pack(folder, out):
    names = sorted(os.path.relpath(os.path.join(d, f), folder) for d, _, fs in os.walk(folder) for f in fs)
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        for n in names:
            with open(os.path.join(folder, n), 'rb') as f:
                z.writestr(zipfile.ZipInfo(n, (1980, 1, 1, 0, 0, 0)), f.read(), zipfile.ZIP_DEFLATED)
classes, aar, out = sys.argv[1:]
pack(classes, os.path.join(aar, 'classes.jar'))
pack(aar, out)
P
ls -l matatu_phone.aar
