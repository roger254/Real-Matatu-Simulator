#!/bin/bash
# Starts the game on an Android emulator and checks that it runs and draws something.
# It also makes two videos, and turns on the earnings notice as a player would (scripts/tester/phone_try.gd).
# Usage: ANDROID_HOME=... tools/try_on_emulator.sh game.apk DIR    leaves a picture and the log in DIR
# Then it starts twice more as a grown-up player: once to see that Google's test ads load, once without internet.
# The APK needs the x86_64 library: X86=1 tools/build_gradle.sh apk
set -euo pipefail
APK=$1; OUT=$2; mkdir -p "$OUT"
ID=com.theangrybot254.realmatatusimulator
IMAGE="system-images;android-34;google_apis;x86_64"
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
# Android is still settling its screen settings then, and Godot closes when they change under it.
sleep 30
"$ADB" install "$APK"
"$ADB" logcat -c
"$ADB" shell monkey -p $ID -c android.intent.category.LAUNCHER 1 > /dev/null
PID=; TAPPED=; AGAIN=
for i in $(seq 1 36); do
	# Android's own question about notices, answered the way a player does.
	if [ -z "$TAPPED" ] && "$ADB" logcat -d | grep -q "PHONE asking"; then
		sleep 3; "$ADB" exec-out screencap -p > "$OUT/question.png"
		"$ADB" shell uiautomator dump /sdcard/view.xml > /dev/null 2>&1 || true
		SPOT=$("$ADB" shell cat /sdcard/view.xml 2>/dev/null | grep -oE 'permission_allow_button"[^>]*bounds="\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]"' | grep -oE '\[.*\]' | tr -c '0-9\n' ' ' || true)
		echo "On top: $("$ADB" shell dumpsys window | grep -m1 mCurrentFocus || true)"
		if [ -n "$SPOT" ]; then
			read -r A B C D <<< "$SPOT"; "$ADB" shell input tap $(((A + C) / 2)) $(((B + D) / 2))
		else
			# The dialog could not be read while the game moves behind it. Its first button is the yes.
			"$ADB" shell input keyevent KEYCODE_TAB; "$ADB" shell input keyevent KEYCODE_ENTER
		fi
		sleep 2
		if "$ADB" shell dumpsys package $ID | grep -q "POST_NOTIFICATIONS: granted=true"; then TAPPED=1; echo "Said yes to notices"; fi
	fi
	"$ADB" shell dumpsys notification --noredact 2>/dev/null | grep -q "Your earnings are full" && [ ! -f "$OUT/noticed" ] && { touch "$OUT/noticed"; echo "The notice is there"; } || true
	"$ADB" logcat -d | grep -q "PHONE done" && [ "$i" -ge 6 ] && break
	sleep 15
	NOW=$("$ADB" shell pidof $ID || true)
	echo "After $((i * 15)) seconds: process ${NOW:-gone}"
	if [ -z "$NOW" ] && [ "$i" = 1 ] && [ -z "$AGAIN" ] && "$ADB" logcat -d | grep -q "Destroying GodotActivity" && ! "$ADB" logcat -d | grep -qE "FATAL EXCEPTION|F DEBUG"; then
		echo "Android started the screen anew and Godot closed without an error. One more go."
		AGAIN=1; "$ADB" shell monkey -p $ID -c android.intent.category.LAUNCHER 1 > /dev/null; continue
	fi
	[ -n "$NOW" ] && [ "${PID:-$NOW}" = "$NOW" ] || { "$ADB" logcat -d > "$OUT/log.txt"; grep -E "FATAL|F DEBUG|AndroidRuntime|godot" "$OUT/log.txt" | tail -60; echo "The game stopped"; exit 1; }
	PID=$NOW
done
"$ADB" exec-out screencap -p > "$OUT/start.png"
"$ADB" logcat -d > "$OUT/log.txt"
grep -E " godot +:" "$OUT/log.txt" | grep -vE "Shader|uniform|_compile|_display_error|_version_bind|Method/function failed|: *$" | cut -c1-200 | head -60 || true
"$ADB" pull "/sdcard/Movies/Real Matatu Simulator" "$OUT/videos" > /dev/null && ls -l "$OUT/videos" || true
if grep -E "SCRIPT ERROR|FATAL EXCEPTION" "$OUT/log.txt"; then echo "The log has errors"; exit 1; fi
grep -oE "PHONE .*" "$OUT/log.txt" | sort -u || true
for want in "add-on here" "colours ok" "notices allowed" "replay ok" "done"; do
	grep -q "PHONE $want" "$OUT/log.txt" || { echo "Missing from the log: $want"; grep -E "MatatuPhone" "$OUT/log.txt" | head -40; exit 1; }
