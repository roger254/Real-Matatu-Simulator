"""Builds the City Centre street (0..LEN m) with real depth, packs a lightmap, and writes street/street.npz for baking and export.
Local axes: x = metres right of the road centre, y = metres along the road, z = up."""
import numpy as np, random, math, pickle, sys, os
# Also park_a, park_b (game fence and dry grass on the left, open plots on the right), rongai_a, rongai_b (packed town on dirt shoulders)
# tea_a, tea_b (tea fields on slopes in the highlands), dry_a, dry_b (narrow dirt road through dry country)
# coast_a (old plastered town), sea_a (beach, sea on the right), lake_a (reeds and boats on the right): shapes are in coast.py
# Tile name: city_a, city_b (tall streets), town_a, town_b (low shop streets), estate_a, estate_b (dirt shoulders, walls, flats)
NAME=sys.argv[1]; KIND=NAME[:-2]; random.seed(dict(city_a=11,city_b=23,town_a=31,town_b=47,estate_a=59,estate_b=71,park_a=83,park_b=97,rongai_a=101,rongai_b=113,back_a=131,back_b=149,tea_a=163,tea_b=179,dry_a=191,dry_b=211,coast_a=227,sea_a=241,lake_a=257)[NAME]); LEN=160.0
Q=[]      # (material, 4 corner points, 4 uvs, 4 colours, lightmap rect id, 4 lightmap corner fractions, normal jitter)
RECT=[]   # lightmap rectangles in metres
def quad(m,p,uv,col=(1,1,1),lm=None,lf=None,jit=None):
    p=np.array(p,float)
    if lm is None:
        w=max(np.linalg.norm(p[1]-p[0]),np.linalg.norm(p[2]-p[3])); h=max(np.linalg.norm(p[3]-p[0]),np.linalg.norm(p[2]-p[1])); RECT.append((w,h)); lm=len(RECT)-1; lf=[(0,0),(1,0),(1,1),(0,1)]
    c=np.array(col,float); c=np.tile(c,(4,1)) if c.ndim==1 else c
    Q.append((m,p,np.array(uv,float),c,lm,lf,jit))
def ruv(u0,v0,u1,v1): return [(u0,v0),(u1,v0),(u1,v1),(u0,v1)]
COAST=KIND in('coast','sea','lake')
SC=dict(wall=.35,conc=.35,pave=.42,asph=.3,metal=.5,shut=.55,glass=.2,iron=.5,block=.45,soil=.3,veld=.3)
ROUGH=KIND in('estate','park','rongai','back','tea','dry','coast','sea','lake')   # dirt shoulders instead of a kerb and pavement
class F:
    """A facade frame: u runs left to right as seen from the road, z up, o out towards the road."""
    def __init__(s,d,y,face): s.d,s.y,s.f=d,y,face
    def P(s,u,z,o): return (s.d+s.f*o, s.y+s.f*u, z)
    def q(s,m,a,b,c,d,uv=None,col=(1,1,1),jit=None):
        if uv is None:
            k=SC.get(m,.4); pa,pb,pd=map(np.array,(a,b,d)); w=np.linalg.norm(pb-pa); h=np.linalg.norm(pd-pa); u0=(a[0]+a[2]*.7)*k; v0=(a[1])*k; uv=ruv(u0,v0,u0+w*k,v0+h*k)
        quad(m,[s.P(*a),s.P(*b),s.P(*c),s.P(*d)],uv,col,jit=jit)
    def front(s,m,u0,z0,u1,z1,o,**k): s.q(m,(u0,z0,o),(u1,z0,o),(u1,z1,o),(u0,z1,o),**k)
    def box(s,m,u0,z0,u1,z1,o0,o1,col=(1,1,1),faces='flrtb',**k):
        if 'f' in faces: s.front(m,u0,z0,u1,z1,o1,col=col,**k)
        if 'l' in faces: s.q(m,(u0,z0,o0),(u0,z0,o1),(u0,z1,o1),(u0,z1,o0),col=col)
        if 'r' in faces: s.q(m,(u1,z0,o1),(u1,z0,o0),(u1,z1,o0),(u1,z1,o1),col=col)
        if 't' in faces: s.q(m,(u0,z1,o1),(u1,z1,o1),(u1,z1,o0),(u0,z1,o0),col=col)
        if 'b' in faces: s.q(m,(u0,z0,o0),(u1,z0,o0),(u1,z0,o1),(u0,z0,o1),col=col)
    def wall(s,m,u0,z0,u1,z1,holes,dep,col,o=0):
        """Wall with window holes and their reveals."""
        zs=sorted({z0,z1,*[h[1] for h in holes],*[h[3] for h in holes]})
        for a,b in zip(zs,zs[1:]):
            u=u0
            for h in sorted(h for h in holes if h[1]<=a+1e-6 and h[3]>=b-1e-6):
                if h[0]>u+1e-6: s.front(m,u,a,h[0],b,o,col=col)
                u=h[2]
            if u<u1-1e-6: s.front(m,u,a,u1,b,o,col=col)
        for h in holes:
            a,b,c,d=h[:4]
            s.q(m,(a,b,o),(a,b,o-dep),(a,d,o-dep),(a,d,o),col=col); s.q(m,(c,b,o-dep),(c,b,o),(c,d,o),(c,d,o-dep),col=col)
            s.q(m,(a,d,o-dep),(c,d,o-dep),(c,d,o),(a,d,o),col=col); s.q(m,(a,b,o),(c,b,o),(c,b,o-dep),(a,b,o-dep),col=col)
