#!/bin/bash
# Builds build/web and a test-signed build/matatu-<version>-tester.apk.
# Needs Godot 4.8 with export templates, zipalign, apksigner, and ANDROID SDK/Java paths set in Godot's editor settings.
# Both are for trying the game out, so they have the tester menu. tools/build_android.sh makes the public files.
# KEYSTORE is a throwaway test key. A Google Play release needs its own private key.
set -e
cd "$(dirname "$0")/.."
: "${KEYSTORE:?path to the test keystore}"
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
rm -rf build/web; mkdir -p build/web; touch build/.gdignore
# Computers and phones read different texture formats, so the page downloads only the set it needs.
cp export_presets.cfg build/presets.keep; trap 'mv build/presets.keep export_presets.cfg' EXIT
sed -i 's#,scripts/tester/\*##' export_presets.cfg
sed -i 's/for_desktop=true/for_desktop=false/;s/for_mobile=false/for_mobile=true/' export_presets.cfg
godot --headless --export-pack Web build/phone.pck
sed -i 's/for_desktop=false/for_desktop=true/;s/for_mobile=true/for_mobile=false/' export_presets.cfg
godot --headless --export-release Web build/web/index.html
mv build/web/index.pck build/pc.pck
rm -f build/web/*.import
godot --headless --export-release Android build/unsigned.apk
zipalign -f -p 4 build/unsigned.apk build/aligned.apk
apksigner sign --ks "$KEYSTORE" --ks-pass pass:matatutest --out "build/matatu-$V-tester.apk" build/aligned.apk
rm -f build/unsigned.apk build/aligned.apk build/*.idsig
python3 - <<'P'
p='build/web/index.html'; s=open(p).read()
s=s.replace('<head>','<head>\n<title>Real Matatu Simulator</title>\n<meta name="claude:search" content="A playable 3D matatu bus driving game set on a Nairobi road. The player drives a 14-seat minibus, stops at stages to pick up and drop off passengers, collects fares and tries to beat the owner\'s target. Realistic look, on-screen buttons and keyboard controls. A bus simulator prototype.">',1)
import re
i=s.find('</title>')+8
s=s[:i]+re.sub(r'<title>.*?</title>','',s[i:],count=1)
# Game data and engine travel gzipped inside scripts: smaller, and safe on hosts that refuse the .pck file type.
import base64, gzip, os
def pack(src, dst, name, parts=1):
    data=base64.b64encode(gzip.compress(open(src,'rb').read(), 9)).decode(); step=-(-len(data)//parts//4)*4
    for i in range(parts):
        open(dst%i if parts>1 else dst,'w').write('(((window.PACKED = window.PACKED || {})["'+name+'"] ||= [])['+str(i)+']="'+data[i*step:(i+1)*step]+'");\n')
    os.remove(src)
pack('build/pc.pck','build/web/data-pc-%d.js','index.pck',4)
pack('build/phone.pck','build/web/data-phone-%d.js','index.pck',4)
pack('build/web/index.wasm','build/web/engine.js','index.wasm')
open('build/web/unpack.js','w').write("""(() => {
	const gl = document.createElement('canvas').getContext('webgl2');
	const pc = gl && gl.getExtension('WEBGL_compressed_texture_s3tc');
	document.write('<script src="engine.js"><\\/script>' + [0, 1, 2, 3].map(i => '<script src="data-' + (pc ? 'pc' : 'phone') + '-' + i + '.js"><\\/script>').join(''));
	const real = window.fetch;
	window.fetch = (r, o) => {
		const name = String(r && r.url || r).split(/[?#]/)[0].split('/').pop();
		if (!window.PACKED || !window.PACKED[name]) return real.call(window, r, o);
		const parts = window.PACKED[name].map(p => Uint8Array.from(atob(p), c => c.charCodeAt(0)));
		delete window.PACKED[name];
		const body = new Blob(parts).stream().pipeThrough(new DecompressionStream('gzip'));
		return Promise.resolve(new Response(body, {headers: {'Content-Type': name.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream'}}));
	};
})();
""")
s=s.replace('<script src="index.js"></script>','<script src="unpack.js"></script>\n\t\t<script src="index.js"></script>',1)
open(p,'w').write(s)
P
