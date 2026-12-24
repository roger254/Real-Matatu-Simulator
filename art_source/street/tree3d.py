"""Real-geometry tree: a thinned jacaranda trunk plus ~800 cards carrying rendered clumps of its own leaves."""
import bpy,bmesh,numpy as np,math,random
from mathutils import Vector as V
from PIL import Image
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='ph/jacaranda_tree/jacaranda_tree.gltf')
o=[x for x in bpy.data.objects if x.type=='MESH'][0]; me=o.data
bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
n=len(me.vertices); co=np.empty(n*3,np.float32); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
f=len(me.polygons); mi=np.empty(f,np.int32); me.polygons.foreach_get('material_index',mi)
ls=np.empty(f,np.int32); me.polygons.foreach_get('loop_start',ls); li=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',li)
uv=np.empty(len(me.loops)*2,np.float32); me.uv_layers[0].data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
tri=np.stack([li[ls],li[ls+1],li[ls+2]],1); tuv=np.stack([uv[ls],uv[ls+1],uv[ls+2]],1)
names=[m.name for m in me.materials]; L=[i for i,x in enumerate(names) if 'leaves' in x][0]; T=[i for i,x in enumerate(names) if 'trunk' in x][0]; B=[i for i,x in enumerate(names) if 'branches' in x][0]
cen=co[tri].mean(1); rng=np.random.default_rng(3)
def sub(name,mask,mat):
    t=tri[mask]; u=tuv[mask]; idx,inv=np.unique(t.ravel(),return_inverse=True); m=bpy.data.meshes.new(name)
    m.from_pydata(co[idx].tolist(),[],inv.reshape(-1,3).tolist()); l=m.uv_layers.new(name='UVMap'); l.data.foreach_set('uv',u.reshape(-1)); m.materials.append(mat); ob=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(ob); return ob
leaf=cen[mi==L]; crown=leaf.mean(0); lo,hi=leaf.min(0),leaf.max(0); print('crown',crown,lo,hi)
# flat, unlit colours for the clump pictures
def flat(m):
    nt=m.node_tree; img=[x for x in nt.nodes if x.type=='TEX_IMAGE' and 'diff' in x.image.name][0]; out=[x for x in nt.nodes if x.type=='OUTPUT_MATERIAL'][0]
    d=nt.nodes.new('ShaderNodeBsdfDiffuse'); nt.links.new(img.outputs[0],d.inputs[0]); nt.links.new(d.outputs[0],out.inputs[0])
