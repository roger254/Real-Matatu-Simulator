"""Three loud matatus for Rongai, names and art our own: blender -b -P nganya.py -- [body] [radi chui tufani]
The big one is a new body (nganya.glb) with room for art on its flanks; Tufani is a coat for matatu_lite."""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import cars2; from cars2 import *; from vlib import smooth
SPAN,TALL=7.6,2.9                                   # metres covered by the picture of one side
def sheet(span,w):
    """2048 x 1024: left side, right side, then front, back and roof below"""
    def atlas(ax,c):
        u=(c.y+SPAN/2)/SPAN; z=c.z/TALL
        if ax=='L': return ((1-u)*.5,.5+z*.5)
        if ax=='R': return (.5+u*.5,.5+z*.5)
        if ax=='F': return ((-c.x+1.15)/2.3*.25,z*.5)
        if ax=='B': return (.25+(c.x+1.15)/2.3*.25,z*.5)
        return (.52+(c.x+1.15)/2.3*.2,.02+u*.46)
    return atlas
def body():
    cars2.gatlas=sheet; cars2.picture=lambda *a:None
    p=[(3.42,.30,.06),(3.54,.54,.07),(3.50,1.10,.12),(3.24,2.40,.24),(2.86,2.64,.20),(-3.30,2.64,.20),(-3.50,2.30,.12),(-3.54,.54,.08),(-3.48,.30,.05)]
    g=[rect(-1.50+i*1.15,1.42,-.44+i*1.15,2.12,.09) for i in range(3)]+[fl([(2.16,.62,.04),(2.80,.62,.04),(2.72,2.18,.08),(2.16,2.18,.04)])]
    def x(v,P,f,b):
        v.tube([(-.6,3.53,1.18),(-.1,3.45,1.62)],.012,'black',4); v.tube([(.12,3.53,1.18),(.62,3.45,1.62)],.012,'black',4)
        # sun visor with a row of lamps, and a wing at the back
        v.plate([(-.98,2.24),(.98,2.24),(.90,2.56),(-.90,2.56)],F(3.30),-.16,.075,'@F',.02)
        for i in range(7): v.cube((-.78+i*.26,3.02,2.735),(.17,.10,.10),'lamp',.02)
        v.cube((0,2.96,2.70),(1.76,.05,.05),'chrome',.01)
        v.cube((0,-3.42,2.88),(2.0,.46,.045),'@T',.018)
        for s in(-1,1):
            v.cube((s*.98,-3.42,2.86),(.04,.52,.20),'@L',.012); v.cube((s*.62,-3.36,2.74),(.05,.22,.22),'black',.01)
            v.cube((s*1.075,.12,.30),(.09,3.05,.17),'black',.03); v.cube((s*1.125,.12,.34),(.02,2.95,.03),'chrome',.004)     # skirts
            for i in range(9): v.cube((s*1.125,-1.2+i*.33,.27),(.02,.09,.05),'amber' if i%2 else 'white',.008)
            v.tube([(s*.72,2.2,2.66),(s*.72,2.1,2.78),(s*.72,-2.6,2.80),(s*.72,-2.75,2.68)],.022,'chrome',6)
            v.tube([(s*.95,3.60,.40),(s*.95,3.66,.62),(s*.62,3.70,.72)],.028,'chrome',6)
            for i in range(3): v.cube((s*(.60+.15*i),-3.56,1.30),(.11,.05,.11),'tail',.015)                                  # extra round-the-back lamps
            v.cube((s*1.06,2.02,2.50),(.05,.10,.06),'amber',.01); v.cube((s*1.06,-3.1,2.50),(.05,.10,.06),'amber',.01)
            v.tube([(s*.55,-3.45,.30),(s*.55,-3.68,.30)],.055,'chrome',10)
        for y in(1.4,.2,-1.0,-2.2): v.tube([(-.72,y,2.79),(.72,y,2.79)],.014,'chrome',5)
        v.cube((0,-.4,2.70),(.80,1.3,.12),'white',.04)
    build('nganya',p,1.06,g,[((3.50,1.14),(3.27,2.26),.94,.95)],[((-3.525,1.62),(-3.50,2.30),.74,.96)],(2.10,-1.86),.44,.27,.92,belt=1.39,zs=.98,tumble=.065,plan=.20,plan2=.08,span=7.6,crown=.04,bevel=.09,wheel='rim',flare=.035,
      lampf=[(.58,.98,.72,.94,.05,'lamp'),(.62,.80,.40,.54,.05,'round'),(.86,1.0,.98,1.05,.02,'amber')],lampr=[(.86,1.0,.72,1.12,.03,'tail')],grille=[(-.46,.46,.68,.94,.05,'grille')],bump=('@F',.28,.60),bumpr=('@B',.28,.58),plate=(.42,.44),step=.45,mirror=(3.30,1.80,.34),extra=x)
