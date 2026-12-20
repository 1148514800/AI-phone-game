from pathlib import Path
import numpy as np
from PIL import Image
def pause_details(a,b):
    left=np.asarray(Image.open(a))
    right=np.asarray(Image.open(b))
    diff=np.any(left!=right,axis=2)
    y,x=np.nonzero(diff)
    print("Different pixels",len(y),"of",diff.size)
    print("Pause panel rectangle (124,44)-(643,386) pixels identical",not diff[44:387,124:644].any())
    if len(y): print("Bounds x",x.min(),x.max(),"y",y.min(),y.max())
