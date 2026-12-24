"""Shop signs (street/signs.jpg): 16 printed boards, 2 columns x 8 rows, 1024x128 each."""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np,random,subprocess
random.seed(4); rs=np.random.RandomState(4)
def f(name,sz):
    p=subprocess.run(['fc-match','-f','%{file}',name],capture_output=True,text=True).stdout; return ImageFont.truetype(p,sz)
S=[('NAIVAS'.replace('NAIVAS','TUMAINI')+' SUPERMARKET','Bei Nafuu Kila Siku',(196,24,30),(255,255,255),(255,205,0)),
('AFYA BORA CHEMIST','Pharmacy  |  Lab  |  Clinic 1st Floor',(250,250,248),(0,110,60),(200,20,30)),
('MWANGAZA ELECTRONICS','TVs  Radios  Phones  Repairs',(16,38,96),(255,255,255),(255,190,0)),
('Mama Njeri Hotel','Chai  Chapati  Nyama Choma  Ugali',(120,16,16),(255,226,130),(255,255,255)),
('KINYOZI SAFI','Executive Barber & Salon',(18,18,20),(240,240,240),(214,30,40)),
('SIMU POINT','Phones, Screens, Chargers, Airtime',(0,128,74),(255,255,255),(255,214,0)),
('JAMBO FASHIONS','Ladies & Gents Wear. Wholesale / Retail',(233,228,214),(140,20,90),(40,40,40)),
('UMOJA HARDWARE','Paint  Cement  Timber  Plumbing',(250,196,0),(20,20,20),(180,20,20)),
('ELIMU BOOKSHOP','Textbooks  Stationery  Photocopy  Printing',(20,84,160),(255,255,255),(255,230,120)),
('RAHA CYBER & PRINTING','Internet  Scanning  Lamination',(240,242,244),(20,60,150),(230,90,0)),
('PENDO BAKERY','Mkate Safi  Keki  Maandazi',(94,50,22),(255,238,205),(255,190,90)),
('MAISHA SACCO SOCIETY','Save. Borrow. Grow.',(0,66,52),(255,255,255),(240,190,40)),
('BIDII SHOES & BAGS','Original Quality. Fair Prices',(30,30,34),(255,150,0),(230,230,230)),
('SOKO MILLERS OUTLET','Unga  Mchele  Sukari  Mafuta',(214,220,205),(30,90,40),(190,30,20)),
('ZURI BEAUTY SHOP','Hair  Cosmetics  Braiding Upstairs',(205,40,110),(255,255,255),(255,220,230)),
('PAMOJA BUTCHERY','Fresh Beef  Goat  Kuku',(245,245,242),(190,16,24),(30,30,30))]
A=Image.new('RGB',(2048,1024))
fonts=['Liberation Sans Narrow:bold','Noto Sans:bold','Carlito:bold','DejaVu Sans Condensed:bold','FreeSerif:bold','Caladea:bold']
for i,(t,sub,bg,fg,ac) in enumerate(S):
    im=Image.new('RGB',(1024,128),bg); d=ImageDraw.Draw(im); k=i%4
    if k==0: d.rectangle([0,104,1024,128],fill=ac)
    if k==1: d.polygon([(0,0),(150,0),(105,128),(0,128)],fill=ac); d.polygon([(1024,0),(900,0),(945,128),(1024,128)],fill=ac)
    if k==2: d.rectangle([4,4,1019,123],outline=ac,width=5)
    if k==3: d.rectangle([0,0,1024,12],fill=ac); d.rectangle([0,116,1024,128],fill=ac)
    # simple round emblem
    x0=28
    if k!=1: d.ellipse([24,20,108,104],fill=ac); d.ellipse([32,28,100,96],fill=bg); d.text((66,62),t[0],font=f(fonts[1],52),fill=fg,anchor='mm'); x0=128
    else: x0=170
    w=(890 if k==1 else 1000)-x0; sz=74; F=fonts[i%len(fonts)]
    while f(F,sz).getlength(t)>w: sz-=2
    ft=f(F,sz)
    d.text((x0+w/2+3,51),t,font=ft,fill=tuple(int(c*.45) for c in bg),anchor='mm'); d.text((x0+w/2,48),t,font=ft,fill=fg,anchor='mm')
    d.text((x0+w/2,100 if k!=0 else 116),sub,font=f(fonts[2],25 if k!=0 else 23),fill=(ac if k!=0 else bg),anchor='mm')
    a=np.asarray(im).astype(np.float32)
    # sun fading, streaks and grime from the top edge
    streak=np.asarray(Image.fromarray((rs.rand(1,256)*255).astype(np.uint8)).resize((1024,1),3)).astype(np.float32)/255
    yy=np.linspace(0,1,128)[:,None]
    g=.86+.14*np.clip(yy*2.2-streak*.6,0,1); n=np.asarray(Image.fromarray((rs.rand(32,256)*255).astype(np.uint8)).resize((1024,128),3)).astype(np.float32)/255
    a=(a*.9+14)*g[...,None]*(.94+.1*n[...,None]); A.paste(Image.fromarray(a.clip(0,255).astype(np.uint8)),((i%2)*1024,(i//2)*128))
A.save('street/signs.jpg',quality=94)