done
[ -f "$OUT/noticed" ] || { echo "The notice never came"; exit 1; }
python3 -I - "$OUT"/videos/*.mp4 <<'P'
# The boxes of an MP4 file say how long it is and what is in it.
import struct, sys
def boxes(b):
    i = 0
    while i + 8 <= len(b):
        n, kind = struct.unpack('>I4s', b[i:i+8])
        yield kind, b[i+8:i+n]
        i += max(n, 8)
def find(b, *path):
    for kind, inside in boxes(b):
        if kind == path[0]: return inside if len(path) == 1 else find(inside, *path[1:])
for f in sys.argv[1:]:
    b = open(f, 'rb').read()
    if not find(b, b'moov', b'trak'): sys.exit(f'{f} has no pictures in it')
    head = find(b, b'moov', b'mvhd'); size = find(b, b'moov', b'trak', b'tkhd')
    scale, long = struct.unpack('>II', head[12:20]); w, h = struct.unpack('>II', size[-8:])
    frames = struct.unpack('>I', find(b, b'moov', b'trak', b'mdia', b'minf', b'stbl', b'stsz')[8:12])[0]
    print(f'{f.split("/")[-1]}: {w >> 16}x{h >> 16}, {long / scale:.1f} seconds, {frames} pictures, {len(b) // 1000} KB')
    assert w < h and long / scale > 1.5 and frames > 40
P
if command -v ffmpeg > /dev/null; then
	for p in 100:100 400:100 200:800; do   # red, green and blue
		echo "Colour at $p: $(ffmpeg -v error -ss 1 -i "$OUT/videos/try-colours.mp4" -frames:v 1 -vf "crop=2:2:$p" -f rawvideo -pix_fmt rgb24 - | od -An -tu1 | head -1)"
	done
fi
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

start() { # seconds, name of the log
	"$ADB" shell am force-stop $ID
	"$ADB" logcat -c
	"$ADB" shell monkey -p $ID -c android.intent.category.LAUNCHER 1 > /dev/null
	sleep "$1"
	"$ADB" logcat -d > "$OUT/$2.txt"
	grep "MatatuShop" "$OUT/$2.txt" | grep -v " V \| D " | cut -c1-220 | head -20 || true
	[ -n "$("$ADB" shell pidof $ID || true)" ] || { grep -E "FATAL|F DEBUG|AndroidRuntime" "$OUT/$2.txt" | tail -40; echo "The game stopped"; exit 1; }
	if grep -E "SCRIPT ERROR|FATAL EXCEPTION" "$OUT/$2.txt"; then echo "The log has errors"; exit 1; fi
}
if grep -q "MatatuShop" "$OUT/log.txt" && ! grep -q "Ads are ready" "$OUT/log.txt"; then echo "Nothing about ads starts before the age is known."; else echo "Ads started without an age, or the shop is missing"; exit 1; fi
# Going over to root cuts the line, and adb may call that an error, so ask who we are instead.
for i in 1 2 3; do
	"$ADB" root > /dev/null 2>&1 || true
	sleep 5; timeout 60 "$ADB" wait-for-device
	[ "$("$ADB" shell id -u || true)" = 0 ] && break
	[ "$i" -lt 3 ] || { echo "The emulator gives no root, so the age can't be set"; exit 1; }
done
DIR=/data/data/$ID/files
"$ADB" shell "printf '[ads]\n\nborn=1990\nseen=0\nlast=0\ndate=\"\"\n' > $DIR/ads.cfg; chown \$(stat -c %u:%g $DIR) $DIR/ads.cfg; chmod 600 $DIR/ads.cfg; restorecon $DIR/ads.cfg"
start 75 with_internet
"$ADB" exec-out screencap -p > "$OUT/with_internet.png"
grep -q "Ads are ready to load" "$OUT/with_internet.txt" || { echo "The ads did not start"; exit 1; }
grep -q "An ad that pays is ready" "$OUT/with_internet.txt" || { echo "No test ad came"; exit 1; }
"$ADB" shell svc wifi disable; "$ADB" shell svc data disable; sleep 5
start 45 no_internet
if grep -q "is ready$" "$OUT/no_internet.txt"; then echo "The internet was still there, so this proves nothing"; exit 1; fi
echo "It loads Google's test ads, and runs without internet."
