"""People from MakeHuman's CC0 body data, dressed and posed here."""
import sys,json,math,random; sys.path.insert(0,'/home/user/art/scripts')
import numpy as np, bpy, bmesh
D='/home/user/art/mh/src/makehuman/data/'
Vtx=[];G={};g=None
for l in open(D+'3dobjs/base.obj'):
    if l.startswith('v '): Vtx.append([float(a) for a in l.split()[1:4]])
    elif l.startswith('g '): g=l.split()[1]; G.setdefault(g,[])
    elif l.startswith('f '): G[g].append([int(a.split('/')[0])-1 for a in l.split()[1:]])
Vtx=np.array(Vtx); N=len(Vtx)
SK=json.load(open(D+'rigs/default.mhskel')); WT=json.load(open(D+'rigs/default_weights.mhw'))['weights']; B=SK['bones']; names=list(B)
W=np.zeros((N,len(names)))
for i,n in enumerate(names):
    for v,w in WT.get(n,[]): W[v,i]=w
W/=np.maximum(W.sum(1,keepdims=True),1e-9); dom=np.array(names)[W.argmax(1)]
def tgt(n):
    d=np.zeros((N,3))
    for l in open(D+'targets/macrodetails/'+n+'.target'):
        p=l.split()
        if len(p)==4 and p[0].isdigit(): d[int(p[0])]=[float(a) for a in p[1:]]
    return d
def rot(ax,deg):
    a=math.radians(deg); c,s=math.cos(a),math.sin(a); x,y,z=ax; C=1-c
    return np.array([[c+x*x*C,x*y*C-z*s,x*z*C+y*s],[y*x*C+z*s,c+y*y*C,y*z*C-x*s],[z*x*C-y*s,z*y*C+x*s,c+z*z*C]])
def pose(P,rots):
    J=lambda k: P[SK['joints'][k]].mean(0); M={}
    def mat(n):
        if n in M: return M[n]
        A=mat(B[n]['parent']) if B[n]['parent'] else np.eye(4)
        if n in rots:
            h=J(B[n]['head']); T=np.eye(4); T[:3,:3]=rots[n]; T[:3,3]=h-rots[n]@h; A=A@T
        M[n]=A; return A
    ms=np.array([mat(n) for n in names]); H=np.c_[P,np.ones(N)]; Q=np.einsum('nb,bij,nj->ni',W,ms,H)[:,:3]
    return Q
