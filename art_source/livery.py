from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageChops
import random,glob,sys,math
random.seed(4)
FD='/usr/share/fonts'; fonts=glob.glob(FD+'/**/*.ttf',recursive=True)
def font(n,pref=('LiberationSans-BoldItalic','DejaVuSans-BoldOblique','DejaVuSans-Bold')):
    for p in pref:
        for f in fonts:
            if p in f: return ImageFont.truetype(f,n)
    return ImageFont.load_default(n)
S=2 # supersample
def side(flip,base,c1,c2,name,sacco):
    """1024x512 = 5 m x 2.5 m, front on the left"""
    w,h=1024*S,512*S; im=Image.new('RGB',(w,h),base); d=ImageDraw.Draw(im); px=lambda m:m/5*w; pz=lambda z:h-z/2.5*h
    # sweeping bands rising to the back
    def band(z0,z1,t0,t1,col):
        top=[];bot=[]
        for i in range(61):
            f=i/60; x=px(.15+f*4.7); e=f*f*(3-2*f); top.append((x,pz(z0+(z1-z0)*e+(t0+(t1-t0)*e)/2))); bot.append((x,pz(z0+(z1-z0)*e-(t0+(t1-t0)*e)/2)))
        d.polygon(top+bot[::-1],fill=col)
    band(.42,1.25,.10,.95,c1); band(.36,.72,.04,.34,c2); band(.52,1.72,.015,.05,(240,240,236)); band(.62,1.98,.01,.10,c2)
    # yellow PSV line, required on the real thing
    d.rectangle((0,pz(1.075),w,pz(.965)),fill=(240,184,12)); d.rectangle((0,pz(1.08),w,pz(1.072)),fill=(30,30,30)); d.rectangle((0,pz(.968),w,pz(.96)),fill=(30,30,30))
    f=font(int(.30*h/2.5)); tw=d.textlength(name,font=f); d.text((px(2.72)-tw/2,pz(.90)),name,font=f,fill=(248,248,244),stroke_width=int(3*S),stroke_fill=(16,16,18))
    f=font(int(.07*h/2.5),('DejaVuSans-Bold',)); d.text((px(1.25)-d.textlength(sacco,font=f)/2,pz(1.055)),sacco,font=f,fill=(20,20,20))
    d.text((px(3.9),pz(1.055)),'14 PASSENGERS',font=f,fill=(20,20,20))
    im=im.resize((1024,512),Image.LANCZOS); 
    # door gaps
    lines=Image.new('L',(1024*2,512*2),0); q=ImageDraw.Draw(lines); PX=lambda y:(2.5-y)/5*2048; PZ=lambda z:1024-z/2.5*1024
    def path(p): q.line([(PX(a),PZ(b)) for a,b in p],fill=255,width=4,joint='curve')
    path([(.82,1.95),(.82,.42),(1.05,.36)]); path([(1.86,1.16),(1.90,.80),(1.86,.74)]); path([(1.86,1.16),(1.36,1.83),(.82,1.86)])
    path([(-.235,1.88),(-.235,.42),(.82,.40)]); path([(-.235,1.06),(-2.2,1.06)]); path([(-2.20,1.9),(-2.20,.5)])
    q.rounded_rectangle((PX(-1.75),PZ(.92),PX(-1.98),PZ(.70)),14,outline=255,width=4) if not flip else None
    lines=lines.resize((1024,512),Image.LANCZOS); soft=lines.filter(ImageFilter.GaussianBlur(2.2)).point(lambda a:min(255,int(a*1.1)))
    im=Image.composite(Image.new('RGB',im.size,(8,8,9)),im,ImageChops.lighter(lines.point(lambda a:int(a*.9)),soft.point(lambda a:int(a*.45))))
    # road dust, heavier at the sills
    dust=Image.new('L',(1024,512),0); p=dust.load()
    n=Image.effect_noise((128,64),90).resize((1024,512),Image.BICUBIC).load()
    for y in range(512):
        z=(512-y)/512*2.5; a=max(0,1-(z-.28)/.55)
        for x in range(1024): p[x,y]=int(max(0,min(1,a*a*(.45+.55*n[x,y]/255)))*150)
    im=Image.composite(Image.new('RGB',im.size,(126,88,62)),im,dust)
    return im
