"""The coast and the lake: coast_a (old plastered town), sea_a (beach road, sea on the right), lake_a (reeds and fishing boats on the right).
street.py runs this file inside itself, so it uses that file's helpers. Everything here is drawn by hand in code; no pictures were added.
Materials are the ones the game already has, coloured per corner: "iron" is thatch, "wall" is sand and wood, "conc" is packed sand and reeds, "water" is new."""
WOOD=[(.20,.10,.055),(.26,.14,.075),(.15,.085,.05),(.30,.18,.10)]; BRASS=(.62,.45,.16); LIME=(.93,.90,.82)
SAND=(1.0,.86,.62); TRIM=(.95,.94,.90)
SHUT=[(.10,.27,.24),(.09,.20,.36),(.22,.12,.07),(.16,.33,.20),(.28,.36,.40)]
WATER_Z=-.8
def shade(c,k): return tuple(min(1,x*k) for x in c)
def oq(m,p,out,uv=None,col=(1,1,1),both=False,k=None):
    """A quad given by its corners, turned so that it faces 'out'."""
    p=[np.array(q,float) for q in p]; n=np.cross(p[1]-p[0],p[2]-p[0])
    if np.linalg.norm(n)<1e-9: n=np.cross(p[2]-p[0],p[3]-p[0])
    c=np.array(col,float); c=np.tile(c,(4,1)) if c.ndim==1 else c
    if uv is None: s=k or SC.get(m,.4); w=np.linalg.norm(p[1]-p[0]); h=np.linalg.norm(p[3]-p[0]); a,b=(p[0][0]+p[0][2])*s,p[0][1]*s; uv=ruv(a,b,a+w*s,b+h*s)
    if np.dot(n,out)<0: p=[p[1],p[0],p[3],p[2]]; uv=[uv[1],uv[0],uv[3],uv[2]]; c=c[[1,0,3,2]]
    quad(m,p,uv,c)
    if both: quad(m,[p[1],p[0],p[3],p[2]],[uv[1],uv[0],uv[3],uv[2]],c[[1,0,3,2]])
def pole(m,a,b,r,col,n=4,r1=None):
    """A thin post or spar from a to b."""
    a,b=np.array(a,float),np.array(b,float); t=(b-a)/np.linalg.norm(b-a); u=np.cross(t,(0,0,1) if abs(t[2])<.9 else (1,0,0)); u/=np.linalg.norm(u); w=np.cross(t,u); r1=r if r1 is None else r1
    d=[u*math.cos(2*math.pi*i/n)+w*math.sin(2*math.pi*i/n) for i in range(n)]
    for i in range(n): p,q=d[i],d[(i+1)%n]; oq(m,[a+p*r,a+q*r,b+q*r1,b+p*r1],p+q,col=col)
# --- thatch
def thatch_slope(P0,P1,T0,T1,out,rows=4,fringe=.28):
    """One face of a palm thatch roof, from the eave P0-P1 up to T0-T1, laid in overlapping courses with a ragged lower edge."""
    P0,P1,T0,T1=(np.array(v,float) for v in(P0,P1,T0,T1)); up=np.array((0,0,1.)); base=random.choice([(.62,.47,.31),(.55,.44,.32),(.68,.52,.33)])
    for r in range(rows):
        a,b=r/rows,(r+1)/rows; lo0,lo1=P0+(T0-P0)*a,P1+(T1-P1)*a; hi0,hi1=P0+(T0-P0)*b,P1+(T1-P1)*b; v=random.uniform(.82,1.1); w=np.linalg.norm(lo1-lo0); h=np.linalg.norm(hi0-lo0)
        lift=up*.10; c=[shade(base,v*1.08)]*2+[shade(base,v*.72)]*2; u=random.random()
        oq('iron',[lo0+lift,lo1+lift,hi1+up*.02,hi0+up*.02],np.array(out,float)+up,uv=ruv(u,0,u+w*1.15,h*.8),col=c)
        if r: oq('iron',[lo0-up*.02,lo1-up*.02,lo1+lift,lo0+lift],out,uv=ruv(u,0,u+w*1.15,.1),col=shade(base,.38))
    w=np.linalg.norm(P1-P0); n=max(2,int(w/.34)); o=np.array(out,float)
    for i in range(n):
        a,b=P0+(P1-P0)*i/n,P0+(P1-P0)*(i+1)/n; d0,d1=random.uniform(.5,1.1)*fringe,random.uniform(.5,1.1)*fringe; oq('iron',[a-up*d0+o*.03,b-up*d1+o*.03,b+up*.1,a+up*.1],out,uv=ruv(i*.37,0,i*.37+.37,.3),col=[shade(base,.62)]*2+[shade(base,.95)]*2)
    oq('iron',[P0,P1,T1,T0],-up*2-o,uv=ruv(0,0,w,1),col=shade(base,.3))
def thatch_roof(f,u0,u1,o0,o1,z,rise,hip=.3,rows=4):
    """Hipped thatch over the rectangle u0..u1, o0..o1 in a facade frame; the ridge runs along the street."""
    m=(o0+o1)/2; k=min((u1-u0)*hip,(u1-u0)/2-.05); P=f.P; out=lambda u,o:np.array(P(u,0,o))-np.array(P(0,0,0)); a,b=P(u0+k,z+rise,m),P(u1-k,z+rise,m)
    thatch_slope(P(u0,z,o1),P(u1,z,o1),a,b,out(0,1),rows); thatch_slope(P(u0,z,o0),P(u1,z,o0),a,b,out(0,-1),rows)
    thatch_slope(P(u0,z,o0),P(u0,z,o1),a,a,out(-1,0),rows); thatch_slope(P(u1,z,o0),P(u1,z,o1),b,b,out(1,0),rows)
    f.box('iron',u0+k-.2,z+rise-.05,u1-k+.2,z+rise+.17,m-.16,m+.16,(.42,.33,.23),'flrt'); 
