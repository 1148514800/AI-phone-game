"""Encode the paired Godot captures. Requires Pillow, FFmpeg and ffprobe.

python tools/visual573.py PATH/TO/baseA PATH/TO/candidateA [--godot PATH/TO/Godot]
The optional staged still uses the two sibling base/game and candidate/game
projects. Its test fixture never participates in the benchmark or the movie.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import tempfile
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "evidence/phase573/visual"
SOURCES = DEST / "originals"
FONT = ROOT / "game/NotoSansSC.ttf"
VERSIONS = ("5.7.2", "5.7.3")
SIZE = (2656, 912)
NATIVE = (1280, 720)
PANELS = ((36, 104), (1340, 104))
FPS = 15
DURATION = 4
# Both sea captures switch to the recovery dialog at frame 01.
# Show their common first frame and explicitly label it as a still.
SCENES = [
    ("valley", "折枝驿", "旅人装束、树影与屋檐", 15),
    ("hall", "灯河镇", "灯笼、桥面与沿河铺面", 15),
    ("forest", "鸣铃林", "树冠层次、林间小径与萤光", 15),
    ("sea", "潮织遗庭", "浅滩水色、浪花与海岛建筑", 0),
    ("pause", "旅途暂停", "暂停菜单与帧率选项", 15),
]
INK, PAPER, MUTED = "#0C222D", "#FFFAE8", "#AFCDCF"
JADE, GOLD, RULE = "#81E6CB", "#FFCF81", "#38606A"


@lru_cache(maxsize=16)
def font(size, weight):
    f = ImageFont.truetype(str(FONT), size)
    f.set_variation_by_axes([weight])
    return f


def ribbon(title, detail, step, label):
    canvas = Image.new("RGB", SIZE, INK)
    d = ImageDraw.Draw(canvas)
    mid = SIZE[0] // 2
    def write(x, y, phrase, size, color=PAPER, weight=600, align="mm"):
        d.text((x, y), phrase, font=font(size, weight), anchor=align, fill=color)

    # Labels live outside the native viewports. The two fine rules touch
    # their respective frames with a 5 px gap, never covering a game pixel.
    for (x, y), color in zip(PANELS, (GOLD, JADE)):
        d.rectangle((x, y-8, x+1279, y-6), fill=color)
    write(36, 47, "5.7.2", 47, GOLD, 780, "lm")
    write(182, 49, "原版", 32, PAPER, 550, "lm")
    write(2620, 47, "5.7.3", 47, JADE, 780, "rm")
    write(2474, 49, "新版", 32, PAPER, 550, "rm")
    write(mid, 46, title, 49, PAPER, 700)
    offset = int(font(49,700).getlength(title)/2)+37
    for side in (-1, 1):
        p = mid + side*offset
        d.line((p, 51, p+side*130, 51), fill=RULE, width=2)
        d.polygon([(p,45),(p+6,51),(p,57),(p-6,51)], fill=GOLD)
    # Pixel ridge and sunrise, matching the landscape palette.
    d.ellipse((67,844,90,867), fill=GOLD)
    for i in range(11):
        x = 36 + i*6
        top = 883 - (2,3,5,7,6,4,3,4,5,3,2)[i]*4
        d.rectangle((x,top,x+5,884), fill=JADE if i<6 else "#4A9E9D")
        d.rectangle((x,top,x+5,top+3), fill=PAPER if i in (2,3,4,8) else JADE)
    write(118, 864, "山外旅人", 32, PAPER, 680, "lm")
    write(282, 865, "画面对照", 28, MUTED, 460, "lm")
    write(mid, 864, detail, 33, PAPER, 530)
    write(2396, 864, label, 28, JADE, 600, "rm")
    d.line((2432,849,2432,883), fill=RULE, width=2)
    write(2620, 863, f"{step:02d}  /  05" if step else "特效", 31, PAPER, 650, "rm")
    return canvas


def compose(template, pair):
    frame = template.copy()
    for path, xy in zip(pair, PANELS):
        with Image.open(path) as src:
            if src.size != NATIVE or src.mode not in ("RGB","RGBA"):
                raise ValueError(f"Unexpected source {path}, {src.size}, {src.mode}")
            frame.paste(src.convert("RGB"), xy)
    return frame


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def originals(pair, key):
    copied = []
    for path, version in zip(pair, VERSIONS):
        target = SOURCES / f"{key}-{version}{path.suffix}"
        shutil.copyfile(path, target)
        assert sha256(target)==sha256(path)
        copied.append(dict(source=path.name, filename=target.name, sha256=sha256(target)))
    return copied


def still(frame, name, pair):
    path = DEST / name
    frame.save(path, compress_level=5)
    # The composed PNG must preserve both decoded sources pixel-for-pixel.
    with Image.open(path) as png:
        for (x, y), source in zip(PANELS, pair):
            with Image.open(source) as native:
                assert png.crop((x,y,x+1280,y+720)).tobytes() == native.convert("RGB").tobytes()


# Deterministic artwork fixture. Only this optional PNG omits the HUD and
# directly sets attack timers and spell positions for an isolated render.
FX_SCRIPT="""extends SceneTree
func _initialize():
    call_deferred("shoot")

