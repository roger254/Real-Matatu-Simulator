import sys; sys.path.insert(0,'/home/user/art/scripts')
import bpy,math
from mathutils import Vector as V
def tex(nt,p,nc=False):
    n=nt.nodes.new('ShaderNodeTexImage'); n.image=bpy.data.images.load(p); 
    if nc: n.image.colorspace_settings.name='Non-Color'
    return n
def go(items,out,livery,cams,res=(900,560),smp=24):
    O='/home/user/art/out/'; bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
    for f,loc in items:
        bpy.ops.import_scene.gltf(filepath=O+f)
        for o in bpy.context.selected_objects:
            o.location=V(loc[:3]); 
            if len(loc)>3: o.rotation_euler=(o.rotation_euler[0],o.rotation_euler[1],loc[3]); o.rotation_mode='XYZ'
    for m in bpy.data.materials:
        m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); b=nt.nodes.new('ShaderNodeBsdfPrincipled'); u=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(b.outputs[0],u.inputs[0])
        if m.name.startswith('paint'):
            t=tex(nt,O+livery); nt.links.new(t.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.3; b.inputs['Coat Weight'].default_value=1
        else:
            t=tex(nt,O+'trim_col.png'); t.interpolation='Closest'; nt.links.new(t.outputs[0],b.inputs['Base Color']); r=tex(nt,O+'trim_orm.png',1); r.interpolation='Closest'; s=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(r.outputs[0],s.inputs[0]); nt.links.new(s.outputs[1],b.inputs['Roughness']); nt.links.new(s.outputs[2],b.inputs['Metallic'])
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; e=w.node_tree.nodes.new('ShaderNodeTexEnvironment'); e.image=bpy.data.images.load('/home/user/art/ph/kloofendal_48d_partly_cloudy_puresky/1k.hdr'); w.node_tree.links.new(e.outputs[0],w.node_tree.nodes['Background'].inputs[0])
    bpy.ops.mesh.primitive_plane_add(size=80); g=bpy.context.object; gm=bpy.data.materials.new('g'); gm.use_nodes=True; gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.12,.12,.12,1); g.data.materials.append(gm)
    c=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(c); sc.camera=c; c.data.lens=45
    sc.render.engine='CYCLES'; sc.cycles.samples=smp; sc.cycles.use_denoising=True; sc.render.resolution_x,sc.render.resolution_y=res; sc.view_settings.view_transform='AgX'; sc.render.image_settings.file_format='JPEG'
    for i,(p,t) in enumerate(cams):
        c.location=p; c.rotation_euler=(V(t)-V(p)).to_track_quat('-Z','Y').to_euler(); sc.render.filepath=f'{out}{i}.jpg'; bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    W=[('wheel.glb',(s*.735,y,.325,0 if s>0 else math.pi)) for s in(-1,1) for y in(1.47,-1.27)]
    go([('matatu.glb',(0,0,0))]+W,'/tmp/mat','livery_player.jpg',[((-4.2,5.2,1.7),(0,0,.95)),((3.6,-5.6,2.4),(0,0,.95))])
