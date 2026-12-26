"""Windows: compare imported game directories in alternating order.
python tools/profile574.py GODOT_EXE TEMP_ROOT   (base/game and candidate/game)
"""
from pathlib import Path
import subprocess, sys, json, statistics, time, ctypes, ctypes.wintypes as wt
engine=Path(sys.argv[1]).resolve()
label=sys.argv[3] if len(sys.argv)>3 else ""
root=Path(sys.argv[2]).resolve()
bench=Path(__file__).with_name("bench574.gd").resolve()
fixture=bench.parents[1]/"evidence/phase52/harbor51.sav"
data=[]
for name in ("baseA","candidateA","candidateB","baseB","baseC","candidateC"):
    dest=root/(label+name)
    if dest.exists(): raise FileExistsError(dest)
    args=[str(engine),"--path",str(root/name[:-1]/"game"),"--resolution","1280x720","--audio-driver","Dummy",
          "--log-file",str(root/(label+name+".log")),"--disable-vsync","--fixed-fps","60","--script",str(bench),"--",str(dest),str(fixture)]
    print(name,flush=True)
    begin=time.monotonic()
    with subprocess.Popen(args,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL) as proc:
        proc.wait(timeout=270)
        end=time.monotonic()
        times=[ctypes.c_uint64() for _ in range(4)]
        assert ctypes.windll.kernel32.GetProcessTimes(wt.HANDLE(int(proc._handle)),*[ctypes.byref(t) for t in times])
        cpu=(times[2].value+times[3].value)*1e-7
        assert proc.returncode==0
    rows=[json.loads(row) for row in (dest/"frames.jsonl").read_text(encoding="utf8").splitlines()]
    assert len(rows)==6 and all(not r["page"] for r in rows[2:])
    assert not any(x in (root/(label+name+".log")).read_text(encoding="utf8") for x in ("ERROR:","WARNING:"))
    data.append(dict(name=name,wall_s=round(end-begin,4),cpu_s=round(cpu,4),device=rows[0],scenes=rows[1:]))
    (root/(label+"profile.json")).write_text(json.dumps(data,indent=1),encoding="utf8")
    print([(r["scene"],r["ms"][:3],r["draw"][0]) for r in rows[1:]],flush=True)
