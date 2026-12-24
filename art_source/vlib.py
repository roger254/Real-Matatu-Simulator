"""Vehicle modelling helpers for Blender. x = width, +y = front, z = up. Features are built flat, then one shared bend shapes everything."""
import bpy, bmesh, math
from mathutils import Vector as V, Matrix
CELLS=['glass','black','chrome','lamp','tail','amber','rubber','rim','dark','white','yellow','red','blue','pink','grille','plate']
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def fillet(pts,seg=5):
    """pts: (a,b[,radius]) -> rounded outline"""
    out=[];n=len(pts)
    for i,p in enumerate(pts):
        r=p[2] if len(p)>2 else 0; c=V(p[:2]); a=V(pts[i-1][:2]); b=V(pts[(i+1)%n][:2])
        if r<=0: out.append(c); continue
        u=(a-c).normalized(); w=(b-c).normalized(); ang=u.angle(w)
        t=min(r/math.tan(ang/2),(a-c).length*.49,(b-c).length*.49); r2=t*math.tan(ang/2)
        o=c+(u+w).normalized()*(r2/math.sin(ang/2)); s=c+u*t-o; e=c+w*t-o
        tot=s.angle_signed(e) if hasattr(s,'angle_signed') else 0
        for k in range(seg+1):
            f=k/seg; q=s.lerp(e,f); q=q.normalized()*r2 if q.length>1e-9 else q; out.append(o+q)
    return out
def rect(a0,b0,a1,b1,r=0): return fillet([(a0,b0,r),(a1,b0,r),(a1,b1,r),(a0,b1,r)],4)
def obj(name,bm):
    m=bpy.data.meshes.new(name); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(m); bm.free()
    o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o); return o
def prism(outline,frame,d0,d1,name='p'):
    """outline in (a,b); frame = (origin, A, B, N)."""
    o,A,B,N=frame; bm=bmesh.new()
    lo=[bm.verts.new(o+A*p[0]+B*p[1]+N*d0) for p in outline]; hi=[bm.verts.new(o+A*p[0]+B*p[1]+N*d1) for p in outline]
    bm.faces.new(lo); bm.faces.new(hi); n=len(lo)
    for i in range(n): bm.faces.new((lo[i],lo[(i+1)%n],hi[(i+1)%n],hi[i]))
    return obj(name,bm)
def ring(outline,frame,width,d,name='ring'):
    """flat band just inside an outline"""
    o,A,B,N=frame; c=sum((V(p) for p in outline),V((0,0)))/len(outline); bm=bmesh.new(); n=len(outline); L=[];H=[]
    for i,p in enumerate(outline):
        a=V(outline[i-1]);b=V(outline[(i+1)%n]); t=(b-a).normalized(); nn=V((-t.y,t.x)); 
        if nn.dot(c-V(p))<0: nn=-nn
        q=V(p)+nn*width; L.append(bm.verts.new(o+A*p[0]+B*p[1]+N*d)); H.append(bm.verts.new(o+A*q[0]+B*q[1]+N*d))
    for i in range(n): bm.faces.new((L[i],L[(i+1)%n],H[(i+1)%n],H[i]))
    ob=obj(name,bm)
    for f in ob.data.polygons:
        if f.normal.dot(N)<0: f.flip()
    return ob
def side(w,s): return (V((s*w,0,0)),V((0,1,0)),V((0,0,1)),V((s,0,0)))
def slope(p,q):
    """plane across the vehicle through profile points p,q (y,z); A = x, B = along the slope from p"""
    p=V((0,p[0],p[1]));q=V((0,q[0],q[1]));B=(q-p).normalized();A=V((1,0,0));N=A.cross(B)
    return (p,A,B,N),(q-p).length
def outward(fr,ref):
    o,A,B,N=fr
    return (o,A,B,N if N.dot(o-ref)>0 else -N)
def boolean(o,cut):
    m=o.modifiers.new('b','BOOLEAN'); m.object=cut; m.operation='DIFFERENCE'; m.solver='EXACT'
    bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier='b'); bpy.data.objects.remove(cut)
