"""Roadside animals, all our own: blender -b -P animals.py [-- names]   Writes assets/models/animals.glb and assets/tex/animals.jpg.
Each one is a set of round shapes melted together, turned into a light mesh, and painted from the same shapes. Forward is +y, metres."""
import sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy,bmesh,numpy as np,openvdb
from paint2d import *
OUT=os.path.join(H,'..','assets',''); A_=np.array
class Beast:
    def __init__(s,name,step,limit=2400,flat=.86): s.name,s.step,s.limit,s.flat=name,step,limit,flat; s.p=[]
    def cone(s,a,b,ra,rb,tag='skin',k=.03,flat=None): s.p.append(('c',A_(a,float),A_(b,float),ra,rb,tag,k,flat or 1.0)); return s
    def ball(s,c,r,tag='skin',k=.03,axes=None): s.p.append(('e',A_(c,float),A_(r,float),axes,0,tag,k,1.0)); return s
    def path(s,pts,tag='skin',k=.03):
        for a,b in zip(pts,pts[1:]): s.cone(a[:3],b[:3],a[3],b[3],tag,k)
        return s
    def one(s,q,P):
        if q[0]=='c':
            a,b,ra,rb,f=q[1],q[2],q[3],q[4],q[7]; P=P/np.array([f,1,1]); a=a/np.array([f,1,1]); b=b/np.array([f,1,1]); d=b-a; t=np.clip(((P-a)@d)/(d@d+1e-9),0,1); return (np.linalg.norm(P-a-t[...,None]*d,axis=-1)-(ra+(rb-ra)*t))*f
        v=P-q[1]; v=v@A_(q[3],float).T if q[3] is not None else v; k=np.linalg.norm(v/q[2],axis=-1); return (k-1)*q[2].min()*np.where(k>1,1,1)
    def dist(s,P,tags=False):
        D=None; T={}
        for q in s.p:
            d=s.one(q,P); T[q[5]]=np.minimum(T.get(q[5],9),d)
            if D is None: D=d; continue
            h=np.clip(.5+.5*(D-d)/q[6],0,1); D=D*(1-h)+d*h-q[6]*h*(1-h)
        return (D,T) if tags else D
    def mesh(s):
        lo=np.min([np.minimum(q[1],q[2] if q[0]=='c' else q[1]-q[2].max())-(max(q[3],q[4]) if q[0]=='c' else 0) for q in s.p],0)-.08; hi=np.max([np.maximum(q[1],q[2] if q[0]=='c' else q[1]+q[2].max())+(max(q[3],q[4]) if q[0]=='c' else 0) for q in s.p],0)+.08
        n=np.ceil((hi-lo)/s.step).astype(int); ax=[lo[i]+np.arange(n[i])*s.step for i in range(3)]; G=np.stack(np.meshgrid(*ax,indexing='ij'),-1); D=s.dist(G.reshape(-1,3)).reshape(n)
        g=openvdb.FloatGrid(1.0); g.copyFromArray(D.astype(np.float32)); pts,quads=g.convertToQuads(isovalue=0.0); V=pts*s.step+lo
        me=bpy.data.meshes.new(s.name); me.from_pydata(V.tolist(),[],quads.tolist()); o=bpy.data.objects.new(s.name,me); bpy.context.collection.objects.link(o); s.o=o
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
        bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.triangulate(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
        m=o.modifiers.new('d','DECIMATE'); m.ratio=s.limit/len(me.polygons); m.use_symmetry=True; m.symmetry_axis='X'; bpy.ops.object.modifier_apply(modifier='d')
        while len(o.data.polygons)>2490: m=o.modifiers.new('d','DECIMATE'); m.ratio=.97; bpy.ops.object.modifier_apply(modifier='d')
        me=o.data; P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3); N=s.grad(P); P-=N*s.dist(P)[:,None]*.9; me.vertices.foreach_set('co',P.ravel()); me.update()
        for f in me.polygons: f.use_smooth=True
        me.normals_split_custom_set_from_vertices(N.tolist())
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(70),island_margin=.012); bpy.ops.object.mode_set(mode='OBJECT'); print('BUILT',s.name,len(me.polygons),'triangles, height %.2f'%(P[:,2].max()-P[:,2].min()),'lowest %.3f'%P[:,2].min()); return o
    def grad(s,P):
        e=.006; N=np.stack([s.dist(P+d)-s.dist(P-d) for d in np.eye(3)*e],-1); return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
