import sys; sys.path.insert(0,'/home/user/art/scripts')
from vlib import *
reset(); v=Veh('boda'); v.w=.2; bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=14,v_segments=10,radius=1)
for q in bm.verts: q.co=V((q.co.x*.135,q.co.y*.24+.16,q.co.z*.125+.80))
v.body=obj('body',bm); v.box=(-1,1,0,1.2)
v.cube((0,-.33,.80),(.25,.78,.09),'black',.035); v.cube((0,-.80,.76),(.20,.18,.05),'chrome',.01); v.cube((0,.02,.44),(.22,.34,.30),'chrome',.05); v.cube((0,.02,.62),(.18,.22,.12),'dark',.03)
v.tube([(0,.62,1.0),(0,.30,.70),(0,.22,.32),(0,-.15,.28),(0,-.42,.62),(0,.25,.72)],.022,'black')
for s in(-1,1):
    v.tube([(s*.075,.56,1.02),(s*.08,.74,.31)],.022,'chrome'); v.tube([(s*.10,-.10,.36),(s*.10,-.64,.31)],.02,'black'); v.tube([(s*.12,-.42,.72),(s*.12,-.62,.33)],.022,'chrome'); v.tube([(s*.03,.52,1.03),(s*.22,.48,1.09),(s*.37,.36,1.07)],.014,'black'); v.tube([(s*.28,.44,1.09),(s*.31,.46,1.24)],.006,'black'); v.cube((s*.33,.46,1.27),(.11,.02,.075),'black',.01); v.cube((s*.13,-.02,.33),(.12,.05,.03),'rubber',0); v.cube((s*.13,-.88,.74),(.035,.05,.04),'amber',.008)
v.tube([(.13,.12,.34),(.15,-.1,.27),(.16,-.85,.33)],.036,'chrome',8); v.plate([(math.cos(a)*.085,.97+math.sin(a)*.085) for a in [k*math.tau/14 for k in range(14)]],(V((0,.62,0)),V((1,0,0)),V((0,0,1)),V((0,1,0))),0,.06,'lamp')
v.cube((0,-.93,.74),(.12,.04,.08),'tail',.01); v.cube((0,-.95,.60),(.2,.015,.14),'plate',0); v.cube((0,.76,.63),(.10,.42,.02),'black',.008); v.cube((0,-.74,.655),(.13,.42,.02),'black',.008)
o=v.finish(lambda c:c,lambda ax,c:(.62,.25),step=9)
obs=[o]
for y in(.76,-.62):
    w=wheel('w',.31,.10); w.data.transform(Matrix.Translation((0,y,.31))); obs.append(w)
src=open('/home/user/art/scripts/cars.py').read(); bpy.ops.object.select_all(action='DESELECT'); [q.select_set(True) for q in obs]; bpy.context.view_layer.objects.active=o; bpy.ops.object.join()
names=[m.name.split('.')[0] if m else 'trim' for m in o.data.materials]; idx=[0 if names[p.material_index]=='paint' else 1 for p in o.data.polygons]
ma,mb=[next(m for m in bpy.data.materials if m.name.startswith(n)) for n in('paint','trim')]; o.data.materials.clear(); o.data.materials.append(ma); o.data.materials.append(mb)
for p,i in zip(o.data.polygons,idx): p.material_index=i
print('boda',sum(len(p.vertices)-2 for p in o.data.polygons)); export('/home/user/art/out/boda.glb',[o])