def inset(faces): return [f for f in faces]
ARM=('upperarm','lowerarm'); 
def isb(v,*pre): return any(dom[v].startswith(p) for p in pre)
HANDP=('wrist','finger','metacarpal','lowerarm'); LEG=('upperleg','lowerleg'); TORSO=('spine','clavicle','shoulder','breast','neck01'); 
def make(name,sex,age,weight,skin,top,low,shoe,kind='trousers',sleeve='short',hair='short',mode='stand',h=None,muscle='average',jacket=False,step=0):
    P=Vtx+tgt(f'african-{sex}-{age}')+tgt(f'universal-{sex}-{age}-{muscle}muscle-{weight}weight')
    X,Y,Z=(1,0,0),(0,1,0),(0,0,1); r={}
    for s,q in(('L',1),('R',-1)):
        r[f'upperarm01.{s}']=rot(X,random.uniform(-4,4)+q*step*1.2)@rot(Z,-q*(41+random.uniform(-1,3))); r[f'lowerarm01.{s}']=rot(X,-random.uniform(2,8))
        r[f'upperleg01.{s}']=rot(X,q*step); r[f'lowerleg01.{s}']=rot(X,max(0,-q*step)*.9)
        if mode=='ride': r[f'upperleg01.{s}']=rot(Y,q*14)@rot(X,-78); r[f'lowerleg01.{s}']=rot(X,84); r[f'upperarm01.{s}']=rot(X,-42)@rot(Z,-q*30); r[f'lowerarm01.{s}']=rot(X,-30)
    P=pose(P,r); body=G['body']; bm=bmesh.new(); cl=bm.loops.layers.color.new('Col')
    # vertex normals of whichever faces we use
    def normals(F):
        n=np.zeros((N,3))
        for f in F:
            a=np.cross(P[f[1]]-P[f[0]],P[f[-1]]-P[f[0]]); 
            for v in f: n[v]+=a
        return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
    y0=P[body and sorted({v for f in body for v in f})][:,1].min(); H=P[[v for f in body for v in f]][:,1].max()-y0
    def put(F,off,col,smooth=2,drop=False):
        used=sorted({v for f in F for v in f}); nn=normals(F); Q=P.copy(); o=off if callable(off) else (lambda v:off)
        for v in used: Q[v]=P[v]+nn[v]*o(v)
        nb={v:set() for v in used}
        for f in F:
            for a,b in zip(f,f[1:]+f[:1]): nb[a].add(b); nb[b].add(a)
        for _ in range(smooth):
            R=Q.copy()
            for v in used: R[v]=Q[v]*.5+Q[list(nb[v])].mean(0)*.5
            Q=R
        if drop:
            for v in used:
                if isb(v,'lowerleg02'): 
                    t=max(0,min(1,(ank+.9-Vtx[v][1])/.9)); Q[v]=Q[v]+np.array([0,-.55*t,.03*t])
        idx={v:bm.verts.new((-Q[v][0]*.1,Q[v][2]*.1,(Q[v][1]-y0)*.1)) for v in used}
        for f in F:
            try: a=bm.faces.new([idx[v] for v in f])
            except ValueError: continue
            a.smooth=True
            for l,v in zip(a.loops,f): c=col(v) if callable(col) else col; l[cl]=(*c,1)
    ank=min(Vtx[v][1] for f in G['helper-tights'] for v in f if isb(v,'lowerleg02'))
    t=G['helper-tights']; allv=np.arange(N)
    slv=TORSO+(('upperarm01','upperarm02') if sleeve=='short' else ('upperarm','lowerarm'))
    zt=lambda v:(Vtx[v][1]) 
    waist=Vtx[SK['joints'][B['spine05']['head']]].mean(0)[1]
    hem=waist+.12
    topf=[f for f in t if all(zt(v)>hem and (isb(v,*slv) or not isb(v,'upperarm','lowerarm','wrist','finger','metacarpal','head','neck02','neck03')) for v in f)]
    legf=[f for f in t if all((isb(v,*LEG,'pelvis','spine05','spine04','root') and zt(v)<waist+.95) for v in f)]
    def fold(v): p=P[v]; return .045*math.sin(p[1]*3.1+p[0]*2.3+p[2]*1.7)*math.sin(p[1]*1.3+1)
    def tcol(v):
        c=top; f=.93+.9*fold(v)
        if jacket and abs(Vtx[v][0])<.28 and Vtx[v][2]>.4: c=(.55,.55,.54)
        return tuple(a*f for a in c)
    put(topf,lambda v:(.16 if not jacket else .24)+fold(v)+(.10 if zt(v)<waist+.8 else 0),tcol)
    if kind=='skirt': 
        kn=Vtx[SK['joints'][B['lowerleg01.L']['head']]].mean(0)[1]
        put([f for f in G['helper-skirt'] if all(Vtx[v][1]>kn-.9 for v in f)],.12,lambda v:tuple(a*(.93+fold(v)) for a in low))
    else: put(legf,lambda v:.13+fold(v)*1.3+(.10 if isb(v,'lowerleg02') else 0),lambda v:tuple(a*(.92+fold(v)) for a in low),2,True)
    # skin that still shows, plus shoes and close-cropped hair
    eye=Vtx[SK['joints'][B['eye.L']['head']]].mean(0) if 'eye.L' in B else np.array([.3,7.2,.9]); htop=Vtx[[v for f in body for v in f]][:,1].max()
    def scalp(v):
        p=Vtx[v]; a=(p[1]-eye[1])/(htop-eye[1]); return p[1]>eye[1]-.35 and (a>.60 or (p[2]<eye[2]-.75 and a>-.35-(0) ) and not(abs(p[0])>.70 and a<.12 and p[2]>eye[2]-1.35)) and isb(v,'head','neck03') and a>-.5
    show=[]; shoes=[]; hr=[]
    for f in body:
        if all(isb(v,'foot','toe') for v in f): shoes.append(f); continue
        cov=all(isb(v,*slv) and not isb(v,'neck','clavicle') or (isb(v,'pelvis','spine')) for v in f) or (all(isb(v,'upperleg01','upperleg02','pelvis') for v in f)) or (kind!='skirt' and all(isb(v,*LEG) and zt(v)>ank+.7 for v in f))
        if cov: continue
        show.append(f)
        if all(scalp(v) for v in f): hr.append(f)
    def skc(v):
        p=Vtx[v]; c=np.array(skin); 
        if isb(v,'head','oris','levator','jaw','special','tongue'):
            if abs(p[1]-(eye[1]+.24))<.06 and .10<abs(p[0])<.52 and p[2]>eye[2]-.15: c=c*.25
        if dom[v].startswith('oris'): c=c*np.array([.82,.62,.62])
        return tuple(c)
    put(show,0,skc,0); put(shoes,.12,shoe,7)
    for e in('helper-l-eye','helper-r-eye'): 
        cz=P[[v for f in G[e] for v in f]]; c0=cz.mean(0); zmax=cz[:,2].max(); put(G[e],0,lambda v:(.02,.012,.01) if np.hypot(P[v][0]-c0[0],P[v][1]-c0[1])<.075 and P[v][2]>c0[2] else (.55,.52,.48),0)
    if hair in('short','braids'): put(hr,lambda v:.05,(.012,.010,.009),1)
    def dome(rx,ry,rz,up,back,col,cut):
        hc=P[[v for f in hr for v in f]].mean(0); c=(-hc[0]*.1,(hc[2]-back)*.1,(hc[1]+up-y0)*.1); g=bmesh.ops.create_uvsphere(bm,u_segments=18,v_segments=12,radius=1)['verts']
        for v in g: v.co=(v.co.x*rx,v.co.y*ry,v.co.z*rz)
        bmesh.ops.delete(bm,geom=[v for v in g if v.co.z<cut(v.co.y)],context='VERTS'); g=[v for v in g if v.is_valid]
        for v in g: v.co=(v.co.x+c[0],v.co.y+c[1],v.co.z+c[2])
        for f in {f for v in g for f in v.link_faces}:
            f.smooth=True
            for l in f.loops: l[cl]=(*col,1)
    if hair=='afro': put(hr,.05,(.013,.010,.009),1); dome(.106,.118,.108,-.05,.12,(.016,.012,.010),lambda y:-.03+max(0,y)*.75)
    if hair=='braids':
        put([f for f in G['helper-hair'] if all(Vtx[v][2]<eye[2]-.55 and Vtx[v][1]>eye[1]-2.4 for v in f)],-.02,(.014,.010,.009),1)
    if hair=='cap': put(hr,lambda v:.11,(.03,.045,.10),2)
    if hair=='helmet':
        dome(.128,.150,.135,-.12,.0,(.42,.03,.02),lambda y:-.075+max(0,y)*.75)
    bm.normal_update()
    ztop=H*.1
    for f in bm.faces:
        for l in f.loops: n=l.vert.normal; a=.66+.34*(n.z*.5+.5); c=l[cl]; l[cl]=(c[0]*a,c[1]*a,c[2]*a,1)
    s=(h/ztop) if h else 1; bmesh.ops.scale(bm,vec=(s,)*3,verts=bm.verts)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active=o; tris=sum(len(p.vertices)-2 for p in me.polygons)
    # keep the face detailed: decimate everything else harder
    vg=o.vertex_groups.new(name='d'); zc=max(v.co.z for v in me.vertices)-.27; vg.add([v.index for v in me.vertices if v.co.z<zc],1.0,'REPLACE'); vg.add([v.index for v in me.vertices if v.co.z>=zc],.35,'REPLACE')
    d=o.modifiers.new('d','DECIMATE'); d.ratio=min(1,TARGET/tris); d.vertex_group='d'; bpy.ops.object.modifier_apply(modifier='d')
    m=bpy.data.materials.get('people'); me.materials.append(m); print(name,'was',tris,'now',sum(len(p.vertices)-2 for p in o.data.polygons),'height',round(max(v.co.z for v in o.data.vertices),2)); return o
