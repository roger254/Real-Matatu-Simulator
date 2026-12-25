#!/bin/bash
# Checks that the Gradle build is the same app as today's build: name, version, permissions, phones, game files and size.
# The one difference allowed is NEW: what Google's shop and ads ask for. Anything else that an add-on brings fails here.
# Before NEW grows, change the privacy policy and the Data safety form in Play Console.
# Usage: BUNDLETOOL=bundletool.jar tools/compare_builds.sh today.apk gradle.apk [today.aab gradle.aab]
# Needs aapt2, java and unzip.
set -euo pipefail
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
BAD=0
NEW="android.permission.INTERNET android.permission.ACCESS_NETWORK_STATE android.permission.WAKE_LOCK android.permission.FOREGROUND_SERVICE
	android.permission.ACCESS_ADSERVICES_AD_ID android.permission.ACCESS_ADSERVICES_ATTRIBUTION android.permission.ACCESS_ADSERVICES_TOPICS
	com.android.vending.BILLING com.google.android.gms.permission.AD_ID com.theangrybot254.realmatatusimulator.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"

facts() { # apk: what a phone and Google Play see
	aapt2 dump badging "$1" | grep -E "^(package|sdkVersion|minSdkVersion|targetSdkVersion|uses-permission|uses-feature|  uses-feature|native-code|application-label:|supports-)" |
		sed -E "s/ (platformBuild|compileSdk)[A-Za-z]*='[^']*'//g" | sort
}
same() { # what, file, file
	if diff "$2" "$3" > "$W/diff"; then echo "Same: $1"; else echo "DIFFERENT: $1 (< today, > Gradle)"; head -40 "$W/diff"; BAD=1; fi
}
close() { # what, bytes, bytes
	echo "$1: today $(($2 / 1000000)) MB, Gradle $(($3 / 1000000)) MB"
	[ "$3" -le $(($2 * 110 / 100)) ] || { echo "TOO BIG: more than a tenth over today's"; BAD=1; }
}

facts "$1" > "$W/a"; facts "$2" > "$W/b"
for p in $NEW; do echo "uses-permission: name='$p'"; done | sort - "$W/a" -o "$W/a"
cat "$W/b"
# The one permission that only the Gradle build has: the optional notice about the crews' earnings (addons/matatu_phone).
OURS=android.permission.POST_NOTIFICATIONS
grep -q "$OURS" "$W/b" || { echo "The notice has lost its permission"; BAD=1; }
sed -i "/$OURS/d" "$W/b"
same "name, version, permissions and phones" "$W/a" "$W/b"
for i in 1 2; do unzip -Z1 "${!i}" 'assets/*' | grep -v '^assets/dexopt/' | sort > "$W/files$i"; done
same "$(wc -l < "$W/files1") game files" "$W/files1" "$W/files2"
close "APK" "$(stat -c %s "$1")" "$(stat -c %s "$2")"
if [ $# -ge 4 ]; then
	for i in 3 4; do
		java -jar "$BUNDLETOOL" validate --bundle="${!i}" > /dev/null
		java -jar "$BUNDLETOOL" dump manifest --bundle="${!i}" | grep -oE '<uses-permission[^>]*android:name="[^"]*"|package="[^"]*"|android:versionCode="[^"]*"|(min|target)SdkVersion="[^"]*"' | grep -v "$OURS" | sort > "$W/m$i"
		java -jar "$BUNDLETOOL" build-apks --bundle="${!i}" --output="$W/$i.apks" > /dev/null
		java -jar "$BUNDLETOOL" get-size total --apks="$W/$i.apks" | tail -1 | cut -d, -f2 | tr -dc 0-9 > "$W/size$i"
	done
	for p in $NEW; do echo "<uses-permission android:name=\"$p\""; done | sort - "$W/m3" -o "$W/m3"
	same "bundle's name, version and permissions" "$W/m3" "$W/m4"
	close "Largest download from Google Play" "$(cat "$W/size3")" "$(cat "$W/size4")"
fi
exit $BAD
