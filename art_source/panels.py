from PIL import Image,ImageDraw,ImageFilter,ImageChops
def make(out,span,paths,stripe=None):
    A=Image.new('RGB',(1024,512),(255,255,255)); w,h=1024,512
    L=Image.new('L',(w,h),0); d=ImageDraw.Draw(L); X=lambda y:(span/2-y)/span*w; Z=lambda z:h-z/(span/2)*h
    for p in paths: d.line([(X(a),Z(b)) for a,b in p],fill=255,width=3,joint='curve')
    L=L.resize((512,256),Image.LANCZOS); im=Image.new('RGB',(512,256),(255,255,255))
    if stripe: q=ImageDraw.Draw(im); [q.rectangle((0,256-b/(span/2)*256,512,256-a/(span/2)*256),fill=c) for a,b,c in stripe]
    im=Image.composite(Image.new('RGB',im.size,(18,18,18)),im,L)
    dust=Image.new('L',im.size,0); px=dust.load()
    for y in range(256):
        z=(256-y)/256*span/2; v=int(max(0,1-(z-.25)/.6)**2*110) if z>.25 else 110
        for x in range(512): px[x,y]=v
    im=Image.composite(Image.new('RGB',im.size,(150,112,86)),im,dust); A.paste(im,(0,0)); A.paste(im.transpose(Image.FLIP_LEFT_RIGHT),(512,0)); A.save(out,quality=92)
O='/home/user/art/out/'
make(O+'pan_car.jpg',5,[[(.86,.93),(.92,.6),(.86,.34),(-.95,.34)],[(-.255,1.36),(-.255,.34)],[(-1.0,.98),(-.98,.72),(-.95,.6)],[(.05,.84),(-.13,.84)],[(-1.02,.84),(-.86,.84)],[(1.3,.86),(2.0,.76)]])
make(O+'pan_suv.jpg',5,[[(.98,1.1),(1.0,.8),(.95,.48),(-.95,.48)],[(-.03,1.65),(-.03,.48)],[(-1.01,1.65),(-1.01,.75)],[(.18,1.0),(.0,1.0)],[(-.95,1.0),(-.78,1.0)]])
make(O+'pan_bus.jpg',10.4,[[(3.85,2.6),(3.85,.4)],[(4.7,2.6),(4.7,.4)],[(-4.8,.75),(4.7,.75)]]+[[(x,.75),(x,.38)] for x in(-4,-1.4,0,1.4)],[(1.05,1.22,(255,205,40)),(.4,.72,(90,90,96))])
make(O+'pan_lorry.jpg',7.6,[[(3.4,1.3),(3.42,.95)],[(2.25,2.3),(2.25,.75)],[(2.5,1.2),(2.32,1.2)]])
