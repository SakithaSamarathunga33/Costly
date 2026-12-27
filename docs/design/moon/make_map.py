"""Mixes the moon surface for the app: soft violet shapes (moon_map_soft.png)
with the fine craters of moon_map.png. Run from the repository root."""
import cv2,numpy as np
from PIL import Image
L=np.array([.114,.587,.299],np.float32)
def rd(f):
    g=cv2.imread('docs/design/moon/'+f).astype(np.float32)@L
    w=90;t=np.linspace(0,1,w)[None];o=g[:,w:].copy();o[:,-w:]=g[:,-w:]*(1-t)+g[:,:w]*t
    return cv2.resize(o,(1600,800),interpolation=cv2.INTER_AREA)
def blur(a,s):
    p=120;b=np.hstack([a[:,-p:],a,a[:,:p]]);return cv2.GaussianBlur(b,(0,0),s)[:,p:-p]
norm=lambda a:(a-a.mean())/a.std()
real,soft=rd('moon_map.png'),rd('moon_map_soft.png')
base=0.72*norm(blur(real,7))+0.38*norm(blur(soft,3))
fine=cv2.GaussianBlur(real,(0,0),.9)-blur(real,9)
fine=np.tanh(fine/22)          # tame the brightest specks
a=178+base*29+fine*23
print(a.mean(),np.percentile(a,[1,50,99]))
Image.fromarray(np.repeat(np.clip(a,0,255)[...,None],3,2).astype(np.uint8)).save('assets/images/home/moon_map.webp','WEBP',quality=88,method=6)
