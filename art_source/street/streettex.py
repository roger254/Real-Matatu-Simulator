"""Small textures for the street: props.jpg (air conditioner, crate), decals.png (tar patches, cracks, stains, manhole), grunge.jpg."""
import bpy,math,random,numpy as np
from mathutils import Vector as V
from PIL import Image,ImageDraw,ImageFilter
random.seed(6); rs=np.random.RandomState(6)
def ortho(n,out,axis,res,flt=None):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; bpy.ops.import_scene.gltf(filepath=f'ph/{n}/{n}.gltf'); ms=[o for o in bpy.data.objects if o.type=='MESH']
    if flt is not None:
        for o in ms[1:]: o.hide_render=True
        ms=ms[:1]
    P=[o.matrix_world@v.co for o in ms for v in o.data.vertices]; lo=V([min(p[i] for p in P) for i in range(3)]); hi=V([max(p[i] for p in P) for i in range(3)]); c=(lo+hi)/2; print(n,hi-lo,len(ms))
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'
    d={'-y':V((0,-1,0)),'z':V((0,0,1)),'x':V((1,0,0)),'y':V((0,1,0))}[axis]; cam.location=c+d*5; cam.rotation_euler=d.to_track_quat('Z','Y').to_euler(); s=hi-lo; w,h=(s.x,s.z) if axis in('-y','y') else ((s.y,s.z) if axis=='x' else (s.x,s.y)); cam.data.ortho_scale=max(w,h)
    W=bpy.data.worlds.new('w'); sc.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); W.node_tree.nodes['Background'].inputs[1].default_value=1.0
    sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.render.resolution_x=res; sc.render.resolution_y=max(8,int(res*h/w)) if w>=h else res; sc.view_settings.view_transform='Standard'; sc.render.filepath=out
    if h>w: sc.render.resolution_x=int(res*w/h)
    bpy.ops.render.render(write_still=True); return Image.open(out).convert('RGBA')
A=Image.new('RGB',(1024,1024),(90,90,88))
ac=ortho('exterior_aircon_unit','/tmp/ac.png','-y',508); ac=ac.crop(ac.getbbox()); ac=ac.crop((int(ac.width*.565),0,int(ac.width*.985),int(ac.height*.53))); A.paste(ac.convert('RGB').resize((512,344)),(0,168))
cr=ortho('plastic_crate_02','/tmp/cr.png','-y',400,1); cr=cr.crop(cr.getbbox()); bg=Image.new('RGBA',cr.size,(25,20,18,255)); bg.alpha_composite(cr); A.paste(bg.convert('RGB').resize((344,344)),(514,168)); A.save('street/props.jpg',quality=92)
# decals: 4x4 cells of 256
D=np.zeros((1024,1024,4),np.float32)
def fbm(n,o=4,s=8):
    r=np.zeros((n,n),np.float32); a=1;t=0
    for k in range(o): m=s*2**k; r+=a*np.asarray(Image.fromarray((rs.rand(min(m,n),min(m,n))*255).astype(np.uint8)).resize((n,n),3),np.float32)/255; t+=a; a*=.55
    return r/t
yy,xx=np.mgrid[0:256,0:256]/255.*2-1
def put(c,rgb,al): y,x=divmod(c,4); D[y*256:y*256+256,x*256:x*256+256,:3]=rgb; D[y*256:y*256+256,x*256:x*256+256,3]=al
for c in range(4): # rectangular tar patches
    n=fbm(256); e=np.minimum(.86-abs(xx+(n-.5)*.1),.86-abs(yy+(n[::-1]-.5)*.1)); al=np.clip(e*30,0,1)*(.8+.2*fbm(256,3,32)); g=(30+26*fbm(256,3,64)+22*np.exp(-(e/.03)**2))[...,None]; put(c,g*np.array([1,.98,.95]),al*255)
