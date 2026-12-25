import numpy as np
try: from PIL import Image
except ImportError: Image=None   # inside Blender
import sys,os; NAME=sys.argv[1]; MORE=int(sys.argv[2]) if len(sys.argv)>2 else 2   # passes over big open patches
L=np.load('street/'+NAME+'_light.npz'); R=np.load('street/'+NAME+'_rects.npz'); a=(L['sky'].astype(np.float32),L['sun'].astype(np.float32))
print([np.percentile(x[x.sum(2)>0],(50,90,99)) for x in a])
im=a[0]*1.0+a[1]*1.0
# smooth sampling noise inside each patch only
for x,y,w,h in zip(R['X'],R['Y'],R['W'],R['H']):
    if w<4 and h<4: continue
    p=im[y:y+h,x:x+w]
    for _ in range(MORE if min(w,h)>50 else 2):
        q=np.pad(p,((1,1),(1,1),(0,0)),'edge'); q=(q[:-2]+2*q[1:-1]+q[2:])/4; p=(q[:,:-2]+2*q[:,1:-1]+q[:,2:])/4
    im[y:y+h,x:x+w]=p
    im[y-1,x:x+w]=p[0]; im[min(y+h,2047),x:x+w]=p[-1]
out=(np.sqrt(im.clip(0,2)/2)*255).astype(np.uint8)
if Image: Image.fromarray(out).save('street/'+NAME+'_light.png')
else:
    import bpy; g=bpy.data.images.new('l',2048,2048); g.colorspace_settings.name='Non-Color'; g.pixels.foreach_set(np.concatenate([out[::-1]/255.,np.ones((2048,2048,1))],2).astype(np.float32).ravel()); g.file_format='PNG'; g.save(filepath=os.path.abspath('street/'+NAME+'_light.png'))
