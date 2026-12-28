"""Compress the captured viewport, preserving wall time, into four silent MP4s.
Usage: python3 tools/film59.py FFMPEG OUTPUT_OF_CAPTURE59 NEW_DIR
"""
import csv
import json
import subprocess
import sys
from pathlib import Path

ff, root, out = sys.argv[1:]
root, out = Path(root).resolve(), Path(out).resolve()
out.mkdir(parents=True, exist_ok=False)
summary = json.loads((root/"summary.json").read_text())
assert summary["verified"] and summary["wall_ms"] >= 7200000
times = [int(r["ms"]) for r in csv.DictReader((root/"frames.csv").open())]
assert times[0] == 0 and len(times) == summary["frames"]
times.append(summary["wall_ms"])
assert all(b>a for a,b in zip(times,times[1:]))
edges = [0] + [next(i for i,t in enumerate(times) if t>=n*1800000) for n in range(1,4)] + [len(times)-1]
parts=[]
for j,(a,b) in enumerate(zip(edges,edges[1:]),1):
    name = "Journey59-%02d.mp4"%j
    timeline=out/("part%d.ffconcat"%j)
    def entry(n):
        path=root/"frames"/("%06d.jpg"%n)
        assert path.stat().st_size>0
        return "file '%s'\n"%path.as_posix().replace("'","'\\''")
    timeline.write_text("ffconcat version 1.0\n"+"".join(
        entry(i)+"duration %.3f\n"%((times[i+1]-times[i])*.001) for i in range(a,b))+entry(b-1))
    target=out/name
    subprocess.run([ff,"-hide_banner","-loglevel","error","-xerror","-safe","0","-f","concat","-i",timeline,
        "-vf","fps=6,scale=864:486:flags=lanczos,format=yuv420p","-an","-c:v","libx264","-threads","3",
        "-b:v","320k","-maxrate","375k","-bufsize","750k","-preset","fast","-movflags","+faststart",target],check=True)
    assert 0<target.stat().st_size<100*1024**2
    subprocess.run([ff,"-loglevel","error","-xerror","-i",target,"-f","null","-"],check=True)
    parts.append(dict(name=name,begin_ms=times[a],end_ms=times[b],source_frames=b-a,size=target.stat().st_size))
    print(parts[-1],flush=True)
(out/"movie.json").write_text(json.dumps(parts,indent=2)+"\n")
