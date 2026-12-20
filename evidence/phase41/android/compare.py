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
    delta = np.abs(left.astype(np.int16) - right.astype(np.int16))
    print("Maximum channel difference inside pause panel",delta[44:387,124:644].max())
    print("Save text rectangle (148,115)-(399,191) bright pixels identical",
          np.array_equal(left[115:192,148:400,:3].min(axis=2)>130,right[115:192,148:400,:3].min(axis=2)>130))
    print("Save text rectangle differing bright pixels",int(np.count_nonzero(
          (left[115:192,148:400,:3].min(axis=2)>130) != (right[115:192,148:400,:3].min(axis=2)>130))))