ALU=(.62,.62,.6); DARK=(.05,.05,.055); BROWN=(.16,.09,.055); WHITE=(.8,.8,.78)
CURT=[(.55,.47,.34),(.42,.15,.12),(.2,.3,.38),(.62,.62,.58),(.5,.36,.18),(.25,.33,.22)]
def glasscol(): v=random.uniform(.5,1.25); return (.05*v,.062*v,.066*v)
def window(f,u0,z0,u1,z1,o,n=2,fr=ALU,trans=True,bars=False,curtain=.55,tint=None):
    b=u0
    for i in range(n):
        a,b=u0+(u1-u0)*i/n,u0+(u1-u0)*(i+1)/n; jit=(random.uniform(-.012,.012),random.uniform(-.012,.012))
        c=glasscol() if tint is None else tuple(t*random.uniform(.75,1.2) for t in tint)
        r=random.random()
        if r<curtain*.6:
            k=random.choice(CURT); h=random.choice([0,0,.35,.5]); zz=z0+(z1-z0)*h
            if h: f.front('glass',a,z0,b,zz,o,col=c,jit=jit)
            f.front('glass',a,zz,b,z1,o,col=tuple(x*.45 for x in k),jit=jit)
        elif r<.92: f.front('glass',a,z0,b,z1,o,col=c,jit=jit)
        else: # open pane
            f.front('glass',a,z0,b,z1,o-.04,col=(.012,.012,.014))
    t=.045
    for i in range(n+1):
        a=u0+(u1-u0)*i/n; a=min(max(a,u0+t/2),u1-t/2); f.box('metal',a-t/2,z0,a+t/2,z1,o,o+.05,fr,'flr')
    for z in [z0+t/2,z1-t/2]+([z1-(z1-z0)*.27] if trans else []): f.box('metal',u0,z-t/2,u1,z+t/2,o,o+.045,fr,'ftb')
    if bars:
        a=u0+.1
        while a<u1: f.front('metal',a,z0,a+.018,z1,o+.13,col=(.12,.12,.12)); a+=.14
        for h in(.3,.65): f.front('metal',u0,z0+(z1-z0)*h,u1,z0+(z1-z0)*h+.02,o+.135,col=(.12,.12,.12))
def aircon(f,u,z,o=0):
    f.box('metal',u,z,u+.82,z+.56,o,o+.32,(.6,.6,.57),'lrtb'); f.front('prop',u,z,u+.82,z+.56,o+.32,uv=ruv(.004,.504,.496,.836))
    for a in(.1,.68): f.box('metal',u+a,z-.05,u+a+.05,z,o,o+.36,(.2,.2,.2),'flrb')
    f.box('metal',u+.86,z-1.6,u+.89,z+.3,o,o+.03,(.55,.55,.52),'flr')
