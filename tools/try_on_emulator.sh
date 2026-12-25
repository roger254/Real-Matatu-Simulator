#!/bin/bash
# Starts the game on an Android emulator and checks that it runs and draws something.
# Usage: ANDROID_HOME=... tools/try_on_emulator.sh game.apk DIR    leaves a picture and the log in DIR
# The APK needs the x86_64 library: X86=1 tools/build_gradle.sh apk
set -euo pipefail
APK=$1; OUT=$2; mkdir -p "$OUT"
ID=com.theangrybot254.realmatatusimulator
IMAGE="system-images;android-34;default;x86_64"
SDK=$ANDROID_HOME/cmdline-tools/latest/bin
ADB=$ANDROID_HOME/platform-tools/adb
# The two Android tools disagree on where emulators live unless told.
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p "$ANDROID_AVD_HOME"
(yes 2>/dev/null || true) | "$SDK/sdkmanager" --install "$IMAGE" emulator platform-tools > /dev/null
echo no | "$SDK/avdmanager" create avd --force -n try -k "$IMAGE" -d pixel_5 > /dev/null
"$ANDROID_HOME/emulator/emulator" -avd try -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 4096 > "$OUT/emulator.txt" 2>&1 &
EMU=$!
trap 'kill $EMU 2>/dev/null || true' EXIT
timeout 300 "$ADB" wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done' || { echo "The emulator did not start"; tail -40 "$OUT/emulator.txt"; exit 1; }
echo "The emulator is up"
"$ADB" install "$APK"
"$ADB" logcat -c
"$ADB" shell monkey -p $ID -c android.intent.category.LAUNCHER 1 > /dev/null
PID=
for i in 1 2 3 4 5 6; do
	sleep 15
	NOW=$("$ADB" shell pidof $ID || true)
	echo "After $((i * 15)) seconds: process ${NOW:-gone}"
	[ -n "$NOW" ] && [ "${PID:-$NOW}" = "$NOW" ] || { "$ADB" logcat -d > "$OUT/log.txt"; grep -E "FATAL|F DEBUG|AndroidRuntime|godot" "$OUT/log.txt" | tail -60; echo "The game stopped"; exit 1; }
	PID=$NOW
done
"$ADB" exec-out screencap -p > "$OUT/start.png"
"$ADB" logcat -d > "$OUT/log.txt"
grep -iE " godot +:" "$OUT/log.txt" | cut -c1-200 | head -40 || true
if grep -E "SCRIPT ERROR|FATAL EXCEPTION" "$OUT/log.txt"; then echo "The log has errors"; exit 1; fi
COLOURS=$(python3 -I - "$OUT/start.png" <<'P'
# A blank screen has a handful of colours. Reads the PNG without any extra package.
import struct, sys, zlib
b = open(sys.argv[1], 'rb').read(); i = 8; d = b''; n = 4
while i < len(b):
    size, kind = struct.unpack('>I4s', b[i:i+8])
    if kind == b'IHDR': w, h, _, t = struct.unpack('>IIBB', b[i+8:i+18]); n = {2: 3, 6: 4}[t]
    if kind == b'IDAT': d += b[i+8:i+8+size]
    i += size + 12
raw = zlib.decompress(d); s = w * n; last = bytearray(s); seen = set()
for y in range(h):
    f = raw[y*(s+1)]; r = bytearray(raw[y*(s+1)+1:(y+1)*(s+1)])
    for x in range(s):
        a = r[x-n] if x >= n else 0; u = last[x]; c = last[x-n] if x >= n else 0
        if f == 1: r[x] = (r[x] + a) & 255
        elif f == 2: r[x] = (r[x] + u) & 255
        elif f == 3: r[x] = (r[x] + (a + u) // 2) & 255
        elif f == 4:
            p = a + u - c; q = min((abs(p-a), 0, a), (abs(p-u), 1, u), (abs(p-c), 2, c))[2]; r[x] = (r[x] + q) & 255
    last = r
    if y % 8 == 0: seen.update(bytes(r[k:k+3]) for k in range(0, s, n * 8))
print(len(seen))
P
)
echo "The picture has $COLOURS colours"
[ "$COLOURS" -gt 200 ] || { echo "The screen looks blank"; exit 1; }
echo "The game starts and draws."
