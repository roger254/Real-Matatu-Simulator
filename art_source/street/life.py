"""Fruit stall with an umbrella, and a smaller crate-top seller. Plain vertex colours with painted shade."""
import bpy,bmesh,math,random
from mathutils import Vector as V, Matrix, Quaternion
bpy.ops.wm.read_factory_settings(use_empty=True)
def make(name,fn,seed):
    r=random.Random(seed); bm=bmesh.new(); col=bm.loops.layers.float_color.new('Col')
    def paint(verts,c,shade=None,smooth=False):
        S=set(verts)
        for f in {f for v in verts for f in v.link_faces if all(x in S for x in f.verts)}:
            f.smooth=smooth
            for l in f.loops:
                k=shade(l.vert.co) if shade else 1; l[col]=(c[0]*k,c[1]*k,c[2]*k,1)
    def box(c,s,colr,rot=0,shade=None):
        v=bmesh.ops.create_cube(bm,size=1,matrix=Matrix.Translation(c)@Matrix.Rotation(rot,4,'Z')@Matrix.Diagonal((*s,1)))['verts']; paint(v,colr,shade)
    def rod(a,b,rad,c,n=8):
        a,b=V(a),V(b); d=b-a; v=bmesh.ops.create_cone(bm,segments=n,radius1=rad,radius2=rad,depth=d.length,cap_ends=True,matrix=Matrix.Translation((a+b)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4())['verts']; paint(v,c,smooth=True)
    def heap(x,y,z,R,rad,c,stretch=1):
        lay=0; n=int(R/rad)
        while n>0:
            for i in range(n):
                for j in range(n):
                    p=V((x+(i-(n-1)/2)*rad*1.95,y+(j-(n-1)/2)*rad*1.95,z+rad+lay*rad*1.45))+V((r.uniform(-1,1),r.uniform(-1,1),0))*rad*.12
                    k=r.uniform(.75,1.15); v=bmesh.ops.create_icosphere(bm,subdivisions=1 if rad<.05 else 2,radius=rad,matrix=Matrix.Translation(p)@Quaternion((0,0,1),r.uniform(0,6)).to_matrix().to_4x4()@Matrix.Diagonal((stretch,1,1,1)))['verts']; z0=p.z
                    paint(v,tuple(q*k for q in c),lambda co:.45+.55*min(1,max(0,(co.z-z0)/rad*.5+.6)),True)
            n-=1; lay+=1
    def brolly(c,R,h,c1,c2):
        c=V(c); rod((c.x,c.y,0),(c.x,c.y,h+.05),.022,(.35,.35,.36)); N=8
        for i in range(N):
            a0,a1=i*math.tau/N,(i+1)*math.tau/N; top=c+V((0,0,h)); prev=None; K=(c1 if i%2 else c2)
            for t in (.0,.4,.75,1.0,1.02):
                z=h-.62*t**1.6-(.10 if t>1 else 0); e=min(t,1)*R; w=[]
                for q in range(4):
                    a=a0+(a1-a0)*q/3; sag=.05*t*math.sin(math.pi*q/3); w.append(bm.verts.new(c+V((math.cos(a)*e*(1-sag),math.sin(a)*e*(1-sag),z-sag*.6))))
                if prev:
                    for q in range(3):
                        f=bm.faces.new((prev[q],w[q],w[q+1],prev[q+1])); f.smooth=True; f.normal_update()
                        for l in f.loops: l[col]=(*[x*(.8+.2*t) for x in K],1)
                prev=w
    fn(box,rod,heap,brolly,r)
    m=bpy.data.meshes.new(name); bm.to_mesh(m); bm.free(); m.materials.append(bpy.data.materials.new('mat')); m.color_attributes.active_color=m.color_attributes[0]; o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o); print('TRI',name,sum(len(p.vertices)-2 for p in m.polygons)); return o
WOOD=(.20,.12,.065); RED=(.55,.035,.02); MANGO=(.75,.30,.04); AVO=(.05,.10,.025); LIME=(.25,.42,.05); ONION=(.42,.08,.14); POT=(.42,.27,.13)
def table(box,rod,x,y,w,d,h,c=WOOD):
    n=int(w/.16)
    for i in range(n): box((x-w/2+(i+.5)*w/n,y,h),(w/n-.012,d,.035),tuple(q*(.8+.4*((i*7)%5)/5) for q in c))
    for a in(-1,1):
        for b in(-1,1): rod((x+a*(w/2-.08),y+b*(d/2-.08),0),(x+a*(w/2-.08),y+b*(d/2-.08),h),.028,c,6)
    box((x,y-d/2+.05,h*.45),(w-.1,.04,.07),c); box((x,y+d/2-.02,h+.05),(w,.03,.10),c); box((x,y-d/2+.02,h+.05),(w,.03,.10),c)
def fruit(box,rod,heap,brolly,r):
    table(box,rod,0,0,2.1,1.0,.72)
    for i,(c,rad,st) in enumerate(((RED,.036,1),(MANGO,.055,1.25),(AVO,.052,1.3),(LIME,.04,1),(ONION,.04,1))): heap(-.83+i*.415,-.22,.74,.17,rad,c,st); heap(-.83+i*.415,.24,.74,.15,rad,(RED,MANGO,LIME,ONION,POT)[(i+2)%5],1)
    for i,c in enumerate(((.02,.10,.28),(.42,.05,.03),(.03,.20,.08))): box((-.9+i*.52,-.86,.16),(.46,.34,.32),c,r.uniform(-.1,.1)); heap(-.9+i*.52,-.86,.31,.16,.045,(MANGO,POT,RED)[i])
    brolly((.1,.25,0),1.45,2.35,(.60,.03,.03),(.72,.70,.62))
def small(box,rod,heap,brolly,r):
    table(box,rod,0,0,1.3,.75,.62,(.10,.16,.22))
    for i in range(5):
        for j in range(3): box((-.52+i*.26,-.24+j*.24,.70),(.2,.16,.12+.05*((i+j)%3)),((.55,.05,.04),(.7,.5,.05),(.05,.2,.5),(.6,.6,.58),(.08,.35,.12))[(i*2+j)%5],r.uniform(-.1,.1))
    box((.95,.1,.2),(.36,.36,.4),(.05,.18,.32)); brolly((0,.3,0),1.15,2.2,(.03,.13,.36),(.70,.52,.05))
make('stall_fruit',fruit,1); make('stall_small',small,2)
bpy.ops.export_scene.gltf(filepath='street/stalls.glb',export_format='GLB',export_yup=True,export_image_format='NONE',export_vertex_color='ACTIVE',export_all_vertex_colors=True)
