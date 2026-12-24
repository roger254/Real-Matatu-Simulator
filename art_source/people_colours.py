"""Makes the exported people usable in Godot: keeps the real vertex colours and undoes a second linear conversion.
Usage: python3 people_colours.py IN.glb OUT.glb"""
import json, struct, sys
import numpy as np
src, dst = sys.argv[1:3]
d = open(src, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]
j = json.loads(d[20:20+n]); rest = bytearray(d[20+n:])
for m in j['meshes']:
    for p in m['primitives']:
        a = p['attributes']; a['COLOR_0'] = a.pop('COLOR_1')
        acc = j['accessors'][a['COLOR_0']]; off = 8 + j['bufferViews'][acc['bufferView']].get('byteOffset', 0)
        c = np.frombuffer(bytes(rest[off:off+acc['count']*8]), np.uint16).reshape(-1, 4) / 65535
        c[:, :3] = np.where(c[:, :3] < .0031308, c[:, :3]*12.92, 1.055*c[:, :3]**(1/2.4)-.055)
        c[:, :3] = np.minimum(c[:, :3] * 1.8, .8)  # lifts skin and clothes to match the street's exposure
        rest[off:off+acc['count']*8] = (c*65535).round().astype(np.uint16).tobytes()
b = json.dumps(j).encode(); b += b' '*(-len(b) % 4)
open(dst, 'wb').write(d[:8] + struct.pack('<II', 20+len(b)+len(rest), len(b)) + b'JSON' + b + rest)