SIGN=[]; 
def ground_floor(f,W,H,tint,canopy=True):
    n=max(1,round(W/4.3)); bw=W/n; pil=.46
    f.box('wall',0,3.32,W,H,-.6,0,tint,'f'); f.q('wall',(0,3.32,-.6),(W,3.32,-.6),(W,3.32,0),(0,3.32,0),col=tint)
    for i in range(n+1):
        a=min(max(i*bw-pil/2,0),W-pil); f.box('wall',a,0,a+pil,3.32,-.6,.06,tuple(c*.92 for c in tint),'flr')
        f.box('conc',a-.01,0,a+pil+.01,.45,-.6,.075,(.42,.4,.38),'flrt')
    for i in range(n):
        a=i*bw+pil/2+(pil/2 if i==0 else 0); b=(i+1)*bw-pil/2-(pil/2 if i==n-1 else 0)
        if not SIGN: SIGN.extend(random.sample(range(16),16))
        k=SIGN.pop(); r=random.random(); u=(k%2)*.5; v=1-(k//2+1)*.125
        f.box('metal',a-.12,2.62,b+.12,3.24,0,.2,(.3,.3,.3),'lrtb'); f.front('sign',a-.12,2.62,b+.12,3.24,.2,uv=ruv(u+.002,v+.002,u+.498,v+.123))
        if r<.26: # closed shutter
            c=random.choice([(.55,.6,.62),(.35,.5,.42),(.6,.42,.3),(.42,.47,.58)]); f.front('shut',a,0,b,2.62,-.22,col=c); f.box('metal',a,2.3,b,2.62,-.22,-.02,tuple(x*.7 for x in c),'fb')
        else:
            s=random.choice([0,1,2,3]) if k not in(0,1,2,6,7,15) else {0:0,1:0,2:1,6:2,7:3,15:3}[k]; su=(s%2)*.5; sv=.5-(s//2)*.5
            f.front('shop',a,.12,b,2.62,-.55,uv=ruv(su+.004,sv+.006,su+.496,sv+.496)); f.box('conc',a,0,b,.12,-.55,-.02,(.6,.57,.52),'ft')
            f.box('shut',a,2.3,b,2.62,-.4,-.05,(.4,.42,.44),'fb')
            if r<.62: # glazed front with a door
                g=(.02,.024,.026); m=a+(b-a)*.62; 
                for x in(a,m,b-.06): f.box('metal',x,.12,x+.06,2.3,-.2,-.12,ALU,'flr')
                f.box('metal',a,2.0,b,2.06,-.2,-.12,ALU,'fb'); f.box('metal',a,.12,m,.6,-.2,-.13,random.choice([(.1,.12,.2),(.3,.05,.05),(.35,.35,.33)]),'ft')
                f.front('pane',a+.06,.6,m,2.0,-.16,col=(1,1,1)); 
            else: # goods set out in front
                for j in range(random.randint(1,3)):
                    x=random.uniform(a+.1,b-1.0); w,h,d=random.uniform(.5,.9),random.uniform(.3,.8),random.uniform(.4,.7); f.box('prop',x,0,x+w,h,.1,.1+d,(1,1,1),'flrt',uv=ruv(.504,.504,.836,.836))
        if random.random()<.3: # hanging sign
            k2=random.randrange(16); u=(k2%2)*.5; v=1-(k2//2+1)*.125; x=a+.1
            for sgn in(0,.06): f.q('sign',(x+sgn,2.75,.3 if sgn==0 else 1.5),(x+sgn,2.75,1.5 if sgn==0 else .3),(x+sgn,3.1,1.5 if sgn==0 else .3),(x+sgn,3.1,.3 if sgn==0 else 1.5),uv=ruv(u+.06,v+.002,u+.46,v+.123))
    if canopy:
        f.box('conc',0,H-.2,W,H,0,2.3,(.8,.79,.76),'flrtb'); f.box('conc',0,H-.42,W,H-.2,2.12,2.3,tuple(c*.9 for c in tint),'flrb')
        for i in range(n): f.box('lamp',(i+.5)*bw-.6,H-.26,(i+.5)*bw+.6,H-.2,1.0,1.08,(.9,.9,.86),'flrb')
def roof(f,W,D,top,tint,busy=True):
    f.q('conc',(0,top,0),(W,top,0),(W,top,-D),(0,top,-D),col=(.5,.49,.47)); f.box('wall',0,top,W,top+.85,-.2,0,tint,'flrt'); f.box('conc',-.04,top+.85,W+.04,top+.95,-.26,.07,(.7,.69,.66),'flrtb')
    if not busy: return
    for i in range(random.randint(1,3)):
        cx,r=random.uniform(1.4,W-1.4),.8; N=12; z0=top+random.choice([.4,1.8]); o=-3-random.random()*2
        for k in range(N):
            a,b=2*math.pi*k/N,2*math.pi*(k+1)/N; pa=(cx+r*math.cos(a),o+r*math.sin(a)); pb=(cx+r*math.cos(b),o+r*math.sin(b))
            f.q('metal',(pb[0],z0,pb[1]),(pa[0],z0,pa[1]),(pa[0],z0+1.5,pa[1]),(pb[0],z0+1.5,pb[1]),col=(.045,.047,.05)); f.q('metal',(pb[0],z0+1.5,pb[1]),(pa[0],z0+1.5,pa[1]),(cx+(pa[0]-cx)*.4,z0+1.75,o+(pa[1]-o)*.4),(cx+(pb[0]-cx)*.4,z0+1.75,o+(pb[1]-o)*.4),col=(.05,.052,.055))
        if z0>top+1: f.box('conc',cx-1,top,cx+1,z0,o-1,o+1,(.6,.59,.56),'flrt')
    x=random.uniform(1,W-4); f.box('wall',x,top,x+3.2,top+2.6,-7,-4,tint,'flrt')
    for k in range(3): x=random.uniform(.5,W-.5); f.box('metal',x,top,x+.03,top+random.uniform(2,3.6),-1.2,-1.17,(.3,.3,.3),'flr')
def building(d,y,face,W,floors,style,tint,D=13):
    f=F(d,y,face); H=3.95; ground_floor(f,W,H,tint if style!='glass' else (.5,.52,.55)); fl=3.15; top=H+floors*fl; w2=tuple(c*.8 for c in tint)
    for sgn,u in((-1,0),(1,W)):
        a,b=((u,0,-D),(u,0,0)) if sgn<0 else ((u,0,0),(u,0,-D)); f.q('wall',a,b,(b[0],top,b[2]),(a[0],top,a[2]),col=tuple(c*.86 for c in tint))
    if style=='flats':
        n=round(W/3.4); bw=W/n
        for k in range(floors):
            z=H+k*fl; hs=[]; bal=[]
            for i in range(n):
                u=i*bw
                if i%3==1: bal.append(u)
                else: hs.append((u+.65,z+1.0,u+bw-.65,z+2.5))
            f.wall('wall',0,z,W,z+fl,hs+[(u,z+.0,u+bw,z+fl-.28) for u in bal],.0 if 0 else .22,tint)
            for h in hs:
                window(f,*h,-.2,n=2,bars=k<2 or random.random()<.4,fr=random.choice([ALU,BROWN,WHITE])); f.box('conc',h[0]-.1,h[1]-.1,h[2]+.1,h[1],-.05,.12,(.75,.73,.7)); f.box('conc',h[0]-.2,h[3]+.05,h[2]+.2,h[3]+.13,0,.45,(.75,.73,.7))
                if random.random()<.28: aircon(f,h[0]+.1,h[1]-.85)
            for u in bal:
                b=u+bw; f.front('wall',u,z,b,z+fl-.28,-1.5,col=w2); f.q('wall',(u,z,0),(u,z,-1.5),(u,z+fl-.28,-1.5),(u,z+fl-.28,0),col=tint); f.q('wall',(b,z,-1.5),(b,z,0),(b,z+fl-.28,0),(b,z+fl-.28,-1.5),col=tint)
                f.q('conc',(u,z+fl-.28,-1.5),(b,z+fl-.28,-1.5),(b,z+fl-.28,0),(u,z+fl-.28,0),col=(.7,.69,.66)); f.q('conc',(u,z,0),(b,z,0),(b,z,-1.5),(u,z,-1.5),col=(.5,.48,.45))
                f.front('metal',u+.4,z,u+1.3,z+2.1,-1.47,col=random.choice([BROWN,(.2,.25,.3)])); window(f,u+1.6,z+.9,b-.35,z+2.1,-1.46,n=2)
                f.box('conc',u-.02,z-.12,b+.02,z+.1,-.02,.55,(.78,.76,.72)); a=u
                while a<b: f.box('metal',a,z+.1,a+.022,z+1.0,.5,.52,(.13,.13,.14),'flr'); a+=.13
                for sx in(u,b-.03): f.box('metal',sx,z+.95,sx+.03,z+1.0,0,.52,(.13,.13,.14),'lrtb')
                f.box('metal',u,z+1.0,b,z+1.05,.48,.54,(.13,.13,.14))
                if random.random()<.75:
                    x=u+.15
                    while x<b-.5: w=random.uniform(.3,.7); f.front('cloth',x,z+1.05-random.uniform(.55,.95),x+w,z+1.07,.56,col=random.choice([(.55,.06,.07),(.08,.18,.45),(.75,.75,.72),(.7,.5,.1),(.12,.35,.2),(.45,.12,.35),(.05,.05,.07)])); x+=w+random.uniform(.03,.3)
    elif style=='bands':
        n=round(W/4.6); bw=W/n; sp=tuple(c*.95 for c in tint)
        for k in range(floors):
            z=H+k*fl; f.box('wall',0,z,W,z+1.0,-.3,0,sp,'ft'); f.box('conc',-.0,z-.1,W,z+.08,0,.5,(.72,.71,.68)); f.box('wall',0,z+2.75,W,z+fl,-.3,0,sp,'fb')
            for i in range(n):
                window(f,i*bw+.25,z+1.0,(i+1)*bw-.25,z+2.75,-.28,n=4,curtain=.4)
                if random.random()<.45: aircon(f,i*bw+random.uniform(.5,bw-1.6),z+.32)
        for i in range(n+1): a=min(max(i*bw-.25,0),W-.5); f.box('conc',a,H,a+.5,top,-.3,.32,(.8,.78,.74),'flr')
    elif style=='fins':
        n=round(W/1.25); bw=W/n
        for k in range(floors):
            z=H+k*fl; f.box('wall',0,z,W,z+.85,-.5,-.35,w2,'ft')
            for i in range(0,n,2): window(f,i*bw,z+.85,min((i+2)*bw,W),z+2.8,-.5,n=2,curtain=.35)
            f.box('conc',0,z+2.8,W,z+fl,-.5,.12,(.82,.8,.76),'ftb')
        for i in range(n+1): a=min(max(i*bw-.06,0),W-.12); f.box('wall',a,H,a+.12,top,-.5,.2,tint,'flr')
        f.box('wall',W*.42,H,W*.58,top+1.6,-.3,.3,tuple(min(1,c*1.05) for c in(.72,.35,.2)),'flrt')
    elif style=='glass':
        n=round(W/1.5); bw=W/n
        for k in range(floors*2):
            z=H+k*fl/2
            for i in range(n):
                v=random.uniform(.7,1.25); c=(.028*v,.06*v,.075*v) if k%2 else (.022*v,.045*v,.057*v)
                if random.random()<.07: c=(.17,.17,.15)
                f.front('glass',i*bw,z,(i+1)*bw,z+fl/2,-.02,col=c,jit=(random.uniform(-.02,.02),random.uniform(-.02,.02)))
            f.box('metal',0,z-.035,W,z+.035,-.02,.07,(.45,.47,.48),'ftb')
        for i in range(n+1): a=min(max(i*bw-.03,0),W-.06); f.box('metal',a,H,a+.06,top,-.02,.13,(.45,.47,.48),'flr')
    else: # old low shop house
        n=round(W/2.6); bw=W/n
        for k in range(floors):
            z=H+k*3.15; hs=[(i*bw+.75,z+.8,(i+1)*bw-.75,z+2.55) for i in range(n)]; f.wall('wall',0,z,W,z+fl,hs,.28,tint)
            for h in hs:
                window(f,*h,-.25,n=2,fr=WHITE,curtain=.8); f.box('wall',h[0]-.14,h[3],h[2]+.14,h[3]+.16,0,.12,WHITE); f.box('wall',h[0]-.14,h[1]-.13,h[2]+.14,h[1],0,.16,WHITE)
                for sx in(h[0]-.14,h[2]): f.box('wall',sx,h[1],sx+.14,h[3],0,.05,WHITE,'flr')
        f.box('wall',0,top-.35,W,top,0,.22,WHITE); f.box('wall',W*.32,top+.8,W*.68,top+1.7,-.2,.05,tint,'flrt')
    for u in(.18,W-.3): f.box('metal',u,H,u+.11,top,0,.12,tuple(c*.6 for c in tint),'flr')
    roof(f,W,D,top,tint)
CREAM=(.83,.74,.55); WARM=(.8,.58,.42); GREY=(.7,.7,.66); MINT=(.6,.72,.62); PALE=(.84,.82,.76); BLUE=(.52,.64,.74); PINK=(.8,.6,.52); YEL=(.86,.68,.32)
def row(face,d,y0,y1,items):
    y=y0; i=0
    while y<y1-6:
        W,fl,st,t=items[i%len(items)]; W=min(W,y1-y) if y1-y-W>6 else y1-y
        building(d,y if face>0 else y+W,face,W,fl,st,t); y+=W; i+=1

def iron_roof(f,u0,u1,z,o0,o1,rise,rust):
    """Corrugated sheet sloping down to the front; dark underside."""
    c=(.62,.36,.26) if rust else (.62,.64,.65)
    f.q('iron',(u0,z,o1),(u1,z,o1),(u1,z+rise,o0),(u0,z+rise,o0),uv=ruv(u0*.5,0,u1*.5,(o1-o0)*.5),col=c); f.q('iron',(u0,z+rise-.03,o0),(u1,z+rise-.03,o0),(u1,z-.03,o1),(u0,z-.03,o1),uv=ruv(u0*.5,0,u1*.5,(o1-o0)*.5),col=tuple(x*.35 for x in c))
    f.box('metal',u0,z-.14,u1,z,o1-.05,o1,(.35,.33,.3),'flrb')
def low_shops(d,y,face,W,tint,D=9):
    """Single-storey shops with a tin-roofed veranda, each unit painted its own colour."""
    f=F(d,y,face); n=max(1,round(W/3.7)); bw=W/n; H=3.35
    for sgn,u in((-1,0),(1,W)):
        a,b=((u,0,-D),(u,0,0)) if sgn<0 else ((u,0,0),(u,0,-D)); f.q('wall',a,b,(b[0],H+(.0 if sgn<0 else 0),b[2]),(a[0],H,a[2]),col=tint)
    for i in range(n):
        c=random.choice([(.12,.42,.25),(.62,.10,.08),(.10,.28,.55),(.80,.55,.12),(.70,.66,.55),(.45,.20,.40),tint]); a,b=i*bw,(i+1)*bw; x0,x1=a+.35,b-.35
        r=random.random()
        if not SIGN: SIGN.extend(random.sample(range(16),16))
        k=SIGN.pop(); u=(k%2)*.5; v=1-(k//2+1)*.125
        if r<.42: # counter window with grille and a door
            m=a+bw*.62; f.wall('wall',a,0,b,H,[(x0,1.0,m-.1,2.2),(m+.1,.05,x1,2.2)],.25,c); s=random.randrange(4); su=(s%2)*.5; sv=.5-(s//2)*.5
            f.front('shop',x0,1.0,m-.1,2.2,-.24,uv=ruv(su+.01,sv+.06,su+.3,sv+.42)); f.box('conc',x0-.08,.92,m-.02,1.0,0,.28,(.7,.68,.64)); f.front('metal',m+.1,.05,x1,2.2,-.24,col=random.choice([(.1,.2,.33),(.3,.08,.06),(.12,.25,.16)]))
            q=x0+.12
            while q<m-.12: f.front('metal',q,1.0,q+.016,2.2,-.04,col=(.12,.12,.12)); q+=.13
        elif r<.72: # open shop front
            f.wall('wall',a,0,b,H,[(x0,.1,x1,2.35)],.45,c); s=random.randrange(4); su=(s%2)*.5; sv=.5-(s//2)*.5; f.front('shop',x0,.1,x1,2.35,-.44,uv=ruv(su+.004,sv+.006,su+.496,sv+.496))
            for j in range(random.randint(1,2)):
                x=random.uniform(x0,x1-.9); w,h,dd=random.uniform(.5,.85),random.uniform(.3,.8),random.uniform(.4,.6); f.box('prop',x,0,x+w,h,.1,.1+dd,(1,1,1),'flrt',uv=ruv(.504,.504,.836,.836))
        else:
            f.wall('wall',a,0,b,H,[(x0,.05,x1,2.35)],.2,c); f.front('shut',x0,.05,x1,2.35,-.19,col=random.choice([(.5,.55,.6),(.3,.42,.55),(.55,.35,.25)]))
        f.box('metal',a+.25,2.45,b-.25,2.45+(bw-.5)*.19,0,.08,(.3,.3,.3),'lrtb'); f.front('sign',a+.25,2.45,b-.25,2.45+(bw-.5)*.19,.08,uv=ruv(u+.002,v+.002,u+.498,v+.123))
        f.box('conc',a,0,a+.03,.9,0,.02,(.3,.28,.26),'f')
    iron_roof(f,-.3,W+.3,3.05,0,2.0,.35,random.random()<.5); iron_roof(f,-.3,W+.3,H,-D,.25,1.3,random.random()<.6)
    for i in range(n+1): u=min(max(i*bw-.05,0),W-.1); f.box('metal',u,0,u+.08,3.05,1.8,1.88,(.33,.22,.15),'flr')
    f.box('conc',0,0,W,.14,0,1.9,(.66,.62,.56),'flrt')
def stone_wall(f,u0,u1,h=2.3,gate=None,col=(.85,.83,.79)):
    segs=[(u0,u1)] if gate is None else [(u0,gate),(gate+3.6,u1)]
    for a,b in segs:
        if b-a<.2: continue
        f.box('block',a,0,b,h,-.2,0,col,'flr'); f.box('conc',a-.03,h,b+.03,h+.1,-.26,.06,(.75,.73,.69),'flrt'); u=a
        while u<b-.3: f.box('block',u,0,min(u+.35,b),h+.12,-.2,.07,tuple(c*.94 for c in col),'flrt'); u+=3.6
        u=a
        while u<b: f.box('metal',u,h+.1,u+.02,h+.5,-.1,-.08,(.2,.2,.2),'flr'); u+=1.8
        for z in(.25,.36,.47): f.box('metal',a,h+z,b,h+z+.012,-.1,-.09,(.25,.25,.25),'ft')
    if gate is not None:
        g=random.choice([(.05,.16,.28),(.28,.05,.05),(.06,.2,.12),(.1,.1,.11)])
        for i in range(2):
            a=gate+i*1.8; f.box('metal',a+.03,.08,a+1.77,h+.25,-.12,-.06,g,'flrt')
            for j in range(1,7): f.box('metal',a+.03+j*.25,.12,a+.06+j*.25,h+.2,-.06,-.03,tuple(c*1.5 for c in g),'flr')
        for a in(gate-.35,gate+3.6): f.box('block',a,0,a+.35,h+.6,-.25,.12,(.9,.88,.84),'flrt')
def yard_flats(d,y,face,W,floors,tint):
    """Apartment block standing back behind a stone wall with a gate."""
    f=F(d,y,face); stone_wall(f,0,W,gate=random.uniform(2,W-6)); building(d+(8.5 if d>0 else -8.5),y+face*1.2,face,W-2.4,floors,'flats',tint,D=11)
def kiosk(d,y,face):
    f=F(d,y,face); W=random.uniform(2.3,3.1); c=random.choice([(.25,.5,.35),(.2,.36,.62),(.72,.22,.16),(.78,.62,.25),(.7,.7,.68)]); s=random.randrange(4); su=(s%2)*.5; sv=.5-(s//2)*.5
    f.wall('iron',0,0,W,2.35,[(.25,1.0,W-.25,1.95)],.1,c); f.front('shop',.25,1.0,W-.25,1.95,-.1,uv=ruv(su+.01,sv+.1,su+.45,sv+.42)); f.box('metal',.15,.92,W-.15,.98,-.05,.4,(.35,.22,.13)); 
    f.q('iron',(0,0,-2),(0,0,0),(0,2.35,0),(0,2.35,-2),col=c); f.q('iron',(W,0,0),(W,0,-2),(W,2.35,-2),(W,2.35,0),col=c); iron_roof(f,-.25,W+.25,2.3,-2.2,1.1,.4,random.random()<.6)
    for u in(0,W-.05): f.box('metal',u,0,u+.05,2.3,.95,1.0,(.3,.2,.13),'flr')
    k=random.randrange(16); u=(k%2)*.5; v=1-(k//2+1)*.125; h=(W-.3)*.17; f.front('sign',.15,2.32-h,W-.15,2.32,.03,uv=ruv(u+.002,v+.002,u+.498,v+.123))
def low_row(face,d,items,off=-30):
    """items: (kind,width,...) laid along the street."""
    y=off; i=0
    while y<LEN-3:
        k,W,*a=items[i%len(items)]; i+=1; W=min(W,LEN-y); yy=y if face>0 else y+W; sg=1 if d>0 else -1
        if W<7 and k!='gap': k,a='gap',[]
        if k=='gap': stone_wall(F(d+sg*.2,yy,face),0,W,h=random.choice([1.9,2.2]),col=random.choice([(.85,.83,.79),(.7,.72,.74),(.8,.66,.5)]))
        elif k=='open': pass
        elif k=='shops': low_shops(d,yy,face,W,random.choice([CREAM,PALE,YEL,MINT]))
        elif k=='yard': yard_flats(d,yy,face,W,*a)
        elif k=='kiosks':
            stone_wall(F(d+sg*.3,yy,face),0,W); p=y+.8
            while p<y+W-3.3: kiosk(d-sg*1.6,p if face>0 else p+3,face); p+=random.uniform(3.8,6.5)
        else: building(d,yy,face,W,a[0],k,a[1],D=11)
        y+=W
def park_fence(d,face):
    """Tall wire fence of a game park: posts, struts and strands."""
    f=F(d,-30 if face>0 else LEN,face); u=0.
    while u<LEN+30:
        k=random.uniform(.8,1.05); f.box('conc',u,0,u+.12,2.5,-.06,.06,(.62*k,.6*k,.56*k),'flrt')
        if int(u/3)%8==0: f.q('conc',(u+.12,1.9,0),(u+1.5,0,0),(u+1.62,0,0),(u+.12,2.05,0),col=(.55,.53,.5))
        for i,z in enumerate((.25,.5,.75,1.0,1.3,1.6,1.95,2.3)): f.front('metal',u,z,min(u+3,LEN+30),z+.018,.07,col=(.34,.34,.33) if i%2 else (.5,.5,.48))
        u+=3
if NAME=='rongai_a':
    low_row(1,-18.4,[('shops',14.8),('old',10.4,1,YEL),('flats',17,4,WARM),('kiosks',12),('shops',11.1),('bands',13.8,3,MINT),('shops',18.5),('old',12.9,2,BLUE),('flats',13.6,5,CREAM),('shops',14.8),('kiosks',10)])
    low_row(-1,18.4,[('flats',13.6,4,PINK),('shops',18.5),('old',12.9,2,CREAM),('shops',11.1),('bands',18.4,4,PALE),('kiosks',14),('old',10.4,1,MINT),('flats',17,3,YEL),('shops',14.8),('open',7)])
elif NAME=='rongai_b':
    low_row(1,-18.4,[('bands',13.8,2,PINK),('shops',18.5),('flats',17,5,PALE),('shops',11.1),('old',12.9,2,MINT),('kiosks',16),('open',7),('shops',14.8),('flats',13.6,3,BLUE),('old',10.4,1,WARM),('shops',18.5)])
    low_row(-1,18.4,[('shops',14.8),('kiosks',12),('flats',17,4,CREAM),('old',12.9,2,WARM),('shops',18.5),('bands',13.8,3,BLUE),('shops',11.1),('flats',13.6,5,MINT),('old',10.4,1,PINK),('kiosks',12)])
elif NAME=='back_a':
    low_row(1,-15.4,[('yard',22,4,CREAM),('shops',14.8),('gap',12),('kiosks',16),('flats',13.6,4,WARM),('shops',11.1),('yard',20,3,MINT),('old',10.4,1,PINK),('kiosks',14)])
    low_row(-1,15.4,[('shops',18.5),('yard',22,5,PALE),('kiosks',14),('gap',10),('shops',14.8),('flats',17,3,YEL),('gap',9),('old',12.9,2,BLUE)])
elif NAME=='back_b':
    low_row(1,-15.4,[('kiosks',14),('flats',17,5,PINK),('shops',18.5),('yard',24,4,YEL),('gap',11),('old',12.9,1,CREAM),('shops',14.8),('yard',20,5,PALE)])
    low_row(-1,15.4,[('gap',12),('shops',14.8),('flats',13.6,4,MINT),('kiosks',18),('yard',22,3,WARM),('shops',11.1),('old',10.4,2,GREY),('yard',20,4,CREAM)])
elif NAME=='park_a':
    park_fence(-17.6,1)
    low_row(-1,18.4,[('gap',26),('open',22),('kiosks',14),('gap',18),('yard',24,3,CREAM),('open',30),('gap',34)])
elif NAME=='park_b':
    park_fence(-17.6,1)
    low_row(-1,18.4,[('open',34),('gap',28),('shops',14.8),('open',26),('gap',30),('yard',22,4,PALE),('open',20)])
elif NAME=='tea_b':
    low_row(-1,18.4,[('open',38),('kiosks',14),('open',30),('yard',22,3,CREAM),('gap',16),('open',40),('shops',14.8),('open',30)])
elif NAME=='dry_a':
    low_row(-1,16.4,[('open',62),('kiosks',9),('open',200)])
elif NAME=='dry_b':
    low_row(1,-16.4,[('open',88),('shops',11.1),('gap',12),('open',200)])
elif NAME=='tea_a': pass
elif COAST: exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'coast.py'),encoding='utf8').read(),'coast.py','exec'))
elif NAME=='city_a':
    row(1,-18.4,-30,LEN,[(17.2,5,'bands',PALE),(12.9,3,'old',YEL),(20.4,6,'flats',WARM),(15,8,'fins',GREY),(18,9,'glass',GREY),(13.6,4,'flats',MINT),(17.2,6,'bands',CREAM),(12.9,2,'old',PINK),(20,7,'fins',PALE)])
    row(-1,18.4,-30,LEN,[(15,7,'fins',PALE),(20.4,5,'flats',CREAM),(12.9,2,'old',BLUE),(18.4,6,'bands',MINT),(20.4,7,'flats',PALE),(18,8,'glass',GREY),(12.9,3,'old',CREAM),(17.2,5,'bands',WARM),(17,6,'flats',YEL)])
elif NAME=='city_b':
    row(1,-18.4,-30,LEN,[(13,4,'old',CREAM),(18.4,7,'bands',BLUE),(16.5,10,'glass',GREY),(20.4,5,'flats',PALE),(12.9,3,'old',MINT),(15,6,'fins',WARM),(17,5,'flats',PINK),(13.8,8,'bands',GREY),(17,4,'flats',YEL)])
    row(-1,18.4,-30,LEN,[(17,6,'flats',MINT),(13.8,4,'bands',PINK),(15,9,'fins',CREAM),(12.9,2,'old',YEL),(20.4,6,'flats',GREY),(18.4,7,'bands',PALE),(12.9,3,'old',WARM),(16.5,8,'glass',GREY),(17,5,'flats',BLUE)])
elif NAME=='town_a':
    low_row(1,-18.4,[('old',12.9,2,CREAM),('flats',17,4,WARM),('shops',14.8),('bands',13.8,3,PALE),('gap',7),('old',12.9,1,BLUE),('flats',20.4,3,MINT),('shops',11.1),('kiosks',14),('bands',18.4,4,PINK)])
    low_row(-1,18.4,[('shops',18.5),('flats',17,5,PALE),('gap',9),('old',12.9,2,PINK),('bands',13.8,2,YEL),('yard',20,4,CREAM),('shops',14.8),('old',10.4,1,MINT),('flats',17,3,GREY)])
elif NAME=='town_b':
    low_row(1,-18.4,[('bands',18.4,3,MINT),('shops',14.8),('old',12.9,2,WARM),('yard',22,5,PALE),('flats',17,3,CREAM),('kiosks',13),('old',10.4,1,YEL),('shops',18.5),('flats',13.6,4,BLUE)])
    low_row(-1,18.4,[('old',12.9,1,CREAM),('shops',11.1),('flats',20.4,4,PINK),('bands',13.8,3,PALE),('gap',8),('shops',14.8),('old',12.9,2,GREY),('yard',22,4,WARM),('kiosks',13),('flats',17,3,MINT)])
elif NAME=='estate_a':
    low_row(1,-18.4,[('shops',14.8),('yard',24,5,CREAM),('kiosks',18),('shops',11.1),('gap',14),('yard',22,4,PINK),('open',9),('shops',18.5),('gap',12)])
    low_row(-1,18.4,[('gap',16),('kiosks',16),('yard',24,6,PALE),('shops',14.8),('open',10),('yard',22,4,WARM),('shops',18.5),('gap',11)])
else:
    low_row(1,-18.4,[('yard',22,4,MINT),('shops',18.5),('gap',12),('kiosks',20),('yard',24,6,WARM),('shops',14.8),('open',8),('gap',15)])
    low_row(-1,18.4,[('shops',14.8),('open',9),('yard',24,5,YEL),('gap',13),('shops',18.5),('kiosks',16),('yard',22,4,CREAM),('gap',14)])
# --- ground: one continuous lightmap sheet per strip, vertex colours carry wear
rs=np.random.RandomState(3); N1=rs.rand(200,60); N2=rs.rand(60,16)
def noise(x,y):
    def s(N,a,b): a%=N.shape[0]-1; b%=N.shape[1]-1; i,j=int(a),int(b); a-=i; b-=j; return (N[i,j]*(1-a)+N[i+1,j]*a)*(1-b)+(N[i,j+1]*(1-a)+N[i+1,j+1]*a)*b
    return .55*s(N1,y*.9+50,x*.9+30)+.45*s(N2,y*.22+20,x*.22+7)
def sheet(m,x0,x1,y0,y1,z,nx,ny,colf,scale,zf=None):
    RECT.append((abs(x1-x0),y1-y0)); r=len(RECT)-1; X=np.linspace(x0,x1,nx+1); Y=np.linspace(y0,y1,ny+1)
    for i in range(nx):
        for j in range(ny):
            c=[(X[i],Y[j]),(X[i+1],Y[j]),(X[i+1],Y[j+1]),(X[i],Y[j+1])]
            quad(m,[(a,b,z if zf is None else zf(a,b)) for a,b in c],[(a*scale,b*scale) for a,b in c],[colf(a,b) for a,b in c],r,[((a-x0)/(x1-x0),(b-y0)/(y1-y0)) for a,b in c])
DIRT=dict(city=0,town=.3,estate=.75,park=.6,rongai=1.0,back=1.0,tea=.45,dry=1.0,coast=1.0,sea=1.0,lake=1.0)[KIND]
def tar(x,y):
    if KIND=='back': # one lane each way with broken edges, dirt beyond
        a=abs(x); v=.9+.34*(noise(x,y)-.5)-.12*math.exp(-((a-2.15)/.35)**2)-.12*math.exp(-((a-3.65)/.35)**2); e=5.5+1.1*(noise(x*.2+31,y*2.1)-.5); dust=min(1,max(0,(a-e+.35)/.7)+.25*max(0,noise(x*1.4,y*1.2+77)-.5)); c=np.array([v,v,v]); return tuple(c*(1-dust)+np.array([1.18,.93,.7])*(.75+.3*noise(x,y))*dust)
    a=abs(x); v=.92+.3*(noise(x,y)-.5)
    for l in(2.9,6.2): v-=.13*math.exp(-((a-l-.75)/.32)**2)+.13*math.exp(-((a-l+.75)/.32)**2)+.09*math.exp(-((a-l)/.25)**2)*noise(x+9,y*.5)
    dust=np.clip((a-9.5)/2.9,0,1)**1.5*.75+(np.clip((a-(8.0 if ROUGH else 9)+noise(x+40,y*1.7)*1.6)/1.6,0,1)*DIRT)+np.clip((1.0-a)/.7,0,1)*.55+.12*max(0,noise(x*2,y+77)-.6)*2; dust=min(1,dust)
    c=np.array([v,v,v]); return tuple(c*(1-dust)+np.array([1.18,.93,.7])*(.75+.3*noise(x,y))*dust)
def murram(x,y):
    # Red earth: pale, packed wheel tracks, loose gravel between them and on the edges, washboard in places.
    a=abs(x); v=.86+.5*(noise(x*1.2,y*.8)-.5); track=sum(math.exp(-((a-l)/.38)**2) for l in(2.1,3.75)); v+=.2*track-.16*math.exp(-((a-5.5-.6*(noise(3,y)-.5))/.5)**2)
    v*=1-.1*max(0,math.sin(y*7.9))*max(0,noise(5,y*.35)-.45)*3; g=min(1,max(0,(a-5.6-1.4*noise(x+20,y*1.1))/1.6)); v*=1-.22*g; return (v*(1.1-.18*g),v*(1.06-.0*g),v*(.92-.02*g))
if KIND=='dry': sheet('soil',-12.4,12.4,-30,LEN,0,40,190,murram,.3)
else: sheet('asph',-12.4,12.4,-30,LEN,0,40 if KIND=='back' else 34,72 if KIND=='lake' else 100 if KIND=='sea' else 80 if KIND=='coast' else 190,tar,.3)
def pav(x,y):
    a=abs(x); v=.8+.35*(noise(x*1.5,y*1.5)-.5); edge=np.clip((a-17.6)/.8,0,1)*.22+np.clip((13.2-a)/.6,0,1)*.15; v-=edge; return (v,v*.965,v*.92)
def dirt(x,y):
    v=.62+.5*(noise(x*1.3,y*1.3)-.5); return (v*.92,v*1.12,v*.98)
def veld(x,y):
    v=.8+.7*(noise(x*1.1,y*1.1)-.5); w=noise(x*.3+11,y*.3); return (v*(1.75+.35*w),v*(1.4+.15*w),v*1.0)
def hill(x): return max(0,abs(x)-19)*.15
def tea_ground(x,y): v=.45+.4*(noise(x*1.3,y*1.3)-.5); return (v*.95,v*1.0,v*.85)
def tea_row(x):
    # One hedge of tea bushes, plucked flat, running along the road.
    prof=[(-.62,0),(-.66,.55),(-.36,.86),(.36,.86),(.66,.55),(.62,0)]; per=[0,.55,.98,1.7,2.13,2.68]; RECT.append((2.68,LEN+30)); r=len(RECT)-1; ny=76
    def at(i,j):
        a,z=prof[i]; y=-30+(LEN+30)*j/ny; n=noise(x*1.7+i,y*1.9); b=hill(x); return (x+a*(.86+.28*n),y,b+z*(.8+.4*n))
    def col(i,j): y=-30+(LEN+30)*j/ny; v=(.42 if i in(0,5) else .8 if i in(1,4) else 1.05)*(.78+.5*noise(x*1.3+i,y*1.7)); return (v*.66,v*.95,v*.52)
    for i in range(5):
        for j in range(ny): quad('veld',[at(i,j),at(i+1,j),at(i+1,j+1),at(i,j+1)],[(per[i]*.5,j*1.25),(per[i+1]*.5,j*1.25),(per[i+1]*.5,(j+1)*1.25),(per[i]*.5,(j+1)*1.25)],[col(i,j),col(i+1,j),col(i+1,j+1),col(i,j+1)],r,[(per[i]/2.68,j/ny),(per[i+1]/2.68,j/ny),(per[i+1]/2.68,(j+1)/ny),(per[i]/2.68,(j+1)/ny)])
if KIND=='tea':
    for sx in(-1,1):
        a,b=(18.45,40) if sx>0 else (-40,-18.45); sheet('soil',a,b,-30,LEN,0,8,30,tea_ground,.3,lambda x,y:-.02+hill(x)); k=0
        while 20+k*1.75<39.5 and not(NAME=='tea_b' and sx>0): tea_row(sx*(20+k*1.75)); k+=1
elif KIND=='dry':
    def scrub(x,y): v=.85+.6*(noise(x*1.1,y*1.1)-.5); w=noise(x*.3+11,y*.3); return (v*(1.6+.3*w),v*(1.04+.1*w),v*(1.0-.2*w))
    for sx in(-1,1): a,b=(18.45,40) if sx>0 else (-40,-18.45); sheet('veld',a,b,-30,LEN,-.02,8,60,scrub,.3)
elif KIND=='park':
    for sx in(-1,1): a,b=(18.45,40) if sx>0 else (-40,-18.45); sheet('veld',a,b,-30,LEN,-.02,8,60,veld,.3)
elif COAST: coast_ground()
elif KIND!='city':
    for sx in(-1,1):
        a,b=(18.45,40) if sx>0 else (-40,-18.45); sheet('soil',a,b,-30,LEN,.02 if KIND=='town' else -.02,6,40,dirt,.3)
for sx in(-1,1):
    if ROUGH:
        a,b=(12.4,18.45) if sx>0 else (-18.45,-12.4); sheet('veld' if KIND=='dry' else 'conc' if COAST and KIND!='lake' else 'soil',a,b,-30,LEN,0,5 if COAST else 7,56 if COAST else 95,scrub if KIND=='dry' else sandy if COAST and KIND!='lake' else dirt,.3,lambda x,y:-.02+.05*noise(x*2,y*2)*min(1,(abs(x)-12.4)*2)*min(1,(18.45-abs(x))*2)); continue
    a,b=(12.62,18.45) if sx>0 else (-18.45,-12.62); sheet('pave',a,b,-30,LEN,.16,6,95,pav,.42)
    y=-30.
    while y<LEN:
        blk=int(round(y))%2==0; c=(.78,.76,.7) if blk else (.09,.09,.09); w=random.uniform(.7,1); c=tuple(k*w+.05*(1-w) for k in c)
        xa,xb=sx*12.4,sx*12.62; yy=[y+.008,y+.992]
        p=lambda x,yv,z:(x,yv,z)
        quad('conc',[p(xa,yy[0],0),p(xa,yy[1],0),p(xa,yy[1],.17),p(xa,yy[0],.17)] if sx<0 else [p(xa,yy[1],0),p(xa,yy[0],0),p(xa,yy[0],.17),p(xa,yy[1],.17)],ruv(y*.35,0,y*.35+.35,.06),[tuple(k*.62 for k in c)]*2+[c]*2)
        quad('conc',[p(xa,yy[0],.17),p(xb,yy[0],.17),p(xb,yy[1],.17),p(xa,yy[1],.17)] if sx>0 else [p(xb,yy[0],.17),p(xa,yy[0],.17),p(xa,yy[1],.17),p(xb,yy[1],.17)],ruv(.3,y*.35,.38,y*.35+.35),c); y+=1
if KIND in('sea','lake'): coast_life()
# median barrier
y=-30. if KIND not in('back','dry') else LEN
prof=[(.34,0),(.34,.09),(.2,.34),(.1,.86),(0,.88)]
while y<LEN:
    v=random.uniform(.8,1)
    for sx in(-1,1):
        for (a,z0),(b,z1) in zip(prof,prof[1:]):
            c0=v*(.5+.5*min(1,z0*2)); c1=v*(.5+.5*min(1,z1*2)); e0,e1=y+.02,y+2.98; pts=[(sx*a,e0,z0),(sx*a,e1,z0),(sx*b,e1,z1),(sx*b,e0,z1)]; 
            if sx>0: pts=[pts[0],pts[1],pts[2],pts[3]]
            else: pts=[pts[1],pts[0],pts[3],pts[2]]
            quad('conc',pts,ruv(y*.35,z0*.35,y*.35+1.05,z1*.35+.05),[(c0,c0*.93,c0*.84)]*2+[(c1,c1*.96,c1*.9)]*2)
    y+=3
pickle.dump((Q,RECT),open('street/'+NAME+'.pkl','wb')); print(len(Q),len(RECT),sum(a*b for a,b in RECT))
