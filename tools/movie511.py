"""Encode the uninterrupted viewport samples with their original timestamps. No speed-up or audio."""
from pathlib import Path
import csv, hashlib, json, statistics, subprocess, sys
from collections import Counter
run=Path(sys.argv[1]).resolve()
movie=Path(sys.argv[2]).resolve()
dest=Path(sys.argv[3])
data=json.loads((run/"summary.json").read_text(encoding="utf8"))
events=data["outcomes"]
with (run/"frames.csv").open(encoding="utf8") as f:
    frames=list(csv.DictReader(f))
assert all(int(row["frame"])==i and (run/"frames"/f"{i:06d}.jpg").exists() for i,row in enumerate(frames))
assert data["verified"] and data["wall_ms"]>=465000 and len(frames)==data["frames"]
assert bool(data["live"])==bool(events) and all(row["mode"]=="cloud" for row in events)
ms=[int(r["ms"]) for r in frames]
gaps=[b-a for a,b in zip(ms,ms[1:])]
assert min(gaps)>0 and max(gaps)==data["max_gap_ms"]
assert max(gaps)<10000, "Document recorder stall before publishing"
assert abs(len(frames)/6-data["wall_ms"]/1000)<.5
# Variable-rate H.264. Keep stalls and catch-up frames exactly as observed.
playlist=run/"session.ffconcat"
playlist.write_text("ffconcat version 1.0\n"+"".join(
    f"file 'frames/{j:06d}.jpg'\noption framerate 1000\nduration {gap/1000:.3f}\n"
    for j,gap in enumerate(gaps+[max(1,data["wall_ms"]-ms[-1])])),encoding="ascii")
subprocess.run(["ffmpeg","-loglevel","error","-y","-f","concat","-safe","0","-i",str(playlist),
                "-fps_mode","vfr","-enc_time_base","1:1000",                "-an","-c:v","libx264","-preset","medium","-threads","8","-pix_fmt","yuv420p",
                "-crf","24","-maxrate","1350k","-bufsize","2400k","-movflags","+faststart",str(movie)],check=True)
subprocess.run(["ffmpeg","-v","error","-xerror","-i",str(movie),"-f","null","-"],check=True)
stream=json.loads(subprocess.check_output(["ffprobe","-v","error","-select_streams","v:0","-show_entries",
                    "stream=width,height,duration,nb_frames,avg_frame_rate,codec_name","-of","json",str(movie)]))["streams"][0]
timestamps=sorted(round(float(v)*1000) for v in subprocess.check_output(
    ["ffprobe","-v","error","-select_streams","v:0","-show_entries","packet=pts_time","-of","csv=p=0",str(movie)]).decode().splitlines())
assert timestamps==[t-ms[0] for t in ms]
assert abs(float(stream["duration"])-data["wall_ms"]/1000)<.5
assert int(stream["nb_frames"])==len(frames) and movie.stat().st_size<104857600
times=sorted(o["latency_ms"] for o in events)
info={"all_pts_verified":True,"longest_gap_ms":max(gaps),"sample_count":len(frames),"stream":stream,"bytes":movie.stat().st_size,
      "sha256":hashlib.sha256(movie.read_bytes()).hexdigest(),"wall_ms":data["wall_ms"],
      "live":data["live"],"latency_ms":{"median":statistics.median(times),"max":max(times)} if times else None,"usage":data["usage"],
      "reasons":Counter(o["reason"] for o in events),"actors":Counter(o["actor"] for o in events),
      "kinds":Counter(o["kind"] for o in events),"accepted":data["accepted"]}
dest.mkdir(exist_ok=True,parents=True)
for name in ["summary.json","events.jsonl","frames.csv"]:
    raw=(run/name).read_bytes()
    assert b"sk-" not in raw.lower() and b"Authorization: Bearer" not in raw
    (dest/name).write_bytes(raw)
(dest/"movie.json").write_text(json.dumps(info,indent=2),encoding="utf8")
print(json.dumps(info,indent=2))