# ---- painting ----
W,Hh=2048,1024
def word(A,t,cx,cy,height,width=None,shear=.25,fat=.03):
    """slanted, heavy letters: a mask"""
    c=bpy.data.curves.new('t','FONT'); c.body=t; c.align_x='CENTER'; c.offset=fat; c.shear=shear; o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); bpy.context.view_layer.update()
    me=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); me.calc_loop_triangles(); P=np.array([v.co[:2] for v in me.vertices]); lo,hi=P.min(0),P.max(0)
    k=height/(hi[1]-lo[1]); kx=min(k,width/(hi[0]-lo[0])) if width else k; P=(P-(lo+hi)/2)*[kx,k]+[cx,cy]; S=3; m=np.zeros((A.h*S,A.w*S),bool)
    for tr in me.loop_triangles:
        q=P[list(tr.vertices)]*S; x0,y0=np.maximum(np.floor(q.min(0)).astype(int),0); x1,y1=np.minimum(np.ceil(q.max(0)).astype(int)+1,[A.w*S,A.h*S])
        if x1<=x0 or y1<=y0: continue
        yy,xx=np.mgrid[y0:y1,x0:x1]+.5; e=[(q[(i+1)%3][0]-q[i][0])*(yy-q[i][1])-(q[(i+1)%3][1]-q[i][1])*(xx-q[i][0]) for i in range(3)]
        m[y0:y1,x0:x1]|=((e[0]>=0)&(e[1]>=0)&(e[2]>=0))|((e[0]<=0)&(e[1]<=0)&(e[2]<=0))
    bpy.data.objects.remove(o); return m.reshape(A.h,S,A.w,S).mean((1,3)).astype(np.float32)
def grow(m,r): return np.clip(blur(m,max(1,int(r/2)))*6,0,1)
def tag(A,t,cx,cy,h,top,low,edge=(.02,.02,.03),glow=None,width=None,shear=.25):
    """a name in the graffiti way: glow, thick outline, fill that changes from top to bottom, and a shine"""
    m=word(A,t,cx,cy,h,width,shear)
    if glow is not None: A.mix(np.clip(blur(m,int(h*.16))*1.5,0,1),glow,.9)
    A.mix(np.roll(grow(m,h*.09),(-int(h*.05),int(h*.04)),(0,1)),(0,0,0),.75); A.mix(grow(m,h*.10),edge); A.mix(grow(m,h*.03),(.97,.97,.97))
    k=np.clip((A.Y-(cy-h/2))/h,0,1)[...,None]; A.a=A.a*(1-m[...,None])+(np.asarray(low)*(1-k)+np.asarray(top)*k)*m[...,None]
    A.mix(m*np.clip(1-np.abs(A.Y-(cy+h*.27))/(h*.05),0,1),(1,1,1),.6)
def bolt(A,p,q,rng,width,col,forks=2,jag=.16):
    pts=[np.array(p,float),np.array(q,float)]
    for lv in range(5):
        out=[pts[0]]
        for a,b in zip(pts,pts[1:]): d=b-a; out+=[(a+b)/2+np.array([-d[1],d[0]])*rng.uniform(-jag,jag),b]
        pts=out
    m=A.line(pts,width); A.mix(np.clip(blur(m,int(width*2.2)+2)*2.2,0,1),col,.8); A.mix(A.line(pts,width*1.5),col); A.mix(m,(1,1,1),.95)
    for f in range(forks):
        i=rng.integers(6,len(pts)-6); d=pts[-1]-pts[0]; a=rng.uniform(.4,.8)*rng.choice([-1,1]); e=np.array([d[0]*math.cos(a)-d[1]*math.sin(a),d[0]*math.sin(a)+d[1]*math.cos(a)])*rng.uniform(.2,.4); bolt(A,pts[i],pts[i]+e,rng,width*.55,col,0)