def legs(b,H,w,yf,yr,zf,zr,r,hoof='hoof',k=.04):
    """four legs: r is the thickness of the shin; everything else follows"""
    for s in(-1,1):
        b.cone((s*w*.9,yf,zf),(s*w,yf-.04*H,.56*H),r*3.0,r*2.0,'skin',.08).path([(s*w,yf-.04*H,.56*H,r*2.0),(s*w*.96,yf,.31*H,r*1.32),(s*w*.96,yf,.27*H,r*1.25),(s*w*.94,yf-.01*H,.09*H,r),(s*w*.94,yf+.012*H,.045*H,r*1.2)],'leg',k)
        b.cone((s*w*.94,yf+.012*H,.045*H),(s*w*.94,yf+.028*H,r*1.2),r*1.15,r*1.45,hoof,.01)
        b.cone((s*w*.8,yr,zr),(s*w*1.02,yr+.09*H,.58*H),r*4.4,r*2.7,'skin',.09).path([(s*w*1.02,yr+.09*H,.58*H,r*2.7),(s*w,yr-.075*H,.36*H,r*1.45),(s*w,yr-.075*H,.32*H,r*1.3),(s*w*.96,yr-.03*H,.09*H,r),(s*w*.96,yr-.01*H,.045*H,r*1.2)],'leg',k)
        b.cone((s*w*.96,yr-.01*H,.045*H),(s*w*.96,yr+.008*H,r*1.2),r*1.15,r*1.45,hoof,.01)
def face(b,c,r,out,fwd=(0,1,0)):
    for s in(-1,1): b.ball((s*c[0],c[1],c[2]),(r,r,r),'eye',.004)
def ears(b,c,size,droop,back=0.0):
    """a flat leaf each side: size = length, height, thickness"""
    for s in(-1,1):
        a=A_([s*math.cos(droop),-back,-math.sin(droop)]); a/=np.linalg.norm(a); f=A_([0,1.0,0]); f=f-a*(f@a); f/=np.linalg.norm(f); u=np.cross(a,f); b.ball(A_([s*c[0],c[1],c[2]])+a*size[0]*.8,(size[0],size[1],size[2]),'ear',.012,[a,u,f])
def cow():
    b=Beast('cow',.021); Hh=1.34
    b.cone((0,.42,.92),(0,-.62,.95),.335,.30,flat=.80).ball((0,-.08,.80),(.33,.52,.30),k=.12).ball((0,.52,.84),(.23,.26,.34),k=.10).ball((0,-.70,1.08),(.22,.20,.17),k=.10).ball((0,.36,1.27),(.10,.19,.13),k=.10)
    b.cone((0,.58,1.06),(0,1.02,1.22),.22,.145,k=.10,flat=.75).cone((0,.60,.72),(0,.95,1.02),.10,.06,k=.10,flat=.4)
    b.cone((0,1.06,1.27),(0,1.42,1.02),.135,.088,'head',.05).cone((0,1.36,1.04),(0,1.44,1.0),.092,.088,'nose',.03).ball((0,1.07,1.36),(.12,.09,.07),'head',.05)
    legs(b,Hh,.19,.50,-.66,.88,.95,.041)
    ears(b,(.11,1.05,1.30),(.115,.055,.022),.18)
    for s in(-1,1): b.path([(s*.08,1.06,1.39,.030),(s*.20,1.07,1.46,.026),(s*.25,1.12,1.58,.018),(s*.22,1.15,1.68,.008)],'horn',.01)
    b.path([(0,-.90,1.12,.035),(0,-.97,.98,.024),(0,-.97,.62,.017),(0,-.97,.56,.030),(0,-.96,.40,.022)],'tail',.02).ball((0,-.42,.62),(.12,.15,.11),'udder',.05); face(b,(.098,1.17,1.255),.026,.9); return b
