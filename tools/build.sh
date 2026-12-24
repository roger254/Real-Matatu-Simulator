#!/bin/bash
# Builds build/web and a test-signed build/matatu-<version>.apk.
# Needs Godot 4.8 with export templates, zipalign, apksigner, and ANDROID SDK/Java paths set in Godot's editor settings.
# KEYSTORE is a throwaway test key. A Google Play release needs its own private key.
set -e
cd "$(dirname "$0")/.."
: "${KEYSTORE:?path to the test keystore}"
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
mkdir -p build/web; touch build/.gdignore
godot --headless --export-release Web build/web/index.html
rm -f build/web/*.import
godot --headless --export-release Android build/unsigned.apk
zipalign -f -p 4 build/unsigned.apk build/aligned.apk
apksigner sign --ks "$KEYSTORE" --ks-pass pass:matatutest --out "build/matatu-$V.apk" build/aligned.apk
rm -f build/unsigned.apk build/aligned.apk build/*.idsig
python3 - <<'P'
p='build/web/index.html'; s=open(p).read()
s=s.replace('<head>','<head>\n<title>Matatu test drive</title>\n<meta name="claude:search" content="A playable 3D matatu bus driving game set on a Nairobi road. The player drives a 14-seat minibus, stops at stages to pick up and drop off passengers, collects fares and tries to beat the owner\'s target. Colourful low-poly look, on-screen buttons and keyboard controls. A bus simulator prototype.">',1)
import re
i=s.find('</title>')+8
s=s[:i]+re.sub(r'<title>.*?</title>','',s[i:],count=1)
# Some hosts refuse the unknown .pck file type, so the game data travels in a script and fetch() hands it over.
import base64, os
data=base64.b64encode(open('build/web/index.pck','rb').read()).decode()
open('build/web/pack.js','w').write('const PACK="'+data+'";\n(() => { const real = window.fetch; window.fetch = (r, o) => String(r && r.url || r).endsWith("index.pck")'
 ' ? Promise.resolve(new Response(Uint8Array.from(atob(PACK), c => c.charCodeAt(0)))) : real.call(window, r, o); })();\n')
os.remove('build/web/index.pck')
s=s.replace('<script src="index.js"></script>','<script src="pack.js"></script>\n\t\t<script src="index.js"></script>',1)
open(p,'w').write(s)
P
