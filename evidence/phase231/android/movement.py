"""Estimate camera translation from non-UI pixels, no screenshot editing.
Run python tmp/mobile231/movement.py <folder/02-inn.png> <folder/03-walk.png>.
"""
from pathlib import Path
import sys
from PIL import Image
import numpy as np
from scipy import ndimage,signal
def background(p):
 a=np.asarray(Image.open(p).convert('L'),dtype=np.float32)
 h,w=a.shape
 y,x=np.mgrid[0:h,0:w]
 x=x/w
 y=y/h
 keep=(y>.225)&(y<.78)&(x>.064)&(x<.905)&((x>.22)|(y<.57))&((x<.76)|(y<.53))&((x<.44)|(x>.56)|(y<.39)|(y>.6))
 # Exclude stationary speech cards as well as controls. A large pan leaves less vertical overlap.
 keep &= ~((y>.22)&(y<.39)&(x>.25)&(x<.75))
 edges=ndimage.gaussian_filter(a,.7)-ndimage.gaussian_filter(a,2.5)
 return keep*edges,keep
def measure(original,after):
 a,ma=background(original)
 b,mb=background(after)
 h,w=a.shape
 c=signal.fftconvolve(b,a[::-1,::-1],mode='full')
 v1=signal.fftconvolve(b*b,ma[::-1,::-1].astype(np.float32))
 v2=signal.fftconvolve(mb.astype(np.float32),(a*a)[::-1,::-1])
 samples=signal.fftconvolve(mb.astype(np.float32),ma[::-1,::-1].astype(np.float32))
 corr=c/np.sqrt(np.maximum(v1*v2,1))
 corr[samples<.20*ma.sum()]=-1
 iy,ix=np.unravel_index(corr.argmax(),corr.shape)
 dx=ix-w+1
 dy=iy-h+1
 print(Path(original).name,'->',Path(after).name,'background drift px',dx,dy,'normalized correlation',round(float(corr[iy,ix]),4),'zero-offset',round(float(corr[h-1,w-1]),4),'overlap pixels',round(samples[iy,ix]))
 print('Camera follows player with 48 units per tile @1280x720. Approx. player delta tiles',round(-dx*1280/w/48,2),round(-dy*1280/w/48,2))
if __name__=='__main__':measure(*sys.argv[1:])
