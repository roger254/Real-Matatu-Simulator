import sys; sys.path.insert(0,'/home/user/art/scripts')
from vlib import *
reset(); v=Veh('matatu')
W=.86
prof=[(2.36,.30,.05),(2.40,.62,.08),(2.36,.98,.10),(2.02,1.17,.10),(1.22,1.90,.16),(.6,1.985,.6),(-2.1,1.975,.17),(-2.33,1.15,.3),(-2.34,.30,.05)]
v.hull(prof,W,bevel=.075,seg=4)
for y in (1.47,-1.27): v.arch(y,.385,.33)
# glass
v.sides(fillet([(1.80,1.17,.05),(.86,1.17,.04),(.86,1.76,.05),(1.33,1.76,.10)],4))
for a,b in ((.78,-.20),(-.27,-1.20),(-1.27,-2.12)): v.sides(rect(b,1.17,a,1.76,.06),cell='@S')
C=V((0,0,1.1))
fr,L=slope((2.02,1.17),(1.22,1.90)); fr=outward(fr,C); v.window(fillet([(-.74,.05,.07),(.74,.05,.07),(.67,L-.07,.09),(-.67,L-.07,.09)],4),fr)
fr2,L2=slope((-2.33,1.15),(-2.1,1.975)); fr2=outward(fr2,C); v.window(rect(-.66,.09,.66,L2-.16,.07),fr2,cell='@W')
# wipers
o,A,B,N=fr
for x in (-.55,.12): v.tube([o+A*x+B*.05+N*.012,o+A*(x+.12)+B*.10+N*.03,o+A*(x+.52)+B*.17+N*.018],.008,'black',5)
F=(V((0,2.40,0)),V((1,0,0)),V((0,0,1)),V((0,1,0))); R=(V((0,-2.335,0)),V((1,0,0)),V((0,0,1)),V((0,-1,0)))
# face: grille, lamps, bumper
v.plate(fillet([(-.42,.79,.03),(.42,.79,.03),(.46,.95,.03),(-.46,.95,.03)],3),F,-.05,-.012,'grille')
for z in (.82,.865,.91): v.plate(rect(-.43,z,.43,z+.014),F,-.03,.0,'chrome')
v.plate(rect(-.055,.835,.055,.915,.03),F,-.02,.008,'chrome')
for s in (-1,1):
    X=lambda pts:[(s*a,b,*r) for a,b,*r in pts][::s]
    v.plate(fillet(X([(.46,.78,.03),(.80,.79,.04),(.82,.99,.05),(.50,.96,.03)]),3),F,-.09,-.012,'black')
    v.plate(fillet(X([(.485,.80,.03),(.70,.80,.03),(.715,.955,.03),(.51,.945,.03)]),3),F,-.03,.0,'lamp')
    v.plate(fillet(X([(.71,.80,.02),(.79,.80,.03),(.805,.965,.03),(.725,.955,.02)]),3),F,-.05,-.001,'amber')
    v.plate([(s*.62+math.cos(a)*.05,.47+math.sin(a)*.05) for a in [k*math.tau/12 for k in range(12)]],F,-.02,.052,'lamp')
    # rear lamps: black housing, chrome lip, three lenses with moulded ribs
    x0,x1=sorted((s*.705,s*.825)); xm=(x0+x1)/2
    v.plate(rect(x0-.014,.625,x1+.014,1.145,.03),R,-.05,.012,'black',.006); v.plate(rect(x0-.006,.633,x1+.006,1.137,.026),R,-.03,.018,'chrome',.003)
    for z0,z1,c in ((.90,1.13,'tail'),(.775,.893,'amber'),(.70,.768,'lamp'),(.64,.693,'tail')):
        v.plate(rect(x0,z0,x1,z1,.014),R,-.03,.032,c,.006)
        for q in range(1,int((z1-z0)/.03)): v.plate(rect(x0+.008,z0+q*.03-.004,x1-.008,z0+q*.03+.004),R,.03,.036,c)
    v.plate(rect(s*.60-.05,.435,s*.60+.05,.475,.008),R,.05,.066,'tail')
    # mirrors, handles, trims, mud flaps
    v.tube([(s*.86,1.72,1.14),(s*.97,1.76,1.18),(s*1.0,1.76,1.24)],.014,'black'); v.cube((s*1.01,1.76,1.33),(.17,.075,.25),'black',.025); v.cube((s*1.01,1.722,1.33),(.14,.006,.21),'chrome',0)
    v.cube((s*.872,.96,1.03),(.03,.15,.032),'chrome',.008); v.cube((s*.872,-.12,1.03),(.03,.15,.032),'chrome',.008)
    v.cube((s*.862,-.42,1.135),(.016,3.4,.02),'black',.004)
    v.cube((s*.855,.1,.33),(.05,1.9,.075),'black',.012)
    v.cube((s*.74,1.00,.24),(.2,.012,.2),'rubber',0); v.cube((s*.74,-1.74,.24),(.2,.012,.22),'rubber',0)
    # roof rack rails
    v.tube([(s*.60,.55,1.99),(s*.60,.50,2.09),(s*.60,-1.95,2.08),(s*.60,-2.0,1.98)],.016,'chrome')