def star(A,cx,cy,r,col):
    m=A.poly([(cx+math.cos(math.pi/2+i*math.pi/5)*r*(1 if i%2==0 else .42),cy+math.sin(math.pi/2+i*math.pi/5)*r*(1 if i%2==0 else .42)) for i in range(10)]); A.mix(m,col)
def dust(A,col=(.42,.32,.24),low=.42):
    nz=noise(A.w,A.h,40,3); A.mix(np.clip(1-(A.Y-A.h*.10)/(A.h*low*.5),0,1)**2*(.25+.6*nz),col,.6)
def psv(A,z,h,left,right):
    A.mix(A.rrect(0,z-h/2,A.w,z+h/2),(.92,.70,.05))
    for t,x in((left,A.w*.17),(right,A.w*.80)): A.mix(word(A,t,x,z,h*.62,None,0,.012),(.05,.05,.05))
class Side(Canvas):
    """one side, 1024 x 512, front on the left; the right side is painted again, not mirrored, so words read well"""
def lay(name,side,front,back,roof,plate=None,pane=None):
    S=Canvas(W,Hh); half=Hh//2
    for i in(0,1):
        A=Canvas(1024,512); side(A,(lambda x:x) if i==0 else (lambda x:1024-x)); dust(A); S.a[half:,i*1024:(i+1)*1024]=A.a
    A=Canvas(512,512); front(A); dust(A); S.a[:half,:512]=A.a
    A=Canvas(512,512); back(A); dust(A); S.a[:half,512:1024]=A.a
    A=Canvas(1024,512); roof(A); S.a[:half,1024:]=A.a
    S.save(TEX+f'livery_{name}.jpg',93); print('PAINTED',name)
def fade(A,cols,ang=0.0,X=None):
    """background through a list of colours from the front backwards"""
    x=A.X if X is None else X; t=np.clip(x/A.w+ang*(A.Y/A.h-.5),0,1)*(len(cols)-1); i=np.minimum(t.astype(int),len(cols)-2); f=(t-i)[...,None]; C=np.asarray(cols,np.float32); f=f*f*(3-2*f); A.a=C[i]*(1-f)+C[i+1]*f
# pixel helpers for the big body: metres from the front, metres up
PX=lambda y:(SPAN/2-y)/SPAN*1024
PZ=lambda z:z/TALL*512
def radi():
    cy,pu,ye=(.05,.85,1.0),(.62,.10,.95),(1.0,.86,.10)
    def side(A,X):
        r=np.random.default_rng(5); fade(A,[(.10,.03,.42),(.38,.03,.80),(.85,.06,.72),(.40,.03,.85),(.05,.03,.30)],.25,X(A.X)); n=noise(1024,512,9,2)*.6+noise(1024,512,26,4)*.4; A.mix(np.clip((n-.45)*2.2,0,1),(.55,.12,.85),.45)
        for a,b,c,d,w in((980,500,560,40,7),(700,512,330,190,4),(1010,300,760,20,4),(420,512,60,250,4),(860,512,900,140,3)): bolt(A,(X(a),b),(X(c),d),r,w,cy if w>3 else pu,3)
        for k in range(26): star(A,X(r.uniform(20,1000)),r.uniform(PZ(2.2),505),r.uniform(2,6),(1,1,1))
        for lo,h,c in((.40,.10,ye),(.53,.04,cy)): A.mix(np.clip((A.Y-PZ(lo))/1.5,0,1)*np.clip((PZ(lo+h)-A.Y)/1.5,0,1),c)
        psv(A,PZ(1.30),PZ(.12),'RONGAI  MAGADI RD','29 PASSENGERS')
        tag(A,'RADI',X(PX(-2.62)),PZ(1.86),PZ(.86),(1,1,.75),ye,(.02,.01,.08),cy,PX(0)-PX(1.75)); tag(A,'RADI',X(PX(.12)),PZ(.86),PZ(.62),(.9,1,1),cy,(.02,.01,.08),(1,.2,.8),PX(0)-PX(2.7))
        A.mix(word(A,'MWANGA WA USIKU',X(PX(.35)),PZ(2.36),PZ(.17),None,.25,.02),ye)
    def front(A):
        fade(A,[(.10,.03,.42),(.80,.06,.75),(.10,.03,.42)]); r=np.random.default_rng(9); bolt(A,(20,430),(250,150),r,5,cy); bolt(A,(492,430),(262,150),r,5,cy); tag(A,'RADI',256,PZ(2.41),46,(1,1,.8),ye,(.02,.01,.08),cy); A.mix(A.rrect(0,PZ(1.10),512,PZ(1.14)),ye)
    def back(A):
        fade(A,[(.10,.03,.42),(.80,.06,.75),(.10,.03,.42)]); r=np.random.default_rng(3); bolt(A,(60,500),(200,60),r,6,cy); bolt(A,(450,500),(330,60),r,6,pu); tag(A,'RADI',256,PZ(1.02),70,(1,1,.75),ye,(.02,.01,.08),cy); A.mix(word(A,'KAA MACHO',256,PZ(2.44),24,None,.25,.02),(1,1,1)); A.mix(A.rrect(0,PZ(.60),512,PZ(.66)),ye)
    def roof(A): fade(A,[(.12,.02,.34),(.34,.03,.55)])
    lay('radi',side,front,back,roof)
