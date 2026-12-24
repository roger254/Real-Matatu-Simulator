import json,urllib.request,os,sys,hashlib
from concurrent.futures import ThreadPoolExecutor
U={'User-Agent':'Mozilla/5.0 game-asset-script'}
def get(u): return urllib.request.urlopen(urllib.request.Request(u,headers=U),timeout=60).read()
def save(f,p):
    os.makedirs(os.path.dirname(p),exist_ok=True)
    if os.path.exists(p): return
    d=get(f['url']); assert hashlib.md5(d).hexdigest()==f['md5'],p
    open(p,'wb').write(d)
def tex(i):
    j=json.loads(get(f'https://api.polyhaven.com/files/{i}'))
    for k,s in (('Diffuse','col'),('nor_gl','nor'),('arm','arm')):
        if k in j: save(j[k]['1k']['jpg'],f'ph/{i}/{s}.jpg')
        else: print(i,'no',k,list(j)[:12])
def model(i):
    j=json.loads(get(f'https://api.polyhaven.com/files/{i}'))['gltf']['1k']['gltf']
    save(j,f'ph/{i}/{i}.gltf')
    for r,f in j['include'].items():
        assert '..' not in r and not r.startswith('/'); save(f,f'ph/{i}/{r}')
def hdr(i):
    j=json.loads(get(f'https://api.polyhaven.com/files/{i}'))
    save(j['tonemapped'],f'ph/{i}/tone.jpg'); save(j['hdri']['1k']['hdr'],f'ph/{i}/1k.hdr')
T='asphalt_02 worn_asphalt red_laterite_soil_stones sparse_grass concrete_pavers_02 plastered_wall_02 painted_plaster_wall worn_plaster_wall concrete_wall_008 corrugated_iron_02 painted_metal_shutter brushed_concrete concrete_block_wall'.split()
M='jacaranda_tree tree_small_02 island_tree_02 shrub_02 street_lamp_01 modular_electricity_poles plastic_monobloc_chair_01 exterior_aircon_unit'.split()
H='kloofendal_48d_partly_cloudy_puresky qwantani_sunset_puresky'.split()
def run(a):
    try: a[0](a[1])
    except Exception as e: print('ERR',a[1],repr(e)[:150])
with ThreadPoolExecutor(8) as x: list(x.map(run,[(tex,i) for i in T]+[(model,i) for i in M]+[(hdr,i) for i in H]))
