"""One person per run, from MakeHuman's CC0 bodies, skins and clothes (MPFB add-on), posed, trimmed for phones and baked to one small picture.
They keep their rest pose; moves.py works out how each one walks, talks and so on, and every corner remembers which two bones move it.
blender -b -P people2.py -- NAME   writes out/people/NAME.glb and NAME.png; people_join.py then packs them into people.glb"""
import sys,os,math,random,glob; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy,bmesh,numpy as np; from mathutils import Matrix,Vector as V
import moves; import addon_utils; MOD='bl_ext.user_default.mpfb'
addon_utils.enable(MOD,default_set=True)
from importlib import import_module as im
HS=im(MOD+'.services.humanservice').HumanService; TS=im(MOD+'.services.targetservice').TargetService
MH=os.environ.get('MH','C:/dev/matatu-models-tools/mh/'); SY=MH+'makehuman_system_assets/'; OUT=H+'/out/people/'; os.makedirs(OUT,exist_ok=True); SIZE=512
def find(name,ext='mhclo'):
    p=glob.glob(MH+f'*/**/{name}.{ext}',recursive=True)
    if not p: raise SystemExit('no '+name)
    return p[0].replace('\\','/')
def principled(img,ao=None,tint=None,name='m'):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.8; src=None
    def mul(a,c):
        x=nt.nodes.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; nt.links.new(a,x.inputs[6])
        if isinstance(c,tuple): x.inputs[7].default_value=(*c,1)
        else: nt.links.new(c,x.inputs[7])
        return x.outputs[2]
    if img:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(img); src=t.outputs[0]
        if tint and len(tint)==4:                          # recolour: keep the cloth's light and dark, swap its colour
            h=nt.nodes.new('ShaderNodeRGBToBW'); nt.links.new(src,h.inputs[0]); g=nt.nodes.new('ShaderNodeMath'); g.operation='MULTIPLY'; g.inputs[1].default_value=tint[3]; nt.links.new(h.outputs[0],g.inputs[0]); src=mul(g.outputs[0],tint[:3])
        elif tint: src=mul(src,tint)
        if ao: a=nt.nodes.new('ShaderNodeTexImage'); a.image=bpy.data.images.load(ao); a.image.colorspace_settings.name='Non-Color'; src=mul(src,a.outputs[0])
        nt.links.new(src,b.inputs['Base Color'])
    else: b.inputs['Base Color'].default_value=(*tint[:3],1)
    return m
def wear(body,name,tint=None,mat=None,kind='Clothes'):
    f=find(name); o=HS.add_mhclo_asset(f,body,asset_type=kind,subdiv_levels=0,material_type='MAKESKIN'); d=os.path.dirname(f)
    img=None
    if mat: d2=os.path.dirname(find(mat,'mhmat')); mm=open(find(mat,'mhmat'),errors='ignore').read(); d3,mt=d2,mm
    else: mt=''.join(open(x,errors='ignore').read() for x in glob.glob(d+'/*.mhmat')[:1]); d3=d
    for l in mt.splitlines():
        if l.strip().lower().startswith('diffusetexture'): img=d3+'/'+l.split(None,1)[1].strip()
    if not img or not os.path.exists(img): c=[x for x in glob.glob(d3+'/*.png')+glob.glob(d3+'/*.jpg') if 'diff' in x.lower() or 'normal' not in x.lower() and 'ao' not in x.lower() and 'bump' not in x.lower()]; img=c[0] if c else None; tint=tint or ((.5,.5,.5) if not c else None)
    if kind=='Eyes': img=(glob.glob(SY+'eyes/**/brown*.png',recursive=True)+glob.glob(SY+'eyes/**/*eye*.png',recursive=True))[0]
    ao=(glob.glob(d+'/*_ao.png') or [None])[0]
    o.data.materials.clear(); o.data.materials.append(principled(img,ao,tint,name)); return o