for m in me.materials: flat(m)
S=bpy.context.scene; S.render.engine='CYCLES'; S.cycles.samples=24; S.render.film_transparent=True; S.render.resolution_x=S.render.resolution_y=512; S.view_settings.view_transform='Standard'
W=bpy.data.worlds.new('w'); S.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); W.node_tree.nodes['Background'].inputs[1].default_value=1.7
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=2.5; C=bpy.data.objects.new('c',cam); bpy.context.collection.objects.link(C); S.camera=C
o.hide_render=True; sheet=Image.new('RGBA',(1024,1024))
picks=leaf[rng.integers(0,len(leaf),4000)]; r=np.linalg.norm((picks-crown)/((hi-lo)/2),axis=1); picks=picks[(r>.55)&(r<.95)]
for k in range(4):
    c=picks[k*37]; d=np.linalg.norm(cen-c,axis=1); R=1.12*(1+.12*np.sin(5*np.arctan2(cen[:,1]-c[1],cen[:,0]-c[0])+k))
    a=sub('a',(mi==L)&(d<R),me.materials[L]); b=sub('b',(mi!=L)&(d<R*.8),me.materials[B])
    v=V((c-crown)).normalized(); C.location=V(c)+v*6; C.rotation_euler=(-v).to_track_quat('-Z','Y').to_euler(); S.render.filepath=f'/tmp/cl{k}.png'; bpy.ops.render.render(write_still=True)
    im=Image.open(f'/tmp/cl{k}.png').convert('RGBA'); sheet.paste(im,((k%2)*512,k//2*512)); bpy.data.objects.remove(a); bpy.data.objects.remove(b)
A=np.asarray(sheet).astype(np.float32); al=A[...,3:]/255
from scipy.ndimage import gaussian_filter as gf
w=np.stack([gf(al[...,0],6)]*3,-1)+1e-4; fill=np.stack([gf(A[...,i]*al[...,0],6) for i in range(3)],-1)/w; bg=(A[...,:3]*al).sum((0,1))/al.sum(); fill=np.where(w>.01,fill,bg)
A[...,:3]=A[...,:3]*al+fill*(1-al); Image.fromarray(A.clip(0,255).astype('uint8')).save('street/leaves.png'); print('coverage',al.mean(), 'mean',bg)
# trunk and main limbs
t=sub('trunk',mi==T,me.materials[T]); bpy.context.view_layer.objects.active=t; m=t.modifiers.new('d','DECIMATE'); m.ratio=min(1,2600/len(t.data.polygons)); bpy.ops.object.modifier_apply(modifier='d'); print('trunk',len(t.data.polygons))
# cards: spread over the crown with a minimum spacing
P=leaf[rng.permutation(len(leaf))[:60000]]; keep=[]
for p in P:
    if len(keep)>=620: break
    if not keep or np.min(np.linalg.norm(np.array(keep)-p,axis=1))>.95: keep.append(p)
keep=np.array(keep); print('cards',len(keep)); half=(hi-lo)/2
vs=[];fs=[];us=[];ns=[];cs=[]
for p in keep:
    e=(p-crown)/half; rad=min(1,np.linalg.norm(e)); nn=V(e/np.linalg.norm(e)+np.array([0,0,.35])).normalized()
    for q in range(2):
        a=V(rng.normal(size=3)).normalized(); fa=(nn*.7+a).normalized(); u=fa.orthogonal().normalized(); u.rotate(__import__('mathutils').Quaternion(fa,rng.uniform(0,6.28))); w=fa.cross(u); s=rng.uniform(1.25,1.75)
        cell=rng.integers(0,4); x0,y0=(cell%2)*.5,1-(cell//2)*.5; i=len(vs); sh=(.42+.58*rad**2)*(.72+.28*(p[2]-lo[2])/(hi[2]-lo[2]))*rng.uniform(.85,1.1)
        for du,dw,uu,vv in((-1,-1,0,-.5),(1,-1,.5,-.5),(1,1,.5,0),(-1,1,0,0)):
            vs.append(V(p)+u*du*s+w*dw*s); us.append((x0+uu*.98+.005,y0+vv*.98-.005)); ns.append(nn); cs.append((sh,sh,sh,1))
        fs.append((i,i+1,i+2,i+3))
m=bpy.data.meshes.new('leaves'); m.from_pydata(vs,[],fs); l=m.uv_layers.new(name='UVMap'); 
for lp in m.loops: l.data[lp.index].uv=us[lp.vertex_index]
ca=m.color_attributes.new('Col','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',np.array(cs,np.float32).ravel()); m.normals_split_custom_set_from_vertices(ns)
m.materials.append(bpy.data.materials.new('leaves')); lv=bpy.data.objects.new('leaves',m); bpy.context.collection.objects.link(lv)
t.data.materials.clear(); t.data.materials.append(bpy.data.materials.new('trunk'))
bpy.ops.object.select_all(action='DESELECT'); t.select_set(True); lv.select_set(True); lv.name='leaves'; t.name='trunk'
bpy.ops.export_scene.gltf(filepath='street/tree3d.glb',export_format='GLB',use_selection=True,export_yup=True,export_image_format='NONE',export_vertex_color='ACTIVE',export_all_vertex_colors=True)
for a,b in(('diff','bark'),('nor_gl','bark_n')): Image.open(f'ph/jacaranda_tree/textures/jacaranda_tree_trunk_{a}_1k.jpg').resize((512,512)).save(f'street/{b}.jpg',quality=90)
