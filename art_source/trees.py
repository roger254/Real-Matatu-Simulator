import bpy,sys,math
from mathutils import Vector as V
n,ang=sys.argv[-2],float(sys.argv[-1]); P=f'/home/user/art/ph/{n}/{n}.gltf'
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
bpy.ops.import_scene.gltf(filepath=P); obs=[o for o in sc.objects if o.type=='MESH']
if n=='shrub_02':
    for o in obs[1:]: bpy.data.objects.remove(o)
    obs=obs[:1]
bpy.context.view_layer.update()
pts=[o.matrix_world@V(c) for o in obs for c in o.bound_box]; lo=V([min(p[i] for p in pts) for i in range(3)]); hi=V([max(p[i] for p in pts) for i in range(3)])
c=(lo+hi)/2; r=max(hi.x-lo.x,hi.y-lo.y,hi.z-lo.z)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.9
for rot,e in(((.5,.3,ang),2.2),((.9,-.5,ang+2.5),.7)):
    l=bpy.data.lights.new('s','SUN'); l.energy=e; l.angle=.2; o=bpy.data.objects.new('s',l); o.rotation_euler=rot; sc.collection.objects.link(o)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=r*1.02; cam.clip_end=500; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
d=V((math.sin(ang),-math.cos(ang),0)); co.location=V((c.x,c.y,lo.z+r*.505))+d*r*2; co.rotation_euler=(math.pi/2,0,ang)
sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.use_denoising=True; sc.cycles.transparent_max_bounces=24; sc.cycles.max_bounces=4; sc.render.film_transparent=True; sc.view_settings.view_transform='Standard'
sc.render.resolution_x=sc.render.resolution_y=1024; sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'; sc.render.filepath=f'/home/user/art/out/raw_{n}.png'; bpy.ops.render.render(write_still=True); print('SIZE',n,round(r,2),hi-lo)