def goods(f,a,b,z,o0,o1):
    """Fruit, coconuts and baskets on a counter."""
    u=a
    while u<b-.3:
        c=random.choice([(.75,.42,.05),(.62,.55,.08),(.20,.36,.08),(.45,.28,.13),(.66,.12,.06),(.80,.62,.12)]); w=random.uniform(.32,.55); h=random.uniform(.12,.26)
        f.box('cloth',u,z,min(u+w,b),z+h*.45,o0+.05,o1-.05,shade((.42,.28,.15),random.uniform(.8,1.2)),'flrt'); f.q('cloth',(u+.04,z+h*.45,o1-.08),(min(u+w,b)-.04,z+h*.45,o1-.08),(min(u+w,b)-.1,z+h,o0+.1),(u+.1,z+h,o0+.1),col=[shade(c,.75)]*2+[c]*2); u+=w+.05
def stall(f,W=3.2,D=2.4,back=True):
    """A roadside stall: mangrove poles, a counter and a thatched roof. u from 0, o from 0 towards the road."""
    c=random.choice(WOOD)
    for u in(.12,W-.12):
        for o in(.1,D-.15): pole('wall',f.P(u,0,o),f.P(u+random.uniform(-.05,.05),2.25,o),.055,shade((.42,.33,.25),random.uniform(.8,1.15)))
    f.box('wall',.2,.78,W-.2,.86,D-1.05,D-.25,shade(c,1.6),'flrtb'); f.front('wall',.25,.05,W-.25,.78,D-.32,col=shade((.55,.42,.27),random.uniform(.8,1.1)))
    goods(f,.3,W-.3,.86,D-1.0,D-.3)
    if back: f.front('iron',.15,0,W-.15,2.2,.12,uv=ruv(0,0,W*1.3,1.5),col=(.50,.40,.28))
    thatch_roof(f,-.45,W+.45,-.45,D+.5,2.2,1.15,rows=3)
# --- plastered houses
def arch(u0,u1,spring,rise,n=8,point=1.75):
    """Points of a pointed arch, left to right."""
    m,h=(u0+u1)/2,(u1-u0)/2; return [(m-h*math.cos(math.pi*i/n) if 0 else u0+(u1-u0)*i/n, spring+rise*(1-abs(2*i/n-1)**point)**(1/1.55)) for i in range(n+1)]
def arched(f,m,h,top,spring,dep,col,o=0,n=6):
    """Fills the top of a square hole (left, bottom, right) with a pointed arch and its underside."""
    p=arch(h[0],h[2],spring,top-spring-.03,n); t=top+.001
    for (a,z0),(b,z1) in zip(p,p[1:]):
        f.q(m,(a,z0,o),(b,z1,o),(b,t,o),(a,t,o),col=col); f.q(m,(a,z0,o-dep),(b,z1,o-dep),(b,z1,o),(a,z0,o),col=shade(col,.9))
def studs(f,u0,z0,u1,z1,o,nu,nz):
    for i in range(nu):
        for j in range(nz): u,z=u0+(u1-u0)*(i+.5)/nu,z0+(z1-z0)*(j+.5)/nz; f.box('metal',u-.03,z-.03,u+.03,z+.03,o,o+.045,BRASS,'f')
def carved_door(f,u,z0,o,w=1.5,h=2.35):
    """Double door in a carved frame: nested mouldings, a lintel with rosettes, a middle post and brass studs."""
    c=random.choice(WOOD); a,b=u-w/2,u+w/2
    for k,(t,d) in enumerate(((.34,.10),(.22,.16),(.10,.20))):
        s=shade(c,(1.0,1.35,.85)[k]); f.box('wall',a-t,z0,a-t+.12,z0+h+t,o,o+d,s,'flrt'); f.box('wall',b+t-.12,z0,b+t,z0+h+t,o,o+d,s,'flrt'); f.box('wall',a-t,z0+h+t-.12,b+t,z0+h+t,o,o+d,s,'ftb')
    f.box('wall',a-.42,z0+h+.34,b+.42,z0+h+.72,o,o+.14,shade(c,1.1),'flrtb'); f.box('wall',a-.48,z0+h+.72,b+.48,z0+h+.82,o,o+.22,shade(c,1.4),'flrtb')
    n=5
    for i in range(n):
        x=a-.3+(w+.6)*(i+.5)/n; r=.11; z=z0+h+.53
        for q,(rr,cc) in enumerate(((r,1.9),(r*.55,.7))): f.q('wall',(x,z-rr,o+.15+q*.015),(x+rr,z,o+.15+q*.015),(x,z+rr,o+.15+q*.015),(x-rr,z,o+.15+q*.015),col=shade(c,cc))
    for j in range(9): # carving up the frame
        z=z0+.12+j*(h-.1)/9
        for x in(a-.17,b+.17): f.q('metal',(x,z,o+.17),(x+.05,z+.1,o+.17),(x,z+.2,o+.17),(x-.05,z+.1,o+.17),col=shade(c,1.9))
    for l,r in((a,u-.05),(u+.05,b)):
        f.front('wall',l,z0,r,z0+h,o+.02,col=shade(c,.9))
        for i in range(3): zz=z0+.1+i*(h-.1)/3; f.box('wall',l+.07,zz,r-.07,zz+(h-.1)/3-.12,o+.02,o+.05,shade(c,1.25),'ft')
        studs(f,l+.06,z0+.1,r-.06,z0+h-.02,o+.05,3,5)
    f.box('wall',u-.06,z0,u+.06,z0+h,o,o+.12,shade(c,1.5),'flr'); f.box('conc',a-.5,0,b+.5,z0,-.2,.5+o*0,(.72,.68,.6),'flrt')