def goat():
    b=Beast('goat',.0135); Hh=.74
    b.cone((0,.22,.52),(0,-.27,.53),.165,.155,flat=.82).ball((0,-.03,.46),(.17,.27,.155),k=.07).ball((0,.27,.50),(.12,.12,.17),k=.06)
    b.cone((0,.28,.60),(0,.42,.80),.105,.068,k=.06).cone((0,.42,.84),(0,.60,.74),.066,.036,'head',.03).cone((0,.585,.742),(0,.605,.735),.038,.036,'nose',.015).cone((0,.53,.71),(0,.53,.60),.022,.008,'beard',.02)
    legs(b,Hh,.105,.25,-.27,.50,.53,.021)
    ears(b,(.055,.43,.835),(.085,.032,.012),1.0)
    for s in(-1,1): b.path([(s*.028,.42,.89,.019),(s*.045,.385,.97,.016),(s*.07,.31,1.02,.011),(s*.10,.25,1.01,.005)],'horn',.008)
    b.path([(0,-.41,.60,.022),(0,-.47,.68,.026),(0,-.47,.72,.012)],'tail',.02); face(b,(.055,.475,.835),.0135,.9); return b
def zebra():
    b=Beast('zebra',.021); Hh=1.32
    b.cone((0,.40,.94),(0,-.50,.97),.29,.29,flat=.86).ball((0,-.05,.84),(.28,.45,.25),k=.10).ball((0,.48,.90),(.21,.20,.28),k=.10).ball((0,-.60,1.0),(.25,.21,.24),k=.10)
    b.cone((0,.50,1.02),(0,.88,1.42),.20,.115,k=.10,flat=.78).cone((0,.90,1.46),(0,1.20,1.17),.115,.066,'head',.05).cone((0,1.17,1.18),(0,1.215,1.14),.074,.068,'nose',.02).ball((0,.96,1.36),(.075,.11,.10),'head',.04)
    b.path([(0,.40,1.27,.028),(0,.60,1.42,.040),(0,.78,1.57,.042),(0,.90,1.63,.030)],'mane',.015)
    legs(b,Hh,.165,.44,-.56,.92,1.0,.034)
    for s in(-1,1): b.ball((s*.075,.86,1.62),(.035,.022,.082),'ear',.012)
    b.path([(0,-.80,1.08,.030),(0,-.87,.92,.018),(0,-.87,.72,.016),(0,-.87,.62,.030),(0,-.86,.48,.018)],'tail',.02); face(b,(.083,.985,1.42),.021,.9); return b
def giraffe():
    b=Beast('giraffe',.034); Hh=2.75
    b.cone((0,.48,2.35),(0,-.52,2.12),.42,.33,flat=.78).ball((0,.10,2.08),(.31,.55,.36),k=.15).ball((0,.62,2.30),(.27,.26,.44),k=.12).ball((0,-.62,2.12),(.28,.24,.28),k=.10)
    b.cone((0,.66,2.55),(0,1.10,3.55),.29,.155,k=.18,flat=.8).cone((0,1.10,3.55),(0,1.30,4.28),.155,.115,k=.10,flat=.85)
    b.cone((0,1.33,4.40),(0,1.80,4.13),.125,.070,'head',.06).cone((0,1.74,4.16),(0,1.82,4.11),.082,.074,'nose',.03).ball((0,1.38,4.46),(.10,.13,.08),'head',.05)
    b.path([(0,.66,2.92,.035),(0,.93,3.55,.040),(0,1.13,4.25,.036)],'mane',.03)
    legs(b,Hh,.235,.52,-.58,2.05,2.02,.060)
    ears(b,(.10,1.27,4.45),(.13,.055,.028),.15,.25)
    for s in(-1,1): b.path([(s*.06,1.33,4.50,.034),(s*.075,1.29,4.66,.030),(s*.075,1.285,4.70,.044)],'horn',.015)
    b.path([(0,-.84,2.25,.040),(0,-.92,2.0,.027),(0,-.92,1.55,.025),(0,-.92,1.42,.050),(0,-.91,1.12,.028)],'tail',.03); face(b,(.112,1.47,4.41),.034,.9); return b
