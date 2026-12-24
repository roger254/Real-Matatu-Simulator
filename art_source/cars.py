import sys; sys.path.insert(0,'/home/user/art/scripts')
from vlib import *
def gatlas(span):
    def atlas(ax,c):
        s=span
        if ax=='L': return ((s/2-c.y)/s*.5,.5+c.z/(s/2)*.5)
        if ax=='R': return (.5+(c.y+s/2)/s*.5,.5+c.z/(s/2)*.5)
        if ax=='P': return (.76+((c.x/.52)*(-1 if c.y>0 else 1)+.5)*.2,.02+(.5)*.08)
        if ax=='F': return ((-c.x+1.3)/2.6*.25,c.z/3.2*.5)
        if ax=='B': return (.25+(c.x+1.3)/2.6*.25,c.z/3.2*.5)
        return (.5+(c.x+1.3)/2.6*.25,(c.y+s/2)/s*.5)
    return atlas
def lamps(v,yF,yR,zf,zr,w,size=(.34,.14),rs=(.26,.16)):
    F=(V((0,yF,0)),V((1,0,0)),V((0,0,1)),V((0,1,0))); R=(V((0,yR,0)),V((1,0,0)),V((0,0,1)),V((0,-1,0)))
    for s in(-1,1):
        a,b=sorted((s*(w-.05),s*(w-.05-size[0]))); v.plate(rect(a,zf,b,zf+size[1],.04),F,-.12,.03,'lamp')
        a,b=sorted((s*(w-.04),s*(w-.04-rs[0]))); v.plate(rect(a,zr,b,zr+rs[1],.03),R,-.12,.035,'tail')
    return F,R
def boxy(name,prof,w,glass,front,rear,wy,wr,yF,yR,zf,zr,belt,tumble,span=5,rot=.2,plan=.14,extra=None,step=.24,mirz=None):
    v=Veh(name); v.hull(prof,w,bevel=.06,seg=2); C=v.mid
    for y in wy: v.arch(y,wr+.05,wr,.26)
    for g in glass: v.sides(g,rubber=.02)
    for a,b,hw,cell in ((*front,'glass'),(*rear,'glass')):
        fr,L=slope(a,b); fr=outward(fr,C); v.window(fillet([(-hw,.05,.05),(hw,.05,.05),(hw-.09,L-.06,.07),(-hw+.09,L-.06,.07)],3),fr)
    F,R=lamps(v,yF,yR,zf,zr,w)
    v.plate(rect(-w*.5,zf-.02,w*.5,zf+.11,.03),F,-.1,.022,'grille'); v.plate(rect(-w*.62,.24,w*.62,.36,.03),F,-.06,.03,'black'); v.plate(rect(-w*.7,.24,w*.7,.36,.03),R,-.06,.03,'black')
    v.plate(rect(-.26,.42,.26,.53,.01),F,-.05,.05,'white'); v.plate(rect(-.26,zr-.02,.26,zr+.09,.01),R,-.05,.045,'plate')
    z=mirz or belt+.06
    for s in(-1,1): v.cube((s*(w+.06),glass[0][0][0]-.12 if False else front[0][0]-.42,z),(.17,.09,.13),'black',.03)
    v.plate(rect(-w*.92,yR+.2,w*.92,yF-.2),(V((0,0,min(p[1] for p in prof)+.01)),V((1,0,0)),V((0,1,0)),V((0,0,-1))),-.02,0,'dark')
    if extra: extra(v,F,R)
    ztop=max(p[1] for p in prof)
    def bend(c):
        lean=max(0,(c.z-belt)/(ztop-belt)); k=1-tumble*lean**1.1-.03*smooth(.6,.2,c.z); ax=min(1.1,abs(c.x)/w); f=smooth(yF-1.3,yF,c.y); b=smooth(yR+1.1,yR,c.y)
        x=c.x*k*(1-.07*f*smooth(.2,1,ax)-.05*b); return V((x,c.y-f*plan*ax**2.5+b*.10*ax**2.5,c.z+(.02*(1-ax*ax) if c.z>belt else 0)))
    o=v.finish(bend,gatlas(span),step=step); print(name,'TRIS',sum(len(p.vertices)-2 for p in o.data.polygons)); return o
def attach(o,wx,wy,r,w,holes=0):
    obs=[o]
    for s in(-1,1):
        for y in wy:
            q=wheel('w',r,w,holes); q.data.transform(Matrix.Translation((s*wx,y,r))@(Matrix.Rotation(math.pi,4,'Z') if s<0 else Matrix.Identity(4))); obs.append(q)
    bpy.ops.object.select_all(action='DESELECT'); [q.select_set(True) for q in obs]; bpy.context.view_layer.objects.active=o; bpy.ops.object.join()
    names=[m.name.split('.')[0] if m else 'trim' for m in o.data.materials]; idx=[0 if names[p.material_index]=='paint' else 1 for p in o.data.polygons]
    ma,mb=[next(m for m in bpy.data.materials if m.name.startswith(n)) for n in('paint','trim')]; o.data.materials.clear(); o.data.materials.append(ma); o.data.materials.append(mb)
    for p,i in zip(o.data.polygons,idx): p.material_index=i
    print('  total',sum(len(p.vertices)-2 for p in o.data.polygons)); return o
