"""Read back the desk and spout locations in the untouched viewport captures."""
from pathlib import Path
from PIL import Image
import json
root=Path(__file__).resolve().parent
desk=(328,240,336,15)
spout=(967,384,12,30)
crowd=(532,331,336,15)

def sample(frame,region):
    x,y,w,h=region
    return [frame.getpixel((i,j))[:3] for j in range(y,y+h) for i in range(x,x+w)]

def changes(a,b,region):
    return sum(p!=q for p,q in zip(sample(a,region),sample(b,region)))

def compare(rev):
    path=root/rev
    off,on,group=[Image.open(path/('desk_'+state+'.png')) for state in ('closed','open','group')]
    assert all(frame.size==(1280,720) for frame in (off,on,group))
    return {
        'desk_RGB_60d6ec_before_valve':sample(off,desk).count((96,214,236)),
        'desk_RGB_60d6ec_after_valve':sample(on,desk).count((96,214,236)),
        'crowd_RGB_60d6ec_after_valve':sample(group,crowd).count((96,214,236)),
        'desk_changed_pixels':changes(off,on,desk),
        'spout_changed_pixels':changes(off,on,spout)
    }

def main():
    result={'rect_xywh':{'desk':desk,'spout':spout,'crowd':crowd}}
    for rev in ('a4c9237','393921f','9c599e7'):
        result[rev]=compare(rev)
    print(json.dumps(result,indent=2))
    for rev in ('a4c9237','393921f'):
        assert result[rev]['desk_RGB_60d6ec_after_valve']>2500
        assert result[rev]['crowd_RGB_60d6ec_after_valve']>800
    current=result['9c599e7']
    assert current['desk_RGB_60d6ec_after_valve']==0
    assert current['crowd_RGB_60d6ec_after_valve']==0
    assert current['desk_changed_pixels']==0 and current['spout_changed_pixels']>0
if __name__=='__main__': main()