def shutters(f,h,o,col,open_=True):
    """Louvred timber leaves, folded back against the wall or closed over the window."""
    a,z0,b,z1=h; w=(b-a)/2
    for s in(0,1):
        l=(a-w-.02 if s==0 else b+.02) if open_ else a+s*w; r=l+w-.02; f.box('wall',l,z0,r,z1,o,o+.05,shade(col,.8),'flr'); n=5
        for i in range(n): z=z0+.08+(z1-z0-.16)*i/n; q=(z1-z0-.16)/n; f.q('metal',(l+.06,z,o+.085),(r-.06,z,o+.085),(r-.06,z+q*.85,o+.052),(l+.06,z+q*.85,o+.052),col=shade(col,random.uniform(1.15,1.4)))
def balcony(f,u0,u1,z,dep,wood,roof_=True,h=2.55):
    """Timber balcony on carved brackets, with turned rails and a lattice panel."""
    f.box('wall',u0,z-.14,u1,z,0,dep,shade(wood,1.3),'flrtb'); n=max(2,round((u1-u0)/1.7)); post=shade(wood,1.6)
    for i in range(n+1):
        u=min(max(u0+(u1-u0)*i/n,u0+.06),u1-.06); f.q('wall',(u-.05,z-.9,0),(u+.05,z-.9,0),(u+.05,z-.14,dep*.85),(u-.05,z-.14,dep*.85),col=wood)
        for s in(-.05,.05): oq('wall',[f.P(u+s,z-.9,0),f.P(u+s,z-.14,0),f.P(u+s,z-.14,dep*.85),f.P(u+s,z-.9,.04)],np.array(f.P(s,0,0))-np.array(f.P(0,0,0)),col=wood)
        f.box('wall',u-.05,z,u+.05,z+h,dep-.12,dep-.02,post,'flr')
    f.box('wall',u0,z+.95,u1,z+1.03,dep-.13,dep,post,'ftb'); f.box('wall',u0,z+.1,u1,z+.16,dep-.11,dep-.03,post,'ftb')
    k=int((u1-u0)/.23)
    for i in range(k): u=u0+(u1-u0)*(i+.5)/k; f.front('metal',u-.03,z+.16,u+.03,z+.95,dep-.07,col=shade(wood,1.45 if i%2 else 1.15))
    for u in(u0,u1): 
        for zz in(.1,.95): f.box('wall',u-.03,z+zz,u+.03,z+zz+.07,0,dep,post,'lrtb')
        for i in range(5): o=dep*(i+.5)/5; oq('metal',[f.P(u,z+.16,o-.03),f.P(u,z+.16,o+.03),f.P(u,z+.95,o+.03),f.P(u,z+.95,o-.03)],np.array(f.P(1,0,0))-np.array(f.P(0,0,0)),col=shade(wood,1.3),both=True)
    if roof_:
        for i in range(n): # fretwork under the eave
            a,b=u0+(u1-u0)*i/n+.05,u0+(u1-u0)*(i+1)/n-.05; p=arch(a,b,z+h-.5,.42,6)
            for (x,y0),(x2,y1) in zip(p,p[1:]): oq('wall',[f.P(x,y0,dep-.07),f.P(x2,y1,dep-.07),f.P(x2,z+h,dep-.07),f.P(x,z+h,dep-.07)],np.array(f.P(0,0,1))-np.array(f.P(0,0,0)),col=shade(wood,1.35),both=True)
        iron_roof(f,u0-.25,u1+.25,z+h,0,dep+.35,.5,random.random()<.75)
def parapet(f,W,top,tint,style):
    f.box('wall',0,top,W,top+.55,-.3,0,tint,'flrt'); f.box('wall',-.03,top-.12,W+.03,top+.02,-.05,.10,TRIM,'flrtb')
    if style==0: # stepped battlements
        n=max(3,round(W/1.15)); w=W/n
        for i in range(n): f.box('wall',(i+.2)*w,top+.55,(i+.8)*w,top+.85,-.3,0,tint,'flrt'); f.box('wall',(i+.36)*w,top+.85,(i+.64)*w,top+1.08,-.3,0,tint,'flrt')
    elif style==1: # pierced rail
        n=max(3,round(W/.6)); w=W/n; f.box('wall',0,top+1.0,W,top+1.14,-.28,.04,TRIM,'flrtb')
        for i in range(n+1): u=min(max(i*w-.09,0),W-.18); f.box('wall',u,top+.55,u+.18,top+1.0,-.22,-.04,tint,'flr')
    else: # curved gable over the middle
        p=arch(W*.25,W*.75,top+.55,1.25,10,2.0)
        for (a,z0),(b,z1) in zip(p,p[1:]): f.q('wall',(a,top+.55,0),(b,top+.55,0),(b,z1,0),(a,z0,0),col=tint); f.q('wall',(a,z0,0),(b,z1,0),(b,z1,-.3),(a,z0,-.3),col=TRIM)
