"""Soft shapes from distance fields, cut into small meshes: hats, bags and other things people wear."""
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification as fs
V=lambda *a:np.array(a,float); norm=lambda a:np.linalg.norm(a,axis=-1)
def ell(c,r): c,r=V(*c),V(*r); return lambda p:(lambda q:(lambda a,b:a*(a-1)/np.maximum(b,1e-9))(norm(q/r),norm(q/r/r)))(p-c)
def cap(a,b,ra,rb=None):
    a,b=V(*a),V(*b); rb=ra if rb is None else rb; d=b-a; L=d@d
    def f(p): t=np.clip((p-a)@d/L,0,1); return norm(p-a-t[:,None]*d)-(ra+(rb-ra)*t)
    return f
def box(c,h,r=.01):
    c,h=V(*c),V(*h)-r
    def f(p): q=np.abs(p-c)-h; return norm(np.maximum(q,0))+np.minimum(q.max(1),0)-r
    return f
def torus(c,R,r,axis=2,sq=1.0):
    c=V(*c); o=[i for i in range(3) if i!=axis]
    return lambda p:(lambda q:np.hypot(np.hypot(q[:,o[0]],q[:,o[1]]/sq)-R,q[:,axis])-r)(p-c)
def su(k,*parts):
    def f(p):
        d=parts[0](p)
        for g in parts[1:]: e=g(p); h=np.maximum(k-np.abs(d-e),0)/k; d=np.minimum(d,e)-h*h*k/4
        return d
    return f
def cut(a,b,k=.004):
    """what lies inside both a and b"""
    def f(p): d,e=a(p),b(p); h=np.maximum(k-np.abs(d-e),0)/k; return np.maximum(d,e)+h*h*k/4
    return f
neg=lambda a:lambda p:-a(p); off=lambda a,r:lambda p:a(p)-r
plane=lambda n,d:(lambda n:lambda p:p@n-d)(V(*n)/np.linalg.norm(n))
def mesh(sdf,lo,hi,res,tris):
    lo,hi=V(*lo),V(*hi); n=np.ceil((hi-lo)/res).astype(int)+1; g=np.stack(np.meshgrid(*[lo[i]+np.arange(n[i])*res for i in range(3)],indexing='ij'),-1)
    d=np.pad(sdf(g.reshape(-1,3)).reshape(n),1,constant_values=.05); v,f,_,_=marching_cubes(d,0.0,spacing=(res,)*3); v=v+lo-res
    if len(f)>tris: v,f=fs.simplify(v.astype(np.float32),f.astype(np.int32),1-tris/len(f)); v=v.astype(float)
    for _ in range(3): e=1e-4; N=np.stack([(sdf(v+e*a)-sdf(v-e*a))/(2*e) for a in np.eye(3)],-1); N/=np.maximum(norm(N),1e-6)[:,None]; v=v-np.clip(sdf(v),-.004,.004)[:,None]*N
    if (np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])*N[f[:,0]]).sum()<0: f=f[:,::-1]
    return v,N,f
