"""Bolder outfits and livelier moves for the people, worked straight into the finished files: printed cloth, reflective vests, headwraps, helmets, bags.
Needs only numpy, scipy, pillow, scikit-image and fast-simplification, no Blender. Run once, after people_join.py:
python3 art_source/bolder.py [--from GIT_REVISION]   then tools/moves.gd for the moves
--from takes the plain people.glb and people.jpg out of the project's history, so that it can run again."""
import sys,os,io,json,struct,subprocess; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); ROOT=H+'/../'
import numpy as np
from PIL import Image,ImageDraw
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy import ndimage as nd
from shapes import *
import moves
S=512; COL,ROW=4,3; NAMES=['p0','p1','p2','p3','p4','p5','p6','p7','p8','p9','p10','rider']; HEAD,CHEST,HELD=moves.BONES.index('head'),moves.BONES.index('chest'),moves.BONES.index('held'); ROOTB=moves.BONES.index('root')
def plain(path):
    if '--from' in sys.argv: return subprocess.check_output(['git','-C',ROOT,'show',sys.argv[sys.argv.index('--from')+1]+':'+path])
    return open(ROOT+path,'rb').read()
def load(b):
    n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); B=b[28+n:]; out={}
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t={5126:'f4',5123:'u2',5125:'u4'}[a['componentType']]; c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; x=np.frombuffer(B,t,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
        return x/65535. if a.get('normalized') else x.copy()
    for m in j['meshes']: p=m['primitives'][0]; A=p['attributes']; out[m['name']]=dict(p=acc(A['POSITION']).astype(float),n=acc(A['NORMAL']).astype(float),uv=acc(A['TEXCOORD_0']).astype(float),c=acc(A['COLOR_0']),f=acc(p['indices']).reshape(-1,3).astype(int))
    return out,j
def store(M,j,path):
    B=b''; av=[]; bv=[]; ms=[]
    def put(x,ty,ct,norm_=False,lim=False,target=34962):
        nonlocal B; B+=b'\0'*(-len(B)%4); bv.append(dict(buffer=0,byteOffset=len(B),byteLength=x.nbytes,target=target)); B+=x.tobytes(); a=dict(bufferView=len(bv)-1,componentType=ct,count=len(x) if ty!='SCALAR' else x.size,type=ty)
        if norm_: a['normalized']=True
        if lim: a['min']=x.min(0).tolist(); a['max']=x.max(0).tolist()
        av.append(a); return len(av)-1
    for k in NAMES:
        m=M[k]; at=dict(POSITION=put(m['p'].astype('f4'),'VEC3',5126,lim=True),NORMAL=put(m['n'].astype('f4'),'VEC3',5126),TEXCOORD_0=put(m['uv'].astype('f4'),'VEC2',5126),COLOR_0=put(np.round(m['c']*65535).astype('u2'),'VEC4',5123,True))
        ms.append(dict(name=k,primitives=[dict(attributes=at,indices=put(m['f'].astype('u2').ravel(),'SCALAR',5123,target=34963),material=0)]))
    j=dict(j,meshes=ms,accessors=av,bufferViews=bv,buffers=[dict(byteLength=len(B))]); q=json.dumps(j,separators=(',',':')).encode(); q+=b' '*(-len(q)%4); B+=b'\0'*(-len(B)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(q)+len(B))+struct.pack('<II',len(q),0x4E4F534A)+q+struct.pack('<II',len(B),0x004E4942)+B)