def warthog():
    b=Beast('warthog',.0135); Hh=.70
    b.cone((0,.20,.45),(0,-.30,.46),.185,.165,flat=.84).ball((0,-.04,.40),(.16,.28,.155),k=.08).ball((0,.28,.46),(.14,.16,.20),k=.07)
    b.cone((0,.34,.50),(0,.50,.50),.15,.125,k=.07).cone((0,.50,.52),(0,.82,.33),.118,.058,'head',.05).cone((0,.80,.335),(0,.845,.31),.062,.060,'nose',.012).ball((0,.55,.50),(.115,.12,.09),'head',.05)
    for s in(-1,1): b.ball((s*.115,.60,.455),(.038,.030,.030),'head',.02).ball((s*.085,.72,.40),(.028,.028,.024),'head',.02).path([(s*.055,.74,.335,.017),(s*.13,.785,.345,.015),(s*.155,.80,.42,.011),(s*.125,.79,.48,.004)],'tusk',.006)
    b.path([(0,.50,.65,.020),(0,.30,.69,.032),(0,.05,.66,.026),(0,-.20,.63,.014)],'mane',.02)
    legs(b,Hh,.105,.26,-.30,.42,.46,.0225)
    ears(b,(.085,.455,.62),(.055,.032,.012),-.75,.3)
    b.path([(0,-.46,.52,.016),(0,-.50,.60,.010),(0,-.50,.74,.009),(0,-.50,.80,.018),(0,-.505,.85,.008)],'tail',.012); face(b,(.072,.60,.558),.013,.9); return b
# ---- colours, from where a point lies on the body ----
def lump(P,f,seed,n=14):
    r=np.random.default_rng(seed); K=r.normal(size=(n,3)); K/=np.linalg.norm(K,axis=1)[:,None]; K*=f*r.uniform(.7,1.6,(n,1)); return np.sin(P@K.T+r.uniform(0,6.3,n)).sum(1)/math.sqrt(n/2)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def mixc(c,m,q): return c*(1-m[:,None])+np.asarray(q)*m[:,None]