class Veh:
    def __init__(s,name): s.name=name; s.parts=[]; s.body=None
    def hull(s,profile,w,bevel=.07,seg=3):
        out=fillet(profile,5); s.w=w; s.profile=out
        ys=[p[0] for p in out]; zs=[p[1] for p in out]; s.mid=V((0,(min(ys)+max(ys))/2,(min(zs)+max(zs))/2)); s.box=(min(ys),max(ys),min(zs),max(zs))
        o=prism(out,side(0,1),-w,w,'body'); bm=bmesh.new(); bm.from_mesh(o.data)
        E=[e for e in bm.edges if abs(abs(e.verts[0].co.x)-w)<1e-5 and abs(e.verts[0].co.x-e.verts[1].co.x)<1e-5]
        bmesh.ops.bevel(bm,geom=E,offset=bevel,segments=seg,profile=.5,affect='EDGES',clamp_overlap=True); bm.to_mesh(o.data); bm.free(); s.body=o
        return s
    def add(s,o,cell):
        s.parts.append((o,cell)); return o
    def arch(s,y,r,z,depth=.3):
        pts=[(y+math.cos(a)*r,z+math.sin(a)*r) for a in [i*math.tau/20 for i in range(20)]]
        for sg in (-1,1):
            boolean(s.body,prism(pts,side(s.w,sg),-depth,.2))
            # dark liner
            fr=side(s.w,sg); bm=bmesh.new(); o,A,B,N=fr; q=[(y+math.cos(a)*(r+.004),z+math.sin(a)*(r+.004)) for a in [i*math.pi/12 for i in range(13)]]
            lo=[bm.verts.new(o+A*p[0]+B*p[1]+N*(-depth)) for p in q]; hi=[bm.verts.new(o+A*p[0]+B*p[1]+N*(-.035)) for p in q]
            for i in range(12): bm.faces.new((lo[i],hi[i],hi[i+1],lo[i+1]))
            bm.faces.new(lo); L=obj('liner',bm)
            for f in L.data.polygons:
                want=V((0,y,z))-f.center; want.x=0
                if f.normal.dot(want if want.length>.05 else N)<0: f.flip()
            s.add(L,'dark'); s.add(ring([(y+math.cos(a)*(r+.03),z+math.sin(a)*(r+.03)) for a in [i*math.pi/14-.15 for i in range(18)]]+[],fr,.0,.003),'black') if False else None
    def window(s,outline,frame,rubber=.022,depth=.022,cell='glass'):
        boolean(s.body,prism(outline,frame,-depth,.12))
        o,A,B,N=frame; g=ring(outline,frame,rubber,-.004); s.add(g,'black')
        inner=prism(outline,frame,-depth-.004,-.011) if cell!='@W' else prism(outline,frame,-depth-.004,-.011); s.add(inner,cell)
    def sides(s,outline,**k):
        for sg in (-1,1): s.window(outline,side(s.w,sg),**k)
    def plate(s,outline,frame,d0,d1,cell,bev=0):
        o=prism(outline,frame,d0,d1)
        if bev:
            bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bev,segments=1,affect='EDGES',clamp_overlap=True); bm.to_mesh(o.data); bm.free()
        return s.add(o,cell)
    def cube(s,c,size,cell,bev=.01,rot=None):
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); 
        for v in bm.verts: v.co=V((v.co.x*size[0],v.co.y*size[1],v.co.z*size[2]))
        if bev: bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bev,segments=1,affect='EDGES',clamp_overlap=True)
        if rot: bmesh.ops.transform(bm,matrix=rot,verts=bm.verts)
        bmesh.ops.translate(bm,vec=V(c),verts=bm.verts); return s.add(obj('c',bm),cell)
    def tube(s,pts,r,cell,sides=6):
        bm=bmesh.new(); prev=None; P=[V(p) for p in pts]
        for i,p in enumerate(P):
            t=((P[i+1]-p) if i==0 else (p-P[i-1]) if i==len(P)-1 else (P[i+1]-P[i-1])).normalized(); u=t.orthogonal().normalized() if prev is None else (U-t*U.dot(t)).normalized(); U=u; w=t.cross(u)
            R=[bm.verts.new(p+(u*math.cos(a)+w*math.sin(a))*r) for a in [k*math.tau/sides for k in range(sides)]]
            if prev: [bm.faces.new((prev[k],prev[(k+1)%sides],R[(k+1)%sides],R[k])) for k in range(sides)]
            else: bm.faces.new(R)
            prev=R
        bm.faces.new(prev); return s.add(obj('t',bm),cell)
    def finish(s,bend,atlas,step=.17,auto=32):
        """slice, assign UVs in flat space, bend, join. atlas(axis,p)->uv for paint"""
        me=s.body.data; bm=bmesh.new(); bm.from_mesh(me)
        y0,y1,z0,z1=s.box
        def cut(co,no):
            bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),dist=1e-4,plane_co=co,plane_no=no)
        k=y0+step
        while k<y1: cut(V((0,k,0)),V((0,1,0))); k+=step
        k=z0+step*.8
        while k<z1: cut(V((0,0,k)),V((0,0,1))); k+=step*.8
        for f in (-.75,-.45,-.15,.15,.45,.75): cut(V((s.w*f,0,0)),V((1,0,0)))
        bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0008); bmesh.ops.dissolve_degenerate(bm,edges=bm.edges,dist=.0008)
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bm.normal_update(); bm.to_mesh(me); bm.free()
        mats={}
        for n in ('paint','trim'): mats[n]=bpy.data.materials.new(n)
        me.materials.clear(); me.materials.append(mats['paint']); me.materials.append(mats['trim'])
        uv=me.uv_layers.new(name='UVMap')
        for f in me.polygons:
            n=f.normal; ax='L' if n.x<-.6 else 'R' if n.x>.6 else 'F' if n.y>.75 else 'B' if n.y<-.75 else 'T' if n.z>-.3 else 'U'
            f.material_index=0
            for l in f.loop_indices: uv.data[l].uv=atlas(ax,me.vertices[me.loops[l].vertex_index].co)
        for o,cell in s.parts:
            m=o.data; m.materials.append(mats['paint']); m.materials.append(mats['trim']); u=m.uv_layers.new(name='UVMap')
            c=CELLS.index(cell) if not callable(cell) and cell!='paint' and not cell.startswith('@') else None
            # long pieces need cuts so they follow the bend
            b2=bmesh.new(); b2.from_mesh(m)
            ys=[v.co.y for v in b2.verts]; xs=[v.co.x for v in b2.verts]
            for a,lo,hi in ((1,min(ys),max(ys)),(0,min(xs),max(xs))):
                if hi-lo>.45:
                    no=V((0,0,0)); no[a]=1; q=lo+.3
                    while q<hi-.05: bmesh.ops.bisect_plane(b2,geom=list(b2.verts)+list(b2.edges)+list(b2.faces),dist=1e-4,plane_co=no*q,plane_no=no); q+=.3
            b2.normal_update(); b2.to_mesh(m); b2.free(); u=m.uv_layers['UVMap']
            for f in m.polygons:
                f.material_index=1 if c is not None else 0
                for l in f.loop_indices:
                    if c is not None: u.data[l].uv=((c%4+.5)/4,1-(c//4+.5)/4)
                    else:
                        n=f.normal; ax=cell[1:] if cell.startswith('@') else ('L' if n.x<-.6 else 'R' if n.x>.6 else 'T')
                        u.data[l].uv=atlas(ax,m.vertices[m.loops[l].vertex_index].co)
        obs=[s.body]+[o for o,_ in s.parts]
        for o in obs:
            for v in o.data.vertices: v.co=bend(v.co.copy())
        bpy.ops.object.select_all(action='DESELECT')
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active=s.body; bpy.ops.object.join(); o=s.body; o.name=s.name; o.data.name=s.name
        # joined duplicates of the two materials collapse to two slots
        names=[m.name.split('.')[0] for m in o.data.materials]; idx=[0 if names[p.material_index]=='paint' else 1 for p in o.data.polygons]
        o.data.materials.clear(); o.data.materials.append(mats['paint']); o.data.materials.append(mats['trim'])
        for p,i in zip(o.data.polygons,idx): p.material_index=i
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(auto)); return o
def smooth(a,b,x):
    t=max(0,min(1,(x-a)/(b-a))); return t*t*(3-2*t)
def wheel(name,r=.32,w=.2,holes=8,alloy=False):
    """axis along x, outer face at +x"""
    bm=bmesh.new(); N=28; uv=bm.loops.layers.uv.new('UVMap')
    def lathe(pts,cell):
        c=CELLS.index(cell); R=[]
        for x,q in pts: R.append([bm.verts.new((x,math.cos(k*math.tau/N)*q,math.sin(k*math.tau/N)*q)) for k in range(N)])
        for a,b in zip(R,R[1:]):
            for k in range(N):
                f=bm.faces.new((a[k],a[(k+1)%N],b[(k+1)%N],b[k])); f.smooth=True
                for l in f.loops: l[uv].uv=((c%4+.5)/4,1-(c//4+.5)/4)
    R0=r*.66
    lathe([(-w/2,R0),(-w/2,r*.93),(-w/2+.02,r*.985),(-w*.2,r),(w*.2,r),(w/2-.02,r*.985),(w/2,r*.93),(w/2-.004,r*.8),(w/2-.02,R0)],'rubber')
    lathe([(w/2-.02,R0),(w/2-.008,R0*.97),(w/2-.03,R0*.9),(w/2-.075,R0*.86),(w/2-.055,R0*.6),(w/2-.03,R0*.42),(w/2-.028,R0*.3),(w/2-.008,R0*.26),(w/2-.004,.001)],'rim')
    for k in range(holes):
        a=k*math.tau/holes; c=V((w/2-.058,math.cos(a)*R0*.72,math.sin(a)*R0*.72)); vs=[bm.verts.new(c+V((0,math.cos(b)*R0*.1,math.sin(b)*R0*.1))) for b in [j*math.tau/8 for j in range(8)]]
        f=bm.faces.new(vs); i=CELLS.index('dark')
        for l in f.loops: l[uv].uv=((i%4+.5)/4,1-(i//4+.5)/4)
    for k in range(5):
        a=k*math.tau/5; c=V((w/2-.02,math.cos(a)*R0*.36,math.sin(a)*R0*.36)); 
        bmesh.ops.create_cone(bm,segments=6,radius1=.012,radius2=.012,depth=.02,cap_ends=True,matrix=Matrix.Translation(c)@Matrix.Rotation(math.pi/2,4,'Y'))
    m=bpy.data.meshes.new(name); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); i=CELLS.index('chrome')
    for f in bm.faces:
        for l in f.loops:
            if l[uv].uv.length<1e-6: l[uv].uv=((i%4+.5)/4,1-(i//4+.5)/4)
    bm.to_mesh(m); bm.free(); m.materials.append(bpy.data.materials.get('trim') or bpy.data.materials.new('trim')); o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o)
    return o
def export(path,obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT',export_image_format='NONE',export_apply=True)
