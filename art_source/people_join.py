"""Packs out/people/*.glb and *.png into assets/models/people.glb and assets/tex/people.jpg, and their moves into out/moves.bin (tools/moves.gd turns that into assets/models/people_moves.res): blender -b -P people_join.py"""
import sys,os,glob; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
from paint2d import *
bpy.ops.wm.read_factory_settings(use_empty=True); D=H+'/out/people/'; S=512; COL,ROW=4,3
names=sorted((os.path.basename(f)[:-4] for f in glob.glob(D+'*.glb')),key=lambda n:(n=='rider',int(n[1:]) if n[1:].isdigit() else 0)); A=Canvas(S*COL,S*ROW); obs=[]
for i,n in enumerate(names):
    bpy.ops.import_scene.gltf(filepath=D+n+'.glb'); o=[q for q in bpy.context.selected_objects if q.type=='MESH'][0]; o.name=o.data.name=n; obs.append(o)
    cx,cy=i%COL,ROW-1-i//COL; im=bpy.data.images.load(D+n+'.png'); im.colorspace_settings.name='Non-Color'; a=np.empty(S*S*4,np.float32); im.pixels.foreach_get(a); A.a[cy*S:cy*S+S,cx*S:cx*S+S]=a.reshape(S,S,4)[...,:3]
    for l in o.data.uv_layers.active.data: l.uv=((l.uv[0]+cx)/COL,(l.uv[1]+cy)/ROW)
A.a=np.where(A.a<=.0031308,A.a*12.92,1.055*np.maximum(A.a,1e-6)**(1/2.4)-.055) if '--linear' in sys.argv else A.a
A.save(os.path.join(H,'..','assets','tex','people.jpg'),93)
T=np.stack([np.load(D+n+'.npy') for n in names]); f,b=T.shape[1:3]; pic=np.zeros((6*f,2*b*3,4),np.float16)
for i in range(len(names)): pic[i%6*f:(i%6+1)*f,i//6*b*3:(i//6+1)*b*3]=T[i].reshape(f,b*3,4)
open(H+'/out/moves.bin','wb').write(np.array(pic.shape[1::-1],np.int32).tobytes()+pic.tobytes()); print('JOINED MOVES',pic.shape,'rows each',f)
m=bpy.data.materials.new('people')
for o in obs: o.data.materials.clear(); o.data.materials.append(m)
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]
bpy.ops.export_scene.gltf(filepath=os.path.join(H,'..','assets','models','people.glb'),export_format='GLB',use_selection=True,export_image_format='NONE',export_vertex_color='ACTIVE',export_all_vertex_colors=False); print('JOINED',names)
