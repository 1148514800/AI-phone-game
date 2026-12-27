"""python tools/eyes575.py "[[1.5,200,450,70,0],[0.2,1160,600]]" """
from pathlib import Path
import os,sys,time,json
p=Path(os.environ['TEMP'])/'MT575'/os.environ.get('MT_BLIND','eyes')
i=len(list(p.glob("*.ready")))-1
if len(sys.argv)>1:
    a=json.loads(sys.argv[1])
    assert i>=0 and all(len(c) in (1,3,5,7) for c in a)
    f=p/f"{i:03}.json"
    assert not f.exists()
    f.with_suffix(".tmp").write_text(json.dumps(a))
    f.with_suffix(".tmp").rename(f)
    if not a: sys.exit()
    i+=1
    for _ in range(900):
        if (p/f"{i:03}.ready").exists(): break
        time.sleep(.1)
    else: raise RuntimeError("no next image")
print(p/f"{i:03}.jpg")
