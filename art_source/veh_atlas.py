"""Draws the shared picture for lamps, grilles, wheels and number plates: blender -b -P veh_atlas.py"""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
from paint2d import *
N=128; T=os.path.join(H,'..','assets','tex','')
CELLS=['glass','black','chrome','lamp','tail','amber','rubber','rim','dark','white','yellow','grille','platew','platey','steel','round']
bpy.ops.wm.read_factory_settings(use_empty=True); S=N*2
def cell(n):
    c=Canvas(S,S); r=Canvas(S,S,(1,.4,0)); q=c.X/S; w=c.Y/S; nz=noise(S,S,9,3)
    def flat(col,ro,me): c.a[:]=col; r.a[:]=(1,ro,me)
    if n=='glass': flat((.05,.065,.07),.05,.0); c.a*=(.75+.6*w)[...,None]
    elif n=='black': flat((.055,.055,.058),.6,0)
    elif n=='chrome': flat((.80,.81,.82),.14,1)
    elif n=='dark': flat((.02,.02,.022),.95,0)
    elif n=='white': flat((.86,.86,.84),.4,0)
    elif n=='yellow': flat((.9,.66,.05),.4,0)
    elif n=='rubber': flat((.075,.074,.073),.9,0); c.a*=(.85+.3*nz)[...,None]
    elif n in('lamp','round'):
        flat((.62,.64,.66),.08,.35); d=np.hypot((q-.5)*(1 if n=='round' else 1.9),(w-.5)*(1 if n=='round' else 1.15))
        for x in range(0,S,S//14): c.mix(c.line([(x,0),(x,S)],S*.012,2),(.42,.44,.46),.55)
        c.mix(np.clip((.40-d)*9,0,1),(.90,.92,.94),.75); c.mix(np.clip((.17-d)*14,0,1),(.30,.32,.34),.8); c.mix(np.clip((.10-d)*20,0,1),(1,1,.96)); e=np.maximum(np.abs(q-.5),np.abs(w-.5)) if n=='lamp' else d*.98; c.mix(np.clip((e-.455)*40,0,1),(.05,.05,.055))
    elif n=='tail':
        flat((.42,.018,.015),.12,0); 
        for x in range(0,S,S//16): c.mix(c.line([(x,0),(x,S)],1.6,1),(.62,.05,.04),.6)
        for y in range(0,S,S//16): c.mix(c.line([(0,y),(S,y)],1.6,1),(.24,.01,.01),.6)
        c.mix(c.rrect(0,S*.36,S,S*.52),(.78,.78,.78),.9); c.mix(c.rrect(0,0,S,S*.34),(.75,.30,.03),.9); e=np.maximum(np.abs(q-.5),np.abs(w-.5)); c.mix(np.clip((e-.465)*40,0,1),(.05,.01,.01))
        for y in(.35,.53): c.mix(c.line([(0,S*y),(S,S*y)],3),(.08,.01,.01))
    elif n=='amber': flat((.80,.32,.03),.15,0)
    elif n=='grille':
        flat((.02,.02,.022),.8,0)
        for y in np.linspace(.08,.92,7): m=c.rrect(0,S*(y-.035),S,S*(y+.035),2,1.2); c.mix(m,(.16,.165,.17)); c.mix(c.rrect(0,S*(y+.012),S,S*(y+.035),1,1.2),(.36,.37,.38)); r.mix(m,(1,.35,.3))
    elif n in('platew','platey'):
        flat((.88,.88,.86) if n=='platew' else (.93,.70,.10),.45,0); c.mix(c.rrect(8,10,S-8,S-10,10)-c.rrect(14,18,S-14,S-18,8),(.05,.05,.05)); c.mix(c.text('KDK 418Q',S/2,S/2,S*.50,S*.84),(.03,.03,.035))
    else:                                           # wheels seen from outside: rim = alloy, steel = pressed steel with a hub cap
        d=np.hypot(q-.5,w-.5)*2; a=np.arctan2(w-.5,q-.5); al=n=='rim'; flat((.03,.03,.032),.9,0)
        if al:
            k=5; f=np.abs((a/(2*np.pi)*k+.25)%1-.5)*2; sp=np.clip((.52-d*.20-f)*16*d+.0,0,1)*(d<.93); c.mix(sp,(.62,.63,.65)); c.mix(sp*np.clip((f-.24)*8,0,1),(.38,.39,.41),.7); r.mix(sp,(1,.32,.75))
        else:
            m=(d<.9)*1.0; c.mix(m,(.40,.41,.42)); r.mix(m,(1,.42,.6)); c.a*=(1-.28*np.clip((d-.45)*3,0,1)*np.clip((.86-d)*8,0,1))[...,None]
            for i in range(10): t=i*np.pi/5; c.mix(np.clip((.062-np.hypot((q-.5)*2-np.cos(t)*.68,(w-.5)*2-np.sin(t)*.68))*26,0,1),(.02,.02,.02))
        m=np.clip((d-.86)*30,0,1)*np.clip((1.0-d)*30,0,1); c.mix(m,(.60,.61,.63) if al else (.44,.45,.46)); r.mix(m,(1,.3,.75))
        for i in range(5): t=i*np.pi*.4+.3; c.mix(np.clip((.035-np.hypot((q-.5)*2-np.cos(t)*.26,(w-.5)*2-np.sin(t)*.26))*40,0,1),(.05,.05,.05))
        m=np.clip((.17-d)*30,0,1); c.mix(m,(.30,.31,.33) if al else (.52,.53,.55)); r.mix(m,(1,.3,.7)); c.mix(np.clip((d-.72)*1.6,0,.35),(.34,.27,.2))
    return [x.a.reshape(N,2,N,2,3).mean((1,3)) for x in(c,r)]
A=Canvas(N*4,N*4); R=Canvas(N*4,N*4)
for i,n in enumerate(CELLS):
    x,y=i%4*N,(3-i//4)*N; A.a[y:y+N,x:x+N],R.a[y:y+N,x:x+N]=cell(n)
A.save(T+'veh_trim.png'); R.save(T+'veh_trim_orm.png'); print('ATLAS OK')
