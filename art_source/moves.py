"""How the people move: joints, clips and the table of poses the game's people shader reads. Plain numpy, so it runs quickly.
In Blender's space the model looks along -Y, +X is its left, Z is up."""
import numpy as np, math
BONES=['root','spine','chest','neck','head','clav.L','clav.R','uarm.L','uarm.R','farm.L','farm.R','hand.L','hand.R','thigh.L','thigh.R','shin.L','shin.R','foot.L','foot.R','held']
PARENT=dict(spine='root',chest='spine',neck='chest',head='neck')
for s in 'LR': PARENT.update({f'clav.{s}':'chest',f'uarm.{s}':f'clav.{s}',f'farm.{s}':f'uarm.{s}',f'hand.{s}':f'farm.{s}',f'thigh.{s}':'root',f'shin.{s}':f'thigh.{s}',f'foot.{s}':f'shin.{s}'})
HEAD={'root':'root','spine':'spine04','chest':'spine02','neck':'neck01','head':'head'}
for s in 'LR': HEAD.update({f'clav.{s}':f'clavicle.{s}',f'uarm.{s}':f'upperarm01.{s}',f'farm.{s}':f'lowerarm01.{s}',f'hand.{s}':f'wrist.{s}',f'thigh.{s}':f'upperleg01.{s}',f'shin.{s}':f'lowerleg01.{s}',f'foot.{s}':f'foot.{s}'})
CLIPS=[('idle',32),('phone',32),('talk',32),('sell',24),('hail',16),('walk',24),('run',16),('ride',1),('sit',1)]
def rot(axis,deg):
    a=np.asarray(axis,float); a=a/np.linalg.norm(a); t=math.radians(deg); K=np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]]); return np.eye(3)+math.sin(t)*K+(1-math.cos(t))*K@K
X=lambda d:rot((1,0,0),d); Y=lambda d:rot((0,1,0),d); Z=lambda d:rot((0,0,1),d)
def cyc(t,keys):
    """smooth repeating curve through (time, value) keys"""
    n=len(keys); t%=1
    for i in range(n):
        t0,v0=keys[i]; t1,v1=keys[(i+1)%n]; t1+=(i==n-1); u=t+(1 if t<keys[0][0] else 0)
        if t0<=u<=t1:
            pt,pv=keys[i-1]; pt-=(i==0); nt,nv=keys[(i+2)%n]; nt+=(i+2>=n)
            m0=(v1-pv)/(t1-pt); m1=(nv-v0)/(nt-t0); d=t1-t0; f=(u-t0)/d
            return (2*f**3-3*f*f+1)*v0+(f**3-2*f*f+f)*d*m0+(-2*f**3+3*f*f)*v1+(f**3-f*f)*d*m1
