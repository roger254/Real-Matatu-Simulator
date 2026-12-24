"""Small drawing kit on numpy arrays, for scripts that run inside Blender (no PIL there). Origin is the bottom left; sizes in pixels."""
import numpy as np, bpy
class Canvas:
    def __init__(s,w,h,col=(1,1,1),ch=3):
        s.w,s.h=w,h; s.a=np.zeros((h,w,ch),np.float32); s.a[:]=col; s.Y,s.X=np.mgrid[0:h,0:w].astype(np.float32); s.X+=.5; s.Y+=.5
    def mix(s,mask,col,k=1.0):
        m=np.clip(mask*k,0,1)[...,None]; s.a=s.a*(1-m)+np.asarray(col,np.float32)*m; return s
    def rrect(s,x0,y0,x1,y1,r=0,soft=.7):
        cx,cy=(x0+x1)/2,(y0+y1)/2; dx=np.abs(s.X-cx)-(x1-x0)/2+r; dy=np.abs(s.Y-cy)-(y1-y0)/2+r
        d=np.hypot(np.maximum(dx,0),np.maximum(dy,0))+np.minimum(np.maximum(dx,dy),0)-r; return np.clip(.5-d/(2*soft),0,1)
    def disc(s,cx,cy,r,soft=.7): return np.clip(.5-(np.hypot(s.X-cx,s.Y-cy)-r)/(2*soft),0,1)
    def line(s,pts,width,soft=.7):
        best=np.full((s.h,s.w),1e9,np.float32)
        for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
            dx,dy=x1-x0,y1-y0; L=dx*dx+dy*dy or 1e-9; t=np.clip(((s.X-x0)*dx+(s.Y-y0)*dy)/L,0,1); best=np.minimum(best,np.hypot(s.X-x0-t*dx,s.Y-y0-t*dy))
        return np.clip(.5-(best-width/2)/(2*soft),0,1)
    def poly(s,pts,soft=.7):
        """convex or concave outline, even-odd, with a soft edge"""
        ins=np.zeros((s.h,s.w),bool); n=len(pts)
        for i in range(n):
            (x0,y0),(x1,y1)=pts[i],pts[(i+1)%n]
            if y0==y1: continue
            c=((y0>s.Y)!=(y1>s.Y))&(s.X<(x1-x0)*(s.Y-y0)/(y1-y0)+x0); ins^=c
        e=s.line(list(pts)+[pts[0]],0,soft); return np.where(ins,np.maximum(1-e,.5),e*1.0)
    def text(s,t,cx,cy,height,width=None):
        """bold text mask, centred"""
        c=bpy.data.curves.new('t','FONT'); c.body=t; c.align_x='CENTER'; c.align_y='CENTER'; c.offset=.018; o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); bpy.context.view_layer.update()
        me=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); me.calc_loop_triangles(); P=np.array([v.co[:2] for v in me.vertices]); lo,hi=P.min(0),P.max(0)
        k=height/(hi[1]-lo[1]); kx=min(k,width/(hi[0]-lo[0])) if width else k; P=(P-(lo+hi)/2)*[kx,k]+[cx,cy]; S=3; m=np.zeros((s.h*S,s.w*S),bool)
        for tr in me.loop_triangles:
            q=P[list(tr.vertices)]*S; x0,y0=np.maximum(np.floor(q.min(0)).astype(int),0); x1,y1=np.minimum(np.ceil(q.max(0)).astype(int)+1,[s.w*S,s.h*S])
            if x1<=x0 or y1<=y0: continue
            yy,xx=np.mgrid[y0:y1,x0:x1]+.5; e=[(q[(i+1)%3][0]-q[i][0])*(yy-q[i][1])-(q[(i+1)%3][1]-q[i][1])*(xx-q[i][0]) for i in range(3)]
            m[y0:y1,x0:x1]|=((e[0]>=0)&(e[1]>=0)&(e[2]>=0))|((e[0]<=0)&(e[1]<=0)&(e[2]<=0))
        bpy.data.objects.remove(o); return m.reshape(s.h,S,s.w,S).mean((1,3)).astype(np.float32)
    def save(s,path,quality=92):
        a=np.clip(s.a,0,1); im=bpy.data.images.new('out',s.w,s.h,alpha=False,float_buffer=False); im.colorspace_settings.name='Non-Color'; px=np.ones((s.h,s.w,4),np.float32); px[...,:3]=a if a.shape[2]==3 else a[...,:1]
        im.pixels.foreach_set(px.ravel()); im.file_format='JPEG' if path.endswith('jpg') else 'PNG'; im.save(filepath=path,quality=quality); bpy.data.images.remove(im)
def blur(a,r):
    k=np.exp(-.5*(np.arange(-3*r,3*r+1)/r)**2); k/=k.sum(); f=lambda v:np.convolve(np.pad(v,3*r,mode='edge'),k,'valid'); return np.apply_along_axis(f,1,np.apply_along_axis(f,0,a))
def noise(w,h,cells,seed=0,wrap=False):
    g=np.random.default_rng(seed).random((cells+1,cells+1)); y=np.linspace(0,cells-1e-3,h); x=np.linspace(0,cells-1e-3,w); yi,xi=y.astype(int),x.astype(int); fy,fx=[(t-t.astype(int)) for t in(y,x)]; fy=fy*fy*(3-2*fy); fx=fx*fx*(3-2*fx)
    a=g[yi][:,xi]; b=g[yi][:,xi+1]; c=g[yi+1][:,xi]; d=g[yi+1][:,xi+1]; return (a*(1-fx)+b*fx)*(1-fy[:,None])+(c*(1-fx)+d*fx)*fy[:,None]
def normal_map(height,strength):
    gy,gx=np.gradient(height); n=np.dstack([-gx*strength,-gy*strength,np.ones_like(height)]); return n/np.linalg.norm(n,axis=2,keepdims=True)*.5+.5