def spots(A,X,r,size=1.0,col=(.05,.03,.02),n=560,keep=None):
    """leopard rosettes: broken rings, closer and smaller towards the edges"""
    P=[]
    for _ in range(n*12):
        p=(r.uniform(0,A.w),r.uniform(0,A.h)); s=r.uniform(11,17)*size
        if all((p[0]-q[0])**2+(p[1]-q[1])**2>((s+q[2])*1.05)**2 for q in P): P.append((*p,s))
        if len(P)>=n: break
    m=np.zeros((A.h,A.w),np.float32); inner=m.copy()
    for x,y,s in P:
        x0,x1,y0,y1=int(max(0,x-s*1.6)),int(min(A.w,x+s*1.6)),int(max(0,y-s*1.6)),int(min(A.h,y+s*1.6)); yy,xx=np.mgrid[y0:y1,x0:x1]; a=np.arctan2(yy-y,xx-x); d=np.hypot(xx-x,yy-y); ph=r.uniform(0,6.3,3)
        R=s*(.80+.12*np.sin(2*a+ph[0])+.08*np.sin(3*a+ph[1])); wd=s*.20*(1+.4*np.sin(a*2+ph[2])); gap=np.clip((np.sin(a*3+ph[0])+.72)*4,0,1)
        q=np.clip((wd-np.abs(d-R))/1.2+.5,0,1)*gap; m[y0:y1,x0:x1]=np.maximum(m[y0:y1,x0:x1],q); inner[y0:y1,x0:x1]=np.maximum(inner[y0:y1,x0:x1],np.clip((R-d)/2,0,1))
    k=1 if keep is None else keep; A.mix(inner*k,(.62,.30,.05),.55); A.mix(m*k,col)
def eye(A,cx,cy,r,d):
    """one big cat eye; d says which way it leans"""
    t=np.linspace(0,1,24); up=[(cx+d*(x*2-1)*r*1.5,cy+math.sin(x*math.pi)*r*.80+(x-.5)*r*.7) for x in t]; lo=[(cx+d*(x*2-1)*r*1.5,cy-math.sin(x*math.pi)*r*.62+(x-.5)*r*.7) for x in t[::-1]]
    m=A.poly(up+lo); A.mix(grow(m,r*.55),(.02,.02,.02)); A.mix(np.clip(blur(m,int(r*.5))*1.2,0,1),(.55,.95,.10),.35); A.mix(m,(.62,.92,.08)); q=np.hypot(A.X-cx,A.Y-cy)/r; A.mix(m*np.clip(q-.35,0,1),(.05,.30,.05),.9)
    A.mix(m*np.clip(1.5-np.hypot((A.X-cx)/(r*.16),(A.Y-cy)/(r*.62)),0,1),(.01,.01,.01)); A.mix(A.disc(cx+r*.24,cy+r*.24,r*.13),(1,1,1)); A.mix(A.line(up,r*.10),(.02,.02,.02))
