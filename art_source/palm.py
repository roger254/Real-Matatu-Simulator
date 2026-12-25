"""Coconut palm: assets/models/palm.glb (meshes "trunk" and "leaves", like tree3d.glb) and assets/tex/palm.png (one frond, drawn here).
Run inside Blender from the repository: blender -b -P art_source/palm.py"""
import bpy, math, os, sys, numpy as np
from mathutils import Vector as V
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(HERE); sys.path.insert(0,HERE)
bpy.ops.wm.read_factory_settings(use_empty=True)
from paint2d import Canvas
rng=np.random.default_rng(21)
# --- the frond: rib up the middle, leaflets sweeping towards the tip
W,H=256,1024; c=Canvas(W,H,(.17,.26,.06)); alpha=np.zeros((H,W),np.float32)
def spear(x0,y0,x1,y1,w,col):
    """One leaflet, widest a third of the way along, with a pale fold."""
    global alpha
    L=math.hypot(x1-x0,y1-y0); dx,dy=(x1-x0)/L,(y1-y0)/L; t=((c.X-x0)*dx+(c.Y-y0)*dy)/L; sag=14*np.clip(t,0,1)**2; d=np.abs(-(c.X-x0)*dy+(c.Y-y0)*dx+sag*(1 if x1>x0 else -1)); r=w*np.clip(1.15*np.maximum(np.sin(np.pi*np.clip(t*.86+.12,0,1)),0)**.7,0,1); m=np.clip(r-d+.5,0,1)*((t>0)&(t<1)); c.mix(m,col); c.mix(m*np.clip(1.6-d,0,1),[min(1,k*1.35) for k in col],.6); alpha=np.maximum(alpha,m)
n=46
for i in range(n):
    f=i/(n-1); y=26+f*930
    for s in(-1,1):
        L=118*min(1,.42+2.4*f)*(1-.62*max(0,f-.45)/.55)*rng.uniform(.93,1.04); a=math.radians(32+34*f+rng.uniform(-4,4)); g=rng.uniform(.8,1.2); x1=128+s*L*math.cos(a)**.55; y1=min(H-4,y+L*math.sin(a)); spear(128,y+rng.uniform(-3,3),x1,y1,7.2-1.8*f,(.20*g,.33*g,.075*g))
rib=np.clip((4.6*(1-c.Y/H)+1.4)-np.abs(c.X-128)+.5,0,1)*(c.Y<985); c.mix(rib,(.46,.44,.16)); alpha=np.maximum(alpha,rib)
im=bpy.data.images.new('palm',W,H,alpha=True); im.colorspace_settings.name='Non-Color'; im.alpha_mode='CHANNEL_PACKED'; px=np.dstack([np.clip(c.a,0,1)**(1/1.08),alpha]).astype(np.float32); im.pixels.foreach_set(px.ravel()); im.file_format='PNG'; im.save(filepath=os.path.join(ROOT,'assets/tex/palm.png')); print('coverage',alpha.mean())
# --- shapes
def mesh(name,v,f,u,col=None,nrm=None):
    m=bpy.data.meshes.new(name); m.from_pydata(v,[],f); l=m.uv_layers.new(name='UVMap')
    for lp in m.loops: l.data[lp.index].uv=u[lp.vertex_index]
    if col: k=m.color_attributes.new('Col','FLOAT_COLOR','POINT'); k.data.foreach_set('color',np.array(col,np.float32).ravel())
    for p in m.polygons: p.use_smooth=True
    if nrm: m.normals_split_custom_set_from_vertices(nrm)
    m.materials.append(bpy.data.materials.new(name)); o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o); o.select_set(True); return sum(len(p.vertices)-2 for p in m.polygons)
vs,fs,us=[],[],[]; TOP=V((1.15,.25,8.6))
def at(t): return V((1.15*t**1.9,.25*t+.18*math.sin(t*3.1),-.2+8.8*t))
R=13; S=8
for i in range(R*2): # each ring swells a little at its scar
    t=(i//2+(i%2)*.86)/R; p=at(t); r=(.17+.13*math.exp(-t*9)-.045*t)*(1.0 if i%2==0 else 1.10); d=(at(min(1,t+.02))-at(max(0,t-.02))).normalized(); u=d.cross(V((0,1,0))).normalized(); w=d.cross(u)
    for k in range(S+1): a=2*math.pi*k/S; vs.append(p+u*math.cos(a)*r+w*math.sin(a)*r); us.append((k/S*.5,t*3.2))
for i in range(R*2-1):
    for k in range(S): a=i*(S+1)+k; fs.append((a+1,a,a+S+1,a+S+2))
for k in range(8): # coconuts
    a=k*2.4; q=TOP+V((math.cos(a)*.27,math.sin(a)*.27,-.22-.13*(k%3))); b=len(vs); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.145); o=bpy.context.object
    for v in o.data.vertices: vs.append(q+V((v.co.x,v.co.y,v.co.z*1.25))); us.append((.1+v.co.x,.3+v.co.z))
    for p in o.data.polygons: fs.append(tuple(b+j for j in p.vertices))
    bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='DESELECT'); nt=mesh('trunk',vs,fs,us)
lv,lf,lu,lc,ln=[],[],[],[],[]; N=24; M=7
for i in range(N):
    a=i*2.39996; ring=i/(N-1); up=math.radians(72-88*ring+rng.uniform(-6,6)); L=rng.uniform(3.7,4.5)*(.82+.18*min(1,ring*3)); bendy=math.radians(62+22*ring); d=V((math.cos(a),math.sin(a),0)); s=V((-math.sin(a),math.cos(a),0)); p=TOP+V((0,0,.05+.2*(1-ring)))+d*.05; g=rng.uniform(.8,1.12); old=ring>.9; tint=(1.35*g,.85*g,.5*g) if old else (g*(1.0+.12*ring),g,g*.85); row=[]
    for j in range(M+1):
        t=j/M; e=up-bendy*t**1.25; f=d*math.cos(e)+V((0,0,math.sin(e))); 
        if j: p=p+f*(L/M)
        nn=(s.cross(f)*-1).normalized(); nn=nn if nn.z>0 or e<-1.3 else -nn; w=.74; drop=.30+.25*t; base=len(lv); sh=.55+.45*min(1,t*2.2)
        for x,uu,dr in((-w,0.0,drop),(0,.5,0),(w,1.0,drop)): lv.append(p+s*x*.93-nn*dr*w); lu.append((uu,t)); lc.append((min(1,tint[0]*sh),min(1,tint[1]*sh),min(1,tint[2]*sh),1)); ln.append((nn*.55+s*(x*.5)+V((0,0,.6))).normalized())
        row.append(base)
    for q,r in zip(row,row[1:]): lf+=[(q,q+1,r+1,r),(q+1,q+2,r+2,r+1)]
b=mesh('leaves',lv,lf,lu,lc,ln); print('triangles: trunk',nt,'leaves',b)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT,'assets/models/palm.glb'),export_format='GLB',use_selection=True,export_yup=True,export_image_format='NONE',export_vertex_color='ACTIVE',export_all_vertex_colors=True)
