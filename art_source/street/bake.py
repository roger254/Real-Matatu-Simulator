"""Packs the lightmap, bakes sky light and sun bounce with Cycles, and exports street.glb + light.png (sqrt-encoded, range 0..4)."""
import bpy,pickle,numpy as np,math,sys,time,os
# STREET_SKY: another sky picture, and STREET_GAIN: r,g,b to bring it to the same brightness. STREET_THREADS: how many processor threads to use.
S=2048; NAME=sys.argv[1]; SMP=int(sys.argv[2]); T=time.time()
Q,R=pickle.load(open('street/'+NAME+'.pkl','rb')); R=np.array(R)
def pack(d):
    w=np.maximum(2,np.ceil(np.minimum(R[:,0]*d,S-4))+1).astype(int); h=np.maximum(2,np.ceil(np.minimum(R[:,1]*d,S-4))+1).astype(int); rot=h>w; W=np.where(rot,h,w); H=np.where(rot,w,h)
    x=y=1; row=0; X=np.zeros(len(R),int); Y=np.zeros(len(R),int)
    for i in np.lexsort((-W,-H)):
        if x+W[i]+1>S: x=1; y+=row+1; row=0
        if y+H[i]+1>S: return None
        X[i],Y[i]=x,y; x+=W[i]+1; row=max(row,H[i])
    return X,Y,W,H,rot
d=12.0
while (P:=pack(d)) is None: d*=.96
X,Y,W,H,rot=P; print('density px/m',round(d,2))
n=len(Q); co=np.concatenate([q[1] for q in Q]); uv=np.concatenate([q[2] for q in Q]); col=np.concatenate([q[3] for q in Q]); r=np.repeat([q[4] for q in Q],4); lf=np.concatenate([np.array(q[5],float) for q in Q])
a=np.where(rot[r],lf[:,1],lf[:,0]); b=np.where(rot[r],lf[:,0],lf[:,1]); luv=np.stack([(X[r]+.5+a*(W[r]-1))/S,1-(Y[r]+.5+b*(H[r]-1))/S],1)
names=sorted({q[0] for q in Q}); mi=np.array([names.index(q[0]) for q in Q])
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
me=bpy.data.meshes.new('street'); me.vertices.add(4*n); me.vertices.foreach_set('co',co.ravel()); me.loops.add(4*n); me.loops.foreach_set('vertex_index',np.arange(4*n)); me.polygons.add(n); me.polygons.foreach_set('loop_start',np.arange(0,4*n,4)); me.polygons.foreach_set('material_index',mi); me.update(calc_edges=True)
for nm,data in(('UVMap',uv),('Light',luv)): l=me.uv_layers.new(name=nm); l.data.foreach_set('uv',data.ravel())
ca=me.color_attributes.new('Col','FLOAT_COLOR','CORNER'); ca.data.foreach_set('color',np.c_[col,np.ones(4*n)].ravel()); me.color_attributes.active_color=ca
ob=bpy.data.objects.new('street',me); sc.collection.objects.link(ob); bpy.context.view_layer.objects.active=ob; ob.select_set(True)
base=dict(wall=(.62,.58,.52),conc=(.42,.40,.37),asph=(.12,.115,.11),pave=(.33,.29,.26),metal=(1,)*3,shut=(.7,)*3,glass=(1,)*3,sign=(.45,.3,.25),shop=(.15,)*3,prop=(.4,)*3,lamp=(1,)*3,cloth=(1,)*3,pane=(.05,)*3,iron=(.45,.45,.45),block=(.42,.40,.37),soil=(.36,.24,.16),veld=(.3,.25,.12),water=(1,)*3)
img=bpy.data.images.new('lm',S,S,float_buffer=True,alpha=False)
for nm in names:
    m=bpy.data.materials.new(nm); m.use_nodes=True; nt=m.node_tree; bs=nt.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value=1; bs.inputs['Specular IOR Level'].default_value=0
    at=nt.nodes.new('ShaderNodeVertexColor'); at.layer_name='Col'; mx=nt.nodes.new('ShaderNodeVectorMath'); mx.operation='MULTIPLY'; mx.inputs[1].default_value=base[nm]; nt.links.new(at.outputs[0],mx.inputs[0]); nt.links.new(mx.outputs[0],bs.inputs['Base Color'])
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=img; nt.nodes.active=t; me.materials.append(m)
# export before baking (cheap), so the geometry file always matches the packing
# four pieces: near and far half, with small parts apart so the game can drop them at a distance
SMALL={'metal','cloth','prop','pane','lamp'}; half=(co[:,1].reshape(-1,4).mean(1)>65).astype(int); small=np.array([q[0] in SMALL for q in Q]).astype(int); obs=[]
for h in(0,1):
    for t in(0,1):
        sel=np.where((half==h)&(small==t))[0]; vi=(sel[:,None]*4+np.arange(4)).ravel(); k=len(sel); m2=bpy.data.meshes.new(f'p{h}_{["main","small"][t]}'); m2.vertices.add(4*k); m2.vertices.foreach_set('co',co[vi].ravel()); m2.loops.add(4*k); m2.loops.foreach_set('vertex_index',np.arange(4*k)); m2.polygons.add(k); m2.polygons.foreach_set('loop_start',np.arange(0,4*k,4))
        used=sorted(set(mi[sel])); 
        for z in used: m2.materials.append(me.materials[z])
        m2.polygons.foreach_set('material_index',np.array([used.index(z) for z in mi[sel]])); m2.update(calc_edges=True)
        for nm,data in(('UVMap',uv),('Light',luv)): l=m2.uv_layers.new(name=nm); l.data.foreach_set('uv',data[vi].ravel())
        c2=m2.color_attributes.new('Col','FLOAT_COLOR','CORNER'); c2.data.foreach_set('color',np.c_[col[vi],np.ones(4*k)].ravel()); m2.color_attributes.active_color=c2; o2=bpy.data.objects.new(m2.name,m2); sc.collection.objects.link(o2); obs.append(o2)
