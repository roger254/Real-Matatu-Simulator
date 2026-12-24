from PIL import Image
# cell: colour, roughness, metallic
P=dict(glass=((14,18,21),.06,.55),black=((17,17,18),.55,0),chrome=((205,208,212),.12,1),lamp=((168,176,184),.08,.5),tail=((120,8,8),.12,.2),amber=((214,104,12),.15,.1),
 rubber=((22,22,23),.88,0),rim=((168,171,176),.34,.85),dark=((7,7,8),.9,0),white=((232,232,228),.35,0),yellow=((236,178,8),.35,0),red=((160,16,14),.3,0),blue=((40,120,220),.2,0),pink=((210,50,140),.2,0),grille=((26,27,29),.35,.3),plate=((236,196,40),.45,0))
from vlib_cells import CELLS
c=Image.new('RGB',(64,64)); o=Image.new('RGB',(64,64))
for i,k in enumerate(CELLS):
    b=(i%4*16,i//4*16,i%4*16+16,i//4*16+16); col,r,m=P[k]; c.paste(col,b); o.paste((255,int(r*255),int(m*255)),b)
c.save('/home/user/art/out/trim_col.png'); o.save('/home/user/art/out/trim_orm.png')