O='/home/user/art/out/'
# saloon car
reset()
p=[(2.18,.24,.05),(2.24,.52,.10),(2.14,.74,.10),(1.05,.93,.12),(.28,1.40,.22),(-.55,1.44,.4),(-1.45,1.02,.2),(-2.12,.97,.08),(-2.2,.62,.08),(-2.16,.26,.05)]
g=[fillet([(.80,.95,.04),(-.22,.95,.03),(-.22,1.35,.04),(.24,1.33,.08)],3),fillet([(-.29,.95,.03),(-1.22,.98,.05),(-.72,1.31,.08),(-.29,1.35,.03)],3)]
o=boxy('car',p,.86,g,((1.05,.93),(.28,1.40),.72),((-1.45,1.02),(-.55,1.44),.66),(1.36,-1.32),.31,2.20,-2.16,.58,.68,.93,.24)
attach(o,.75,(1.36,-1.32),.31,.19); export(O+'car.glb',[o])
# SUV
reset()
p=[(2.2,.36,.05),(2.26,.66,.08),(2.20,.98,.10),(1.12,1.12,.10),(.52,1.70,.18),(-.6,1.77,.5),(-2.02,1.70,.15),(-2.24,1.05,.12),(-2.22,.36,.05)]
g=[fillet([(.92,1.13,.04),(.0,1.13,.03),(.0,1.62,.04),(.52,1.60,.07)],3),rect(-.98,1.13,-.07,1.62,.04),rect(-1.88,1.13,-1.05,1.60,.07)]
def rails(v,F,R):
    for s in(-1,1): v.tube([(s*.66,.3,1.76),(s*.66,.2,1.83),(s*.66,-1.7,1.80),(s*.66,-1.8,1.72)],.016,'chrome')
o=boxy('suv',p,.91,g,((1.12,1.12),(.52,1.70),.76),((-2.24,1.05),(-2.02,1.70),.68),(1.40,-1.35),.37,2.22,-2.22,.76,.80,1.12,.17,extra=rails)
attach(o,.79,(1.40,-1.35),.37,.23); export(O+'suv.glb',[o])
# city bus
reset()
p=[(5.0,.34,.05),(5.05,1.15,.1),(4.93,2.75,.18),(4.6,2.95,.2),(-4.7,2.95,.18),(-4.95,2.6,.1),(-5.0,.34,.05)]
g=[rect(-4.7+i*1.42,1.42,-3.36+i*1.42,2.45,.06) for i in range(6)]+[rect(3.95,.95,4.62,2.5,.06)]
def busx(v,F,R):
    v.plate(rect(-.9,2.56,.9,2.82,.03),(V((0,4.95,0)),V((1,0,0)),V((0,0,1)),V((0,1,0))),-.2,.03,'black')
o=boxy('bus',p,1.22,g,((5.05,1.15),(4.93,2.75),1.12),((-5.0,1.45),(-4.95,2.6),.95),(3.05,-2.55),.48,5.03,-5.0,.68,.85,1.4,.05,span=10.4,plan=.12,extra=busx,step=.6,mirz=2.0)
attach(o,1.05,(3.05,-2.55),.48,.28,8); export(O+'bus.glb',[o])
# box lorry: cab, then a load body joined on
reset()
p=[(3.7,.45,.05),(3.75,1.2,.1),(3.55,2.25,.15),(3.2,2.42,.15),(1.95,2.42,.12),(1.9,.55,.05)]
g=[fillet([(3.45,1.35,.05),(2.35,1.35,.05),(2.35,2.1,.06),(3.28,2.1,.08)],3)]
def load(v,F,R):
    v.cube((0,-.95,1.95),(2.35,5.4,2.35),'white',.03)
    for i in range(12):
        for s in(-1,1): v.cube((s*1.18,-3.45+i*.455,1.95),(.03,.05,2.3),'white',0)
    for x in(-.55,.55): v.tube([(x,-3.67,.85),(x,-3.67,3.05)],.02,'chrome',5)
    v.cube((0,-3.66,1.95),(.02,.03,2.25),'black',0); v.cube((0,-.9,.68),(.9,5.3,.18),'dark',0); v.cube((0,-3.6,.55),(2.2,.1,.14),'black',.01)
    for s in(-1,1): v.cube((s*.95,-3.66,.62),(.30,.05,.13),'tail',.01); v.cube((s*1.1,-.3,.62),(.05,1.9,.35),'black',.01)
o=boxy('lorry',p,1.1,g,((3.75,1.25),(3.55,2.25),1.0),((1.92,1.4),(1.94,2.2),.7),(2.95,),.46,3.72,1.9,.72,.9,1.35,.06,span=7.6,extra=load,step=.4,mirz=1.75)
q=attach(o,.93,(2.95,-2.3),.46,.28,8); export(O+'lorry.glb',[q])