v.plate(rect(-.84,.34,.84,.60,.05),F,-.06,.045,'@F',.012)
v.plate(rect(-.40,.385,.40,.50,.02),F,.03,.049,'grille')
v.plate(rect(-.26,.535,.26,.645,.01),F,.02,.062,'@P')
v.plate(rect(-.86,.33,.86,.57,.05),R,-.05,.10,'black',.022); v.plate(rect(-.80,.555,.80,.585,.01),R,.0,.13,'chrome',.006); v.plate(rect(-.50,.38,.50,.40),R,.09,.108,'dark')
v.plate(rect(-.29,.665,.29,.805,.012),R,-.02,.012,'black',.004); v.plate(rect(-.26,.68,.26,.79,.008),R,.0,.017,'@P'); v.plate(rect(-.30,.815,.30,.855,.012),R,-.02,.045,'black',.01)
v.cube((0,-2.385,.905),(.30,.03,.03),'chrome',.008)
# wiper, high brake lamp, roof spoiler, exhaust, tow eye
o2,A2,B2,N2=fr2; v.tube([o2+A2*.02+B2*.06+N2*.02,o2+A2*.10+B2*.10+N2*.035,o2+A2*.46+B2*.30+N2*.018],.009,'black',5); v.cube(tuple(o2+A2*.02+B2*.05+N2*.012),(.07,.03,.05),'black',.01)
v.plate([(-.78,1.93),(.78,1.93),(.72,2.0),(-.72,2.0)],(V((0,-2.02,0)),V((1,0,0)),V((0,0,1)),V((0,-1,0))),-.12,.20,'paint',.02); v.plate(rect(-.16,1.945,.16,1.975,.008),(V((0,-2.02,0)),V((1,0,0)),V((0,0,1)),V((0,-1,0))),.1,.207,'tail')
v.tube([(-.52,-1.9,.27),(-.52,-2.42,.25)],.032,'chrome',9); v.cube((.42,-2.40,.33),(.06,.10,.05),'dark',.01)
for y in (.35,-.25,-.85,-1.45,-1.9): v.tube([(-.6,y,2.085),(.6,y,2.085)],.013,'chrome')
# roof light bar
v.cube((0,1.06,1.985),(1.05,.09,.06),'black',.015)
for i,c in enumerate(['blue','pink','yellow','white','yellow','pink','blue']): v.cube((-.42+i*.14,1.105,1.99),(.10,.02,.04),c,.004)
v.tube([(-.68,1.25,1.88),(-.70,1.0,2.35)],.005,'black',4)
v.plate(rect(-.80,-2.2,.80,2.25),(V((0,0,.30)),V((1,0,0)),V((0,1,0)),V((0,0,-1))),-.02,0,'dark')
def atlas(ax,c):
    # 2048x1024 sheet: left side, right side, then front, back and roof
    if ax=='L': u,w=(2.5-c.y)/5,c.z/2.5; return (u*.5,.5+w*.5)      # seen from the left, the front is on the left
    if ax=='R': u,w=(c.y+2.5)/5,c.z/2.5; return (.5+u*.5,.5+w*.5)
    if ax=='F': return ((-c.x+1)/2*.25,c.z/2.2*.5)
    if ax=='B': return (.25+(c.x+1)/2*.25,c.z/2.2*.5)
    if ax=='W': return (1540/2048+(c.x+.67)/1.34*500/2048,(1024-836)/1024+(c.z-1.23)/.62*232/1024)
    if ax=='S':
        k=0 if c.y>-.22 else 1; y0=-.20 if c.y>-.22 else -1.20 if c.y>-1.22 else -2.12; return ((1541+254*k)/2048+max(0,min(1,(c.y-y0)/.98))*244/2048,(1024-913)/1024+(c.z-1.17)/.59*72/1024)
    if ax=='P': 
        z=(c.z-.535)/.11 if c.y>0 else (c.z-.68)/.11; x=(c.x/.52)*(-1 if c.y>0 else 1)+.5
        return (.76+x*.2,.02+z*.08)
    return (.5+(c.x+1)/2*.25,(c.y+2.5)/5*.5)
def bend(c):
    z=c.z; t=smooth(1.0,2.0,z); lean=(z-1.0)/1.0
    k=1-.125*max(0,lean)**1.25-.03*smooth(.7,.25,z)
    x=c.x*k; ax=abs(c.x)/W
    front=smooth(.9,2.3,c.y); back=smooth(-1.4,-2.3,c.y)
    y=c.y-front*.17*ax**2.4+back*.07*ax**2.4
    x*=1-.075*smooth(1.5,2.5,c.y)*smooth(.2,1,ax)-.03*back
    if z>1.8: z+=.03*(1-ax*ax)
    return V((x,y,z))
o=v.finish(bend,atlas); w=wheel('wheel',.325,.21)
print('TRIS',sum(len(p.vertices)-2 for p in o.data.polygons),sum(len(p.vertices)-2 for p in w.data.polygons))
export('/home/user/art/out/matatu.glb',[o]); export('/home/user/art/out/wheel.glb',[w])