class Rig:
    def __init__(s,heads,skirt=1.0,bag=False,seed=0):
        """heads: rest joint positions by BONES name, plus toe.L and toe.R"""
        s.h={k:np.array(v,float) for k,v in heads.items()}; s.skirt=skirt; s.bag=bag; r=np.random.default_rng(seed); s.v=r.uniform(-1,1,8)
        s.floor=0.0
        for q in 'LR':
            u=s.h[f'farm.{q}']-s.h[f'uarm.{q}']; u/=np.linalg.norm(u); f=s.h[f'hand.{q}']-s.h[f'farm.{q}']; f/=np.linalg.norm(f)
            ax=np.cross(u,f); setattr(s,'u'+q,u); setattr(s,'e'+q,ax/np.linalg.norm(ax)); setattr(s,'f'+q,math.degrees(math.acos(np.clip(u@f,-1,1))))
    def arm(s,R,q,ab=9,fwd=0,flex=18,turn=0):
        """ab: away from the body, fwd: swing forward, flex: elbow bend, turn: rolls the upper arm so a bent elbow points the hand inward"""
        k=1 if q=='L' else -1; u=getattr(s,'u'+q); a0=math.degrees(math.atan2(abs(u[0]),-u[2]))
        R[f'uarm.{q}']=X(-fwd)@Y(k*(a0-ab))@rot(u,k*turn); R[f'farm.{q}']=rot(getattr(s,'e'+q),flex-getattr(s,'f'+q))
    def solve(s,R,shift=(0,0,0),ground=True,lift=0.0):
        M={}
        for b in BONES[:-1]:
            h=s.h[b]; m=np.eye(4); r=R.get(b,np.eye(3)); m[:3,:3]=r; m[:3,3]=h-r@h
            if b=='root': m[:3,3]+=shift
            M[b]=m if b=='root' else M[PARENT[b]]@m
        if ground:
            z=1e9
            for q in 'LR':
                a,t=s.h[f'foot.{q}'],s.h[f'toe.{q}']
                for p in((a[0],a[1]+.05,s.floor),(t[0],t[1],s.floor),((a[0]+t[0])/2,(a[1]+t[1]*2)/3,s.floor)): z=min(z,(M[f'foot.{q}']@np.array([*p,1]))[2])
            for b in M: M[b]=M[b].copy(); M[b][2,3]-=z-s.floor-lift
        hp=s.h['hand.L']; m=np.eye(4); m[:3,3]=(M['hand.L']@np.array([*hp,1]))[:3]-hp; M['held']=m
        return np.array([M[b] for b in BONES])
    def legs(s,R,q,hip,knee,foot,wide=0): k=1 if q=='L' else -1; R[f'thigh.{q}']=X(-hip)@Y(k*(3.5-wide)); R[f'shin.{q}']=X(knee); R[f'foot.{q}']=X(-foot)
    def frame(s,clip,t):
        R={}; w=2*math.pi*t; v=s.v; S=math.sin; C=math.cos; shift=[0,0,0]; lift=0; LA=16 if s.bag else 9
        if clip in('walk','run'):
            run=clip=='run'; g=s.skirt; amp=(30 if run else 21)*g
            for q,p in(('L',t),('R',t+.5)):
                hip=(12 if run else 6)*g+amp*C(2*math.pi*p)
                if run: knee=cyc(p,[(0,22),(.16,38),(.36,20),(.62,95),(.86,40)]); foot=cyc(p,[(0,6),(.2,14),(.4,-22),(.7,-8)])
                else: knee=cyc(p,[(0,4),(.13,15),(.38,5),(.55,30),(.70,56),(.88,14)])*(.6+.4*g); foot=cyc(p,[(0,6),(.08,-5),(.42,9),(.60,-17),(.80,2)])
                s.legs(R,q,hip,knee,foot,wide=0)
                a=-C(2*math.pi*p); bag=s.bag and q=='L'
                if run: s.arm(R,q,12,6+34*a,82+12*a,10)
                else: s.arm(R,q,(LA if q=='L' else 9),(3+(6 if bag else 17)*a),(8 if bag else 20+9*a),12)
            tw=(7 if run else 4.5)*C(w)*g; R['root']=Z(-tw)@Y(2.2*S(w)); R['spine']=X(8 if run else 2)@Z(tw)@Y(-1.6*S(w)); R['chest']=Z(tw*.9); R['neck']=Z(-tw*.5); R['head']=Z(-tw*.4)@X(-5 if run else -1)
            shift[0]=.016*S(w); lift=.045*max(0,-C(2*w+.6)) if run else 0
        elif clip=='ride':
            pass
        else:
            side=.022*S(w+v[0]); shift[0]=side; b=S(2*w); R['root']=Y(1.6*S(w+v[0]))@Z(3*v[1]);
            for q,k in(('L',1),('R',-1)): s.legs(R,q,2+k*3*v[2]+k*1.2*S(w),5+k*2*S(w+v[0])+3*abs(v[2]),0,wide=1.2)
            R['spine']=Y(-1.4*S(w+v[0]))@X(.8*b); R['chest']=X(-1.0*b); look=cyc(t,[(0,4+10*v[3]),(.18,6+12*v[3]),(.30,-26),(.52,-22),(.64,14),(.86,18*v[4])])
            s.arm(R,'L',LA,2+1.5*b,14 if s.bag else 20+4*v[5],14); s.arm(R,'R',9,2-1.5*b,22+5*v[6],14)
            if clip=='idle': R['neck']=Z(look*.35); R['head']=Z(look*.65)@X(2+2*S(w))
            if clip=='phone': s.arm(R,"R",10,26+1.5*S(3*w),106+3*S(4*w),32); R['neck']=X(9); R['head']=X(13+2*S(w))@Z(-6+3*S(w)+(24 if .55<t<.68 else 0)*0)
            if clip=='talk':
                s.arm(R,'R',14+6*S(2*w),20+9*S(3*w),76+24*S(3*w+1),22+16*S(2*w+.5));
                if not s.bag: s.arm(R,'L',12+4*S(2*w+2),12+8*S(2*w+1.4),58+20*S(3*w+2.4),24+12*S(w))
                R['head']=X(3+4*S(4*w))@Z(8*S(w)); R['chest']=Z(4*S(w))
            if clip=='sell':
                for q,p in(('L',0),('R',math.pi)):
                    if s.bag and q=='L': continue
                    s.arm(R,q,12+6*S(w+p),34+12*S(2*w+p),52+18*C(2*w+p),20+18*S(w+p))
                R['spine']=X(9+2*S(w))@Z(7*S(w)); R['head']=X(12)@Z(-9*S(w))
            if clip=='hail': s.arm(R,'R',64+5*S(w),40,24+22*S(w),-20); R['hand.R']=rot(s.eR,-10+30*S(w+.6)); R['head']=Z(8)@X(2); R['spine']=Y(3)@Z(-6)
        return s.solve(R,shift,True,lift)
    def ride(s,seat):
        W={}; w=lambda b,r:W.__setitem__(b,r); R={}
        for q,k in(('L',1),('R',-1)): w(f'thigh.{q}',Z(k*12)@X(-76)); w(f'shin.{q}',X(82)); w(f'uarm.{q}',X(-40)@Y(k*36)); w(f'farm.{q}',X(-2))
        acc={}                                                  # these turns are in the world's axes
        for b in BONES[:-1]:
            P=acc.get(PARENT.get(b),np.eye(3)); r=W.get(b,np.eye(3)); R[b]=P.T@r@P; acc[b]=P@R[b]
        hip=(s.h['thigh.L']+s.h['thigh.R'])/2; return s.solve(R,np.asarray(seat)-hip,False)
    def sit(s,seat):
        """hips on the seat, hands in the lap"""
        R={}
        for q,k in(('L',1),('R',-1)): R[f'thigh.{q}']=X(-86)@Y(k*3.5)@Z(k*(3 if s.skirt<1 else 7)); R[f'shin.{q}']=X(82); s.arm(R,q,12,20+3*s.v[0]+3*k*s.v[1],58+5*k*s.v[2],30)
        R['spine']=X(-3); R['chest']=X(4); R['head']=X(2)@Z(8*s.v[3]); hip=(s.h['thigh.L']+s.h['thigh.R'])/2
        M=s.solve(R,np.asarray(seat)-hip,False); M[-1][:3,3]+=(-.12,-.02,.30); return M
    def table(s,A,seat=(0,.3,.93),chair=(0,0,0)):
        """all clips, each with its first frame again at the end; A brings Blender's space to the game's"""
        I=np.linalg.inv(A); out=[]
        for c,n in CLIPS: out+=[s.ride(seat) if c=='ride' else s.sit(chair) if c=='sit' else s.frame(c,(i%n)/n) for i in range(n+1)]
        return np.einsum('ij,fbjk,kl->fbil',A,np.array(out),I)[:,:,:3].astype(np.float32)
    def stride(s,k=1.0):
        """metres walked in one full cycle, from how fast the lower foot moves back under the body"""
        out={}
        for c in('walk','run'):
            P=[]; n=96
            for i in range(n): M=s.frame(c,i/n); P.append([(M[BONES.index(f'foot.{q}')]@np.array([*s.h[f'foot.{q}'][:2],s.floor,1]))[1:3] for q in 'LR'])
            P=np.array(P); d=[]
            for i in range(n):
                q=int(P[i,1,1]<P[i,0,1]); d.append(P[(i+1)%n,q,0]-P[i,q,0])
            out[c]=float(np.median(d)*n*k)
        return out