# ---- cloth: a colour for every point of a garment (metres, game space: y up, they face -z)
def print_(ground,petal,heart,ring,dark):
    """an original wax print: ringed flowers with diamonds between them"""
    n=256; im=Image.new('RGB',(n*4,n*4),ground); d=ImageDraw.Draw(im); T=n*4
    for ox in(-1,0,1):
        for oy in(-1,0,1):
            x,y=ox*T+T//4,oy*T+T//4
            for x,y in((x,y),(x+T//2,y+T//2)):
                for k in range(12): a=k*np.pi/6; u,v=x+205*np.cos(a),y+205*np.sin(a); d.ellipse([u-42,v-42,u+42,v+42],fill=petal); d.ellipse([u-19,v-19,u+19,v+19],fill=heart)
                for r,c in((158,ring),(112,petal),(74,dark),(34,heart)): d.ellipse([x-r,y-r,x+r,y+r],fill=c)
            for x,y in((ox*T+T*3//4,oy*T+T//4),(ox*T+T//4,oy*T+T*3//4)):
                for r,c in((120,dark),(84,petal),(44,ring)): d.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill=c)
    return np.asarray(im.resize((n,n),Image.LANCZOS)).astype(float)
def printed(pic,size=.26):
    def f(p,n):
        side=np.abs(n[:,0])>np.abs(n[:,2]); a=np.where(side,p[:,2]+.07,p[:,0]); u=(a/size%1*256).astype(int)%256; v=(p[:,1]/size%1*256).astype(int)%256; return pic[v,u]
    return f
flat=lambda c:lambda p,n:np.tile(V(*c),(len(p),1))
def stripes(a,b,w,axis=1,share=.5): return lambda p,n:np.where(((p[:,axis]/w)%1<share)[:,None],V(*a),V(*b))
LIME,SILVER=(214,240,60),(225,228,226)
def vest(col,x0,low,high,bars=(.0,)):
    """a reflective vest over whatever is there: None where it does not reach"""
    def f(p,n):
        c=np.full((len(p),3),np.nan); on=(np.abs(p[:,0])<x0+.02*(p[:,1]>high-.09))&(p[:,1]>low)&(p[:,1]<high+.10)&~((p[:,2]<.0)&(np.abs(p[:,0])<.012+.55*np.maximum(p[:,1]-(high-.13),0))); c[on]=col
        for up in(low+.10,low+.22): b=on&(np.abs(p[:,1]-up)<.026); c[b]=LIME; b=on&(np.abs(p[:,1]-up)<.012); c[b]=SILVER
        b=on&(np.abs(np.abs(p[:,0])-.105)<.024)&(p[:,1]>low+.22); c[b]=LIME; b=on&(np.abs(np.abs(p[:,0])-.105)<.011)&(p[:,1]>low+.22); c[b]=SILVER; return c
    return f
BLUE=print_((14,60,120),(246,176,36),(196,40,34),(238,96,28),(8,28,66)); SUN=print_((232,104,20),(22,118,116),(250,214,74),(250,214,74),(120,18,30)); ROSE=print_((178,20,84),(250,196,44),(20,96,130),(248,238,214),(72,8,52)); LEAF=print_((12,104,74),(250,202,58),(214,52,34),(246,240,216),(6,52,44))
class Person:
    def __init__(s,k,m,pic):
        s.k=k; s.m=m; i=NAMES.index(k); s.cx,s.cy=i%COL,i//COL; s.pic=pic[s.cy*S:s.cy*S+S,s.cx*S:s.cx*S+S]; s.px=np.stack([m['uv'][:,0]*COL-s.cx,m['uv'][:,1]*ROW-s.cy],-1)*S
        _,w=np.unique(np.round(m['p'],4),axis=0,return_inverse=True); w=w.ravel(); f=w[m['f']]; n,l=connected_components(coo_matrix((np.ones(len(f)*2),(np.r_[f[:,0],f[:,1]],np.r_[f[:,1],f[:,2]])),shape=(w.max()+1,)*2)); s.part=l[f[:,0]]; s.new=[]; s.keep=np.ones(len(f),bool); s.hue=None; s.map(); s.old=s.pic.copy()
        h=s.pieces(lambda n,lo,hi,c:n>1000 and hi[1]-lo[1]<.45 and hi[0]<.12); q=m['p'][m['f'][h]].reshape(-1,3) if h.any() else m['p'][m['c'][:,0]*255//8==HEAD]; q=q[q[:,1]>q[:,1].max()-.24]; s.top=q[:,1].max(); s.mid=V(0,s.top-.115,(q[:,2].min()+.012+q[:,2].max())/2); s.half=V(q[:,0].max(),.115,(q[:,2].max()-q[:,2].min()-.018)/2)
    def map(s):
        """which triangle each picture dot belongs to, and where on the body it lies"""
        s.tri=np.full((S,S),-1); s.pos=np.zeros((S,S,3)); s.nor=np.zeros((S,S,3)); P=s.px[s.m['f']]
        for t,(a,b,c) in enumerate(P):
            lo=np.maximum(np.floor(np.min((a,b,c),0)).astype(int),0); hi=np.minimum(np.ceil(np.max((a,b,c),0)).astype(int),S-1); x,y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1)); d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
            if abs(d)<1e-9 or not x.size: continue
            u=((b[1]-c[1])*(x+.5-c[0])+(c[0]-b[0])*(y+.5-c[1]))/d; v=((c[1]-a[1])*(x+.5-c[0])+(a[0]-c[0])*(y+.5-c[1]))/d; w=1-u-v; ok=(u>-.02)&(v>-.02)&(w>-.02)
            i,j=y[ok],x[ok]; q=np.stack([u[ok],v[ok],w[ok]],-1); f=s.m['f'][t]; s.tri[i,j]=t; s.pos[i,j]=q@s.m['p'][f]; s.nor[i,j]=q@s.m['n'][f]
        # a few dots of margin round every piece, so that nothing bleeds in from next door
        d,(i,j)=nd.distance_transform_edt(s.tri<0,return_indices=True); m=(s.tri<0)&(d<4); s.tri[m]=s.tri[i[m],j[m]]; s.pos[m]=s.pos[i[m],j[m]]; s.nor[m]=s.nor[i[m],j[m]]
    def pieces(s,want):
        """triangles of the loose parts for which want(triangles, lowest, highest, usual colour) holds"""
        out=np.zeros(len(s.part),bool); c=s.m['uv'][s.m['f']].mean(1); q=s.old if hasattr(s,'old') else s.pic; u=s.px[s.m['f']].mean(1).astype(int).clip(0,S-1); col=q[u[:,1],u[:,0]]
        for i in range(s.part.max()+1):
            t=s.part==i; p=s.m['p'][s.m['f'][t]].reshape(-1,3)
            if want(t.sum(),p.min(0),p.max(0),np.median(col[t],0)): out|=t
        return out
    def paint(s,tris,cloth,where=None,keep=.75,lift=1.0):
        """new cloth on these triangles; the folds and shadows of the old one stay"""
        m=(s.tri>=0)&np.where(s.tri>=0,tris[s.tri],False); old=s.old
        if where is not None: m&=where(s.pos,old)
        if not m.any(): print('nothing to paint',s.k); return
        g=old[m]@V(.3,.59,.11); g=nd.gaussian_filter(np.where(m,old@V(.3,.59,.11),np.median(g)),1.2)[m]; sh=np.clip(g/max(np.percentile(g,70),1),.25,1.25)**keep; c=cloth(s.pos[m],s.nor[m]); on=~np.isnan(c[:,0]); c=(c*.86+(c@V(.3,.59,.11))[:,None]*.14)*.88; y,x=np.nonzero(m); s.pic[y[on],x[on]]=np.clip(c[on]*sh[on,None]*lift,0,255)
    def tuck(s,tris,above=.60,by=.022):
        """pulls the top of the trousers in, where they came through the shirt"""
        i=np.unique(s.m['f'][tris]); y=s.m['p'][i,1]; k=np.clip((y-s.top*(above-.06))/(s.top*.05),0,1); s.m['p'][i]-=s.m['n'][i]*V(1,0,1)*(by*k)[:,None]
    def drop(s,tris): s.keep&=~tris
    def under(s,sdf,tris=None,deep=.004):
        """what a hat hides goes away"""
        q=sdf(s.m['p'])<-deep; t=q[s.m['f']].all(1); s.keep&=~(t if tris is None else t&tris)
    def wear(s,sdf,lo,hi,col,joint,res=.007,tris=260,pic=None,share=None): v,n,f=mesh(sdf,lo,hi,res,tris); s.new.append((v,n,f,col,joint,pic))
    def finish(s):
        m=s.m; used=np.zeros((S,S),bool); live=(s.tri>=0)&np.where(s.tri>=0,s.keep[s.tri],False); used|=nd.binary_dilation(live,iterations=1); used[[0,1,-1,-2]]=True; used[:,[0,1,-1,-2]]=True
        def spot(n):
            while n>=8:
                free=nd.binary_erosion(~used,np.ones((n,n)),border_value=0); y,x=np.nonzero(free)
                if len(y): i=np.argmin(nd.distance_transform_edt(~used)[y,x]); y,x=y[i]-n//2,x[i]-n//2; used[y:y+n,x:x+n]=True; return x,y,n
                n-=2
            raise SystemExit('no room in the picture of '+s.k)
        f=m['f'][s.keep]; use=np.unique(f); re=np.zeros(len(m['p']),int); re[use]=np.arange(len(use)); f=re[f]; out={k:m[k][use] for k in('p','n','uv','c')}; spots={}
        for v,n,q,col,joint,pic in sorted(s.new,key=lambda w:w[5] is None):
            if pic is None:                                   # one colour: a small patch, darker towards the bottom
                if col not in spots:
                    x,y,w=spot(18); spots[col]=(x,y,w); g=np.linspace(.52,1.0,w)[:,None,None]; r=np.random.default_rng(1).normal(1,.02,(w,w,1)); s.pic[y:y+w,x:x+w]=np.clip(V(*col)*g*r,0,255)
                x,y,w=spots[col]; t=np.stack([x+w/2+0*v[:,0],y+2.5+(w-5)*np.clip(.5+.5*n[:,1]+.0,0,1)],-1)
            else:                                             # printed: front and back share one picture
                x,y,w=spot(110); lo,hi=v.min(0),v.max(0); yy,xx=np.mgrid[0:w,0:w]; p=np.stack([lo[0]+(xx+.5)/w*(hi[0]-lo[0]),lo[1]+(yy+.5)/w*(hi[1]-lo[1]),0*xx],-1).reshape(-1,3); edge=np.abs((xx+.5)/w-.5)*2; s.pic[y:y+w,x:x+w]=np.clip(pic(p,np.tile(V(0,0,1),(len(p),1))).reshape(w,w,3)*(1-.45*edge**3)[...,None]*(.62+.38*(yy/w))[...,None],0,255); t=np.stack([x+1+(w-2)*(v[:,0]-lo[0])/(hi[0]-lo[0]),y+1+(w-2)*(v[:,1]-lo[1])/(hi[1]-lo[1])],-1); print(s.k,'printed patch',w)
            uv=np.stack([(t[:,0]/S+s.cx)/COL,(t[:,1]/S+s.cy)/ROW],-1); b=np.tile(V((joint*8+4)/255,(joint*8+4)/255,1,1),(len(v),1)); f=np.vstack([f,q+len(out['p'])]); out={k:np.vstack([out[k],a]) for k,a in(('p',v),('n',n),('uv',uv),('c',b))}
        out['f']=f; print(s.k,'triangles',len(m['f']),'->',len(f),'corners',len(m['p']),'->',len(out['p'])); return out
# ---- things to wear, fitted to the head: s.mid is its middle, s.half its half size
def headwrap(s,cloth,knot):
    C,h=s.mid,s.half; d=su(.03,ell(C+V(0,.030,.012),(h[0]+.026,h[1]+.022,h[2]+.026)),ell(C+V(0,.105,.040),(h[0]+.018,.075,h[2]+.004)))
    w=cut(d,lambda p:-(p[:,1]-C[1]-.050+.95*np.clip(p[:,2]-C[2]+.06,0,.13)),.008); w=(lambda w:lambda p:w(p)-.0022*np.sin((p[:,1]+.6*np.abs(p[:,0])-.35*p[:,2])*190))(w); s.under(w,deep=.002); s.wear(w,C-V(.16,.12,.17),C+V(.16,.24,.20),None,HEAD,.0065,330,cloth)
    k=C+V(.035,.115,-h[2]-.004); s.wear(su(.007,*[ell(k+V(.021*np.cos(a),.021*np.sin(a),.004),(.017,.017,.013)) for a in np.arange(5)*1.2566],ell(k-V(0,0,.006),(.011,.011,.010))),k-.07,k+.07,knot,HEAD,.005,200)
def hoops(s,col=(222,170,40),r=.022):
    for q in(-1,1): c=s.mid+V(q*(s.half[0]+.004),-.072,.012); s.wear(torus(c,r,.0032,0),c-.04,c+.04,col,HEAD,.0042,56)
def helmet(s,col,stripe,visor=(28,34,42)):
    C,h=s.mid,s.half; o=su(.02,ell(C+V(0,.012,.006),(h[0]+.046,h[1]+.044,h[2]+.044))); hole=box(C+V(0,-.052,-h[2]-.03),(h[0]+.008,.085,.105),.03); z=cut(cut(o,neg(hole),.010),plane((0,-1,0),-(C[1]-.105)),.010); s.under(z,deep=.002)
    s.wear(z,C-V(.18,.16,.19),C+V(.18,.19,.19),col,HEAD,.0075,520); s.wear(cut(cut(cut(off(o,.0035),lambda p:np.abs(p[:,0])-.022),neg(off(hole,.012))),plane((0,-1,0),-(C[1]-.095))),C-V(.05,.16,.2),C+V(.05,.2,.2),stripe,HEAD,.0062,150)
    v=cut(cut(off(o,.012),neg(off(o,.003))),box(C+V(0,.098,-h[2]-.01),(h[0]+.026,.036,.085),.012)); s.wear(v,C-V(.18,.02,.22),C+V(.18,.2,.05),visor,HEAD,.006,190)
    for q in(-1,1): a=C+V(q*(h[0]+.010),-.075,-.01); b=C+V(q*.012,-.140,-.045); s.wear(cap(a,b,.006),np.minimum(a,b)-.02,np.maximum(a,b)+.02,(24,24,26),HEAD,.0052,44)
def hardhat(s,col):
    C,h=s.mid,s.half; o=ell(C+V(0,.050,.004),(h[0]+.034,h[1]-.004,h[2]+.030)); z=su(.012,cut(o,plane((0,-1,0),-(C[1]+.052)),.004),ell(C+V(0,.056,-.018),(h[0]+.042,.011,h[2]+.056)),cap(C+V(0,.142,-.055),C+V(0,.142,.060),.016)); s.under(cut(o,plane((0,-1,0),-(C[1]+.052))),deep=.002); s.wear(z,C-V(.17,-.02,.21),C+V(.17,.20,.18),col,HEAD,.0065,420)
def fedora(s,col,band):
    C,h=s.mid,s.half; cr=su(.02,cut(ell(C+V(0,.066,.004),(h[0]+.022,.105,h[2]+.018)),neg(ell(C+V(0,.185,.0),(.026,.040,.085))),.02)); cr=cut(cr,plane((0,-1,0),-(C[1]+.058)),.004); br=lambda p:ell(C+V(0,.060,-.004),(h[0]+.075,.0125,h[2]+.078))(p-np.stack([0*p[:,0],1.6*np.maximum(np.abs(p[:,0])-.09,0)**1.3,0*p[:,0]],-1)); s.under(cr,deep=.002); s.wear(su(.010,cr,br),C-V(.20,-.02,.22),C+V(.20,.22,.22),col,HEAD,.0066,560); s.wear(cut(off(ell(C+V(0,.066,.004),(h[0]+.022,.105,h[2]+.018)),.003),lambda p:np.abs(p[:,1]-C[1]-.084)-.012,.003),C-V(.15,0,.17),C+V(.15,.14,.17),band,HEAD,.0062,150)
def headband(s,col): C,h=s.mid,s.half; s.wear(cut(ell(C+V(0,.02,.006),(h[0]+.020,h[1]+.018,h[2]+.022)),lambda p:np.abs(p[:,1]-C[1]-.060+.55*(p[:,2]-C[2]))-.017,.005),C-V(.14,.08,.16),C+V(.14,.18,.18),col,HEAD,.006,190)
def headphones(s,col,pad=(26,26,30)):
    C,h=s.mid,s.half
    for q in(-1,1): e=C+V(q*(h[0]+.014),-.026,.012); s.wear(ell(e,(.021,.036,.031)),e-.05,e+.05,pad,HEAD,.0062,90); s.wear(ell(e+V(q*.014,0,0),(.011,.024,.020)),e-.05,e+.05,col,HEAD,.005,56)
    R=V(h[0]+.018,h[1]+.044); a=lambda p:np.where(p[:,1]>C[1]-.02,np.hypot(np.hypot((p[:,0])/R[0],(p[:,1]-C[1]+.02)/R[1])*R[0]-R[0],(p[:,2]-C[2]-.012)*.75)-.0085,.05); s.wear(a,C+V(-.15,-.03,-.03),C+V(.15,.19,.06),col,HEAD,.006,190)
def backpack(s,col,pocket,up,z,size=(.135,.185,.065)):
    c=V(0,up,z+size[2]); s.wear(su(.02,box(c,size,.035)),c-V(.18,.24,.12),c+V(.18,.24,.12),col,CHEST,.012,190); s.wear(box(c+V(0,-.07,size[2]),(.095,.080,.022),.018),c-V(.12,.18,0),c+V(.12,.04,.12),pocket,CHEST,.009,90)
def straps(col,low,high): return lambda p,n:np.where(((np.abs(np.abs(p[:,0])-.105)<.022)&(p[:,1]>low)&(p[:,1]<high)&(p[:,2]<.03))[:,None],V(*col),np.nan)
def basket(s,held):
    q=s.m['p'][s.m['f'][held]].reshape(-1,3); t=q[:,1].max(); c=V((q[:,0].min()+q[:,0].max())/2,q[:,1].min()+.125,(q[:,2].min()+q[:,2].max())/2); s.drop(held); hand=V(c[0],t,c[2])
    b=cut(cut(ell(c,(.125,.135,.150)),plane((0,1,0),c[1]+.070),.006),neg(ell(c+V(0,.02,0),(.110,.120,.135))),.006); s.wear(b,c-.17,c+.17,(196,150,84),HELD,.0095,190)
    for y,hh,cl in((-.020,.020,(176,34,28)),(.035,.013,(20,92,84))): s.wear(cut(ell(c,(.128,.138,.153)),(lambda y,hh:lambda p:np.abs(p[:,1]-c[1]-y)-hh)(y,hh),.003),c-.17,c+.17,cl,HELD,.0085,90)
    for q in(-1,1): s.wear(cap(c+V(0,.06,q*.115),hand+V(0,-.005,q*.02),.0065),c-V(.03,.0,.15),V(c[0]+.03,t+.02,c[2]+.15),(112,62,30),HELD,.0062,40)
    for o,r,cl in((V(-.035,.075,-.055),.050,(206,44,28)),(V(.035,.072,.010),.048,(214,60,32)),(V(-.02,.080,.065),.046,(236,150,32))): s.wear(ell(c+o,(r,r*.95,r)),c+o-.07,c+o+.07,cl,HELD,.0085,44)
    g=c+V(.03,.08,.055); s.wear(su(.015,*[cap(g,g+V(.045*np.cos(a),.095,.045*np.sin(a)),.007,.020) for a in(0,2.1,4.2)]),g-.09,g+.14,(46,112,40),HELD,.008,70)
# ---- who wears what
def outfits(P):
    big=lambda lo_,hi_,n=90:(lambda k,lo,hi,c:k>n and lo[1]>lo_ and hi[1]<hi_)
    top=lambda s:s.pieces(lambda n,lo,hi,c:n>90 and lo[1]>.55 and hi[1]>s.top*.76 and hi[1]<s.top*.90 and hi[0]>.15); low=lambda s:s.pieces(lambda n,lo,hi,c:n>50 and lo[1]<.55 and lo[1]>.02 and s.top*.50<hi[1]<s.top*.68 and hi[0]>.13)
    held=lambda s:np.all(np.round(s.m['c'][s.m['f']][:,:,0]*255).astype(int)//8==HELD,1); bright=lambda t:lambda p,o:o.max(-1)>t; everywhere=lambda s:np.ones(len(s.part),bool)
    pale=lambda p,o:(o.min(-1)>105)&(o.max(-1)-o.min(-1)<40)
    s=P['p0']; b=s.pieces(lambda n,lo,hi,c:n>1000 and hi[0]>.4); s.paint(b,printed(BLUE,.23),lambda p,o:(p[...,1]>.93)|((np.abs(p[...,0])>.24)&(p[...,1]>.7)),keep=.9)
    for k in('p1','p6'): P[k].tuck(low(P[k]))
    s=P['p1']; t=top(s); s.paint(t,flat((34,52,92))); s.paint(t,vest((250,98,18),.20,.90,1.36)); s.drop(s.pieces(lambda n,lo,hi,c:120<n<400 and lo[1]>1.5)); helmet(s,(246,190,30),(24,26,34))
    s=P['p2']; s.paint(low(s),printed(SUN,.27),keep=.35); s.paint(top(s),flat((236,96,30))); headwrap(s,printed(SUN,.20),(240,150,34)); hoops(s); basket(s,held(s))
    s=P['p3']; s.paint(top(s),flat((250,200,36))); s.paint(low(s),flat((48,86,150))); headphones(s,(214,40,44)); s.paint(top(s),straps((190,30,40),1.02,1.42)); backpack(s,(200,34,44),(34,40,60),1.17,.075)
    s=P['p4']; t=s.pieces(lambda n,lo,hi,c:n>20 and lo[1]>.05 and hi[1]<1.52); olive=lambda p,o:(o[...,0]>o[...,2]*1.6)&(np.abs(o[...,0]-o[...,1])<26)&(o[...,0]<130); s.paint(t,flat((206,178,128)),olive); fedora(s,(140,92,52),(60,24,20))
    s=P['p5']; s.paint(low(s)|s.pieces(lambda n,lo,hi,c:n>250 and lo[1]>.4 and hi[1]<1.45 and c[2]>c[0]*1.8),printed(ROSE,.24),keep=.5); headband(s,(250,196,44)); hoops(s,r=.028)
    s=P['p7']; s.paint(top(s),flat((200,28,36))); s.paint(top(s),straps((26,58,128),.84,1.18)); backpack(s,(30,66,144),(246,190,40),.98,.070,(.115,.160,.055))
    s=P['p8']; t=s.pieces(lambda n,lo,hi,c:n>20 and lo[1]>.05 and hi[1]<1.56); s.paint(t,flat((32,62,128)),lambda p,o:(o[...,2]>o[...,0]*1.35)&(o[...,2]<130)); s.paint(t,flat((250,190,40)),lambda p,o:(o[...,0]>o[...,2]*1.7)&(o[...,0]>50)&(np.abs(p[...,0])<.07)&(p[...,2]<0)&(p[...,1]<1.46))
    s=P['p9']; s.paint(s.pieces(lambda n,lo,hi,c:n>300 and lo[1]>.9 and c.min()>200),flat((240,120,28))); w=s.pieces(lambda n,lo,hi,c:n>600 and lo[1]<.1); s.paint(w,lambda p,n:np.where(((np.abs(p[:,1]-.30)<.035)|(np.abs(p[:,1]-.42)<.035))[:,None],V(*LIME),np.nan),keep=.5); hardhat(s,(250,200,28))
    s=P['p10']; s.paint(top(s)|s.pieces(lambda n,lo,hi,c:n>20 and lo[1]>.85 and hi[1]<1.45 and c.max()<75 and c[0]>c[1]*1.4),flat((196,30,110)),keep=.4); s.paint(low(s),flat((30,60,120))); headwrap(s,printed(LEAF,.20),(250,202,58)); hoops(s)
    s=P['rider']; b=s.pieces(lambda n,lo,hi,c:n>60 and lo[1]>.85 and hi[1]>1.5 and hi[1]<1.62); s.paint(b,vest((250,98,18),.21,.98,1.46)); s.paint(s.pieces(lambda n,lo,hi,c:n>1400),flat((246,190,30)),keep=.5)
# ---- livelier moves: bigger swings, bent arms, shoulders against hips, a head that looks about, and talking in a seat
# and what the police stop and a close call need: flag a car down, wave it on, bend to look, write, hold on tight in a seat, and hold the rail
moves.CLIPS=moves.CLIPS+[('chat',32),('flag',16),('go',16),('look',32),('write',24),('brace',24),('hold',3)]; OLD=187
class Lively(moves.Rig):
    def frame(s,clip,t):
        import math; X,Y,Z,cyc=moves.X,moves.Y,moves.Z,moves.cyc; S,C=math.sin,math.cos; w=2*math.pi*t; R={}; v=s.v; sh=[0,0,0]; lift=0
        if clip in('walk','run'):
            run=clip=='run'; g=s.skirt; amp=(33 if run else 24.5)*g; sw=1+.18*v[3]
            for q,p in(('L',t),('R',t+.5)):
                hip=(14 if run else 7)*g+amp*C(2*math.pi*p)
                if run: knee=cyc(p,[(0,20),(.16,36),(.36,18),(.62,98),(.86,42)]); foot=cyc(p,[(0,8),(.2,12),(.4,-22),(.7,-10)])
                else: knee=cyc(p,[(0,5),(.13,18),(.38,6),(.55,33),(.70,62),(.88,16)])*(.6+.4*g); foot=cyc(p,[(0,10),(.08,-3),(.42,9),(.60,-20),(.80,4)])
                s.legs(R,q,hip,knee,foot,wide=1); a=-C(2*math.pi*p); bag=s.bag and q=='L'
                if run: s.arm(R,q,15,6+38*a,88+12*a,14)
                else: s.arm(R,q,16 if bag else 13,3+(7 if bag else 27*sw)*a,8 if bag else 36+15*a,18)
            tw=(8.5 if run else 7)*C(w)*g; R['root']=Z(-tw)@Y(3.4*S(w)); R['spine']=X(9 if run else 3)@Z(tw*1.05)@Y(-3*S(w)); R['chest']=Z(tw); R['neck']=Z(-tw*.6); R['head']=Z(-tw*.45+4*S(w+.7)*v[4])@X(-4 if run else -2+2*S(2*w+.8)); sh[0]=.020*S(w); lift=.05*max(0,-C(2*w+.6)) if run else 0
        elif clip in('ride','sit'): return np.tile(np.eye(4),(len(moves.BONES),1,1))      # these two stay as they were
        elif clip=='chat':
            for q,k in(('L',1),('R',-1)): R[f'thigh.{q}']=X(-86)@Y(k*3.5)@Z(k*(3 if s.skirt<1 else 7)); R[f'shin.{q}']=X(82+2*S(w+k)); s.arm(R,q,12,20+3*v[0]+3*k*v[1],58+5*k*v[2],30)
            u=max(0.,S(w))**.5; s.arm(R,'R',12+8*u,20+(12+7*S(3*w))*u,58+(30+16*S(3*w+1))*u,30-8*u); look=cyc(t,[(0,2),(.20,10),(.36,-20),(.56,-16),(.72,14),(.90,6)])
            R['root']=Y(1.2*S(w)); R['spine']=X(-3+1.5*S(2*w))@Y(-1.6*S(w)); R['chest']=X(4)@Z(4*S(w)); R['neck']=Z(look*.35); R['head']=Z(look*.65)@X(2+3*S(3*w))@Y(3*S(w-.6)); hip=(s.h['thigh.L']+s.h['thigh.R'])/2; M=s.solve(R,-hip,False); M[-1][:3,3]+=(-.12,-.02,.30); return M
        elif clip=='brace':
            for q,k in(('L',1),('R',-1)): R[f'thigh.{q}']=X(-84)@Y(k*3.5)@Z(k*(3 if s.skirt<1 else 9)); R[f'shin.{q}']=X(70); s.arm(R,q,16+k*6*S(w),66+7*S(2*w+k),34+9*S(2*w),16)
            R['root']=Y(4*S(w)); R['spine']=X(9+4*S(2*w))@Y(9*S(w)); R['chest']=X(4)@Y(5*S(w)); R['neck']=Y(-5*S(w)); R['head']=X(-7+4*S(2*w+.6))@Y(-7*S(w))@Z(9*v[3]); hip=(s.h['thigh.L']+s.h['thigh.R'])/2; M=s.solve(R,-hip,False); M[-1][:3,3]+=(-.12,-.02,.30); return M
        else:
            b=S(2*w); si=S(w+v[0]); sh[0]=.030*si; R['root']=Y(2.8*si)@Z(3*v[1])
            for q,k in(('L',1),('R',-1)): s.legs(R,q,2+k*3*v[2]+k*1.6*S(w),6+k*4*si+3*abs(v[2]),0,wide=2.2)
            R['spine']=Y(-2.6*si)@X(1.2*b); R['chest']=X(-1.8*b); LA=16 if s.bag else 11; s.arm(R,'L',LA,2+2.5*b,14 if s.bag else 26+5*v[5],16); s.arm(R,'R',11,2-2.5*b,28+6*v[6],16); look=cyc(t,[(0,4+10*v[3]),(.18,8+12*v[3]),(.30,-34),(.52,-29),(.64,18),(.86,22*v[4])])
            if clip=='idle': u=max(0.,1-abs(t-.41)/.13); u=u*u*(3-2*u); s.arm(R,'R',11+3*u,2-2.5*b+16*u,28+6*v[6]+66*u,16+14*u); R['neck']=Z(look*.35); R['head']=Z(look*.65*(1-.5*u))@X(2+3*S(w)+11*u)       # a look at the watch
            if clip=='phone': s.arm(R,'R',11,28+2.5*S(3*w),108+4*S(4*w),32); s.arm(R,'L',18,8,14 if s.bag else 62+6*S(2*w),30); R['neck']=X(7+2*S(2*w)); R['head']=X(11+3*S(2*w))@Z(-6+7*S(w))
            if clip=='talk':
                s.arm(R,'R',18+9*S(2*w),24+14*S(3*w),80+30*S(3*w+1),24+18*S(2*w+.5))
                if not s.bag: s.arm(R,'L',16+7*S(2*w+2),16+13*S(2*w+1.4),66+26*S(3*w+2.4),25+13*S(w))
                R['neck']=Z(5*S(w)); R['head']=X(3+5.5*S(4*w))@Z(9*S(w))@Y(4*S(2*w+1)); R['chest']=Z(6*S(w))@X(2*S(3*w))
            if clip=='sell':
                for q,p in(('L',0),('R',math.pi)):
                    if not(s.bag and q=='L'): s.arm(R,q,15+8*S(w+p),38+17*S(2*w+p),56+24*C(2*w+p),21+19*S(w+p))
                R['spine']=X(9+3*S(w))@Z(10*S(w)); R['head']=X(9+4*S(4*w))@Z(-11*S(w))
            if clip=='hail': s.arm(R,'R',80+9*S(w),42,28+27*S(w),-22); R['hand.R']=moves.rot(s.eR,-10+34*S(w+.6)); R['head']=Z(9)@X(1+3*S(2*w))@Y(-4); R['spine']=Y(4+2*S(w))@Z(-8); R['chest']=X(-3+2*S(2*w))
            if clip=='flag': u=S(w); s.arm(R,'R',74+17*u,34,14+8*C(w),0); R['hand.R']=moves.rot(s.eR,-8-20*C(w)); s.arm(R,'L',12,6,24,16); R['neck']=Z(3); R['head']=Z(4)@X(1+2*u); R['spine']=Y(3)@Z(-5)
            if clip=='hold': s.arm(R,'R',158,14,22,0); R['spine']=Y(4); R['head']=Z(8*v[3])@X(3)
            if clip=='go': u=S(w); s.arm(R,'R',34+10*u,52+14*u,52-44*C(w),24); s.arm(R,'L',14,8,28,16); R['head']=Z(6)@X(2-4*u); R['spine']=Z(-5+3*u)
            if clip=='look':
                for q,k in(('L',1),('R',-1)): s.legs(R,q,38+k*7,52+k*5,12,wide=5)
                R['root']=X(6); R['spine']=X(30+2*S(w)); R['chest']=X(12); R['neck']=X(-10); R['head']=X(-14+4*S(2*w))@Z(20*S(w)); s.arm(R,'L',12,52,30,18); s.arm(R,'R',10+4*S(w),64+10*S(w),30+12*C(w),10)
            if clip=='write': s.arm(R,'L',10,24,92,34); s.arm(R,'R',12+1.5*S(4*w),30+2.5*S(5*w),88+3*S(4*w+1),38); u=max(0.,S(w-.9))**2; R['neck']=X(12-10*u); R['head']=X(16-15*u)@Z(3+3*S(w))
        return s.solve(R,sh,True,lift)
OWN=dict(p0=(1,0),p1=(1,0),p2=(.62,1),p3=(1,0),p4=(1,0),p5=(.7,0),p6=(1,0),p7=(.8,0),p8=(1,0),p9=(1,1),p10=(.75,1),rider=(1,0))      # skirt and bag, as in people2.py
G=np.array([[-1,0,0,0],[0,0,1,0],[0,1,0,0],[0,0,0,1]],float)
def lively(M):
    b=open(H+'/out/moves.bin','rb').read(); w,h=np.frombuffer(b[:8],np.int32); pic=np.frombuffer(b[8:],np.float16).reshape(h,w,4).astype(float); assert h==6*OLD,'moves.bin is not the plain one'
    rows=sum(n+1 for _,n in moves.CLIPS); J=len(moves.BONES); out=np.zeros((6*rows,w,4),np.float16); st={}
    for i,k in enumerate(NAMES):
        T=pic[i%6*OLD:(i%6+1)*OLD,i//6*J*3:(i//6+1)*J*3].reshape(OLD,J,3,4); F=np.zeros((OLD,J,4,4)); F[:,:,:3]=T; F[:,:,3,3]=1; Gi=np.linalg.inv(G); B=np.einsum('ij,fbjk,kl->fbil',Gi,F,G)
        # the joints of the resting body: the one point that each joint leaves in place on the limb before it
        rest={}; mp=M[k]['p']; toB=lambda p:np.stack([-p[:,0],p[:,2],p[:,1]],-1); mb=toB(mp); first=np.round(M[k]['c'][:,0]*255).astype(int)//8
        for j,n in enumerate(moves.BONES[:-1]):
            if n=='root': continue
            L=np.linalg.inv(B[:,moves.BONES.index(moves.PARENT[n])])@B[:,j]; A=(np.eye(3)-L[:,:3,:3]).reshape(-1,3); y=L[:,:3,3].ravel(); q=mb[first==j]; near=q.mean(0) if len(q) else rest[moves.PARENT[n]]; e=.02; rest[n]=np.linalg.solve(A.T@A+e*np.eye(3),A.T@y+e*near)
        rest['root']=(rest['thigh.L']+rest['thigh.R'])/2+V(0,.03,.05)
        for q in 'LR': f=mb[first==moves.BONES.index(f'foot.{q}')]; a=f[f[:,1]<f[:,1].min()+.02].mean(0); rest[f'toe.{q}']=V(a[0],a[1]+.01,0)
        r=Lively(rest,skirt=OWN[k][0],bag=bool(OWN[k][1]),seed=sum(map(ord,k)))
        if '--check' in sys.argv: o=moves.Rig(rest,skirt=OWN[k][0],bag=bool(OWN[k][1]),seed=sum(map(ord,k))); print(k,'joints off by',[round(float(np.abs(o.frame(c,.3 if c!='walk' else .25)[:19,:3]-B[at,:19,:3]).max()),3) for c,at in(('walk',141+6),)],{n:rest[n].round(2).tolist() for n in('head','uarm.L','hand.L','shin.L','foot.L')})
        t=r.table(G)
        for a,m in((183,2),(185,2)): t[a:a+m]=T[a:a+m]
        out[i%6*rows:(i%6+1)*rows,i//6*J*3:(i//6+1)*J*3]=t.reshape(rows,J*3,4); st[k]=round(r.stride()['walk'],2)
    open(H+'/out/moves.bin.new','wb').write(np.array([w,6*rows],np.int32).tobytes()+out.tobytes()); print('rows for one person',rows,'strides',st)
if __name__=='__main__':
    M,j=load(plain('assets/models/people.glb')); pic=np.asarray(Image.open(io.BytesIO(plain('assets/tex/people.jpg'))).convert('RGB')).astype(float).copy(); P={k:Person(k,M[k],pic) for k in NAMES}
    lively(M)
    if '--moves' in sys.argv: sys.exit()      # only the moves, for tools/moves.gd
    outfits(P); store({k:P[k].finish() for k in NAMES},j,ROOT+'assets/models/people.glb'); Image.fromarray(pic.astype(np.uint8)).save(ROOT+'assets/tex/people.jpg',quality=93)