TARGET=4200
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(5); O='/home/user/art/out/'
    m=bpy.data.materials.new('people'); m.use_nodes=True; a=m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'; bs=m.node_tree.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value=.75; m.node_tree.links.new(a.outputs[0],bs.inputs['Base Color'])
    S=[(.20,.095,.052),(.28,.14,.080),(.155,.074,.042),(.34,.18,.105)]; blk=(.02,.02,.022); brn=(.09,.045,.022); wht=(.55,.55,.53)
    ps=[make('p0','male','young','average',S[0],(.05,.058,.08),(.045,.05,.07),blk,sleeve='long',jacket=True,step=5,h=1.77),
        make('p1','male','young','average',S[1],(.36,.045,.05),(.05,.075,.14),wht,hair='cap',step=-9,h=1.74),
        make('p2','female','old','max',S[2],(.52,.30,.05),(.10,.04,.12),brn,kind='skirt',hair='braids',h=1.62),
        make('p3','female','young','average',S[1],(.62,.60,.55),(.03,.035,.05),brn,hair='braids',sleeve='long',step=7,h=1.66),
        make('p4','male','old','average',S[0],(.36,.42,.46),(.14,.105,.066),brn,step=-4,h=1.71),
        make('p5','female','young','average',S[3],(.06,.17,.33),(.25,.06,.05),blk,kind='skirt',hair='afro',h=1.63),
        make('p6','male','young','max',S[2],(.11,.20,.12),(.05,.05,.055),blk,step=6,h=1.75),
        make('p7','female','child','average',S[1],(.55,.56,.56),(.03,.10,.07),blk,kind='skirt',hair='short',h=1.36)]
    rider=make('rider','male','young','average',S[0],(.70,.24,.03),(.05,.06,.09),blk,sleeve='long',hair='helmet',mode='ride')
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ps+[rider]]
    bpy.ops.export_scene.gltf(filepath=O+'people.glb',export_format='GLB',use_selection=True,export_vertex_color='ACTIVE',export_image_format='NONE')
    ps.append(rider)
    for i,o in enumerate(ps): o.location.x=i*.72-2.9; o.rotation_euler.z=math.pi+(-.5 if i%2 else .4)
    sc=bpy.context.scene; w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.5,.6,.75,1); w.node_tree.nodes['Background'].inputs[1].default_value=.9; l=bpy.data.lights.new('s','SUN'); l.energy=3.5; q=bpy.data.objects.new('s',l); q.rotation_euler=(.8,-.4,0); sc.collection.objects.link(q)
    c=bpy.data.objects.new('c',bpy.data.cameras.new('c')); c.location=(0,-7,1.2); c.rotation_euler=(math.pi/2-.03,0,0); c.data.lens=38; sc.collection.objects.link(c); sc.camera=c; sc.render.engine='CYCLES'; sc.cycles.samples=16; sc.cycles.use_denoising=True; sc.render.resolution_x,sc.render.resolution_y=1600,560; sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='JPEG'; sc.render.filepath='/tmp/people.jpg'; bpy.ops.render.render(write_still=True)