RX=lambda a:Matrix.Rotation(math.radians(a),4,'X'); RY=lambda a:Matrix.Rotation(math.radians(a),4,'Y'); RZ=lambda a:Matrix.Rotation(math.radians(a),4,'Z')
def curl(rig,deg=(20,26,18)):
    """relaxed hands: every finger bends a little towards the palm"""
    pb=rig.pose.bones
    for s in 'LR':
        ax=(pb[f'finger5-1.{s}'].head-pb[f'finger2-1.{s}'].head).normalized(); q=1
        tip=pb[f'finger3-3.{s}'].tail-pb[f'finger3-1.{s}'].head
        if (Matrix.Rotation(.3,3,ax)@tip-tip).x*(1 if s=='L' else -1)>0: q=-1
        for f in range(2,6):
            for j,d in enumerate(deg,1):
                b=pb[f'finger{f}-{j}.{s}']; h=b.matrix.to_translation(); b.matrix=Matrix.Translation(h)@Matrix.Rotation(math.radians(q*(d+3*f-8)),4,ax)@Matrix.Translation(-h)@b.matrix; bpy.context.view_layer.update()
def joint_of(rig):
    """every bone of the full skeleton -> the nearest of the few joints the game moves"""
    own={v:k for k,v in moves.HEAD.items()}; out={}
    for b in rig.data.bones:
        q=b
        while q and q.name not in own: q=q.parent
        out[b.name]=moves.BONES.index(own[q.name]) if q else 0
    return out