def claws(A,x,y,h,lean):
    for k in range(4):
        p=[(x+k*h*.20+lean*t*h+math.sin(t*3+k)*2,y-t*h*(.86+.08*(k%2))) for t in np.linspace(0,1,10)]
        for a,b,t in zip(p,p[1:],np.linspace(0,1,9)): A.mix(A.line([a,b],h*.085*math.sin(math.pi*min(1,.12+t*.9))+1),(.02,.02,.02)); A.mix(A.line([(a[0]+1.5,a[1]),(b[0]+1.5,b[1])],h*.03*math.sin(math.pi*min(1,.12+t*.9))+.5),(.80,.08,.05))
def chui():
    go,bl=(.95,.60,.10),(.03,.025,.02)
    def coat(A,X,r,dark):
        fade(A,[(.98,.76,.30),(.95,.58,.12),(.86,.42,.06),(.80,.10,.03),(.10,.03,.02)] if dark else [(.95,.62,.16),(.98,.74,.28),(.95,.62,.16)],0,X(A.X)); spots(A,X,r,1.0,n=420,keep=np.clip((880-X(A.X))/200,0,1) if dark else None)
    def side(A,X):
        r=np.random.default_rng(8); coat(A,X,r,True); cx=X(PX(-2.62)); A.mix(np.clip(1.25-np.hypot((A.X-cx)/150,(A.Y-PZ(1.9))/105),0,1)*2,bl)
        eye(A,cx-52,PZ(1.98),27,-1); eye(A,cx+52,PZ(1.98),27,1)
        A.mix(np.clip((PZ(.42)-A.Y)/2,0,1),bl); A.mix(A.rrect(0,PZ(.42),1024,PZ(.47)),(.80,.08,.05))
        psv(A,PZ(1.30),PZ(.12),'RONGAI  MAGADI RD','29 PASSENGERS'); claws(A,X(PX(1.95))-24,PZ(1.20),PZ(.70),.15 if X(0)==0 else -.15)
        tag(A,'CHUI',X(PX(.05)),PZ(.87),PZ(.56),(1,.96,.80),go,bl,None,PX(0)-PX(2.7)); A.mix(A.rrect(*sorted((X(PX(1.95)),X(PX(-1.35))))[:1],PZ(2.24),sorted((X(PX(1.95)),X(PX(-1.35))))[1],PZ(2.48),6),bl); A.mix(word(A,'MWENDO WA CHUI',X(PX(.30)),PZ(2.36),PZ(.15),None,.25,.02),go)
        tag(A,'CHUI',cx,PZ(1.56),PZ(.24),(1,.96,.80),go,bl)
    def front(A):
        coat(A,lambda x:x,np.random.default_rng(2),False); A.mix(A.rrect(40,PZ(2.20),472,PZ(2.62)),bl); tag(A,'CHUI',256,PZ(2.41),46,(1,.96,.80),go,bl); A.mix(A.rrect(0,0,512,PZ(.62)),bl)
    def back(A):
        coat(A,lambda x:x,np.random.default_rng(4),False); A.mix(np.clip(1.3-np.hypot((A.X-256)/190,(A.Y-PZ(1.12))/85),0,1)*2,bl); eye(A,190,PZ(1.24),30,-1); eye(A,322,PZ(1.24),30,1); tag(A,'CHUI',256,PZ(.84),40,(1,.96,.80),go,bl); A.mix(A.rrect(120,PZ(2.36),392,PZ(2.53)),bl); A.mix(word(A,'TARATIBU',256,PZ(2.445),21,None,.25,.02),go); A.mix(A.rrect(0,0,512,PZ(.60)),bl)
    def roof(A): fade(A,[(.10,.06,.03),(.05,.03,.02)])
    lay('chui',side,front,back,roof)
