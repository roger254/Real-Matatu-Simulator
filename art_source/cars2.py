"""Traffic vehicles and the hidden cars, version 2: blender -b -P cars2.py -- [names]
Own designs, no real makes. Bodies are built flat with vlib, then shaped by one bend; soft shade is baked into vertex colours."""
import sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import vlib; from vlib import *; from paint2d import *
ATLAS=['glass','black','chrome','lamp','tail','amber','rubber','rim','dark','white','yellow','grille','platew','platey','steel','round']
vlib.CELLS[:]=ATLAS
OUT=os.path.join(H,'..','assets','models',''); TEX=os.path.join(H,'..','assets','tex','')
PICT=('lamp','tail','grille','platew','platey','round')      # cells that carry a picture
def uvcell(i,u=.5,v=.5): return ((i%4+.04+.92*u)/4,1-(i//4+1-.04-.92*v)/4)
def gatlas(span,w):
    """paint picture: left side, right side, then front, back and top"""
    def atlas(ax,c):
        u=(c.y+span/2)/span
        if ax=='L': return ((1-u)*.98+.01,.51+c.z/(span*.5)*.48)
        if ax=='R': return (u*.98+.01,.01+c.z/(span*.5)*.48)
        return (.5,.985)
    return atlas
def wheel2(r,w,cell,seg=16):
    bm=bmesh.new(); uv=bm.loops.layers.uv.new('UVMap'); R0=r*.70; ru=ATLAS.index('rubber'); ri=ATLAS.index(cell); rings=[]
    pts=[(-w/2,R0*.8),(-w/2,r*.93),(-w*.36,r),(w*.36,r),(w/2,r*.94),(w/2+.004,r*.84),(w/2-.012,R0),(w/2-.03,R0*.90),(w/2-.055,R0*.62),(w/2-.026,R0*.28),(w/2-.022,.0005)]
    for x,q in pts: rings.append([bm.verts.new((x,math.cos(k*math.tau/seg)*q,math.sin(k*math.tau/seg)*q)) for k in range(seg)])
    for j,(a,b) in enumerate(zip(rings,rings[1:])):
        for k in range(seg):
            f=bm.faces.new((a[k],a[(k+1)%seg],b[(k+1)%seg],b[k])); f.smooth=True
            for l in f.loops: c=l.vert.co; l[uv].uv=uvcell(ru) if j<6 else uvcell(ri,.5+c.y/R0*.5,.5+c.z/R0*.5)
    m=bpy.data.meshes.new('w'); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0008); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(m); bm.free()
    o=bpy.data.objects.new('w',m); bpy.context.collection.objects.link(o); o.data.materials.append(bpy.data.materials.get('trim') or bpy.data.materials.new('trim')); return o
def pictures(v):
    """give picture parts real coordinates: call after finish has set flat ones, before the join"""
F=lambda y:(V((0,y,0)),V((1,0,0)),V((0,0,1)),V((0,1,0)))
B=lambda y:(V((0,y,0)),V((1,0,0)),V((0,0,1)),V((0,-1,0)))
def build(name,prof,w,sides,front,rear,wy,wr,ww=.2,track=None,belt=.95,zs=.72,tumble=.2,plan=.16,plan2=.10,span=5,wheel='steel',lampf=None,lampr=None,grille=None,bump=('black',.30,.44),bumpr=None,plate=(.42,.62),step=.27,flare=.02,crown=.05,extra=None,mirror=True,pillars=(),lines=(),handles=(),strip=None,bevel=.06,wheels=True,dirt=1.0,xw=(),keep=None):
    reset(); v=Veh(name); v.hull(prof,w,bevel=bevel,seg=3); C=v.mid; yF=max(p[0] for p in prof); yR=min(p[0] for p in prof); ztop=max(p[1] for p in prof)
    for y in wy: v.arch(y,wr+.055,wr+.01,.27)
    for g in sides: v.sides(g,rubber=.024,depth=.02)
    for a,b,hw,top in (*front,*rear):
        fr,L=slope(a,b); fr=outward(fr,C); v.window(fillet([(-hw,.045,.05),(hw,.045,.05),(hw*top,L-.05,.08),(-hw*top,L-.05,.08)],3),fr,rubber=.03)
    for x0,x1 in pillars:                                              # dark door posts between side windows
        for s in(-1,1): v.plate(rect(x0,belt+.03,x1,ztop-.13),side(w,s),-.015,.010,'black')
    f,b=F(yF-.03),B(yR+.03); pic=[]
    def P(outline,fr,d0,d1,cell,bev=.008): o=v.plate(outline,fr,d0,d1,cell,bev); pic.append((o,cell)); return o
    def flush(x0,x1,z0,z1,r,cell,fwd,d0,d1,bev=.008):                  # lies on the bodywork, however it leans
        pr=v.profile; n=len(pr)
        def at(z):
            ys=[a[0]+(b_[0]-a[0])*(z-a[1])/(b_[1]-a[1]) for a,b_ in((pr[i],pr[(i+1)%n]) for i in range(n)) if (a[1]-z)*(b_[1]-z)<=0 and a[1]!=b_[1]]
            return max(ys) if fwd else min(ys)
        fr,L=slope((at(z0),z0),(at(z1),z1)); return P(rect(x0,0,x1,L,r),outward(fr,C),d0,d1,cell,bev)
    for s in(-1,1):
        for x0,x1,z0,z1,r,cell in lampf or(): a,c=sorted((s*x0,s*x1)); flush(a,c,z0,z1,r,cell,True,-.10,.014)
        for x0,x1,z0,z1,r,cell in lampr or(): a,c=sorted((s*x0,s*x1)); flush(a,c,z0,z1,r,cell,False,-.10,.018)
    for x0,x1,z0,z1,r,cell in grille or(): flush(x0,x1,z0,z1,r,cell,True,-.10,.008,.005)
    for spec,fr in((bump,f),(bumpr or bump,b)):
        if spec: v.plate(rect(-w*.99,spec[1],w*.99,spec[2],.05),fr,-.22,.075,spec[0],.022)
    P(rect(-.26,plate[0],.26,plate[0]+.115,.008),f,-.03,.085,'platew',0); P(rect(-.26,plate[1],.26,plate[1]+.115,.008),b,-.03,.088,'platey',0)
    if mirror:
        y=front[0][0][0]-.36 if mirror is True else mirror[0]; z=belt+.10 if mirror is True else mirror[1]; h=.12 if mirror is True else mirror[2]
        for s in(-1,1): v.cube((s*(w+.075),y,z),(.17,.075,h),'black',.022); v.cube((s*(w+.0),y+.01,z-.05),(.10,.04,.03),'black',.004)
    for y,z in handles:
        for s in(-1,1): v.cube((s*(w+.012),y,z),(.022,.15,.026),strip or 'black',.006)
    if strip:                                                          # bright line along the waist
        for s in(-1,1): v.cube((s*(w+.006),(yF+yR)/2,zs-.02),(.014,yF-yR-.5,.022),strip,.003)
    v.plate(rect(-w*.9,yR+.25,w*.9,yF-.25),(V((0,0,min(p[1] for p in prof)+.02)),V((1,0,0)),V((0,1,0)),V((0,0,-1))),-.02,0,'dark')
    v.tube([(-w*.55,yR+.35,.25),(-w*.55,yR-.05,.24)],.024,'chrome',6)
    if extra: extra(v,P,f,b)
    flat={o.name:[tuple(q.co) for q in o.data.vertices] for o,_ in pic}
    def bend(c):
        ax=min(1.15,abs(c.x)/w); t=c.z
        k=1-tumble*max(0,(t-belt)/(ztop-belt))**1.08-.075*smooth(zs-.12,.18,t)**1.4-.022*smooth(zs,belt+.03,t)
        k+=.012*math.exp(-((t-zs)/.028)**2)*(1 if ax>.9 else 0)
        for y in wy:
            d=math.hypot(c.y-y,t-wr); k+=flare/w*smooth(wr+.24,wr+.07,d)*(1 if t<belt else 0)*smooth(.8,.97,ax)
        g=smooth(yF-1.25,yF,c.y); h=smooth(yR+1.1,yR,c.y); x=c.x*k*(1-.075*g*smooth(.2,1,ax)-.055*h*smooth(.2,1,ax))
        z=t
        if t>belt-.12: z+=crown*(.45-ax*ax)*smooth(belt-.12,belt,t)*(.55+.45*smooth(belt+.05,ztop,t))
        return V((x,c.y-g*plan*ax**2.4+h*plan2*ax**2.4,z))
    print('  body',sum(len(p.vertices)-2 for p in v.body.data.polygons),'parts',sum(len(p.vertices)-2 for q,_ in v.parts for p in q.data.polygons)); o=v.finish(bend,gatlas(span,w),step=step,auto=38)
    # picture cells: project from the front, using each part's own box
    me=o.data; uv=me.uv_layers['UVMap'].data; seen=set(); link={}
    comp=components(me); 
    for faces in comp:
        us={(round(uv[l].uv[0],4),round(uv[l].uv[1],4)) for fi in faces for l in me.polygons[fi].loop_indices}
        if len(us)!=1 or me.polygons[faces[0]].material_index!=1: continue
        u0=next(iter(us)); i=int(u0[0]*4)+4*int((1-u0[1])*4); n=ATLAS[i]
        vs=[me.vertices[a].co for fi in faces for a in me.polygons[fi].vertices]; x0,x1=min(q.x for q in vs),max(q.x for q in vs); z0,z1=min(q.z for q in vs),max(q.z for q in vs); y0,y1=min(q.y for q in vs),max(q.y for q in vs)
        rearward=sum(q.y for q in vs)/len(vs)<0
        for fi in faces:
            for l in me.polygons[fi].loop_indices:
                q=me.vertices[me.loops[l].vertex_index].co
                if n in PICT: a=(q.x-x0)/(x1-x0); uv[l].uv=uvcell(i,a if rearward else 1-a,(q.z-z0)/(z1-z0))
                elif n=='glass': uv[l].uv=uvcell(i,.5,min(1,max(0,(q.z-z0)/(z1-z0))) if z1-z0>.05 else .5)
                else: uv[l].uv=uvcell(i)
    if wheels or keep:
        obs=[o]+(keep or [])
        for s in(-1,1) if wheels else ():
            for y in (*wy,*xw):
                q=wheel2(wr,ww,wheel); q.data.transform(Matrix.Translation((s*(track or w-.12),y,wr))@(Matrix.Rotation(math.pi,4,'Z') if s<0 else Matrix.Identity(4))); obs.append(q)
        bpy.ops.object.select_all(action='DESELECT'); [q.select_set(True) for q in obs]; bpy.context.view_layer.objects.active=o; bpy.ops.object.join()
    names=[m.name.split('.')[0] for m in o.data.materials]; idx=[0 if names[p.material_index]=='paint' else 1 for p in o.data.polygons]
    ma,mb=bpy.data.materials['paint'],bpy.data.materials['trim']; o.data.materials.clear(); o.data.materials.append(ma); o.data.materials.append(mb)
    for p,i in zip(o.data.polygons,idx): p.material_index=i
    mb.name='trim2'; o.name=o.data.name=name; shade(o); tri=sum(len(p.vertices)-2 for p in o.data.polygons); print('BUILT',name,'tris',tri)
    export2(OUT+name+'.glb',[o]); picture(name,span,lines,handles,(*wy,*xw),wr,zs,dirt); return o
def components(me):
    p=list(range(len(me.vertices)))
    def find(a):
        while p[a]!=a: p[a]=p[p[a]]; a=p[a]
        return a
    for f in me.polygons:
        a=find(f.vertices[0])
        for q in f.vertices[1:]: p[find(q)]=a
    out={}
    for f in me.polygons: out.setdefault(find(f.vertices[0]),[]).append(f.index)
    return list(out.values())
def shade(o,floor=True):
    """soft contact shade in the vertex colours"""
    sc=bpy.context.scene; me=o.data; a=me.color_attributes.new('Col','FLOAT_COLOR','CORNER'); me.color_attributes.active_color=a; me.color_attributes.render_color_index=0
    bpy.ops.mesh.primitive_plane_add(size=20); g=bpy.context.object
    sc.render.engine='CYCLES'; sc.cycles.samples=24; w=bpy.data.worlds.new('w'); sc.world=w; w.light_settings.distance=1.1
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.bake(type='AO',target='VERTEX_COLORS'); bpy.data.objects.remove(g)
    n=len(a.data); c=np.zeros(n*4,np.float32); a.data.foreach_get('color',c); c=c.reshape(-1,4); q=np.clip(.42+.66*c[:,:1]**.8,0,1); c[:,:3]=q; c[:,3]=1; a.data.foreach_set('color',c.ravel())
def export2(path,obs):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT',export_image_format='NONE',export_apply=True,export_vertex_color='ACTIVE',export_all_vertex_colors=False)
def picture(name,span,lines,handles,wy,wr,zs,dirt):
    """door gaps, handles, road dust: white paint that the game tints, plus a matching bump picture"""
    W,Hh=1024,512; A=Canvas(W,Hh); hgt=np.zeros((Hh,W),np.float32); half=Hh//2
    for sd,base in((1,half),(0,0)):
        X=lambda y:(1-(y+span/2)/span)*W*.98+W*.01 if sd else (y+span/2)/span*W*.98+W*.01
        Z=lambda z:base+(.02 if sd else .02)*half+z/(span*.5)*half*.96
        for L in lines:
            p=[(X(y),Z(z)) for y,z in L]; m=A.line(p,2.2,.8); A.mix(m,(.035,.035,.04),.92); hgt-=A.line(p,3.4,1.6)*1.0; A.mix(A.line([(a,b-2.6) for a,b in p],1.2,.9),(1.0,1.0,1.0),.0)
        for y,z in handles: A.mix(A.rrect(min(X(y-.09),X(y+.09)),Z(z)-5,max(X(y-.09),X(y+.09)),Z(z)+5,4,1.5),(.4,.4,.41),.35)
        band=(A.Y>=base)&(A.Y<base+half); z=(A.Y-base-.02*half)/(half*.96)*span*.5; nz=noise(W,Hh,38,7); nz2=noise(W,Hh,9,5)
        d=np.clip(1-(z-.18)/.55,0,1)**1.7*(.35+.8*nz)*.75
        for y in wy: q=np.hypot((A.X-X(y))/W*span/.98,z-wr); d+=np.clip(1-(q-wr)/.24,0,1)*.30*(.4+nz)
        d+=.07*nz2+.05*nz*nz2; A.mix(np.where(band,np.clip(d*dirt,0,.72),0),(.42,.32,.24))
    A.save(TEX+f'pan_{name}.jpg',93); N=Canvas(W,Hh); N.a=normal_map(hgt,1.1).astype(np.float32); N.save(TEX+f'pan_{name}_n.png')
CARS={}
def car(f): CARS[f.__name__]=f; return f
def fl(p,seg=3): return fillet(p,seg)
@car
def saloon():
    p=[(2.16,.22,.05),(2.24,.40,.06),(2.24,.62,.09),(2.12,.77,.12),(1.02,.945,.10),(.26,1.41,.22),(-.62,1.45,.45),(-1.42,1.05,.22),(-2.10,1.00,.07),(-2.18,.70,.10),(-2.20,.42,.06),(-2.14,.24,.05)]
    g=[fl([(.76,.965,.03),(-.20,.965,.03),(-.20,1.365,.03),(.20,1.35,.08)]),fl([(-.29,.965,.03),(-1.02,.985,.04),(-.96,1.17,.06),(-.62,1.36,.09),(-.29,1.37,.03)])]
    build('car',p,.86,g,[((1.02,.945),(.26,1.41),.73,.84)],[((-1.42,1.05),(-.62,1.45),.68,.86)],(1.33,-1.30),.305,.19,.745,belt=.95,zs=.74,tumble=.23,plan=.20,plan2=.13,
      lampf=[(.42,.80,.56,.72,.04,'lamp'),(.60,.76,.33,.40,.02,'amber')],lampr=[(.46,.82,.66,.88,.03,'tail')],grille=[(-.36,.36,.58,.70,.03,'grille'),(-.42,.42,.27,.36,.03,'dark')],bump=('@L',.24,.50),plate=(.40,.70),
      pillars=[(-.28,-.21)],handles=[(-.06,.86),(-.98,.88)],lines=[[(.86,.94),(.93,.72),(.90,.33),(-.93,.33)],[(-.245,1.38),(-.245,.33)],[(-1.10,.98),(-1.06,.78),(-.97,.66)],[(2.24,.52),(1.68,.52)],[(-2.2,.52),(-1.66,.52)]])
@car
def hatch():
    p=[(1.82,.22,.05),(1.92,.40,.06),(1.92,.62,.10),(1.76,.82,.14),(1.02,1.00,.10),(.36,1.46,.22),(-1.30,1.49,.30),(-1.74,1.02,.14),(-1.80,.62,.08),(-1.78,.24,.05)]
    g=[fl([(.82,1.02,.03),(-.12,1.02,.03),(-.12,1.42,.03),(.32,1.40,.08)]),fl([(-.21,1.02,.03),(-.98,1.03,.04),(-1.02,1.25,.06),(-.80,1.41,.08),(-.21,1.42,.03)])]
    build('hatch',p,.83,g,[((1.02,1.0),(.36,1.46),.71,.84)],[((-1.74,1.02),(-1.36,1.44),.62,.90)],(1.22,-1.20),.29,.18,.725,belt=1.0,zs=.76,tumble=.19,plan=.20,plan2=.10,
      lampf=[(.46,.78,.58,.76,.06,'lamp')],lampr=[(.60,.79,.72,1.0,.04,'tail')],grille=[(-.40,.40,.62,.70,.03,'grille'),(-.46,.46,.27,.38,.03,'dark')],bump=('@L',.24,.52),plate=(.42,.76),span=5,
      pillars=[(-.20,-.13)],handles=[(.02,.90),(-.88,.92)],lines=[[(.90,.98),(.90,.72),(.80,.32),(-.80,.32)],[(-.165,1.43),(-.165,.32)],[(-.99,1.05),(-.92,.76),(-.84,.62)],[(1.92,.54),(1.54,.54)],[(-1.8,.54),(-1.52,.54)]])
@car
def wagon():
    p=[(2.06,.24,.05),(2.13,.42,.05),(2.11,.68,.07),(2.00,.80,.10),(1.02,.96,.08),(.44,1.45,.16),(-1.86,1.47,.14),(-2.10,1.00,.08),(-2.14,.62,.05),(-2.10,.26,.05)]
    g=[fl([(.84,.98,.03),(-.08,.98,.03),(-.08,1.40,.03),(.40,1.39,.06)]),rect(-1.02,.98,-.17,1.40,.04),fl([(-1.10,.98,.03),(-1.92,.98,.04),(-1.76,1.38,.06),(-1.10,1.40,.03)])]
    def rack(v,P,f,b):
        for s in(-1,1): v.tube([(s*.60,.20,1.46),(s*.60,.16,1.54),(s*.60,-1.5,1.55),(s*.60,-1.56,1.47)],.014,'black',5)
        for y in(-.1,-.7,-1.3): v.tube([(-.6,y,1.55),(.6,y,1.55)],.012,'black',5)
    build('wagon',p,.84,g,[((1.02,.96),(.44,1.45),.72,.86)],[((-2.10,1.0),(-1.89,1.44),.66,.90)],(1.28,-1.28),.30,.18,.735,belt=.965,zs=.75,tumble=.15,plan=.15,plan2=.08,
      lampf=[(.44,.79,.57,.74,.03,'lamp')],lampr=[(.66,.81,.62,.94,.02,'tail')],grille=[(-.40,.40,.59,.72,.02,'grille'),(-.5,.5,.29,.38,.02,'dark')],bump=('black',.26,.50),plate=(.40,.72),extra=rack,
      pillars=[(-.16,-.09),(-1.09,-1.03)],handles=[(.06,.87),(-.90,.87)],lines=[[(.92,.95),(.94,.72),(.90,.33),(-.92,.33)],[(-.125,1.42),(-.125,.33)],[(-1.06,1.42),(-1.06,.80),(-.97,.62)],[(2.1,.5),(1.64,.5)],[(-2.1,.5),(-1.64,.5)]])
@car
def suv():
    p=[(2.18,.34,.05),(2.28,.52,.06),(2.28,.86,.10),(2.16,1.02,.12),(1.10,1.14,.10),(.48,1.73,.18),(-1.90,1.77,.20),(-2.20,1.12,.12),(-2.24,.74,.08),(-2.20,.36,.05)]
    g=[fl([(.90,1.16,.03),(.0,1.16,.03),(.0,1.67,.03),(.46,1.65,.07)]),rect(-.98,1.16,-.09,1.67,.04),fl([(-1.07,1.16,.03),(-1.92,1.18,.05),(-1.76,1.62,.09),(-1.07,1.67,.03)])]
    def x(v,P,f,b):
        for s in(-1,1): v.tube([(s*.68,.25,1.74),(s*.68,.18,1.82),(s*.68,-1.6,1.83),(s*.68,-1.7,1.76)],.016,'black',5)
        for s in(-1,1): v.cube((s*.90,.02,.40),(.10,1.85,.05),'black',.015)
    build('suv',p,.92,g,[((1.10,1.14),(.48,1.73),.78,.86)],[((-2.20,1.12),(-1.93,1.72),.70,.90)],(1.40,-1.36),.37,.23,.80,belt=1.145,zs=.90,tumble=.16,plan=.18,plan2=.10,wheel='rim',flare=.035,
      lampf=[(.48,.86,.78,.96,.04,'lamp'),(.62,.80,.46,.56,.03,'round')],lampr=[(.68,.88,.84,1.18,.03,'tail')],grille=[(-.42,.42,.74,.96,.04,'grille'),(-.56,.56,.42,.56,.04,'dark')],bump=('@L',.36,.66),plate=(.58,.86),extra=x,
      pillars=[(-.08,-.01),(-1.06,-.99)],handles=[(.14,1.04),(-.86,1.04)],lines=[[(.98,1.12),(1.0,.86),(.94,.46),(-.90,.46)],[(-.045,1.70),(-.045,.46)],[(-1.025,1.70),(-1.025,.98),(-.94,.80)],[(2.26,.68),(1.84,.68)],[(-2.24,.68),(-1.80,.68)]])
@car
def bus():
    p=[(4.98,.36,.06),(5.06,.60,.06),(5.05,1.18,.10),(4.90,2.72,.20),(4.60,2.98,.20),(-4.70,2.98,.20),(-4.96,2.62,.12),(-5.02,.60,.08),(-4.98,.36,.05)]
    g=[rect(-4.72+i*1.42,1.44,-3.37+i*1.42,2.42,.07) for i in range(6)]+[fl([(3.94,.80,.04),(4.66,.80,.04),(4.60,2.46,.08),(3.94,2.46,.04)])]
    def x(v,P,f,b):
        v.plate(rect(-.86,2.55,.86,2.82,.04),f,-.32,-.02,'black'); v.tube([(-.7,5.06,1.26),(-.15,5.0,1.75)],.014,'black',4); v.tube([(.15,5.06,1.26),(.7,5.0,1.75)],.014,'black',4)
        for y in(1.6,-2.2): v.cube((0,y,3.0),(.75,1.1,.10),'white',.03)
        for s in(-1,1): v.cube((s*1.225,-.2,1.40),(.02,8.6,.04),'black',.004); v.cube((s*.95,-5.0,2.72),(.18,.05,.07),'tail',.01)
        P(rect(-.7,.66,.7,1.06,.04),b,-.05,.03,'grille')
    build('bus',p,1.23,g,[((5.05,1.18),(4.90,2.72),1.10,.96)],[((-5.0,1.5),(-4.96,2.62),.92,.95)],(3.05,-2.55),.49,.28,1.05,belt=1.42,zs=1.05,tumble=.05,plan=.20,plan2=.08,span=10.6,wheel='steel',crown=.04,bevel=.10,
      lampf=[(.72,1.12,.72,.94,.05,'lamp'),(.98,1.14,.98,1.05,.02,'amber')],lampr=[(.98,1.14,.72,1.16,.03,'tail')],grille=[(-.55,.55,.72,.94,.04,'grille')],bump=('@L',.36,.66),plate=(.45,.46),step=.8,mirror=(5.0,2.05,.40),extra=x,
      lines=[[(3.90,2.6),(3.90,.42)],[(4.72,2.6),(4.72,.42)],[(4.31,2.5),(4.31,.5)],[(-4.9,.80),(3.88,.80)]]+[[(x,.80),(x,.42)] for x in(-4.1,-3.3,-1.7,-.7,.3,1.3,2.3)]+[[(-4.9,1.36),(3.88,1.36)]])
@car
def lorry():
    p=[(3.68,.46,.06),(3.78,.70,.06),(3.76,1.24,.12),(3.52,2.28,.16),(3.20,2.44,.15),(1.98,2.44,.14),(1.92,.60,.05)]
    g=[fl([(3.48,1.36,.05),(2.40,1.36,.05),(2.40,2.14,.06),(3.28,2.14,.10)])]
    def x(v,P,f,b):
        v.cube((0,-.95,1.98),(2.36,5.4,2.36),'white',.025)
        for s in(-1,1):
            for z in(.83,3.13): v.cube((s*1.185,-.95,z),(.04,5.42,.09),'chrome',.008)
            for y in(-3.63,1.73): v.cube((s*1.185,y,1.98),(.045,.07,2.36),'chrome',.008)
            for i in range(11): v.cube((s*1.183,-3.2+i*.45,1.98),(.018,.04,2.2),'white',0)
            v.cube((s*.98,-3.66,.62),(.34,.05,.14),'tail',.008); v.cube((s*1.12,-.35,.62),(.05,1.9,.36),'dark',.01); v.tube([(s*1.12,-1.3,.8),(s*1.12,.6,.8)],.018,'chrome',5)
        for u in(-.55,.55): v.tube([(u,-3.67,.85),(u,-3.68,3.05)],.02,'chrome',5)
        v.cube((0,-3.665,1.98),(.02,.02,2.25),'black',0); v.cube((0,-.9,.70),(.9,5.3,.2),'dark',0); v.cube((0,-3.62,.52),(2.2,.09,.12),'black',.01); v.cube((0,.55,.55),(1.7,.7,.42),'steel',.04); v.cube((0,2.6,2.50),(1.5,.9,.10),'@L',.04)
    build('lorry',p,1.10,g,[((3.76,1.24),(3.52,2.28),.99,.95)],[],(2.95,),.47,.27,.93,belt=1.34,zs=1.05,tumble=.07,plan=.16,plan2=0,span=8,wheel='steel',crown=.04,lampf=[(.62,1.0,.74,.94,.04,'lamp'),(.84,1.02,.98,1.05,.02,'amber')],lampr=[],grille=[(-.52,.52,.72,1.12,.04,'grille')],bump=('black',.44,.68),bumpr=('dark',.62,.66),plate=(.50,.64),step=.38,mirror=(3.45,1.85,.36),extra=x,
      lines=[[(3.44,1.3),(3.46,.98)],[(2.28,2.36),(2.28,.74)],[(1.98,1.3),(3.7,1.3)]],handles=[(2.46,1.22)],xw=(-2.3,))
# ---- hidden cars: exported without wheels, because the player drives them ----
@car
def sungura():
    p=[(1.62,.24,.06),(1.72,.42,.14),(1.66,.72,.22),(1.02,.93,.16),(.62,1.05,.10),(.18,1.42,.26),(-.62,1.44,.42),(-1.30,1.10,.30),(-1.66,.72,.22),(-1.66,.36,.10),(-1.58,.24,.05)]
    g=[fl([(.44,1.04,.05),(-.34,1.04,.05),(-.34,1.36,.05),(.12,1.35,.10)]),fl([(-.44,1.04,.05),(-.98,1.06,.07),(-.70,1.33,.12),(-.44,1.36,.04)])]
    def x(v,P,f,b):
        for s in(-1,1): v.tube([(s*.70,1.70,.36),(s*.70,1.76,.44),(s*.50,1.79,.44)],.02,'chrome',6); v.tube([(s*.70,-1.64,.36),(s*.70,-1.70,.44),(s*.50,-1.73,.44)],.02,'chrome',6)
        for y,q in((1.80,1),(-1.74,-1)): v.tube([(-.74,y-.10*q,.40),(-.5,y,.40),(.5,y,.40),(.74,y-.10*q,.40)],.032,'chrome',8)
        
        for s in(-1,1):
            P([(s*.50+math.cos(a)*.105,.66+math.sin(a)*.105) for a in [i*math.tau/16 for i in range(16)]],F(1.72),-.34,.035,'round',0); v.tube([(s*.50+math.cos(a)*.112,1.752,.66+math.sin(a)*.112) for a in [i*math.tau/14 for i in range(15)]],.014,'chrome',5)
            P(rect(s*.52-.06,.52,s*.52+.06,.72,.05),B(-1.66),-.25,.05,'tail',0)
        v.cube((0,-1.5,.90),(.5,.05,.03),'chrome',.008)
    build('sungura',p,.74,g,[((.62,1.05),(.18,1.42),.58,.82)],[((-1.30,1.10),(-.72,1.43),.46,.84)],(1.08,-1.06),.27,.16,.63,belt=1.03,zs=.70,tumble=.24,plan=.24,plan2=.22,flare=.02,crown=.07,bevel=.07,
      grille=[(-.24,.24,.52,.62,.04,'grille')],bump=None,plate=(.34,.50),extra=x,wheels=False,strip='chrome',handles=[(-.24,.92)],
      lines=[[(.52,1.02),(.56,.7),(.50,.32),(-.50,.32)],[(-.39,1.38),(-.39,.32)]],dirt=.7,mirror=(.36,1.10,.10))
@car
def mzee():
    p=[(2.30,.26,.05),(2.38,.46,.05),(2.38,.80,.06),(2.30,.88,.06),(.92,.96,.06),(.42,1.40,.14),(-.72,1.42,.18),(-1.22,1.00,.08),(-2.32,.92,.06),(-2.40,.80,.06),(-2.38,.44,.05),(-2.32,.28,.05)]
    g=[fl([(.70,.98,.03),(-.14,.98,.03),(-.14,1.35,.03),(.34,1.34,.05)]),fl([(-.24,.98,.03),(-1.02,.99,.03),(-.68,1.34,.06),(-.24,1.35,.03)])]
    def x(v,P,f,b):
        for y,q in((2.45,1),(-2.45,-1)):
            v.tube([(-.92,y-.42*q,.46),(-.90,y-.10*q,.46),(-.80,y,.46),(.80,y,.46),(.90,y-.10*q,.46),(.92,y-.42*q,.46)],.05,'chrome',8)
            for s in(-1,1): v.cube((s*.42,y+.02*q,.47),(.06,.07,.18),'chrome',.02)
        for s in(-1,1): v.tube([(s*.80,.98,.99),(s*.70,.44,1.41),(s*.70,-.74,1.42),(s*.80,-1.22,1.01)],.011,'chrome',5)
        P(rect(-.37,.60,.37,.80,.02),f,-.10,.045,'grille'); v.cube((0,2.31,.93),(.03,.09,.07),'chrome',.01)
    build('mzee',p,.88,g,[((.92,.96),(.42,1.40),.74,.86)],[((-1.22,1.0),(-.72,1.42),.68,.88)],(1.45,-1.38),.32,.17,.72,belt=.965,zs=.80,tumble=.17,plan=.07,plan2=.06,flare=.008,crown=.03,bevel=.05,
      lampf=[(.62,.84,.59,.81,.105,'round'),(.38,.60,.59,.81,.105,'round')],lampr=[(.42,.84,.58,.78,.02,'tail')],bump=None,plate=(.40,.60),extra=x,wheels=False,strip='chrome',handles=[(-.02,.88),(-.94,.88)],mirror=(1.05,1.05,.09),
      lines=[[(.80,.94),(.84,.72),(.82,.34),(-1.0,.34)],[(-.19,1.36),(-.19,.34)],[(-1.06,.98),(-1.03,.7)],[(.98,.80),(2.34,.80)]],dirt=.6)
@car
def shamba():
    p=[(2.24,.34,.05),(2.32,.52,.05),(2.32,.84,.08),(2.20,.96,.08),(1.10,1.06,.08),(.66,1.56,.14),(-.34,1.58,.12),(-.46,1.06,.04),(-2.30,1.02,.04),(-2.34,.50,.04),(-2.28,.38,.04)]
    g=[fl([(.90,1.08,.03),(-.18,1.08,.03),(-.18,1.50,.04),(.60,1.49,.07)])]
    def x(v,P,f,b):
        boolean(v.body,prism(rect(-.76,-2.24,.76,-.56),(V((0,0,0)),V((1,0,0)),V((0,1,0)),V((0,0,1))),.62,1.4))
        for s in(-1,1): v.tube([(s*.80,-.60,1.05),(s*.80,-2.26,1.03)],.022,'black',6); v.tube([(s*.72,-.52,1.02),(s*.72,-.52,1.62)],.022,'black',6)
        v.tube([(-.72,-.52,1.62),(.72,-.52,1.62)],.022,'black',6)
        for i,(a,c,h) in enumerate(((-.42,-1.0,.42),(.30,-.95,.36),(-.05,-1.65,.40))): v.cube((a,c,.62+h/2),(.52,.50,h),'yellow' if i==1 else 'white',.07)
        v.cube((0,-2.335,.90),(1.0,.02,.05),'black',.004)
    build('shamba',p,.86,g,[((1.10,1.06),(.66,1.56),.72,.88)],[((-.46,1.08),(-.36,1.54),.62,.95)],(1.42,-1.36),.34,.20,.70,belt=1.06,zs=.84,tumble=.13,plan=.12,plan2=.02,flare=.02,crown=.02,bevel=.045,
      lampf=[(.56,.80,.62,.84,.105,'round')],lampr=[(.72,.84,.56,.86,.02,'tail')],grille=[(-.50,.50,.62,.84,.03,'grille')],bump=('chrome',.40,.54),bumpr=('black',.40,.52),plate=(.42,.66),extra=x,wheels=False,handles=[(-.10,.96)],
      lines=[[(1.0,1.04),(1.02,.8),(.96,.44),(-.30,.44)],[(-.27,1.52),(-.27,.44)],[(-.50,1.04),(-.50,.42)]],dirt=1.5)
@car
def kifaru():
    p=[(1.98,.50,.04),(2.02,.66,.04),(2.02,1.10,.05),(1.92,1.18,.05),(.86,1.22,.04),(.66,1.86,.06),(-2.02,1.90,.06),(-2.10,1.16,.04),(-2.10,.52,.04)]
    g=[fl([(.72,1.25,.02),(-.02,1.25,.02),(-.02,1.74,.02),(.58,1.74,.03)]),rect(-.90,1.25,-.12,1.74,.03),rect(-1.88,1.27,-1.02,1.70,.04)]
    def x(v,P,f,b):
        w=wheel2(.40,.22,'steel'); w.data.transform(Matrix.Translation((.18,-2.24,1.12))@Matrix.Rotation(-math.pi/2,4,'Z')); keep.append(w)
        for s in(-1,1):
            v.tube([(s*.78,.45,1.96),(s*.78,-1.85,2.0)],.02,'black',6); v.cube((s*.94,.0,.50),(.12,1.7,.05),'black',.012); v.cube((s*.80,1.45,1.22),(.34,1.0,.03),'@L',.01)
        for i in range(7): v.tube([(-.78,.4-i*.37,1.985),(.78,.4-i*.37,1.985)],.014,'black',5)
        v.cube((-.25,-.9,2.10),(.8,.9,.20),'white',.05); v.tube([(.90,1.0,1.0),(.99,.95,1.25),(.90,.72,1.95),(.90,.80,2.02)],.035,'black',7)
        for s in(-1,1): v.tube([(s*.40,2.06,.55),(s*.40,2.16,.62),(s*.40,2.16,1.10),(s*.40,2.06,1.16)],.026,'black',6)
        v.tube([(-.70,2.16,1.0),(.70,2.16,1.0)],.026,'black',6)
    keep=[]; o=build('kifaru',p,.90,g,[((.86,1.22),(.66,1.86),.80,.96)],[((-2.10,1.28),(-2.03,1.84),.62,.98)],(1.32,-1.36),.41,.25,.77,belt=1.22,zs=.98,tumble=.06,plan=.03,plan2=.02,flare=.05,crown=.01,bevel=.03,
      lampf=[(.56,.80,.78,1.02,.115,'round')],lampr=[(.76,.88,.72,.96,.02,'tail')],grille=[(-.50,.50,.74,1.06,.03,'grille')],bump=('black',.50,.66),plate=(.52,.60),extra=x,wheels=False,handles=[(.08,1.10),(-.80,1.10)],mirror=(.74,1.34,.18),keep=keep,
      lines=[[(.80,1.2),(.80,.56),(-.02,.56)],[(-.07,1.78),(-.07,.56),(-.90,.56)],[(-.96,1.78),(-.96,1.0)],[(1.98,.62),(1.75,.62)]],dirt=1.6)
@car
def umeme():
    p=[(2.06,.16,.04),(2.18,.30,.05),(2.16,.48,.10),(1.96,.62,.16),(.96,.84,.14),(.16,1.20,.30),(-.52,1.21,.45),(-1.66,.90,.16),(-2.08,.88,.05),(-2.14,.62,.06),(-2.06,.24,.05)]
    g=[fl([(.66,.87,.04),(-.36,.87,.03),(-.36,1.13,.04),(.10,1.13,.10)]),fl([(-.45,.88,.03),(-1.10,.91,.04),(-.70,1.10,.08),(-.45,1.13,.03)])]
    def x(v,P,f,b):
        for s in(-1,1): v.cube((s*.56,-1.90,1.00),(.04,.20,.20),'black',.01); v.tube([(s*.42,-1.9,.26),(s*.42,-2.20,.26)],.045,'chrome',8); v.cube((s*.90,.0,.21),(.10,1.85,.05),'black',.015); v.cube((s*.24,1.25,.80),(.16,.42,.03),'black',.01)
        v.cube((0,-1.94,1.11),(1.62,.30,.03),'black',.012); v.cube((0,2.14,.17),(1.6,.22,.03),'black',.01); v.cube((0,-2.05,.24),(1.2,.22,.10),'black',.02)
    build('umeme',p,.92,g,[((.96,.84),(.16,1.20),.74,.80)],[((-1.66,.90),(-.52,1.21),.62,.84)],(1.28,-1.26),.33,.25,.77,belt=.86,zs=.62,tumble=.30,plan=.26,plan2=.12,flare=.06,crown=.06,
      lampf=[(.50,.84,.50,.59,.03,'lamp')],lampr=[(.36,.86,.70,.79,.03,'tail')],grille=[(-.62,.62,.24,.42,.05,'grille')],bump=None,plate=(.44,.50),extra=x,wheels=False,handles=[(-.26,.76)],mirror=(.62,.94,.10),
      lines=[[(.76,.84),(.80,.6),(.74,.28),(-.36,.28)],[(-.405,1.14),(-.44,.62),(-.40,.28)]],dirt=.35)
@car
def nyota():
    p=[(3.42,.36,.06),(3.52,.60,.07),(3.50,1.10,.12),(3.28,2.36,.24),(2.92,2.62,.22),(-3.30,2.62,.20),(-3.50,2.30,.12),(-3.54,.60,.08),(-3.48,.36,.05)]
    g=[rect(-3.18+i*1.06,1.36,-2.18+i*1.06,2.12,.07) for i in range(5)]+[fl([(2.16,.66,.04),(2.80,.66,.04),(2.72,2.18,.08),(2.16,2.18,.04)])]
    def x(v,P,f,b):
        v.plate(rect(-.74,2.20,.74,2.44,.04),F(3.24),-.12,.015,'black'); v.tube([(-.6,3.53,1.18),(-.1,3.45,1.62)],.012,'black',4); v.tube([(.12,3.53,1.18),(.62,3.45,1.62)],.012,'black',4)
        for s in(-1,1): v.tube([(s*.84,2.4,2.62),(s*.84,2.3,2.76),(s*.84,-2.9,2.78),(s*.84,-3.0,2.64)],.018,'chrome',5); v.cube((s*1.075,-.4,1.30),(.02,5.8,.035),'chrome',.004)
        for y in(1.4,.2,-1.0,-2.2): v.tube([(-.84,y,2.77),(.84,y,2.77)],.014,'chrome',5)
        for i in range(5): v.cube((-.6+i*.3,3.02,2.66),(.12,.06,.05),'amber' if i%2 else 'white',.008)
        v.tube([(-.80,-3.56,.6),(-.80,-3.58,2.5)],.016,'chrome',5); v.tube([(-.50,-3.56,.6),(-.50,-3.58,2.5)],.016,'chrome',5)
        for i in range(6): v.tube([(-.80,-3.57,.7+i*.33),(-.50,-3.57,.7+i*.33)],.012,'chrome',4)
    build('nyota',p,1.06,g,[((3.50,1.10),(3.28,2.36),.94,.94)],[((-3.535,1.40),(-3.50,2.30),.74,.96)],(2.10,-1.86),.42,.25,.90,belt=1.33,zs=.98,tumble=.07,plan=.20,plan2=.08,span=7.6,crown=.04,bevel=.09,
      lampf=[(.60,.98,.70,.92,.06,'lamp'),(.86,1.0,.95,1.02,.02,'amber')],lampr=[(.84,1.0,.72,1.12,.03,'tail')],grille=[(-.48,.48,.68,.92,.04,'grille')],bump=('@L',.36,.62),plate=(.44,.46),step=.55,mirror=(3.30,1.75,.32),extra=x,wheels=False,
      lines=[[(2.12,2.24),(2.12,.42)],[(2.84,2.24),(2.84,.42)],[(2.48,2.14),(2.48,.46)],[(-3.4,.72),(2.1,.72)]])
    c=bpy.data.images.load(TEX+'pan_nyota.jpg'); c.colorspace_settings.name='Non-Color'; w,h=c.size; a=np.empty(w*h*4,np.float32); c.pixels.foreach_get(a); A=Canvas(w,h); base=a.reshape(h,w,4)[...,:3].copy(); A.a[:]=(.05,.16,.42)
    for sd,b0 in((1,h//2),(0,0)):
        q=(1-(A.X-10)/(w*.98)) if sd else (A.X-10)/(w*.98); z=(A.Y-b0-5)/(h//2*.96)*3.8; on=(A.Y>=b0)&(A.Y<b0+h//2)
        for lo,wd,colr in((.62,.34,(.93,.74,.12)),(1.02,.07,(.95,.95,.93)),(1.16,.05,(.85,.12,.10))): e=lo+.42*np.clip((.55-q)*2,0,1)**1.6; A.mix(np.clip((z-e)*40,0,1)*np.clip((e+wd-z)*40,0,1)*on,colr)
        A.mix(A.text('NYOTA YA MTAA',w*(.60 if sd else .40),b0+.93/3.8*h/2*.96+5,24),(.97,.97,.95)); A.mix(np.clip((z-2.30)*40,0,1)*on,(.95,.95,.93))
    A.a*=base; A.save(TEX+'pan_nyota.jpg',93)
if __name__=='__main__':
    a=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else list(CARS)
    for n in a: CARS[n]()