def make(name,gender,age,weight,height,skin,clothes,hair=None,crop=(.018,.014,.012),muscle=.5,mode='stand',dark=1.0,tris=4000,bag=(.10,.03,.02),tall=1.72,skirt=1.0):
    random.seed(name); bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
    mac=TS.get_default_macro_info_dict(); mac.update(gender=gender,age=age,muscle=muscle,weight=weight,height=height,proportions=.55,cupsize=.5,race=dict(asian=0,caucasian=0,african=1))
    body=HS.create_human(macro_detail_dict=mac,scale=.1); rig=HS.add_builtin_rig(body,'default')
    TS.bake_targets(body)
    obs=[]
    for c in clothes: c=(c,) if isinstance(c,str) else c; obs.append((wear(body,*c),'cloth'))
    if hair: obs.append((wear(body,hair[0],hair[1] if len(hair)>1 else None,kind='Hair'),'hair'))
    eyes=wear(body,'low-poly',kind='Eyes'); obs.append((eyes,'eyes')); obs.append((wear(body,random.choice(['eyebrow001','eyebrow006','eyebrow010']),kind='Eyebrows'),'brow'))
    sk=glob.glob(SY+f'skins/{skin}/*.png')+glob.glob(MH+f'skins*/**/{skin}/*.png',recursive=True); sk=[x for x in sk if 'diffuse' in x.lower() or len(sk)==1] or sk
    body.data.materials.clear(); body.data.materials.append(principled(sk[0].replace('\\','/'),None,(dark,dark*.97,dark*.94),'skin'))
    jo=joint_of(rig); rest={k:tuple(rig.matrix_world@rig.data.bones[v].head_local) for k,v in moves.HEAD.items()}; rest.update({f'toe.{s}':tuple(rig.matrix_world@rig.data.bones[f'toe1-1.{s}'].tail_local) for s in 'LR'}); curl(rig)
    deps=bpy.context.evaluated_depsgraph_get
    parts=[]
    for o,k in [(body,'body')]+obs:                            # freeze pose and hidden-skin masks
        me=bpy.data.meshes.new_from_object(o.evaluated_get(deps()),preserve_all_data_layers=True,depsgraph=deps()); me.transform(o.matrix_world); n=bpy.data.objects.new(k,me); bpy.context.collection.objects.link(n); parts.append((n,k))
    b=parts[0][0]; hz=max(v.co.z for v in b.data.vertices)
    e=parts[[k for _,k in parts].index('eyes')][0]; ey=sum((v.co for v in e.data.vertices),V())/len(e.data.vertices); rad=hz-ey.z
    # cropped hair is colour on the scalp, slightly raised
    m2=bpy.data.materials.new('crop'); m2.use_nodes=True; m2.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(*crop,1); b.data.materials.append(m2); b.data.calc_loop_triangles()
    def scalp(c):
        a=(c.z-ey.z)/rad; back=(c.y-ey.y)/rad; side=abs(c.x-ey.x)/rad
        return c.z>ey.z-.45*rad and (a>.60-.02*back or (back>.78 and a>-.40 and not(side>.52 and a<.14 and back<1.15)))
    if crop[0]<1:
        sc=set()
        for f in b.data.polygons:
            if scalp(f.center) : f.material_index=len(b.data.materials)-1; sc.update(f.vertices)
        if not hair:
            for i in sc: v=b.data.vertices[i]; v.co+=v.normal*.004
    hands={a:rig.matrix_world@rig.pose.bones['finger3-1.'+a].tail for a in 'LR'}
    for q in list(bpy.data.objects):
        if q not in [a for a,_ in parts]: bpy.data.objects.remove(q)
    # skin under clothes goes away, and its edge sinks in, so nothing pokes through
    from mathutils.bvhtree import BVHTree
    trees=[BVHTree.FromPolygons([v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons]) for o,k in parts if k=='cloth']; cov=set()
    for v in b.data.vertices:
        if v.co.z>ey.z-rad*.9: continue
        for t in trees:
            h1=t.ray_cast(v.co-v.normal*.012,v.normal,.075)[0];
            if h1 is not None: cov.add(v.index); break
    bm=bmesh.new(); bm.from_mesh(b.data); bm.verts.ensure_lookup_table(); dead=[f for f in bm.faces if all(v.index in cov for v in f.verts)]
    for v in bm.verts:
        if v.index in cov: v.co-=v.normal*.007
    bmesh.ops.delete(bm,geom=dead,context='FACES'); bm.to_mesh(b.data); bm.free()
    share=dict(body=.36,cloth=.50,hair=.10,eyes=.02,brow=.02); nc=sum(k=='cloth' for _,k in parts); out=[]
    tot=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons)
    cl=sum(tot(o) for o,k in parts if k=='cloth')
    for o,k in parts:
        t=tot(o); want=tris*share[k]*(t/cl if k=='cloth' else 1)
        if k=='cloth': want=max(want,260)
        if t>want and t:
            d=o.modifiers.new('d','DECIMATE'); d.ratio=want/t
            if k=='body':                                       # the face keeps more detail than hands and feet
                g=o.vertex_groups.new(name='keep'); g.add([v.index for v in o.data.vertices if v.co.z<ey.z-rad*1.5],1.0,'REPLACE'); g.add([v.index for v in o.data.vertices if v.co.z>=ey.z-rad*1.5],.45,'REPLACE'); d.vertex_group='keep'
            bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.modifier_apply(modifier='d')
        while len(o.data.uv_layers)>1: o.data.uv_layers.remove(o.data.uv_layers[-1])
        if o.data.uv_layers: o.data.uv_layers[0].name='src'
        else: o.data.uv_layers.new(name='src')
        out.append(o)
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in out]; bpy.context.view_layer.objects.active=out[0]; bpy.ops.object.join(); o=out[0]; me=o.data; o.name=me.name=name
    if mode in('phone','bag'):
        c=hands['R' if mode=='phone' else 'L']; size,off,colr=((.075,.015,.15),(0,-.03,.03),(.02,.02,.025)) if mode=='phone' else ((.13,.30,.24),(0,0,-.24),bag)
        bm=bmesh.new(); bm.from_mesh(me); n0=len(bm.faces); q=bmesh.ops.create_cube(bm,size=1)['verts']
        for v in q: t=1-.18*(v.co.z>0)*(mode=='bag'); v.co=V((v.co.x*size[0]*t+c.x+off[0],v.co.y*size[1]*t+c.y+off[1],v.co.z*size[2]+c.z+off[2]))
        new=list({f for v in q for f in v.link_faces})
        if mode=='bag':
            for y in(-.07,.07):
                w=[bm.verts.new(V((c.x+dx,c.y+y+dy,c.z+dz))) for dx,dy,dz in((-.012,0,-.13),(.012,0,-.13),(.012,-y*.7,.0),(-.012,-y*.7,.0))]; new+=[bm.faces.new(w),bm.faces.new([bm.verts.new(v.co) for v in reversed(w)])]
        m3=bpy.data.materials.new('held'); m3.use_nodes=True; m3.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(*colr,1); me.materials.append(m3)
        for f in new: f.material_index=len(me.materials)-1
        bm.to_mesh(me); bm.free()
    # the two bones that move each corner, and the share of the first, travel in the corner's colour
    gi={g.index:jo[g.name] for g in o.vertex_groups if g.name in jo}; W=np.zeros((len(me.vertices),len(moves.BONES)))
    for v in me.vertices:
        for g in v.groups:
            if g.group in gi: W[v.index,gi[g.group]]+=g.weight
    if mode in('phone','bag'):
        for i in {i for f in me.polygons if me.materials[f.material_index].name.startswith('held') for i in f.vertices}: W[i]=0; W[i,moves.BONES.index('hand.R' if mode=='phone' else 'held')]=1
    lost=np.where(W.sum(1)<.01)[0]; print('LOST',name,len(lost));
    for i in lost: W[i,moves.BONES.index('head' if me.vertices[i].co.z>ey.z-rad*1.6 else 'chest')]=1
    top=np.argsort(-W,1)[:,:2]; w0=np.take_along_axis(W,top,1); share0=w0[:,0]/np.maximum(w0.sum(1),1e-6)
    for v in list(o.vertex_groups): o.vertex_groups.remove(v)
    ca=me.color_attributes.new('Bones','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',np.column_stack([(top[:,0]*8+4)/255,(top[:,1]*8+4)/255,share0,np.ones(len(W))]).astype(np.float32).ravel())
    print('TRIS',name,tot(o),'height',round(hz,2))
    # new picture layout, with the head given more room
    me.uv_layers.new(name='UVMap'); me.uv_layers.active=me.uv_layers['UVMap']; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
    u=me.uv_layers['UVMap'].data
    for f in me.polygons:
        k=2.1 if f.center.z>ey.z-rad*1.35 else .8 if me.materials[f.material_index] and f.center.z<.12 else 1.0
        for l in f.loop_indices: u[l].uv*=k
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(margin=.006,rotate=True,scale=True); bpy.ops.object.mode_set(mode='OBJECT')
    img=bpy.data.images.new('bake',SIZE*2,SIZE*2); sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=1; sc.render.bake.margin=10
    for m in {m for m in me.materials if m}:
        nt=m.node_tree
        for n in nt.nodes:
            if n.type=='TEX_IMAGE' and not n.inputs[0].links: q=nt.nodes.new('ShaderNodeUVMap'); q.uv_map='src'; nt.links.new(q.outputs[0],n.inputs[0])
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=img; nt.nodes.active=t
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
    def px(): a=np.empty(4*(SIZE*2)**2,np.float32); img.pixels.foreach_get(a); return a.reshape(SIZE*2,SIZE*2,4)[...,:3].copy()
    sc.render.bake.use_pass_direct=sc.render.bake.use_pass_indirect=False; bpy.ops.object.bake(type='DIFFUSE',pass_filter={'COLOR'}); col=px()
    w=bpy.data.worlds.new('w'); sc.world=w; w.light_settings.distance=.35; sc.cycles.samples=32; bpy.ops.object.bake(type='AO'); ao=px()
    from paint2d import Canvas
    a=col*(.45+.6*np.clip(ao,0,1)); a=np.clip(a,0,1).reshape(SIZE,2,SIZE,2,3).mean((1,3)); c=Canvas(SIZE,SIZE); c.a=a; c.save(OUT+name+'.png')
    me.uv_layers.remove(me.uv_layers['src']); me.materials.clear(); me.materials.append(bpy.data.materials.new('people')); me.transform(RZ(180))
    z=min(v.co.z for v in me.vertices); k=tall/(max(v.co.z for v in me.vertices)-z) if mode!='ride' else 1; me.transform(Matrix.Scale(k,4)@Matrix.Translation((0,0,-z)))
    R=moves.Rig(rest,skirt=skirt,bag=mode=='bag',seed=sum(map(ord,name))); R.floor=z
    A=np.array(Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))@Matrix.Scale(k,4)@Matrix.Translation((0,0,-z))@RZ(180)); np.save(OUT+name+'.npy',R.table(A,(0,.30,.93+z),(0,0,z))); print('STRIDE',name,{a:round(b,2) for a,b in R.stride(k).items()})
    for p in me.polygons: p.material_index=0
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(55))
    for q in list(bpy.data.objects):
        if q!=o: bpy.data.objects.remove(q)
    bpy.ops.export_scene.gltf(filepath=OUT+name+'.glb',export_format='GLB',export_image_format='NONE',export_apply=True,export_vertex_color='ACTIVE',export_all_vertex_colors=False)