def sheet(out,base,c1,c2,name,sacco,plate,dest):
    A=Image.new('RGB',(2048,1024),base); L=side(False,base,c1,c2,name,sacco); A.paste(L,(0,0))
    # right side: same design with the front on the right, so mirror art but not words
    def mirrored():
        im=side(True,base,c1,c2,'',''); im=im.transpose(Image.FLIP_LEFT_RIGHT); d=ImageDraw.Draw(im)
        y=512; f=font(int(.30*512/2.5)); cx=1024-2.72/5*1024; d.rectangle((0,0,0,0)); d.text((cx-d.textlength(name,font=f)/2,512-.90/2.5*512),name,font=f,fill=(248,248,244),stroke_width=3,stroke_fill=(16,16,18))
        d.rectangle((60,512-1.072/2.5*512,300,512-.97/2.5*512),fill=(240,184,12)); f=font(14,('DejaVuSans-Bold',)); d.text((1024-1.25/5*1024-60,512-1.055/2.5*512),sacco,font=f,fill=(20,20,20)); return im
    A.paste(mirrored(),(1024,0)); d=ImageDraw.Draw(A)
    pz=lambda z:1024-z/2.2*512
    # front (0-512) and back (512-1024)
    f=font(38); d.text((256-d.textlength(name,font=f)/2,pz(1.13)),name,font=f,fill=(245,245,240),stroke_width=2,stroke_fill=(15,15,17))
    d.polygon([(512,pz(.55)),(1024,pz(1.0)),(1024,pz(1.32)),(512,pz(.8))],fill=c1); d.polygon([(512,pz(.5)),(1024,pz(.72)),(1024,pz(.86)),(512,pz(.56))],fill=c2)
    d.rectangle((512,pz(1.055),1024,pz(.97)),fill=(240,184,12))
    f=font(46); d.text((768-d.textlength(name,font=f)/2,pz(1.235)),name,font=f,fill=(248,248,244),stroke_width=3,stroke_fill=(15,15,17))
    d.line((768-175,pz(1.95),768-175,pz(.6)),fill=(10,10,11),width=3); d.line((768+175,pz(1.95),768+175,pz(.6)),fill=(10,10,11),width=3); d.line((593,pz(.6),943,pz(.6)),fill=(10,10,11),width=3)
    # rear window (seats and heads seen through dark glass, sticker across the top) and two side windows
    def pane(x,y,w,h,rows,text=None,seed=1):
        r=random.Random(seed); K=2; g=Image.new('RGB',(w*K,h*K)); q=ImageDraw.Draw(g)
        for j in range(h*K): t=j/(h*K); c=int(30-18*t); q.line((0,j,w*K,j),fill=(c,c+3,c+5))
        q.rectangle((w*K*.08,h*K*.10,w*K*.92,h*K*.42),fill=(66,74,80)) if text else q.rectangle((0,h*K*.12,w*K,h*K*.5),fill=(52,58,62))
        for i in range(rows):
            cx=(i+.5)/rows*w*K; sw=w*K/rows*.40
            if r.random()<.75:
                sk=r.choice([(38,24,18),(30,19,14),(46,30,22)]); hr=sw*.42; q.ellipse((cx-hr,h*K*.30,cx+hr,h*K*.30+hr*2.5),fill=sk); q.ellipse((cx-hr*1.05,h*K*.28,cx+hr*1.05,h*K*.28+hr*1.4),fill=(10,9,9))
            q.rounded_rectangle((cx-sw,h*K*.56,cx+sw,h*K*1.2),int(sw*.3),fill=(58,24,22)); q.rounded_rectangle((cx-sw*.5,h*K*.44,cx+sw*.5,h*K*.60),int(sw*.2),fill=(50,20,19)); q.line((cx-sw*.8,h*K*.62,cx+sw*.8,h*K*.62),fill=(96,44,38),width=3)
        g=g.filter(ImageFilter.GaussianBlur(2.2)); q=ImageDraw.Draw(g)
        if text:
            q.rectangle((0,0,w*K,h*K*.34),fill=c1); q.rectangle((0,h*K*.34,w*K,h*K*.365),fill=c2); f=font(int(h*K*.17)); q.text((w*K/2-q.textlength(text,font=f)/2,h*K*.125),text,font=f,fill=(250,214,60),stroke_width=2,stroke_fill=(10,10,10))
        for k in range(1,16) if text else []: q.line((0,h*K*(.38+k*.038),w*K,h*K*(.38+k*.038)),fill=(34,30,28),width=1)
        A.paste(g.resize((w,h),Image.LANCZOS),(x,y))
    pane(1540,604,500,232,4,'MUNGU MBELE' if name=='BOSS WA STAGE' else 'GOD IS ABLE'); pane(1540,840,246,74,2,None,3); pane(1794,840,246,74,2,None,7)
    # plate
    x0,y0=int(.76*2048),int(1024-.10*1024); d.rectangle((x0-12,y0-8,x0+int(.2*2048)+12,1024),fill=(238,196,42)); f=font(66,('DejaVuSans-Bold',)); d.text((x0+.1*2048-d.textlength(plate,font=f)/2,y0+4),plate,font=f,fill=(14,14,14))
    A.save(out,quality=93)
O='/home/user/art/out/'
sheet(O+'livery_player.jpg',(150,12,14),(22,22,26),(242,146,16),'BOSS WA STAGE','KASA SACCO','KMT 254B','')
sheet(O+'livery_a.jpg',(26,34,92),(110,20,120),(20,170,190),'NYOTA','THIKA RD SACCO','KDA 318K','')
sheet(O+'livery_b.jpg',(226,226,222),(24,110,70),(200,30,30),'MSAFIRI','KASA SACCO','KCX 907T','')
sheet(O+'livery_c.jpg',(18,18,20),(120,12,16),(230,190,30),'SIMBA','THIKA RD SACCO','KDG 552M','')
