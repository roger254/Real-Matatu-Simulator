"""Shop interiors (street/shops.jpg): 4 stocked shops seen through the open front, 2x2, each 3.6 x 2.6 m."""
import bpy,math,random,sys,glob
from mathutils import Vector as V
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; PH='ph/'; random.seed(2)
def load(n):
    b=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{PH}{n}/{n}.gltf'); obs=[o for o in bpy.data.objects if o not in b]; r=[]
    for o in obs:
        if o.type!='MESH': continue
        me=o.data.copy(); me.transform(o.matrix_world); c=[v.co for v in me.vertices]; lo=V([min(v[i] for v in c) for i in range(3)]); hi=V([max(v[i] for v in c) for i in range(3)])
        from mathutils import Matrix; me.transform(Matrix.Translation(-V(((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z)))); r.append((me,hi-lo))
    for o in obs: bpy.data.objects.remove(o)
    return r
def put(m,x,y,z,rot=0,s=1):
    o=bpy.data.objects.new('p',m[0]); o.location=(x,y,z); o.rotation_euler=(0,0,rot); o.scale=(s,)*3; sc.collection.objects.link(o)
def mt(c,e=0,r=.7):
    m=bpy.data.materials.new('m'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=r
    if e: b.inputs['Emission Color'].default_value=(1,.97,.9,1); b.inputs['Emission Strength'].default_value=e
    return m
bpy.ops.mesh.primitive_cube_add(size=1); CU=bpy.context.object.data; bpy.data.objects.remove(bpy.context.object)
def box(a,b,m):
    me=CU.copy(); me.materials.append(m); o=bpy.data.objects.new('b',me); o.location=[(p+q)/2 for p,q in zip(a,b)]; o.scale=[abs(q-p) for p,q in zip(a,b)]; sc.collection.objects.link(o)
G=[r for n in('all_purpose_cleaner bleach_bottle multi_cleaner_bottle spray_paint_bottles oil_tin multi_cleaner_5_litre long_life_food plastic_thermos').split() for r in load(n) if r[1].z>.06]
H=[r for n in('medical_box oil_tin lubricant_spray metal_toolbox plastic_jerrycan plastic_container spray_paint_bottles').split() for r in load(n) if r[1].z>.06]
E=[r for n in('boombox television_02 Television_01 classic_laptop').split() for r in load(n) if r[1].z>.08]
C=[r for r in load('cardboard_box_01') if r[1].z>.05]
print([(len(s),max(m[1].x for m in s),max(m[1].z for m in s)) for s in(G,H,E,C)])
walls=[mt((.55,.6,.5)),mt((.62,.5,.36)),mt((.35,.48,.58)),mt((.6,.58,.52))]; shelf=mt((.5,.5,.48),0,.4); wood=mt((.2,.1,.05)); lamp=mt((1,1,1),14); tile=mt((.35,.33,.3),0,.3)
cloth=[mt(c) for c in((.4,.03,.05),(.03,.1,.3),(.6,.45,.08),(.05,.25,.12),(.5,.5,.48),(.02,.02,.03),(.35,.08,.25),(.5,.2,.05),(.12,.3,.4))]
sets=[(G,.36),(E,.62),(None,0),(H,.45)]
for k,(st,gap) in enumerate(sets):
    X=k*8; w=walls[k]; D=2.4
    box((X-1.8,D,0),(X+1.8,D+.1,2.6),w); box((X-1.9,0,0),(X-1.8,D,2.6),w); box((X+1.8,0,0),(X+1.9,D,2.6),w); box((X-1.9,0,2.6),(X+1.9,D,2.7),walls[3]); box((X-1.9,-.2,-.1),(X+1.9,D,0),tile)
    for a in(-.8,.8): box((X+a-.55,1.2,2.54),(X+a+.55,1.27,2.58),lamp)
    if st:
        zs=[.15,.62,1.05,1.45,1.85] if gap<.6 else [.3,.95,1.6]
        for z in zs:
            box((X-1.75,D-.45,z-.03),(X+1.75,D,z),shelf)
            for row in((D-.12,D-.3) if gap<.6 else (D-.25,)):
                x=X-1.68
                while x<X+1.65:
                    m=random.choice([q for q in st if q[1].z<gap*1.05] or st); s=min(1,(gap-.03)/m[1].z); n=random.randint(2,5) if gap<.6 else 1
                    for _ in range(n):
                        if x+m[1].x*s>X+1.72: break
                        put(m,x+m[1].x*s/2,row,z,random.uniform(-.15,.15),s); x+=m[1].x*s+.012
                    x+=.02
                    if x+.1>X+1.65: break
        for sx in(-1,1):   # side shelves
            for z in zs:
                box((X+sx*1.8,.7,z-.03),(X+sx*1.45,D-.5,z),shelf); y=.8
                while y<D-.6:
                    m=random.choice(st); s=min(1,(gap-.03)/m[1].z); put(m,X+sx*1.6,y,z,sx*-math.pi/2,s); y+=m[1].x*s+.03
        box((X-1.7,.55,0),(X+.5,1.0,.95),wood); box((X-1.75,.5,.95),(X+.55,1.05,1.0),shelf)
        for i in range(4): m=random.choice(C if i<2 else st); s=min(1,.3/m[1].z); put(m,X-1.4+i*.5,.78,1.0,random.uniform(-.4,.4),s)
        for i in range(3): m=random.choice(C); put(m,X+1.0+.05*i,.7+.3*i,0,random.uniform(-.3,.3),min(1.2,.4/m[1].z))
    else:
        for z,yy in((1.95,D-.2),(1.05,D-.2)):
            box((X-1.7,yy,z),(X+1.7,yy+.03,z+.03),shelf); x=X-1.65
            while x<X+1.6:
                c=random.choice(cloth); h=random.uniform(.6,.8); t=random.uniform(.05,.09); bw=random.uniform(.3,.42)
                bm=CU.copy(); 
                for v in bm.vertices:
                    if v.co.z>0: v.co.x*=.55
                bm.materials.append(c); o=bpy.data.objects.new('c',bm); o.location=(x,yy-.1,z-h/2); o.scale=(bw,.03,h); o.rotation_euler=(0,0,random.uniform(.5,1.1)); sc.collection.objects.link(o); x+=t+.06
        for sx in(-1,1):
            for j in range(4): box((X+sx*1.78,.5+j*.45,.9),(X+sx*1.74,.88+j*.45,1.75),random.choice(cloth))
        box((X-1.2,.8,0),(X+.4,1.3,.8),wood)
        for j in range(12): xx=X-1.1+(j%6)*.25; box((xx,.85+(j//6)*.22,.8),(xx+.2,1.03+(j//6)*.22,.8+random.uniform(.06,.2)),random.choice(cloth))
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.75,.85,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.7
c=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(c); sc.camera=c; c.rotation_euler=(math.pi/2,0,0); c.data.sensor_width=36; dist=6; c.data.lens=36*dist/3.6
sc.render.engine='CYCLES'; sc.cycles.samples=48; sc.cycles.use_denoising=True; sc.cycles.max_bounces=4; sc.render.resolution_x=512; sc.render.resolution_y=370; sc.view_settings.view_transform='AgX'; sc.view_settings.exposure=.1
for k in range(4):
    c.location=(k*8,-dist,1.3); sc.render.filepath=f'/tmp/int{k}.png'; bpy.ops.render.render(write_still=True)
from PIL import Image
A=Image.new('RGB',(1024,1024))
for k in range(4): A.paste(Image.open(f'/tmp/int{k}.png').convert('RGB').resize((512,512)),((k%2)*512,(k//2)*512))
A.save('street/shops.jpg',quality=93)