def swahili(d,y,face,W,floors,tint,style=0,D=11,bal=True,door=.5,shop=False):
    """An old house of the coast: thick lime plaster, a carved door, deep shuttered windows and a timber balcony."""
    f=F(d,y,face); G=3.7; fl=3.35; top=G+floors*fl; sc=random.choice(SHUT); wd=random.choice(WOOD); n=max(3,round(W/2.7)); bw=W/n; kd=min(n-1,int(door*n)); hs=[]; ar=[]
    for i in range(n):
        m=(i+.5)*bw
        if i==kd: hs.append((m-1.0,0,m+1.0,3.55)); ar.append(hs[-1])
        elif shop: hs.append((m-.95,.0,m+.95,3.0)); ar.append(hs[-1])
        else: hs.append((m-.5,1.25,m+.5,2.65))
    f.wall('wall',0,0,W,G,hs,.42,tint); lower=shade(tint,.72)
    for i,h in enumerate(hs):
        m=(h[0]+h[2])/2
        if i==kd: arched(f,'wall',h,h[3],2.9,.42,tint); f.front('wall',h[0],.2,h[2],3.55,-.41,col=shade(wd,.5)); carved_door(f,m,.2,-.40,1.12,2.3)
        elif shop:
            arched(f,'wall',h,h[3],2.2,.42,tint); s=random.randrange(4); su,sv=(s%2)*.5,.5-(s//2)*.5; f.front('shop',h[0],.1,h[2],3.0,-.41,uv=ruv(su+.01,sv+.02,su+.33,sv+.49)); f.box('conc',h[0],0,h[2],.1,-.41,0,(.7,.66,.58),'ft')
            for e in(h[0]-.0,h[2]-.42): f.box('wall',e,.1,e+.42,2.2,-.34,-.28,shade(sc,.95),'flr')
        else: window(f,h[0],h[1],h[2],h[3],-.36,n=2,fr=shade(sc,1.2),trans=False,bars=True,curtain=.5); f.box('wall',h[0]-.12,h[1]-.12,h[2]+.12,h[1],0,.13,TRIM,'flrtb'); f.box('wall',h[0]-.12,h[3],h[2]+.12,h[3]+.14,0,.12,TRIM,'flrtb')
    # a stone bench along the front, worn plaster and damp near the ground
    for a,b in((0,hs[kd][0]-.25),(hs[kd][2]+.25,W)):
        if b-a>.9 and not shop: f.box('conc',a+.05,0,b-.05,.48,0,.55,(.86,.80,.69),'flrt')
    f.box('wall',0,G-.1,W,G+.1,0,.09,TRIM,'ftb')
    if shop:
        for i in range(n):
            if i!=kd:
                if not SIGN: SIGN.extend(random.sample(range(16),16))
                k=SIGN.pop(); u=(k%2)*.5; v=1-(k//2+1)*.125; f.box('metal',i*bw+.2,3.08,(i+1)*bw-.2,3.08+(bw-.4)*.2,0,.06,(.3,.3,.3),'lrtb'); f.front('sign',i*bw+.2,3.08,(i+1)*bw-.2,3.08+(bw-.4)*.2,.06,uv=ruv(u+.002,v+.002,u+.498,v+.123))
    b0,b1=(kd-1)*bw+.15,(kd+2)*bw-.15; b0=max(b0,.3); b1=min(b1,W-.3)
    for k in range(floors):
        z=G+k*fl; H=[]; on=[]
        for i in range(n):
            m=(i+.5)*bw; o=bal and k==0 and b0<m<b1; on.append(o); H.append((m-.55,z+.12,m+.55,z+2.55) if o else (m-.5,z+.75,m+.5,z+2.5))
        f.wall('wall',0,z,W,z+fl,H,.32,tint)
        for h,o in zip(H,on):
            arched(f,'wall',h,h[3],h[3]-.42,.32,tint,n=4); shut=random.random()<.3
            if shut: shutters(f,(h[0]+.02,h[1],h[2]-.02,h[3]-.05),-.2,sc,False)
            else: window(f,h[0],h[1],h[2],h[3],-.28,n=2,fr=shade(sc,1.25),curtain=.7); shutters(f,(h[0],h[1],h[2],h[3]-.4),.01,sc)
            if not o: f.box('wall',h[0]-.1,h[1]-.12,h[2]+.1,h[1],0,.16,TRIM,'flrtb')
        if k<floors-1: f.box('wall',0,z+fl-.08,W,z+fl+.06,0,.07,TRIM,'ftb')
    if bal and floors: balcony(f,b0,b1,G+.1,1.25,wd)
    for sgn,u in((-1,0),(1,W)): a,b=((u,0,-D),(u,0,0)) if sgn<0 else ((u,0,0),(u,0,-D)); f.q('wall',a,b,(b[0],top,b[2]),(a[0],top,a[2]),col=shade(tint,.86))
    f.q('conc',(0,top,0),(W,top,0),(W,top,-D),(0,top,-D),col=(.62,.59,.53)); parapet(f,W,top,tint,style)
    if random.random()<.6: a=random.uniform(.5,W-4.2); f.box('wall',a,top,a+3.2,top+2.3,-7,-4,tint,'flrt'); thatch_roof(f,a-.4,a+3.6,-7.4,-3.6,top+2.3,1.3,rows=2)
def arcade(d,y,face,W,tint,D=11):
    """A long low building behind a row of pointed arches."""
    f=F(d,y,face); n=round(W/2.9); bw=W/n; G=4.1; hs=[(i*bw+.42,0,(i+1)*bw-.42,3.6) for i in range(n)]; f.wall('wall',0,0,W,G,hs,.5,tint)
    for h in hs: arched(f,'wall',h,3.6,2.2,.5,tint,n=10)
    f.front('wall',0,0,W,3.7,-2.6,col=shade(tint,.82)); f.q('conc',(0,.14,0),(W,.14,0),(W,.14,-2.6),(0,.14,-2.6),col=(.7,.66,.58)); f.q('wall',(0,3.7,-2.6),(W,3.7,-2.6),(W,3.7,-.5),(0,3.7,-.5),col=shade(tint,.7)); f.front('conc',0,0,W,.14,0,col=(.6,.57,.5))
    for i in range(n):
        m=(i+.5)*bw
        if i%3==1: carved_door(f,m,.2,-2.58)
        else: window(f,m-.5,1.2,m+.5,2.6,-2.56,n=2,fr=random.choice(SHUT),bars=True)
    for sgn,u in((-1,0),(1,W)): a,b=((u,0,-D),(u,0,0)) if sgn<0 else ((u,0,0),(u,0,-D)); f.q('wall',a,b,(b[0],G,b[2]),(a[0],G,a[2]),col=shade(tint,.86))
    f.q('conc',(0,G,0),(W,G,0),(W,G,-D),(0,G,-D),col=(.62,.59,.53)); parapet(f,W,G,tint,1)
def low_wall(f,u0,u1,h=1.25,col=(1.0,.92,.78),gate=None):
    """Low coral-stone garden wall with a rounded cap and piers."""
    for a,b in([(u0,u1)] if gate is None else [(u0,gate),(gate+3.4,u1)]):
        if b-a<.4: continue
        f.box('conc',a,0,b,h,-.3,0,col,'flr'); f.box('wall',a-.02,h,b+.02,h+.1,-.36,.06,LIME,'flrtb'); u=a
        while u<b-.4: f.box('conc',u,0,u+.42,h+.3,-.36,.08,shade(col,.95),'flrt'); f.box('wall',u-.04,h+.3,u+.46,h+.38,-.4,.12,LIME,'flrtb'); u+=5.2
    if gate is not None:
        for a in(gate-.5,gate+3.4): f.box('wall',a,0,a+.5,2.3,-.4,.1,LIME,'flrt'); f.box('wall',a-.06,2.3,a+.56,2.42,-.46,.16,TRIM,'flrtb')
        c=random.choice(WOOD)
        for i in range(2):
            a=gate+.03+i*1.7; f.box('wall',a,.08,a+1.64,1.7,-.2,-.14,c,'flrt')
            for j in range(6): f.box('metal',a+.08+j*.27,.15,a+.24+j*.27,1.62,-.14,-.11,shade(c,1.5),'flr')
def villa(d,y,face,W,tint,o):
    """A beach house under a big thatched roof, standing back from the road."""
    f=F(d,y,face); hs=[(W*.18,.9,W*.36,2.2),(W*.64,.9,W*.82,2.2)]; z=2.9; f0=o-6
    f.wall('wall',0,0,W,z,hs,.3,tint,o)
    for h in hs: window(f,*h,o-.28,n=2,fr=random.choice(WOOD))
    carved_door(f,W/2,.12,o,1.3,2.1)
    for u in(0,W): f.box('wall',u-.01,0,u+.01,z,f0,o,shade(tint,.86),'lr')
    n=max(3,round(W/2.6))
    for i in range(n+1): u=W*i/n; pole('wall',f.P(u,0,o+1.9),f.P(u,z-.35,o+1.9),.09,(.42,.32,.23),5)
    thatch_roof(f,-1.1,W+1.1,f0-.6,o+2.4,z-.4,3.6,rows=5)
def parasol(x,y,z):
    """Thatched beach umbrella with a bench round its post."""
    pole('wall',(x,y,z-.3),(x,y,z+2.4),.07,(.42,.33,.25),5); n=8; r=1.55; c=random.choice([(.62,.47,.31),(.55,.44,.32)])
    for i in range(n):
        a,b=2*math.pi*i/n,2*math.pi*(i+1)/n; A,B=np.array((math.cos(a),math.sin(a),0)),np.array((math.cos(b),math.sin(b),0)); C=np.array((x,y,z)); o=A+B
        for r0,z0,r1,z1,k in((r,2.0,r*.5,2.42,1),(r*.56,2.46,.03,2.95,1.1)): oq('iron',[C+A*r0+(0,0,z0),C+B*r0+(0,0,z0),C+B*r1+(0,0,z1),C+A*r1+(0,0,z1)],o+(0,0,2),uv=ruv(i*.8,0,i*.8+1.2,.7),col=[shade(c,k)]*2+[shade(c,k*.7)]*2)
        oq('iron',[C+A*r+(0,0,2.0),C+B*r+(0,0,2.0),C+B*.03+(0,0,2.8),C+A*.03+(0,0,2.8)],(0,0,-1),col=shade(c,.3)); oq('iron',[C+A*r+(0,0,1.85-random.random()*.1),C+B*r+(0,0,1.85-random.random()*.1),C+B*r+(0,0,2.02),C+A*r+(0,0,2.02)],o,uv=ruv(i,0,i+1,.2),col=shade(c,.7))
    for i in range(4): a=math.pi/2*i+.4; pole('wall',(x+.5*math.cos(a),y+.5*math.sin(a),z-.1),(x+.5*math.cos(a+1.57),y+.5*math.sin(a+1.57),z+.36),.05,(.5,.38,.26),4)
# --- boats
def boat(x,y,z,yaw,L=7.,B=1.25,H=.75,cols=((.10,.25,.5),(.8,.78,.7),(.65,.12,.08)),rig=0,roll=0.):
    """A planked fishing boat with raised ends. cols: lower planks, middle band, top plank. rig 1: outrigger and mast, 2: with the sail up."""
    ca,sa,cr,sr=math.cos(yaw),math.sin(yaw),math.cos(roll),math.sin(roll)
    def W(l,b,h): b,h=b*cr-h*sr,b*sr+h*cr; return (x+l*ca-b*sa,y+l*sa+b*ca,z+h)
    n=10; T=[-1+2*i/n for i in range(n+1)]
    def ring(t,s,g=1.): # s: side, points from keel to gunwale
        w=B/2*(1-abs(t)**2.6)*g+.03; lift=.62*abs(t)**3; k=.16*abs(t)**2
        return [W(t*L/2*(1-.07*(1-q)),s*w*(q**.55 if q else 0),k*(1-q)+q*H+lift*q) for q in(0,.4,.72,1)]
    for s in(-1,1):
        for a,b in zip(T,T[1:]):
            A,C=ring(a,s),ring(b,s); I,J=ring(a,s,.88),ring(b,s,.88); out=np.array(W(0,s,.0))-np.array(W(0,0,0))
            for j in range(3): c=shade(cols[j],random.uniform(.85,1.1)); oq('wall',[A[j],C[j],C[j+1],A[j+1]],out-np.array((0,0,.5*(j==0))),col=c)
            oq('wall',[I[1],J[1],J[3],I[3]],-out,col=(.33,.24,.16)); oq('wall',[A[3],C[3],J[3],I[3]],(0,0,1),col=shade(cols[2],1.2))
            if s>0: K,M=ring(a,-1,.88),ring(b,-1,.88); oq('wall',[I[1],J[1],M[1],K[1]],(0,0,1),col=(.24,.18,.12))
    for t in(-.5,-.1,.35): w=B/2*(1-abs(t)**2.6)*.9; oq('wall',[W(t*L/2-.13,-w,H*.72),W(t*L/2+.13,-w,H*.72),W(t*L/2+.13,w,H*.72),W(t*L/2-.13,w,H*.72)],(0,0,1),col=(.45,.33,.21))
    if rig:
        c=(.45,.34,.23)
        for t in(-.28,.28): pole('wall',W(t*L/2,-B*1.5,H+.1),W(t*L/2,B*1.5,H+.1),.045,c); 
        for s in(-1,1): pole('wall',W(-L*.3,s*B*1.5,.12),W(L*.3,s*B*1.5,.12),.09,c,5); [pole('wall',W(t*L/2,s*B*1.5,.12),W(t*L/2,s*B*1.5,H+.1),.03,c) for t in(-.28,.28)]
        pole('wall',W(L*.08,0,.2),W(L*.08,0,L*.62),.06,c,5); a,b=W(L*.40,0,H+.15),W(-L*.22,.12,L*.95); pole('wall',a,b,.05,c)
        if rig==2: # triangular sail
            a,b,e=np.array(a),np.array(b),np.array(W(-L*.42,.55,H+.5)); m=6
            for i in range(m): p,q=a+(b-a)*i/m,a+(b-a)*(i+1)/m; r,s=a+(e-a)*i/m,a+(e-a)*(i+1)/m; oq('wall',[p,q,s,r],np.array(W(0,-1,0))-np.array(W(0,0,0)),col=shade((1,.95,.84),random.uniform(.9,1.03)),both=True)
# --- reeds and papyrus
def blade(x,y,z,h,w,lean,a,col):
    """One reed leaf."""
    c,s=math.cos(a),math.sin(a); l=(math.cos(a+1.3)*lean,math.sin(a+1.3)*lean); p=[(x-c*w,y-s*w,z),(x+c*w,y+s*w,z),(x+l[0]+c*w*.15,y+l[1]+s*w*.15,z+h),(x+l[0]-c*w*.15,y+l[1]-s*w*.15,z+h)]
    oq('conc',p,(-1 if x>0 else 1,.01,.3),col=[shade(col,.6)]*2+[col]*2)   # only ever seen from the road
def reeds(x,y,z,r,n,h=1.9):
    for i in range(n):
        a=random.uniform(0,6.28); d=r*math.sqrt(random.random()); g=random.uniform(.7,1.05); c=random.choice([(.70,.95,.34),(.58,.86,.32),(.90,.95,.44),(.95,.86,.52)]); blade(x+d*math.cos(a),y+d*math.sin(a)*1.4,z,h*random.uniform(.6,1.15),random.uniform(.045,.085),random.uniform(.1,.6),random.uniform(-.9,.9)+math.pi/2,shade(c,g))
def papyrus(x,y,z,h):
    """A tall bare stem with a mop of green threads."""
    t=np.array((x+random.uniform(-.35,.35),y+random.uniform(-.35,.35),z+h)); blade(x,y,z,h,.05,0,math.pi/2,(.62,.90,.36)); n=10; c=shade((.72,1.0,.40),random.uniform(.8,1.1)); t=np.array((x,y,z+h-.02))
    for i in range(n):
        a=2*math.pi*(i+random.random()*.6)/n; d=np.array((math.cos(a),math.sin(a),0)); e=np.array((-math.sin(a),math.cos(a),0)); r=random.uniform(.34,.5); u,w=random.uniform(-.34,-.12),random.uniform(-.34,-.12); oq('conc',[t-e*.015,t+e*.015,t+d*r+e*.12+(0,0,u),t+d*r-e*.12+(0,0,w)],d+(0,0,.6),col=[c]*2+[shade(c,.7)]*2)
def grid(m,X,Y,zf,colf,scale,rect):
    """Ground on uneven steps with one patch of the light picture, 'rect' metres big there."""
    RECT.append(rect); r=len(RECT)-1; x0,x1,y0,y1=X[0],X[-1],Y[0],Y[-1]
    for a,b in zip(X,X[1:]):
        for c,d in zip(Y,Y[1:]): k=[(a,c),(b,c),(b,d),(a,d)]; quad(m,[(p,q,zf(p,q)) for p,q in k],[(p*scale,q*scale) for p,q in k],[colf(p,q) for p,q in k],r,[((p-x0)/(x1-x0),(q-y0)/(y1-y0)) for p,q in k])
def sandy(x,y): v=.80+.42*(noise(x*1.3,y*1.3)-.5); w=noise(x*.4+3,y*.4); v*=.55+.45*min(1,max(0,(abs(x)-12.3+.8*(w-.5))/2.2)); return (v,v*(.80+.05*w),v*(.58+.08*w))   # darker where tyres carry the tar over
def shore(y): return 27.6+(2.2*(noise(4,y*.45)-.5)+1.1*math.sin(y*.05))*min(1,max(0,min(y+30,LEN-y)/6))   # x of the water's edge; it meets the next stretch at the same place
def bank(x,y):
    """Height of the beach: level by the road, then down into the water."""
    s=shore(y); t=(x-20.5)/(s-20.5); return -.02+(WATER_Z+.02)*max(0,t)**1.25+(.05*(noise(x*2,y*2)-.5) if x>18.6 else 0)
def coast_ground():
    ys=lambda n:list(np.linspace(-30,LEN,n+1))
    if KIND=='coast':
        for a,b in((-40,-18.45),(18.45,40)): sheet('conc',a,b,-30,LEN,-.02,6,40,sandy,.3)
        return
    lake=KIND=='lake'
    def land(x,y): v=.62+.6*(noise(x*1.1,y*1.1)-.5); return (min(1,v*1.15),min(1,v*1.3),v*1.1)
    def bed(x,y):
        s=shore(y); wet=min(1,max(0,(x-s+2.0)/1.6)); v=(.92+.2*(noise(x*1.4,y*1.4)-.5))*(1-.42*wet)
        if lake: g=min(1,max(0,(s-1.6-x)/2+noise(x*2,y*2)-.5)); return tuple(p*(1-g)+q*g for p,q in zip((v*.62,v*.50,v*.34),(v*.42,v*.52,v*.18)))
        weed=max(0,1-abs(x-s+2.6+noise(1,y)*.8)/.35)*max(0,noise(x*3,y*3)-.45)*1.6; return tuple(c*(1-min(.8,weed)) for c in(v*SAND[0],v*SAND[1],v*SAND[2]))
    sheet('veld' if lake else 'conc',-40,-18.45,-30,LEN,-.02,5,34,land if lake else sandy,.3)
    grid('wall',[18.45,20.5,22.5,24.2,25.6,26.8,28,29.4,33],ys(46),lambda x,y:-.02 if x<18.5 else bank(x,y),bed,.22,(11,160))
    # water: shallow and clear at the edge, deep further out; the first strip carries the foam
    def wat(x,y):
        t=min(1,max(0,(x-shore(y))/26)); n=.9+.25*(noise(x*.35,y*.35)-.5); a,b=((.13,.17,.10),(.05,.10,.12)) if lake else ((.11,.40,.38),(.008,.085,.17)); k=t**.6; c=[n*(p*(1-k)+q*k) for p,q in zip(a,b)]; return tuple(c)
    X=[33,37,42,50,62,80,110,160,230,330]; Y=ys(30)
    RECT.append((3,24)); r=len(RECT)-1; cols=[-1.2,-.35,.25,.9,2.2]
    for c,d in zip(Y,Y[1:]):
        for i in range(len(cols)):
            def at(y,j): return 33 if j==len(cols) else shore(y)+cols[j]
            def co(y,j):
                if j==len(cols): return wat(33,y)
                w=wat(at(y,j)+.01,y); f=(0,.75,.35,.0,.25)[j]*(noise(9+j,y*1.5)*1.5 if not lake else .12); f=min(1,f); return tuple(a*(1-f)+.92*f for a in w)
            k=[(at(c,i),c,i),(at(c,i+1),c,i+1),(at(d,i+1),d,i+1),(at(d,i),d,i)]; quad('water',[(p,q,WATER_Z) for p,q,_ in k],[(p*.1,q*.1) for p,q,_ in k],[co(q,j) for p,q,j in k],r,[((j)/9,(q+30)/(LEN+30)) for p,q,j in k])
    grid('water',X,ys(30)[::3],lambda x,y:WATER_Z,wat,.1,(6,20))
# --- where everything stands. Frames on the right side of the road face left.
def coast_row(face,d,items):
    y=-30.; i=0
    while y<LEN-3:
        k,W,*a=items[i%len(items)]; i+=1; W=min(W,LEN-y); yy=y if face>0 else y+W; sg=1 if d>0 else -1
        if W<6.5 and k!='open': k,a,W='wall',[],min(W,LEN-y)
        if k=='house': swahili(d,yy,face,W,*a)
        elif k=='arcade': arcade(d,yy,face,W,*a)
        elif k=='wall': low_wall(F(d+sg*.2,yy,face),0,W,1.9)
        elif k=='villa': low_wall(F(d+sg*.2,yy,face),0,W,1.25,gate=W*.5-1.7); villa(d,yy+face*2.4,face,W-4.8,*a)
        elif k=='low': low_wall(F(d+sg*.2,yy,face),0,W,1.15)
        elif k=='gated': low_wall(F(d+sg*.2,yy,face),0,W,1.3,gate=random.uniform(2,W-6))
        elif k=='stalls':
            low_wall(F(d+sg*.5,yy,face),0,W,1.7); p=.5
            while p<W-3.8: stall(F(d-sg*.35,yy+face*p,face)) if 0 else stall(F(d+sg*.25,yy+face*p,face),D=2.2); p+=random.uniform(4.4,5.4)
        elif k=='shops': low_shops(d,yy,face,W,random.choice([LIME,CREAM,PALE]))
        y+=W
OCHRE=(.90,.68,.38); ROSE=(.88,.62,.50); SEA=(.60,.76,.74); SKY=(.66,.77,.84); BONE=(.88,.82,.69)
BOATS=[((.10,.25,.5),(.8,.78,.7),(.65,.12,.08)),((.12,.38,.28),(.85,.7,.2),(.8,.78,.7)),((.72,.70,.62),(.10,.30,.55),(.08,.16,.3)),((.60,.14,.10),(.85,.82,.72),(.10,.32,.24)),((.30,.20,.13),(.36,.25,.16),(.42,.30,.2))]
if KIND=='coast':
    coast_row(1,-18.4,[('house',11.2,2,LIME,0,11,True,.5),('house',8.4,1,OCHRE,2,11,True,.34),('stalls',15),('house',13.6,1,BONE,1,11,True,.4,True),('arcade',17.5,LIME),('house',10.8,2,ROSE,0,11,True,.3),('shops',11.1),('house',11,1,SEA,0),('stalls',10.5),('house',13.4,2,CREAM,1,11,True,.6,True),('house',8.3,1,LIME,2),('wall',7),('house',11.2,1,SKY,0),('house',13.6,2,LIME,1,11,True,.42,True),('stalls',10),('house',11,1,OCHRE,2)])
    coast_row(-1,18.4,[('house',13.6,1,CREAM,2,11,True,.4,True),('stalls',10.5),('house',11,2,LIME,0),('house',8.3,1,ROSE,1,11,True,.34),('shops',14.8),('house',11.2,1,LIME,0,11,True,.6),('villa',18,BONE,-3.4),('house',13.4,2,SKY,1,11,True,.5,True),('house',8.4,1,OCHRE,0),('stalls',15),('arcade',14.5,BONE),('house',10.8,2,LIME,2),('wall',6.6),('house',11,1,SEA,1),('house',13.6,1,LIME,0,11,True,.3,True)])
elif KIND=='sea':
    coast_row(1,-18.4,[('low',22),('villa',19,LIME,-4.5),('low',26),('gated',18),('low',20),('villa',17,BONE,-5),('low',30),('gated',16),('low',40)])
elif KIND=='lake':
    low_row(1,-18.4,[('open',26),('gap',14),('kiosks',9),('open',40),('gap',22),('open',90)])
def coast_life():
    """Things that stand on the shore; called once the ground exists."""
    if KIND=='sea':
        for y,x in((4,22.6),(12,23.6),(74,22.8),(83,23.4),(91,22.4)): parasol(x,y,bank(x,y))
        stall(F(21.2,40,-1),3.4,2.2); 
        for i,(y,x,a,r) in enumerate(((-14,24.3,1.35,1),(28,24.6,1.8,0),(34,24.4,1.5,0),(56,24.2,1.25,1),(112,24.4,1.7,0),(119,24.8,1.45,1),(140,24.2,1.6,0))): boat(x,y,bank(x,y)-.06,a,random.uniform(5.2,6.6),1.05,.7,BOATS[i%5],r,random.choice([-.16,.16]) if not r else 0)
        for y,x,a,l,r in((18,47,1.2,7,2),(66,78,1.9,9,2),(104,41,1.45,6,1),(138,62,1.0,8,2)): boat(x,y,WATER_Z-.2,a,l,1.3,.8,BOATS[int(y)%5],r)
    else:
        for y,x,a in((34,25.9,.25),(37.5,26.3,.12),(41,25.8,.3),(101,26.2,.2),(104.5,25.9,.05)): boat(x,y,bank(x-1.5,y)+.02,a,random.uniform(6.6,8.2),1.3,.75,BOATS[int(y*2)%5])
        for y,x,a,l in((52,39,1.3,7),(88,52,1.75,8),(12,46,1.5,7)): boat(x,y,WATER_Z-.22,a,l,1.3,.8,BOATS[int(y)%5],0)
        for y in(30,46,97): # racks of drying fish
            for u in(0,3): pole('wall',(21.6,y+u,-.1),(21.6,y+u,1.15),.05,(.42,.33,.25)); pole('wall',(23,y+u,-.1),(23,y+u,1.15),.05,(.42,.33,.25))
            oq('wall',[(21.5,y-.1,1.15),(23.1,y-.1,1.15),(23.1,y+3.1,1.15),(21.5,y+3.1,1.15)],(0,0,1),col=(.40,.33,.25),both=True)
            for j in range(16): a,b=21.7+random.random()*1.1,y+.1+random.random()*2.7; oq('metal',[(a,b,1.17),(a+.26,b+.03,1.17),(a+.26,b+.1,1.17),(a,b+.12,1.17)],(0,0,1),col=shade((.62,.62,.60),random.uniform(.7,1.15)))
        stall(F(21.2,112,-1),3.2,2.2)
        y=-29.
        while y<LEN-1: # reed beds, open where the boats land
            gap=29<y<49 or 95<y<114
            if not gap:
                s=shore(y); reeds(s-.3+random.uniform(-.7,.5),y,bank(s-.5,y)-.15,1.25,20); reeds(s+1.9,y+.8,WATER_Z-.2,1.3,13,2.3)
                if random.random()<.55:
                    for i in range(4): papyrus(s+random.uniform(-.8,2.4),y+random.uniform(-1.3,1.3),WATER_Z-.1,random.uniform(2.1,3.4))
            y+=2.05
        for i in range(34): # floating weed
            x,y=random.uniform(31,46),random.uniform(-28,LEN-2); r=random.uniform(.4,1.7); oq('conc',[(x-r,y-r*.5,WATER_Z+.04),(x+r*.4,y-r,WATER_Z+.04),(x+r,y+r*.6,WATER_Z+.04),(x-r*.5,y+r*1.1,WATER_Z+.04)],(0,0,1),col=shade((.34,.56,.18),random.uniform(.7,1.1)))