def on(T,tag,w): return ss(w,-w,T.get(tag,np.full(1,9.))-np.min([v for k,v in T.items() if k!=tag],0)) if tag in T else 0*next(iter(T.values()))
def coat(name,P,T,N):
    z=P[:,2]; y=P[:,1]; fine=lump(P,60 if name in('goat','warthog') else 38,1); C=np.ones((len(P),3))
    if name=='cow':
        M=P*A_([.6,1,1]); C[:]=(.80,.74,.64); m=ss(.05,.13,lump(M,4.2,12)+.25*lump(M,13,3)+.12); C=mixc(C,m,(.29,.13,.06)); C=mixc(C,on(T,'head',.03),(.27,.12,.055)); C=mixc(C,ss(.07,.04,np.abs(P[:,0])+.03*lump(P,20,5))*on(T,'head',.03),(.82,.77,.68)); C=mixc(C,on(T,'nose',.02),(.42,.27,.23)); C=mixc(C,on(T,'udder',.03),(.62,.40,.34)); C=mixc(C,on(T,'horn',.006),(.55,.49,.38)); C=mixc(C,ss(1.6,1.68,z)*on(T,'horn',.006),(.12,.10,.09)); C=mixc(C,on(T,'ear',.01),(.25,.11,.05)); C=mixc(C,ss(.60,.54,z)*on(T,'tail',.01),(.16,.10,.07))
    elif name=='goat':
        C[:]=(.80,.77,.70); C=mixc(C,ss(.17,.24,y+.05*lump(P,16,4)),(.36,.17,.08)); C=mixc(C,ss(.045,.02,np.abs(P[:,0]))*on(T,'head',.02),(.82,.79,.72)); C=mixc(C,ss(.2,.4,lump(P,9,8)-.9),(.36,.17,.08)); C=mixc(C,on(T,'nose',.01),(.30,.20,.18)); C=mixc(C,on(T,'beard',.01),(.60,.52,.44)); C=mixc(C,on(T,'horn',.004),(.26,.21,.17)); C=mixc(C,on(T,'ear',.006),(.30,.14,.07))
    elif name=='zebra':
        w=.05*lump(P,7,2); body=y*34+2.2*w*10; a=np.arctan2(z-.62,-(y+.05)); rear=-.05*34-(math.pi/2-a)*7.5*1.6; ph=np.where(y<-.05,rear,body); neck=A_([0,.69,.73]); t=(P-A_([0,.50,1.02]))@neck; nk=ss(.0,.10,t)*ss(.36,.44,y); ph=ph*(1-nk)+(17+t*44+w*9)*nk
        low=(on(T,'leg',.05)>.35)*(z<.82); ph=np.where(low,z*62+w*6,ph); h=on(T,'head',.03); d=A_([0,.72,-.69]); th=(P-A_([0,.90,1.46]))@d; ph=ph*(1-h)+(th*30+np.abs(P[:,0])*70)*h
        s=ss(-.18,.18,np.sin(ph)+.12); C[:]=(.84,.81,.75); C=mixc(C,s,(.055,.045,.04)); C=mixc(C,ss(.66,.60,z)*(1-low)*(1-on(T,'tail',.01)),(.84,.81,.75)); C=mixc(C,on(T,'nose',.02),(.05,.04,.04)); C=mixc(C,ss(.70,.62,z)*on(T,'tail',.01),(.05,.04,.04)); C=mixc(C,ss(1.66,1.69,z)*on(T,'ear',.01),(.05,.04,.04))
    elif name=='giraffe':
        r=np.random.default_rng(3); q=[]
        for _ in range(60000):                                    # patches: smaller up the neck and down the legs
            p=r.uniform((-.42,-1.0,.7),(.42,2.0,4.7)); sp=.25 if 1.7<p[2]<2.8 else .19 if p[2]>2.8 else .16
            if all((p[0]-k[0])**2+(p[1]-k[1])**2+(p[2]-k[2])**2>sp*sp for k in q[-1500:]): q.append(p)
            if len(q)>900: break
        Q=np.array(q); d=np.linalg.norm(P[:,None]+.012*np.stack([lump(P,30,i) for i in(5,6,7)],-1)[:,None]-Q[None],axis=2); d.sort(1); e=d[:,1]-d[:,0]; C[:]=(.80,.66,.44); m=ss(.020,.042,e)*ss(.85,1.15,z); C=mixc(C,m,(.36,.17,.06)); C=mixc(C,m*ss(.05,.13,e),(.29,.125,.045)); C=mixc(C,.75*on(T,'head',.05),(.62,.42,.24)); C=mixc(C,on(T,'nose',.03),(.45,.34,.28)); C=mixc(C,on(T,'mane',.015),(.30,.13,.05)); C=mixc(C,ss(4.66,4.69,z)*on(T,'horn',.01),(.06,.04,.03)); C=mixc(C,ss(1.55,1.45,z)*on(T,'tail',.01),(.05,.04,.03)); C=mixc(C,ss(1.80,1.70,z)*ss(.14,.05,np.abs(P[:,0])),(.78,.66,.46))
    else:
        C[:]=(.27,.21,.17); C*=(1+.22*lump(P,11,6))[:,None]; C=mixc(C,ss(.40,.25,z)*.5,(.36,.25,.17)); C=mixc(C,on(T,'head',.03)*.6,(.22,.175,.15)); C=mixc(C,on(T,'mane',.02),(.10,.055,.03)); C=mixc(C,on(T,'tusk',.004),(.82,.76,.62)); C=mixc(C,on(T,'nose',.01),(.26,.18,.16)); C=mixc(C,ss(.76,.80,z)*on(T,'tail',.01),(.08,.05,.03))
    hoof={'cow':.10,'goat':.05,'zebra':.09,'giraffe':.17,'warthog':.045}[name]; C=mixc(C,ss(hoof*1.0,hoof*.82,z)*(1-on(T,'tail',.01)),(.075,.06,.05)); C=mixc(C,on(T,'eye',.004),(.015,.012,.01))
    C*=(1+.07*fine)[:,None]; C*=(.80+.20*ss(-.9,.3,N[:,2]))[:,None]; return np.clip(C,0,1)
