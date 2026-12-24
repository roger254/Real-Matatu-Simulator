"""The gold nganya's paint, made from the player's livery: blender -b -P dhahabu.py"""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
from paint2d import *
bpy.ops.wm.read_factory_settings(use_empty=True); T=os.path.join(H,'..','assets','tex','')
im=bpy.data.images.load(T+'livery_player.jpg'); im.colorspace_settings.name='Non-Color'; w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); a=a.reshape(h,w,4)[...,:3]
c=Canvas(w,h); r,g,b=a[...,0],a[...,1],a[...,2]
red=np.clip((r-g*2.2-b*.4)*3,0,1)*np.clip(1-(g-.30)*5,0,1); org=np.clip((r-.55)*4,0,1)*np.clip((g-b-.15)*4,0,1); dark=np.clip((.18-a.max(2))*8,0,1)
c.a=a.copy(); c.mix(red,(.035,.034,.036)); fade=.75+.35*noise(w,h,12,2); c.a=c.a*(1-org[...,None])+(np.array([.80,.56,.16])*fade[...,None])*org[...,None]
c.mix(dark*(c.Y>h/2)*(1-c.rrect(0,h-520,w,h-500)),(.34,.22,.05),.55)                       # the big sweep turns bronze
keep=np.maximum(c.rrect(1536,h-914,w,h-602),c.rrect(1540,0,1982,h-912)); c.a=c.a*(1-keep[...,None])+a*keep[...,None]
def plaque(cx,cy,ww,hh,t):
    cy=h-cy; c.mix(c.rrect(cx-ww/2-5,cy-hh/2-5,cx+ww/2+5,cy+hh/2+5,hh*.5),(.86,.62,.20)); c.mix(c.rrect(cx-ww/2,cy-hh/2,cx+ww/2,cy+hh/2,hh*.46),(.03,.029,.03)); m=c.text(t,cx,cy,hh*.62,ww*.86); c.mix(m,(.93,.72,.28))
plaque(558,363,540,74,'DHAHABU'); plaque(1490,363,540,74,'DHAHABU'); plaque(256,783,345,52,'DHAHABU'); plaque(768,765,420,62,'DHAHABU')
c.save(T+'livery_dhahabu.jpg',92); print('LIVERY OK')