YM,MM,OM='young_african_male','middleage_african_male','old_african_male'; YF,MF,OF='young_african_female','middleage_african_female','old_african_female'
GREY=(.075,.072,.07); FL=('toigo_flats',(.10,.06,.05,1.2)); JN=('toigo_wool_pants',(.10,.16,.30,2.0)); W='toigo_male_casual_suit_01_'; E='toigo_male_elegant_suit_'
PEOPLE=dict(
 p0=lambda n:make(n,1,.5,.45,.5,YM,[('male_casualsuit01',None,W+'white_shirt'),'shoes01'],mode='walk',tall=1.76),
 p1=lambda n:make(n,1,.48,.42,.5,YM,[('namuhekam_male_polo_shirt',(.75,.10,.08,1.3)),('cortu_cargo_pants',),'shoes04',('jujube_newsboy_cap',(.10,.12,.18,1.4))],mode='lean',dark=1.1,tall=1.72),
 p2=lambda n:make(n,0,.72,.80,.45,MF,[('toigo_basic_tucked_t-shirt',(.85,.55,.10,1.2)),('toigo_long_full_skirt',(.28,.08,.30,1.4)),FL],hair=('braid01',),mode='bag',tall=1.62,skirt=.62),
 p3=lambda n:make(n,0,.48,.45,.5,YF,[('toigo_basic_tucked_t-shirt',(.85,.42,.48,1.3)),JN,FL],hair=('ponytail01',(.12,.10,.09)),mode='walk',tall=1.66),
 p4=lambda n:make(n,1,.92,.5,.5,OM,[('male_elegantsuit01',None,E+'brown'),'shoes04'],crop=GREY,mode='stand',tall=1.70),
 p5=lambda n:make(n,0,.5,.55,.5,YF,[('toigo_shift_dress',(.10,.42,.55,3.0)),FL],hair=('afro01',(.10,.08,.07)),mode='phone',dark=1.15,tall=1.64,skirt=.7),
 p6=lambda n:make(n,1,.6,.55,.5,MM,[('namuhekam_male_polo_shirt',(.36,.52,.80,1.35)),('toigo_wool_pants',(.05,.07,.16,1.4)),'shoes04',('jujube_newsboy_cap',(.04,.05,.12,1.4))],mode='stand',tall=1.78),
 p7=lambda n:make(n,0,.24,.5,.5,YF,[('toigo_fisherman_sweater',(.06,.20,.12,1.3)),('toigo_skirt_with_lace_ruffle',(.35,.36,.40,1.3)),FL],mode='walk',dark=1.05,tall=1.38,skirt=.8),
 p8=lambda n:make(n,1,.6,.6,.5,MM,[('male_elegantsuit01',None,E+'blue_with_red_striped_tie'),'shoes04'],mode='phone',tall=1.75),
 p9=lambda n:make(n,1,.55,.5,.5,YM,['male_worksuit01','shoes04'],mode='bag',bag=(.30,.05,.02),dark=.9,muscle=.7,tall=1.71),
 p10=lambda n:make(n,0,.6,.6,.5,MF,['female_elegantsuit01',FL],hair=('braid01',),mode='bag',bag=(.02,.03,.08),tall=1.65,skirt=.75),
 rider=lambda n:make(n,1,.5,.45,.5,YM,['male_casualsuit03','shoes04',('culturalibre_motorcycle_helmet',(.85,.16,.05,3.0))],mode='ride'))
if __name__=='__main__':
    for n in sys.argv[sys.argv.index('--')+1:]: PEOPLE[n](n)
