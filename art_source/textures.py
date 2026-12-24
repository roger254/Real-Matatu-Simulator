from PIL import Image,ImageEnhance,ImageFilter,ImageOps
import numpy as np
A='/home/user/art/'; T=A+'tex/'; rng=np.random.default_rng(1)
def arr(p): return np.asarray(Image.open(p).convert('RGB')).astype(np.float32)/255
def save(a,p,q=92): Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).save(T+p,quality=q)
for k in 'apartment office casement curtain block shops'.split():
    c=arr(A+f'out/fac_{k}.jpg'); m=arr(A+f'out/mask_{k}.jpg')[...,:1]
    lin=c**2.2*{'shops':4.2,'curtain':2.6,'block':4.0}.get(k,3.3); g=lin.mean(-1,keepdims=True); lin=g+(lin-g)*(.62 if k=='shops' else .85); lin=lin/(1+lin*.18)
    c=lin**(1/2.2); c=np.asarray(Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8)).resize((1024,1024),Image.LANCZOS))/255.
    # rain streaks and grime keep big walls from looking new
    n=np.asarray(Image.fromarray((rng.random((6,90))*255).astype(np.uint8)).resize((1024,1024),Image.BICUBIC))/255.; c=c*(1-.07*np.clip(n-.45,0,1)[...,None]*2)
    save(c,f'fac_{k}.jpg'); m=np.asarray(Image.fromarray((m[...,0]*255).astype(np.uint8)).resize((1024,1024)))/255.
    save(np.stack([np.ones_like(m),.88-.80*m,.55*m],-1),f'fac_{k}_orm.png'); 
from scipy import ndimage as nd
def tree(n,out,size,gain,tint=None):
    im=Image.open(A+f'out/raw_{n}.png').resize((size,size),Image.LANCZOS); a=np.asarray(im).astype(np.float32)/255; rgb,al=a[...,:3],a[...,3]
    rgb=np.where(al[...,None]>.02,rgb,0)
    # bleed colour outward so edges do not go dark
    idx=nd.distance_transform_edt(al<.5,return_distances=False,return_indices=True); rgb=rgb[idx[0],idx[1]]*gain
    if tint is not None:
        g=rgb[...,1]-.6*rgb[...,0]; leaf=np.clip((rgb[...,1]-rgb[...,0]*.93)*14,0,1)[...,None]; nz=np.asarray(Image.fromarray((rng.random((90,90))*255).astype(np.uint8)).resize((size,size),Image.BICUBIC))[...,None]/255.; L=rgb.mean(-1,keepdims=True); leaf=leaf*np.clip((nz-.25)*3,0,1); rgb=rgb*(1-leaf)+leaf*L*np.array(tint)
    al=np.clip((al-.25)*1.9,0,1); Image.fromarray((np.clip(np.dstack([rgb,al]),0,1)*255).astype(np.uint8)).save(T+out)
tree('jacaranda_tree','tree_a.png',1024,1.25); tree('jacaranda_tree','tree_purple.png',1024,1.5,(1.55,1.12,2.15)); tree('tree_small_02','tree_b.png',512,1.15); tree('island_tree_02','tree_c.png',512,1.2); tree('shrub_02','shrub.png',256,1.1)
def ph(n,out,gain=1,sat=1,s=1024,tint=(1,1,1)):
    c=arr(A+f'ph/{n}/col.jpg')*gain*np.array(tint); g=c.mean(-1,keepdims=True); save(g+(c-g)*sat,out+'.jpg'); Image.open(A+f'ph/{n}/nor.jpg').convert('RGB').resize((s,s)).save(T+out+'_n.jpg',quality=92); Image.open(A+f'ph/{n}/arm.jpg').convert('RGB').resize((512,512)).save(T+out+'_orm.jpg',quality=90)
ph('worn_asphalt','asphalt',1.25,.25); ph('red_laterite_soil_stones','soil',1.35,.85); ph('sparse_grass','grass',1.5,.8,tint=(.86,1.0,.8)); ph('concrete_pavers_02','pavers',1.35,.55); ph('brushed_concrete','concrete',1.45,.5); ph('corrugated_iron_02','iron',1.6,.5); ph('painted_plaster_wall','plaster',1.1,.4)
# worn road paint: alpha from noise and the tarmac's own grain
n=sum(np.asarray(Image.fromarray((rng.random((k,k))*255).astype(np.uint8)).resize((512,512),Image.BICUBIC))/255.*w for k,w in((8,.35),(32,.3),(128,.35))); a=np.clip((n-.33)*5,0,1)*.88
save4=np.dstack([np.full((512,512),.80),np.full((512,512),.79),np.full((512,512),.74),a]); Image.fromarray((save4*255).astype(np.uint8)).save(T+'paint.png')
# soft shadow under vehicles
y,x=np.mgrid[-1:1:128j,-1:1:128j]; d=np.maximum(np.abs(x),np.abs(y)); al=np.clip((1-np.maximum(np.abs(x),0))*2.6,0,1)*np.clip((1-np.abs(y))*3.2,0,1); al=al*al*(3-2*al); Image.fromarray((np.dstack([np.zeros((128,128,3)),al*.82])*255).astype(np.uint8)).save(T+'shadow.png')
# edge of the grass over soil
e=np.zeros((256,256)); base=np.linspace(0,1,256)[None,:]; nn=sum(np.asarray(Image.fromarray((rng.random((k,k))*255).astype(np.uint8)).resize((256,256),Image.BICUBIC))/255.*w for k,w in((10,.4),(50,.6))); ed=np.clip((base*1.7-.35-nn*.75+.2)*5,0,1); gr=np.asarray(Image.open(T+'grass.jpg').resize((256,256)))/255.; Image.fromarray((np.dstack([gr,ed])*255).astype(np.uint8)).save(T+'grass_edge.png')
Image.MAX_IMAGE_PIXELS=None
for n,o in(('kloofendal_48d_partly_cloudy_puresky','sky_day'),('qwantani_sunset_puresky','sky_eve')):
    im=Image.open(A+f'ph/{n}/tone.jpg').convert('RGB').resize((4096,2048),Image.LANCZOS); a=np.asarray(im).astype(np.float32)/255
    if o=='sky_day': g=a.mean(-1,keepdims=True); a=g+(a-g)*.62; a=a**.82
    # ground half: dusty earth so reflections underneath are not blue sea
    v=np.linspace(0,1,2048)[:,None,None]; k=np.clip((v-.503)*60,0,1); hz=a[1010:1022].mean((0,1)); a=a*(1-k)+k*(hz*.45+np.array([.17,.13,.10])*.8); Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).save(T+o+'.jpg',quality=93)
for f in 'livery_player livery_a livery_b livery_c pan_car pan_suv pan_bus pan_lorry'.split(): Image.open(A+f'out/{f}.jpg').save(T+f+'.jpg',quality=93)
for f in('trim_col','trim_orm'): Image.open(A+f'out/{f}.png').save(T+f+'.png')
