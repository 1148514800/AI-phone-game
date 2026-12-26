"""Build native-resolution pairs from the two runs of bench574.gd.

python tools/visual574.py ROOT/baseA ROOT/candidateA [--metrics ROOT/medians.json]
Optional --stress points to the separate output of tools/land574.py. Staged
stress stills never enter the five-scene comparison movie.
"""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

from visual573 import DURATION, FPS, NATIVE, PANELS, SIZE, compose, font, sha256

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "evidence/phase574/visual"
VERSIONS = ("5.7.3", "5.7.4")
BUILDS = ("base", "candidate")
FRAMES = 36
SCENES = [
    ("valley", "折枝驿", "屋瓦与落花  ·  旅人衣饰", 15),
    ("hall", "灯河公会", "彩旗与灯绳  ·  桥栏和水面倒影", 15),
    ("forest", "鸣铃林", "营火与林下荧光  ·  飘叶", 15),
    ("sea", "白帆渡", "海图入口  ·  右侧操作区", 15),
    ("pause", "旅途暂停", "暂停菜单  ·  背景场景", 15),
]
STRESS = [
    ("market", "灯河集市", "36 只敌怪  ·  5 名伙伴与旅人"),
    ("spells", "雪线施法", "32 组特效  ·  6 个法术对象"),
    ("spells_low", "雪线施法", "精简特效  ·  同一组法术对象"),
]
INK, PAPER, JADE, GOLD = "#0C2730", "#FFF7DD", "#83EED0", "#FFCE84"


def ribbon(scene, detail, number, state, calls=None):
    """Draw only in margins. Both original 1280x720 fields remain unscaled."""
    image = Image.new("RGB", SIZE, INK)
    draw = ImageDraw.Draw(image)

    def text(x, y, value, px, fill=PAPER, weight=580, anchor="mm"):
        draw.text((x, y), value, anchor=anchor, fill=fill, font=font(px, weight))

    mid = SIZE[0] // 2
    for index, ((x, y), version, color) in enumerate(zip(PANELS, VERSIONS, (GOLD, JADE))):
        right = x + NATIVE[0]
        draw.rectangle((x, y-9, right-1, y-6), fill=color)
        anchor = "rm" if index else "lm"
        text(right if index else x, 46, version, 49, color, 750, anchor)
        text(right-159 if index else x+159, 49, "新版" if index else "原版", 30, PAPER, 550, anchor)
        if calls:
            text(x+640, 48, f"每帧绘制调用中位数   {calls[index]:g}", 27, color, 570)
    text(mid, 45, scene, 50, PAPER, 760)
    half = int(font(50, 760).getlength(scene) / 2) + 38
    for side, color in ((-1, GOLD), (1, JADE)):
        x = mid + half*side
        draw.polygon([(x, 38), (x-8, 46), (x, 54), (x+8, 46)], fill=color)
        draw.line((x+side*20, 46, x+side*98, 46), fill="#44716E", width=2)
    # The small headband silhouette comes from the game's actor sheet.
    with Image.open(ROOT / "game/actors/hero.png") as actors:
        hero = actors.crop((0, 0, 16, 16)).resize((56, 56), Image.Resampling.NEAREST).convert("RGBA")
    image.paste(hero, (36, 841), hero)
    text(112, 867, "山外旅人", 34, PAPER, 700, "lm")
    text(278, 868, "画面对照", 28, JADE, 550, "lm")
    text(mid, 866, detail, 34, PAPER, 620)
    text(2388, 867, state, 29, JADE, 600, "rm")
    draw.line((2420, 851, 2420, 886), fill="#44716E", width=2)
    text(2620, 868, f"{number:02d} / {len(SCENES):02d}" if number else "测试布景", 30, PAPER, 620, "rm")
    return image


def save_pair(destination, template, pair):
    compose(template, pair).save(destination, compress_level=5)
    with Image.open(destination) as png:
        for (x, y), source in zip(PANELS, pair):
            with Image.open(source) as raw:
                crop = png.crop((x, y, x+NATIVE[0], y+NATIVE[1]))
                assert crop.tobytes() == raw.convert("RGB").tobytes()
    return sha256(destination)


def originals(out, pair, key):
    copies = []
    for source, version in zip(pair, VERSIONS):
        target = out / "originals" / f"{key}-{version}{source.suffix}"
        shutil.copyfile(source, target)
        digest = sha256(target)
        assert digest == sha256(source)
        copies.append(dict(source=source.name, filename=target.name, sha256=digest))
    return copies


