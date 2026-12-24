import bpy,sys,math,random
from mathutils import Vector as V
kind=sys.argv[-1]; random.seed(hash(kind)%1000 if False else sum(map(ord,kind)))
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; PH='/home/user/art/ph/'; GL=[]
def mat(name,col=None,tex=None,tint=(1,1,1),scale=.4,glass=False,emit=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.85; b.inputs['Specular IOR Level'].default_value=.1
    if tex:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{PH}{tex}/col.jpg'); t.projection='BOX'; t.projection_blend=.1; g=nt.nodes.new('ShaderNodeNewGeometry'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(scale,)*3
        nt.links.new(g.outputs['Position'],mp.inputs[0]); nt.links.new(mp.outputs[0],t.inputs[0]); mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; mx.inputs[7].default_value=(*tint,1); nt.links.new(t.outputs[0],mx.inputs[6]); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
    else: b.inputs['Base Color'].default_value=(*col,1)
    if glass: GL.append(m)
    return m
bpy.ops.mesh.primitive_cube_add(size=1); CUBE=bpy.context.object.data; bpy.data.objects.remove(bpy.context.object)
def box(x0,z0,x1,z1,y0,y1,m):
    """y grows toward the viewer"""
    me=CUBE.copy(); me.materials.clear(); me.materials.append(m); o=bpy.data.objects.new('b',me); o.location=((x0+x1)/2,-(y0+y1)/2,(z0+z1)/2); o.scale=(abs(x1-x0),abs(y1-y0),abs(z1-z0)); sc.collection.objects.link(o); return o
def wall(x0,z0,x1,z1,holes,m,t=.25):
    """wall with rectangular openings"""
    zs=sorted({z0,z1,*[h[1] for h in holes],*[h[3] for h in holes]})
    for a,b in zip(zs,zs[1:]):
        x=x0
        for h in sorted(h for h in holes if h[1]<=a+1e-6 and h[3]>=b-1e-6): 
            if h[0]>x: box(x,a,h[0],b,-t,0,m)
            x=h[2]
        if x<x1: box(x,a,x1,b,-t,0,m)
glass=[mat(f'g{i}',c,glass=True) for i,c in enumerate([(.02,.03,.035),(.03,.045,.05),(.05,.06,.06),(.015,.02,.025)])]
blue=[mat(f'bl{i}',c,glass=True) for i,c in enumerate([(.03,.09,.13),(.04,.11,.15),(.025,.07,.10),(.05,.12,.16)])]
curt=[mat(f'cu{i}',c) for i,c in enumerate([(.35,.30,.22),(.28,.10,.09),(.12,.20,.26),(.42,.42,.40)])]
frame=mat('f',(.55,.55,.53)); dark=mat('d',(.04,.04,.045)); steel=mat('s',(.12,.12,.13)); brown=mat('br',(.10,.055,.035))
def window(x0,z0,x1,z1,n=2,bars=False,g=glass,fr=frame,sill=None,curtain=.5):
    box(x0,z0,x1,z1,-.24,-.20,random.choice(g))
    if random.random()<curtain:
        c=random.choice(curt); w=(x1-x0)*random.uniform(.2,.5); box(x0,z0,x0+w,z1,-.20,-.195,c)
        if random.random()<.5: box(x1-w*.7,z0,x1,z1,-.20,-.195,c)
    f=.05
    for a in(x0,x1-f): box(a,z0,a+f,z1,-.2,-.13,fr)
    for a in(z0,z1-f): box(x0,a,x1,a+f,-.2,-.13,fr)
    for i in range(1,n): a=x0+(x1-x0)*i/n; box(a-f/2,z0,a+f/2,z1,-.2,-.14,fr)
    box(x0,z1-(z1-z0)*.28,x1,z1-(z1-z0)*.28+.035,-.2,-.14,fr)
    if bars:
        k=x0+.12
        while k<x1: box(k,z0,k+.018,z1,-.09,-.07,steel); k+=.13
        for a in(.33,.66): box(x0,z0+(z1-z0)*a,x1,z0+(z1-z0)*a+.02,-.09,-.07,steel)
    if sill: box(x0-.1,z0-.09,x1+.1,z0,-.05,.10,sill)
def ac(x,z): 
    box(x,z,x+.8,z+.55,0,.32,frame); box(x+.08,z+.07,x+.55,z+.48,.32,.325,dark); box(x+.1,z-.06,x+.14,z,0,.3,steel)
W,H=12.8,12.4; F=3.1; res=(1024,992)
if kind=='apartment':
    wm=mat('w',tex='painted_plaster_wall',tint=(1.0,.86,.62)); con=mat('c',tex='brushed_concrete',tint=(1.2,1.2,1.2)); ho=[]
    for f in range(4):
        for b in(0,1):
            x=b*6.4; z=f*F; ho+=[(x+.7,z+1.0,x+2.1,z+2.4),(x+3.5,z+.15,x+4.4,z+2.35),(x+4.4,z+1.0,x+5.6,z+2.35)]
    wall(0,0,W,H,ho,wm)
    for h in ho: 
        if h[3]-h[1]>2: box(h[0],h[1],h[2],h[3],-.24,-.18,brown); box(h[0]+.1,h[1]+1,h[2]-.1,h[3]-.1,-.18,-.17,glass[0])
        else: window(*h,n=2,bars=h[0]%6.4<2,sill=con if h[0]%6.4<2 else None)
    for f in range(4):
        for b in(0,1):
            x=b*6.4+2.9; z=f*F; box(x,z,x+3.2,z+.15,0,1.05,con); k=x+.03
            while k<x+3.2: box(k,z+.15,k+.022,z+1.05,.98,1.0,steel); k+=.12
            box(x,z+1.03,x+3.2,z+1.08,.96,1.03,steel)
            for s in(x,x+3.17): box(s,z+.15,s+.03,z+1.05,0,1,steel)
            if random.random()<.75:
                k=x+.3
                while k<x+2.7: 
                    w=random.uniform(.3,.55); box(k,z+1.05-random.uniform(.5,.8),k+w,z+1.1,1.03,1.05,mat('l',random.choice([(.5,.08,.07),(.08,.16,.4),(.6,.58,.5),(.55,.4,.08),(.1,.3,.2)]))); k+=w+random.uniform(.05,.5)
        box(0,f*F-.05,W,f*F+.05,0,.05,con)
elif kind=='office':
    con=mat('c',tex='concrete_wall_008',tint=(1.25,1.25,1.28)); pan=mat('p',tex='plastered_wall_02',tint=(1.05,1.03,1.0)); ho=[(.0,f*F+.95,W,f*F+2.55) for f in range(4)]; wall(0,0,W,H,ho,pan)
    for f in range(4):
        for i in range(8): x=i*1.6; window(x,f*F+.95,x+1.6,f*F+2.55,1,g=blue,curtain=.25,fr=steel)
        box(0,f*F+2.55,W,f*F+2.7,0,.45,con); 
        for i in range(8):
            if random.random()<.13: ac(i*1.6+.4,f*F+.25)
    for i in range(5): box(i*3.2-.2,0,i*3.2+.2,H,-.05,.32,con)
elif kind=='casement':
    wm=mat('w',tex='painted_plaster_wall',tint=(.98,1.0,1.0)); con=mat('c',tex='brushed_concrete',tint=(1.3,1.3,1.3)); ho=[(b*3.2+.6,f*F+.95,b*3.2+2.6,f*F+2.35) for f in range(4) for b in range(4)]; wall(0,0,W,H,ho,wm)
    for h in ho:
        window(*h,n=3,bars=random.random()<.5,sill=con); box(h[0]-.15,h[3]+.05,h[2]+.15,h[3]+.13,0,.4,con)
        if random.random()<.22: ac(h[2]-.6,h[1]-.75)
    for f in range(4): box(0,f*F-.09,W,f*F+.09,0,.07,con)
    box(6.33,0,6.43,H,0,.1,frame)
elif kind=='curtain':
    ho=[]; box(0,0,W,H,-.3,-.25,dark)
    for f in range(4):
        for i in range(8): x=i*1.6; box(x,f*F+.8,x+1.6,f*F+F,-.2,-.15,random.choice(blue)); box(x,f*F,x+1.6,f*F+.8,-.2,-.13,mat('sp',(.05,.09,.11),glass=True))
        for z in(0,.8): box(0,f*F+z-.03,W,f*F+z+.03,-.2,-.06,steel)
    for i in range(9): box(i*1.6-.035,0,i*1.6+.035,H,-.2,.0,frame)
elif kind=='block':
    wm=mat('w',tex='concrete_block_wall',tint=(2.3,2.2,2.1),scale=.5); con=mat('c',tex='brushed_concrete',tint=(1.3,1.25,1.2)); ho=[(b*3.2+.8,f*F+1.0,b*3.2+2.4,f*F+2.3) for f in range(4) for b in range(4)]; wall(0,0,W,H,ho,wm)
    for h in ho:
        if random.random()<.8: window(*h,n=2,sill=con,fr=brown)
        else: box(*h[:2],h[2],h[3],-.9,-.85,dark)
    for f in range(5): box(0,f*F-.2,W,f*F+.05,-.02,.05,con)
    for i in range(5): box(i*3.2-.15,0,i*3.2+.15,H,-.02,.05,con)
else: # shops: four rows of ground floors, each 12.8 x 3.2 m
    H=12.8; res=(1024,1024); wm=mat('w',tex='painted_plaster_wall',tint=(.95,.9,.8)); con=mat('c',tex='brushed_concrete',tint=(1.1,1.1,1.1))
    font=None
    names=[['SAFI SUPERMARKET','M-POINT','DUKA LA DAWA'],['MAMA NJERI HOTEL','KINYOZI','HARDWARE'],['BUTCHERY','SIMU & ACCESSORIES','CYBER CAFE'],['FASHION CORNER','CHEMIST','WINES & SPIRITS'][:2]+['BOOKSHOP']]
    cols=[(.45,.02,.02),(.02,.22,.08),(.02,.08,.32),(.5,.3,.02),(.03,.25,.3),(.28,.03,.2)]; wh=mat('wh',(.8,.8,.78)); good=[(.5,.1,.05),(.6,.45,.08),(.1,.35,.12),(.1,.2,.5),(.6,.6,.55),(.4,.15,.35)]
    for r in range(4):
        z=r*3.2; ho=[]
        for i in range(3): x=i*4.266; ho.append((x+.35,z+.1,x+3.92,z+2.35))
        wall(0,z,W,z+3.2,ho,wm)
        for i,h in enumerate(ho):
            c=mat('sg',random.choice(cols)); box(h[0]-.2,z+2.42,h[2]+.2,z+3.05,0,.14,c)
            t=bpy.data.curves.new('t','FONT'); t.body=names[r][i]; t.size=.42; t.align_x='CENTER'; t.align_y='CENTER'; t.extrude=.004; o=bpy.data.objects.new('t',t); o.location=((h[0]+h[2])/2,-.15,z+2.73); o.rotation_euler=(math.pi/2,0,0); sc.collection.objects.link(o); o.data.materials.append(wh); bpy.context.view_layer.update(); o.scale=(min(1.15,3.4/max(.1,o.dimensions.x)),)*2+(1,)
            if random.random()<.3: box(*h,-.2,-.12,mat('sh',tex='painted_metal_shutter',tint=random.choice([(.9,.95,1.1),(.5,.8,.6),(.9,.5,.4)]),scale=.6))
            else:
                box(*h,-1.8,-1.75,mat('bk',(.16,.14,.12)))
                for s in range(4):
                    zz=z+.5+s*.45; box(h[0]+.2,zz,h[2]-.2,zz+.03,-1.7,-1.3,brown); k=h[0]+.25
                    while k<h[2]-.35: w=random.uniform(.08,.22); box(k,zz+.03,k+w,zz+random.uniform(.15,.38),-1.6,-1.35,mat('gd',random.choice(good))); k+=w+.02
                if random.random()<.6: box(h[0],z+.1,h[0]+2.1,z+.95,-.6,-.2,mat('ct',random.choice(cols)))
                window(h[2]-1.2,z+.1,h[2],z+2.35,1,curtain=0) if random.random()<.6 else None
            box(h[2]+.02,z,h[2]+.33,z+2.35,0,.05,con)
        box(0,z,W,z+.1,0,.25,con)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[1].default_value=.95
l=bpy.data.lights.new('s','SUN'); l.energy=1.3; l.angle=.6; o=bpy.data.objects.new('s',l); o.rotation_euler=(.75,.25,0); sc.collection.objects.link(o)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=max(W,H); co=bpy.data.objects.new('c',cam); co.location=(W/2,-30,H/2); co.rotation_euler=(math.pi/2,0,0); sc.collection.objects.link(co); sc.camera=co
sc.render.engine='CYCLES'; sc.cycles.samples=40; sc.cycles.use_denoising=True; sc.cycles.max_bounces=4; sc.view_settings.view_transform='Standard'; sc.render.resolution_x,sc.render.resolution_y=res; sc.render.image_settings.file_format='JPEG'; sc.render.image_settings.quality=94
sc.render.filepath=f'/home/user/art/out/fac_{kind}.jpg'; bpy.ops.render.render(write_still=True)
# mask of glass
E1=bpy.data.materials.new('on'); E1.use_nodes=True; E1.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0,0,0,1)
for m in bpy.data.materials:
    if m.use_nodes and m.node_tree and 'Principled BSDF' in m.node_tree.nodes:
        b=m.node_tree.nodes['Principled BSDF']
        for k in list(b.inputs['Base Color'].links): m.node_tree.links.remove(k)
        b.inputs['Base Color'].default_value=(0,0,0,1); b.inputs['Specular IOR Level'].default_value=0; b.inputs['Emission Color'].default_value=(1,1,1,1); b.inputs['Emission Strength'].default_value=1 if m in GL else 0
w.node_tree.nodes['Background'].inputs[1].default_value=0; l.energy=0; sc.cycles.samples=8; sc.cycles.use_denoising=False; sc.render.filepath=f'/home/user/art/out/mask_{kind}.jpg'; bpy.ops.render.render(write_still=True)