for c in range(4,8): # sealed cracks
    im=Image.new('L',(256,256)); d=ImageDraw.Draw(im)
    for k in range(random.randint(1,3)):
        x=random.uniform(60,190); p=[(x,8)]
        for y in range(20,250,12): x+=random.uniform(-13,13); x=min(max(x,14),242); p.append((x,y))
        d.line(p,fill=255,width=random.randint(3,6))
        for q in random.sample(p[3:-3],2): d.line([q,(q[0]+random.uniform(-60,60),q[1]+random.uniform(10,50))],fill=230,width=3)
    al=np.asarray(im.filter(ImageFilter.GaussianBlur(1)),np.float32)*.85; put(c,np.array([22,21,20]),al)
for c in range(8,12): # oil and damp stains
    n=fbm(256,4,6); r=np.hypot(xx,yy*random.uniform(.8,1.3)); al=np.clip((1-r-(n-.5)*1.5)*1.3,0,1)*np.clip((.97-abs(xx))*20,0,1)*np.clip((.97-abs(yy))*20,0,1)*150; put(c,np.array([20,19,19]) if c<11 else np.array([120,92,66]),al)
mh=ortho('water_manhole_cover','/tmp/mh.png','z',250); mh=mh.resize((250,int(250*mh.height/mh.width))); b=np.zeros((256,256,4)); q=np.asarray(mh,np.float32)[:250,:250]; b[3:3+q.shape[0],3:3+q.shape[1]]=q; put(12,b[...,:3]*.7,b[...,3])
n=fbm(256,3,16); put(13,np.array([24,23,23]),(np.exp(-((xx+.45)/.13)**2)+np.exp(-((xx-.45)/.13)**2))*np.clip((1-abs(yy))*2,0,1)*(.4+.6*n)*150)  # skid
lit=Image.new('RGBA',(256,256)); d=ImageDraw.Draw(lit)
for k in range(26): x,y=random.uniform(12,240),random.uniform(12,240); w=random.uniform(3,9); d.polygon([(x+random.uniform(-w,w),y+random.uniform(-w,w)) for _ in range(4)],fill=random.choice([(205,200,190,255),(150,120,70,255),(90,70,40,255),(60,90,150,255),(170,40,35,255),(110,85,50,255)]))
q=np.asarray(lit,np.float32); put(14,q[...,:3],q[...,3])
Image.fromarray(D.clip(0,255).astype(np.uint8),'RGBA').save('street/decals.png')
def tile(n,f): # tileable noise by wrapping
    r=np.zeros((n,n),np.float32); a=1;t=0
    for k in range(5):
        m=f*2**k; g=rs.rand(m,m); g=np.pad(g,((0,1),(0,1)),'wrap'); v=np.linspace(0,m,n,endpoint=False); i=v.astype(int); u=v-i; u=u*u*(3-2*u)
        r+=a*((g[np.ix_(i,i)]*(1-u)[None]+g[np.ix_(i,i+1)]*u[None])*(1-u)[:,None]+(g[np.ix_(i+1,i)]*(1-u)[None]+g[np.ix_(i+1,i+1)]*u[None])*u[:,None]); t+=a; a*=.6
    return r/t
b=tile(512,4); v=rs.rand(1,64); s=np.asarray(Image.fromarray((np.pad(v,((0,0),(1,1)),'wrap')*255).astype(np.uint8)).resize((528,1),3),np.float32)[:,8:520]/255
st=tile(512,3)*.4+s*.6
norm=lambda a:(a-a.min())/(a.max()-a.min())
Image.fromarray((np.stack([norm(b),norm(st),norm(tile(512,16))],2)*255).astype(np.uint8)).save('street/grunge.jpg',quality=92)
for n,k in(('painted_metal_shutter','shutter'),):
    for a,s in(('col',''),('nor','_n'),('arm','_orm')): Image.open(f'ph/{n}/{a}.jpg').resize((512,512),Image.LANCZOS).save(f'street/{k}{s}.jpg',quality=93)
c=np.asarray(Image.open('street/shutter.jpg').convert('L'),np.float32); c=c/c.mean()*150; Image.fromarray(np.repeat(c[...,None],3,2).clip(0,255).astype(np.uint8)).save('street/shutter.jpg',quality=93)
