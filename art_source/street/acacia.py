"""Umbrella thorn tree of the savannah: a forked trunk and flat plates of leaf cards. Writes street/acacia.glb."""
import bpy, math, numpy as np
from mathutils import Vector as V, Quaternion
bpy.ops.wm.read_factory_settings(use_empty=True); rng=np.random.default_rng(12)
vs=[];fs=[];us=[]
def limb(pts,r0,r1,n=7):
    """A bent tube through pts."""
    base=len(vs); L=0
    for i,p in enumerate(pts):
        a=pts[max(i-1,0)]; b=pts[min(i+1,len(pts)-1)]; t=(V(b)-V(a)).normalized(); u=t.orthogonal().normalized(); w=t.cross(u); r=r0+(r1-r0)*i/(len(pts)-1); L+=(V(p)-V(a)).length
        for k in range(n+1): an=2*math.pi*k/n; vs.append(V(p)+u*math.cos(an)*r+w*math.sin(an)*r); us.append((k/n*max(.4,r0*4),L*.35))
    for i in range(len(pts)-1):
        for k in range(n): a=base+i*(n+1)+k; fs.append((a,a+1,a+n+2,a+n+1))
def bend(a,b,sag,m=4):
    a,b=V(a),V(b); side=V((*rng.normal(size=2)*.18,0)); return [a.lerp(b,i/m)+(side+V((0,0,sag)))*math.sin(math.pi*i/m) for i in range(m+1)]
tips=[]; fork=V((.25,-.1,2.1)); limb(bend((0,0,-.15),fork,0),.27,.2,9)
for i in range(4):
    a=i*math.pi/2+rng.uniform(-.3,.3); k=fork+V((math.cos(a)*1.3,math.sin(a)*1.3,1.5+rng.uniform(-.2,.3))); limb(bend(fork,k,-.15),.15,.09)
    for j in range(3):
        b=a+(j-1)*.62+rng.uniform(-.15,.15); R=rng.uniform(2.6,4.1) if j!=1 else rng.uniform(1.6,2.3); e=V((math.cos(b)*R,math.sin(b)*R,5.35+rng.uniform(-.25,.35)-R*.09)); limb(bend(k,e,-.12),.075,.025,5); tips.append(e)
tips.append(V((.2,0,5.7)))
def mesh(name,v,f,u,col=None,nrm=None):
    m=bpy.data.meshes.new(name); m.from_pydata(v,[],f); l=m.uv_layers.new(name='UVMap')
    for lp in m.loops: l.data[lp.index].uv=u[lp.vertex_index]
    if col: c=m.color_attributes.new('Col','FLOAT_COLOR','POINT'); c.data.foreach_set('color',np.array(col,np.float32).ravel())
    for p in m.polygons: p.use_smooth=True
    if nrm: m.normals_split_custom_set_from_vertices(nrm)
    m.materials.append(bpy.data.materials.new(name)); o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o); o.select_set(True)
mesh('trunk',vs,fs,us)
lv=[];lf=[];lu=[];lc=[];ln=[]
for t in tips:
    for q in range(26):
        r=math.sqrt(rng.uniform(0,1))*1.55; a=rng.uniform(0,6.283); z=rng.uniform(-.16,.3)*(1-.5*r/1.55); p=t+V((math.cos(a)*r,math.sin(a)*r,z))
        fa=V((rng.normal()*.45,rng.normal()*.45,1)).normalized() if q%3 else V((rng.normal(),rng.normal(),.25)).normalized()
        u=fa.orthogonal().normalized(); u.rotate(Quaternion(fa,rng.uniform(0,6.28))); w=fa.cross(u); s=rng.uniform(.55,.85); h=.55 if q%3==0 else 1
        cell=rng.integers(0,4); x0,y0=(cell%2)*.5,1-(cell//2)*.5; i=len(lv); sh=(.62+.38*min(1,(z+.16)/.4))*rng.uniform(.85,1.12)
        for du,dw,uu,vv in((-1,-1,0,-.5),(1,-1,.5,-.5),(1,1,.5,0),(-1,1,0,0)): lv.append(p+u*du*s+w*dw*s*h); lu.append((x0+uu*.98+.005,y0+vv*.98-.005)); ln.append((fa*.3+V((0,0,1))).normalized()); lc.append((sh*1.12,sh*1.05,sh*.8,1))
        lf.append((i,i+1,i+2,i+3))
mesh('leaves',lv,lf,lu,lc,ln); print('trunk quads',len(fs),'cards',len(lf))
bpy.ops.export_scene.gltf(filepath='street/acacia.glb',export_format='GLB',use_selection=True,export_yup=True,export_image_format='NONE',export_vertex_color='ACTIVE',export_all_vertex_colors=True)
