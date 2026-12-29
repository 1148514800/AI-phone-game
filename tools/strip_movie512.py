"""Turn the isolated strip512 viewport into a silent 10 Hz recording, at simulation speed."""
import hashlib,json,subprocess,sys
from pathlib import Path
for slot in sys.argv[2:]:
    w=Path(sys.argv[1])
    label={"A":"Kiln","B":"After","C":"Forest","D":"Coast"}[slot]
    f=w/("review"+slot)
    dst=Path("evidence/phase512/replay")
    dst.mkdir(exist_ok=True,parents=True)
    raw=(f/"replay.json").read_bytes()
    rows=json.loads(raw)
    assert rows[-1]["seq"]==len(rows)-1
    frames=sorted((f/"frames").glob("*.jpg"))
    assert len(frames)>100 and all(x.name==f"{i:06d}.jpg" for i,x in enumerate(frames))
    assert abs(rows[-1]['seconds']-len(frames)/10)<.11
    movie=w/(label+"512.mp4")
    subprocess.run(["ffmpeg","-loglevel","error","-y","-framerate","10","-i",str(f/"frames/%06d.jpg"),"-an",
                    "-c:v","libx264","-preset","fast","-threads","3","-pix_fmt","yuv420p","-crf","22",
                    "-maxrate","1700k","-bufsize","3200k","-movflags","+faststart",str(movie)],check=True)
    subprocess.run(["ffmpeg","-loglevel","error","-xerror","-i",str(movie),"-f","null","-"],check=True)
    stream=json.loads(subprocess.check_output(["ffprobe","-v","error","-select_streams","v:0","-show_entries",
        "stream=width,height,duration,nb_frames,avg_frame_rate,codec_name","-of","json",str(movie)]))["streams"][0]
    assert int(stream["nb_frames"])==len(frames) and movie.stat().st_size<104857600
    meta=dict(file=movie.name,sha256=hashlib.sha256(movie.read_bytes()).hexdigest(),size=movie.stat().st_size,
              observations=len(rows),source="9c599e71d9511320dc49a9fedd25350bf7a51fb8",
              input={"A":"pilgrim","B":"season","C":"pilgrim2","D":"season2"}[slot],mode="offline replay, thinking time excluded",video=stream)
    (dst/(label+"-actions.json")).write_bytes(raw)
    (dst/(label+".json")).write_text(json.dumps(meta,indent=2)+"\n",encoding="utf8")
    print(meta,flush=True)