def tufani():
    """laid out like livery_a.jpg: 5 m by 2.5 m a side, front and back 2.2 m high, windows and plate copied from it"""
    te,aq,wh=(.02,.45,.58),(.10,.88,.92),(.93,.99,1.0); QX=lambda y:(2.5-y)/5*1024; QZ=lambda z:z/2.5*512
    def swirl(A,cx,cy,R,seed,k=1):
        d=np.hypot(A.X-cx,(A.Y-cy)*1.15)+1e-3; a=np.arctan2(A.Y-cy,(A.X-cx)*k); n=noise(A.w,A.h,14,seed)
        for w,arms,col in((.55,3,aq),(.80,3,(.03,.45,.60)),(.90,6,wh)): s=np.sin(arms*a+np.log(d/8)*5.2+n*2.4); A.mix(np.clip((s-w)*7,0,1)*np.clip(1.25-d/R,0,1),col,.95)
        A.mix(np.clip(1.4-d/(R*.07),0,1),(.01,.08,.12))
    def side(A,X):
        r=np.random.default_rng(6); k=1 if X(0)==0 else -1; fade(A,[(.02,.55,.72),(.04,.78,.80),(1.0,.55,.20),(.92,.10,.42)],.2,X(A.X)); swirl(A,X(QX(-1.45)),QZ(1.05),330,3,k)
        x=X(A.X); h=QZ(.52)+np.sin(x/62)*13+np.sin(x/23+1)*4; A.mix(np.clip((h-A.Y)/2,0,1),(.02,.22,.34)); A.mix(np.clip(1-np.abs(A.Y-h)/4,0,1)*1.4,wh)
        for _ in range(90): A.mix(A.disc(r.uniform(0,1024),QZ(.52)+abs(r.normal(0,24))+8,r.uniform(1,3)),wh,.9)
        for a,b,c,d in((1.6,2.4,1.0,1.1),(.2,2.45,-.35,1.2)): bolt(A,(X(QX(a)),QZ(b)),(X(QX(c)),QZ(d)),r,2.5,(1,.95,.5),1)
        psv(A,QZ(1.02),QZ(.105),'RONGAI  LANGATA RD','14 PASSENGERS')
        tag(A,'TUFANI',X(QX(-.15)),QZ(.72),QZ(.42),wh,aq,(.01,.06,.12),(1,.85,.1),QX(0)-QX(1.9)); L=np.zeros((512,1024),np.float32)
        for p in([(.82,1.95),(.82,.42),(1.05,.36)],[(-.235,1.88),(-.235,.42),(.82,.40)],[(-2.20,1.9),(-2.20,.5)],[(1.86,1.16),(1.36,1.83),(.82,1.86)]): L=np.maximum(L,A.line([(X(QX(a)),QZ(b)) for a,b in p],1.8))
        A.mix(L,(.02,.02,.03),.9)
    Zq=lambda z:z/2.2*512
    def front(A): fade(A,[(.02,.45,.62),(.04,.78,.80),(.02,.45,.62)]); tag(A,'TUFANI',256,Zq(1.09),38,wh,aq,(.01,.06,.12),(1,.85,.1)); A.mix(A.rrect(0,Zq(.58),512,Zq(.62)),(1,.85,.1))
    def back(A):
        fade(A,[(.92,.10,.42),(1.0,.55,.20),(.92,.10,.42)]); swirl(A,256,Zq(.95),260,4); A.mix(A.rrect(0,Zq(.98),512,Zq(1.06)),(.92,.70,.05)); tag(A,'TUFANI',256,Zq(.87),46,wh,aq,(.01,.06,.12),(1,.85,.1))
        A.mix(A.line([(81,Zq(1.95)),(81,Zq(.6)),(431,Zq(.6)),(431,Zq(1.95))],2.5),(.03,.03,.04))
    old=bpy.data.images.load(TEX+'livery_a.jpg'); old.colorspace_settings.name='Non-Color'; q=np.empty(W*Hh*4,np.float32); old.pixels.foreach_get(q); q=q.reshape(Hh,W,4)[:512,1024:,:3]
    def roof(A):
        fade(A,[(.02,.45,.62),(.92,.10,.42)]); A.a[:,512:]=q[:,512:]; A.a[348:420,516:1016]=0; A.mix(A.rrect(516,340,1016,420),(.03,.42,.50)); A.mix(A.rrect(516,336,1016,341),(1,.85,.1)); tag(A,'UPEPO TU',766,378,30,(1,.95,.5),(1,.75,.1),(.01,.05,.1))
        A.mix(A.rrect(512,0,1024,110),(.02,.10,.20)); A.mix(A.rrect(520,0,954,111),(.93,.77,.16)); A.mix(word(A,'KDL 207T',737,60,52,400,0,.02),(.05,.05,.05))
    lay('tufani',side,front,back,roof)
if __name__=='__main__':
    for n in sys.argv[sys.argv.index('--')+1:]: globals()[n]()