def paint(b,cell,S):
    x0,y0,w,h=cell; me=b.o.data; uv=me.uv_layers.active.data; n=S.w
    for l in uv: l.uv=((x0+.006+l.uv[0]*(w-.012)),(y0+.006+l.uv[1]*(h-.012)))
    me.calc_loop_triangles(); P,N,ix,iy=[],[],[],[]
    for t in me.loop_triangles:
        q=A_([uv[l].uv[:] for l in t.loops])*n; p=A_([me.vertices[v].co[:] for v in t.vertices]); lo=np.floor(q.min(0)-1.5).astype(int); hi=np.ceil(q.max(0)+1.5).astype(int); xx,yy=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1])); X=np.stack([xx+.5,yy+.5],-1).reshape(-1,2)
        M=np.array([[q[0][0]-q[2][0],q[1][0]-q[2][0]],[q[0][1]-q[2][1],q[1][1]-q[2][1]]]); dt=np.linalg.det(M)
        if abs(dt)<1e-9: continue
        L=np.linalg.solve(M,(X-q[2]).T).T; L=np.c_[L,1-L.sum(1)]; big=max(np.linalg.norm(q[0]-q[1]),np.linalg.norm(q[1]-q[2]),np.linalg.norm(q[2]-q[0])); ok=L.min(1)>-1.3*big/abs(dt); inside=L.min(1)>=0; o=np.argsort(inside[ok],kind='stable')
        P.append((L[ok]@p)[o]); ix.append(X[ok][o][:,0].astype(int)); iy.append(X[ok][o][:,1].astype(int)); N.append(inside[ok][o])
    P=np.concatenate(P); ix=np.concatenate(ix); iy=np.concatenate(iy); ins=np.concatenate(N); o=np.argsort(ins,kind='stable'); P,ix,iy=P[o],ix[o],iy[o]; keep=(ix>=0)&(ix<n)&(iy>=0)&(iy<n); P,ix,iy=P[keep],ix[keep],iy[keep]
    idx=iy*n+ix; last=np.full(n*n,-1); last[idx]=np.arange(len(idx)); k=last[last>=0]; P,ix,iy=P[k],ix[k],iy[k]; C=np.zeros((len(P),3))
    for i in range(0,len(P),40000): q=P[i:i+40000]; _,T=b.dist(q,True); C[i:i+40000]=coat(b.name,q,T,b.grad(q))
    S.a[iy,ix]=C; print('PAINTED',b.name,len(P),'dots')
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); CELLS={'cow':(0,.5,.5,.5),'zebra':(.5,.5,.5,.5),'giraffe':(0,0,.5,.5),'goat':(.5,0,.25,.5),'warthog':(.75,0,.25,.5)}
    S=Canvas(1024,1024,(.4,.33,.27)); mat=bpy.data.materials.new('animals'); obs=[]
    for n,c in CELLS.items(): b=globals()[n](); o=b.mesh(); o.data.materials.append(mat); paint(b,c,S); obs.append(o)
    S.save(OUT+'tex/animals.jpg',93); bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]
    bpy.ops.export_scene.gltf(filepath=OUT+'models/animals.glb',export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT',export_image_format='NONE',export_apply=True)