func shoot():
    seed(573)
    var world=preload("res://expedition.gd").new("")
    var land=preload("res://landscape.gd").new()
    root.add_child(land)
    land.setup(world,preload("res://NotoSansSC.ttf"))
    world.s.p.pos=Vector2(57,17)
    world.s.clock=5.75
    world.s.p.look=Vector2.RIGHT
    world.s.p.cast=0.12
    var guard=world.by_id("watcher")
    guard.aim=Vector2.LEFT
    guard.warn=0.35
    world.s.missiles.append({"kind":"fire","dir":Vector2.RIGHT,"pos":Vector2(59,17),"age":0.3})
    world.s.effects.append({"kind":"bolt","ttl":0.21,"span":0.36,"pos":Vector2(58,15),"ray":Vector2(4,-1)})
    world.s.effects.append({"kind":"burst","ttl":0.26,"span":0.4,"pos":Vector2(64,19),"ray":Vector2(0,1)})
    land.update_camera()
    await process_frame
    RenderingServer.force_draw(false)
    var im=root.get_texture().get_image()
    var result=im.save_png(OS.get_cmdline_user_args()[0])
    quit(0 if result==OK else 1)
"""


def fx(godot, projects):
    with tempfile.TemporaryDirectory(prefix="mt573-fx-") as temp:
        folder=Path(temp)
        probe=folder/"fixture.gd"
        probe.write_text(FX_SCRIPT,encoding="utf8")
        pair=[]
        for root in ("base","candidate"):
            target=folder/(root+".png")
            subprocess.run([str(godot),"--path",str(projects/root/"game"),
                            "--audio-driver","Dummy","--position","2200,1100",
                            "--resolution","1280x720","--script",str(probe),"--",str(target)],
                           check=True, timeout=45)
            pair.append(target)
        caption="测试布景，隐藏界面并固定施法与预警时刻。"
        label=ribbon("雪线遗址","测试布景  ·  隐藏界面，固定施法与预警时刻",0,"独立渲染")
        originals_info = originals(pair,"fx-snow")
        path="fx-snow.png"
        still(compose(label,pair),path,pair)
        return dict(filename=path,originals=originals_info,description=caption,in_movie=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--godot", type=Path)
    args = parser.parse_args()
    roots = [args.baseline.resolve(), args.candidate.resolve()]
    SOURCES.mkdir(exist_ok=True, parents=True)
    scenes = []
    for name, *_ in SCENES:
        pairs = [tuple(root / f"{name}_{i:02d}.jpg" for root in roots) for i in range(36)]
        if not all(p.is_file() for pair in pairs for p in pair):
            raise FileNotFoundError(f"Missing capture in {name}")
        scenes.append(pairs)
    video = DEST / "mountain-traveler-573.mp4"
    report = dict(versions=VERSIONS, source="tools/bench573.gd", source_rate=FPS,
                  viewport=NATIVE, seconds_per_scene=DURATION, scenes=[])
    # 20 s at max. 5 Mb/s, with a 6 Mb VBV buffer. Keep high-contrast HUD
    # text sharp and leave a margin under the 15 MB delivery limit.
    command = ["ffmpeg","-hide_banner","-loglevel","error","-y","-f","rawvideo",
               "-pixel_format","rgb24","-video_size",f"{SIZE[0]}x{SIZE[1]}",
               "-framerate",str(FPS),"-i","pipe:0","-an",
               "-vf","scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p",
               "-colorspace","bt709","-color_primaries","bt709","-color_trc","bt709",
               "-c:v","libx264","-preset","fast","-threads","6","-crf","16",
               "-maxrate","5M","-bufsize","6M","-g","60","-movflags","+faststart",str(video)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as enc:
        try:
            for number, ((key, name, detail, sample), pairs) in enumerate(zip(SCENES, scenes),1):
                print(number, name, flush=True)
                selected = pairs[sample]
                label = "首帧定格" if key=="sea" else "同步定格"
                template = ribbon(name,detail,number,label)
                copied = originals(selected,key)
                if key!="pause":
                    still(compose(template, selected), f"{number:02d}-{key}.png", selected)
                moving = 0 if key=="sea" else len(pairs)
                if moving:
                    motion = ribbon(name,detail,number,"同步采样")
                    for pair in pairs:
                        enc.stdin.write(compose(motion,pair).tobytes())
                freeze = compose(template,pairs[max(0,moving-1)]).tobytes()
                held = FPS*DURATION-moving
                for _ in range(held):
                    enc.stdin.write(freeze)
                scene = dict(key=key, name=name, start=(number-1)*DURATION,
                             motion_frames=moving, hold_frames=held, hold_source=max(0,moving-1),
                             sample=sample, originals=copied)
                if key=="sea":
                    scene["note"]="两版的第二帧均已回到驿站，海景只展示第一帧。"
                report["scenes"].append(scene)
        finally:
            enc.stdin.close()
        if enc.wait():
            raise RuntimeError("FFmpeg encoding failed")
    subprocess.run(["ffmpeg","-v","error","-xerror","-i",str(video),"-f","null","-"],check=True)
    info=json.loads(subprocess.check_output(["ffprobe","-v","error","-show_entries",
            "stream=codec_name,codec_type,width,height,duration,nb_frames,avg_frame_rate,pix_fmt",
            "-of","json",str(video)]))["streams"]
    assert len(info)==1 and info[0]["codec_name"]=="h264"
    assert int(info[0]["nb_frames"])==len(scenes)*FPS*DURATION
    assert info[0]["avg_frame_rate"]==f"{FPS}/1"
    data=video.read_bytes()
    assert 0<data.index(b"moov")<data.index(b"mdat") and len(data)<15_000_000
    report["video"]=dict(filename=video.name, stream=info[0], bytes=len(data),sha256=sha256(video))
    if args.godot:
        report["fixture"]=fx(args.godot.resolve(), roots[0].parent)
    (DEST/"manifest.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
    print(report["video"])


if __name__=="__main__":
    main()