bpy.ops.object.select_all(action='DESELECT')
for o2 in obs: o2.select_set(True)
bpy.ops.export_scene.gltf(filepath='street/'+NAME+'.glb',export_format='GLB',use_selection=True,export_vertex_color='ACTIVE',export_image_format='NONE',export_tangents=False)
for o2 in obs: bpy.data.objects.remove(o2)
bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active=ob
if SMP==0: np.savez('street/'+NAME+'_rects.npz',X=X,Y=Y,W=W,H=H); sys.exit()
import json,struct
def bake(world,sun,flt):
    w=bpy.data.worlds.get('w') or bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; nt=w.node_tree; nt.nodes.clear(); bg=nt.nodes.new('ShaderNodeBackground'); o=nt.nodes.new('ShaderNodeOutputWorld'); nt.links.new(bg.outputs[0],o.inputs[0])
    if world:
        e=nt.nodes.new('ShaderNodeTexEnvironment'); e.image=bpy.data.images.load(os.environ.get('STREET_SKY','/home/user/art/ph/kloofendal_48d_partly_cloudy_puresky/1k.hdr'),check_existing=True); mn=nt.nodes.new('ShaderNodeVectorMath'); mn.operation='MINIMUM'; mn.inputs[1].default_value=(3,3,3); nt.links.new(e.outputs[0],mn.inputs[0]); gn=nt.nodes.new('ShaderNodeVectorMath'); gn.operation='MULTIPLY'; gn.inputs[1].default_value=[float(v) for v in os.environ.get('STREET_GAIN','1,1,1').split(',')]; nt.links.new(mn.outputs[0],gn.inputs[0]); nt.links.new(gn.outputs[0],bg.inputs[0])
    else: bg.inputs[0].default_value=(0,0,0,1)
    for x in [x for x in bpy.data.objects if x.type=='LIGHT']: bpy.data.objects.remove(x)
    if sun:
        L=bpy.data.lights.new('s','SUN'); L.energy=sun; L.color=(1,.93,.82); L.angle=.02; lo=bpy.data.objects.new('s',L); sc.collection.objects.link(lo)
        from mathutils import Vector; az=2*math.pi*.592; el=math.radians(50); lo.rotation_euler=Vector((math.sin(az)*math.cos(el),math.cos(az)*math.cos(el),math.sin(el))).to_track_quat('Z','Y').to_euler()
    sc.render.engine='CYCLES'; sc.render.threads_mode='FIXED' if 'STREET_THREADS' in os.environ else 'AUTO'; sc.render.threads=int(os.environ.get('STREET_THREADS','1')); sc.cycles.samples=SMP; sc.cycles.max_bounces=4; sc.cycles.diffuse_bounces=3; sc.render.bake.margin=2; sc.render.bake.use_clear=True; me.uv_layers.active=me.uv_layers['Light']
    bpy.ops.object.bake(type='DIFFUSE',pass_filter=flt); px=np.empty(S*S*4,np.float32); img.pixels.foreach_get(px); return px.reshape(S,S,4)[::-1,:,:3].copy()
sky=bake(True,0,{'DIRECT','INDIRECT'}); print('sky',time.time()-T); sunb=bake(False,3.2,{'INDIRECT'}); print('sun',time.time()-T)
np.savez_compressed('street/'+NAME+'_light.npz',sky=sky.astype(np.float16),sun=sunb.astype(np.float16)); np.savez('street/'+NAME+'_rects.npz',X=X,Y=Y,W=W,H=H)
print('means',sky.mean((0,1)),sunb.mean((0,1)),np.percentile(sky,99),np.percentile(sunb,99))