def verify(video):
    subprocess.run(["ffmpeg", "-v", "error", "-xerror", "-i", str(video), "-f", "null", "-"], check=True)
    info = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_entries",
        "stream=codec_name,codec_type,width,height,duration,nb_frames,avg_frame_rate,pix_fmt",
        "-of", "json", str(video)]))["streams"]
    assert len(info) == 1 and info[0]["codec_name"] == "h264"
    stream = info[0]
    assert int(stream["nb_frames"]) == len(SCENES)*FPS*DURATION
    assert stream["avg_frame_rate"] == f"{FPS}/1"
    assert (stream["width"], stream["height"]) == SIZE
    data = video.read_bytes()
    assert 0 < data.index(b"moov") < data.index(b"mdat") and len(data) < 15_000_000
    return dict(filename=video.name, stream=stream, bytes=len(data), sha256=sha256(video))


def make_movie(out, roots, metrics, report):
    video = out / "mountain-traveler-574.mp4"
    command = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "rawvideo",
               "-pixel_format", "rgb24", "-video_size", f"{SIZE[0]}x{SIZE[1]}",
               "-framerate", str(FPS), "-i", "pipe:0", "-an",
               "-vf", "scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p",
               "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
               "-c:v", "libx264", "-preset", "fast", "-threads", "5", "-crf", "16",
               "-maxrate", "5M", "-bufsize", "6M", "-g", "60", "-movflags", "+faststart", str(video)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        try:
            for number, (key, name, detail, sample) in enumerate(SCENES, 1):
                print(name, flush=True)
                pairs = [tuple(root / f"{key}_{i:02d}.jpg" for root in roots) for i in range(FRAMES)]
                calls = [metrics[b][key]["draw"][1] for b in BUILDS] if metrics else None
                motion = ribbon(name, detail, number, "同步采样", calls)
                still = ribbon(name, detail, number, "同步定格", calls)
                selected = pairs[sample]
                copies = originals(out, selected, key)
                png = out / f"{number:02d}-{key}.png"
                digest = save_pair(png, still, selected)
                for pair in pairs:
                    encoder.stdin.write(compose(motion, pair).tobytes())
                last = compose(still, pairs[-1]).tobytes()
                held = FPS*DURATION-len(pairs)
                for _ in range(held):
                    encoder.stdin.write(last)
                report["scenes"].append(dict(key=key, name=name, start=(number-1)*DURATION,
                    motion_frames=len(pairs), hold_frames=held, hold_source=len(pairs)-1,
                    sample=sample, originals=copies, draw_medians=calls, filename=png.name, sha256=digest))
        finally:
            encoder.stdin.close()
        if encoder.wait():
            raise RuntimeError("FFmpeg encoding failed")
    report["video"] = verify(video)


def staged_stills(folder, out):
    results = json.loads((folder / "stress.json").read_text("utf-8"))
    images = []
    for key, title, detail in STRESS:
        pair = [folder / f"{key}-{version}.png" for version in VERSIONS]
        for path in pair:
            assert sha256(path) == results["final_frame_sha256"][path.name]
        calls = [results["medians"][b][key]["draw_calls"][1] for b in BUILDS]
        frame = ribbon(title, detail, 0, "隐藏界面", calls)
        target = out / ("stress-" + key + ".png")
        digest = save_pair(target, frame, pair)
        images.append(dict(key=key, filename=target.name, draw_medians=calls, sha256=digest,
                           source="tools/land574.gd", in_movie=False))
    return images


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--out", type=Path, default=DEST)
    parser.add_argument("--metrics", type=Path, help="Output of tools/metrics574.py")
    parser.add_argument("--stress", type=Path, help="Output directory of tools/land574.py")
    args = parser.parse_args()
    roots = [args.baseline.resolve(), args.candidate.resolve()]
    out = args.out.resolve()
    (out / "originals").mkdir(exist_ok=True, parents=True)
    report = dict(versions=VERSIONS, source="tools/bench574.gd", source_rate=FPS,
                  viewport=NATIVE, seconds_per_scene=DURATION, scenes=[])
    metrics = {}
    if args.metrics:
        metrics = json.loads(args.metrics.read_text("utf-8"))
        report["metrics"] = dict(filename=args.metrics.name, sha256=sha256(args.metrics))
    if args.stress:
        report["staged"] = staged_stills(args.stress, out)
    make_movie(out, roots, metrics, report)
    (out / "manifest.json").write_text(json.dumps(report, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    print(report["video"])


if __name__ == "__main__":
    main()
