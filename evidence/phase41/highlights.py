"""Short viewing copy of the uncut desktop capture. No change of speed."""
from pathlib import Path
import re
import subprocess
import json
import hashlib

p=Path(__file__).resolve().parent
dist=p.parents[1]/"dist/Phase4.1"
master=dist/"Journey.mp4"
target=dist/"Highlights.mp4"
log=(p/"Journey.txt").read_text("utf8")
assert "PASS MP4 decode" in log
frames={k:int(v) for k,v in re.findall(r"^scene ([\w-]+) t=[\d.]+ frame=(\d+)",log,re.M)}
spans=[("00-title",0,3),("echo-lamp-0",3,11),("echo-mirror-0",2,14),
       ("duel-watcher",1,6),("career-shi",1,5),("echo-tree-0",2,6),
       ("echo-choir-0",2,12),("watch-39",0,6),("saga-13-return",7,8),("victory-chief3",6,8)]
args=["ffmpeg","-v","error","-y","-xerror"]
parts=[]
links=""
clips=[]
for i,(k,back,span) in enumerate(spans):
    start=max(0,frames[k]/10-back) if i else 0
    clips.append(dict(key=k,source_s=start,duration_s=span))
    args+=["-threads","1","-ss",str(start),"-t",str(span),"-i",str(master)]
    parts.append(f"[{i}:v]setpts=PTS-STARTPTS[v{i}]")
    parts.append(f"[{i}:a]asetpts=PTS-STARTPTS,afade=in:d=0.1,afade=out:st={span-.12:.2f}:d=0.12[a{i}]")
    links+=f"[v{i}][a{i}]"
parts.append(links+f"concat=n={len(clips)}:v=1:a=1[v][a]")
args+=["-filter_complex_threads","2","-filter_complex",";".join(parts),"-map","[v]","-map","[a]",
       "-threads","4","-c:v","libx264","-preset","veryfast","-crf","18","-c:a","aac","-movflags","+faststart",str(target)]
subprocess.run(args,check=True,timeout=180)
subprocess.run(["ffmpeg","-v","error","-xerror","-i",str(target),"-f","null","-"],check=True,timeout=120)
details=json.loads(subprocess.check_output(["ffprobe","-v","error","-show_streams","-of","json",str(target)]))
seconds=sum(x['duration_s'] for x in clips)
assert len(details["streams"])==2 and all(abs(float(t['duration'])-seconds)<.2 for t in details['streams'])
result=dict(clips=clips,duration_s=seconds,sha256=hashlib.sha256(target.read_bytes()).hexdigest())
(p/"Highlights.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf8")
print("PASS excerpts",seconds,result['sha256'])
