"""Desktop engine captures via scripted touch input, 30 fps. Local rules only."""
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
os.chdir(ROOT)
ENGINE = Path("tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe")
OUT = Path("dist/Phase3.2")
LOGS = Path("evidence/phase32")
TEMP = Path("tmp/ph32")
ROUTES = {
    "Adventure": ("chronicle32_test","PASS chronicle32 local team journey",12),
    "Recruit": ("chronicle32_test","PASS chronicle32 touch",6)
}
def relative(s):
    return s.replace(str(ROOT) + os.sep, "").replace(ROOT.as_posix() + "/", "")


def record(name):
    driver, marker, n = ROUTES[name]
    script = Path(f"game/tests/{driver}.gd")
    avi = (TEMP / f"{name}.avi").resolve()
    target = OUT / f"{name}.mp4"
    log_file = LOGS / f"{name}.txt"
    args = [str(ENGINE), "--path", "game", "--script", f"tests/{driver}.gd",
            "--resolution", "1280x720", "--disable-vsync", "--fixed-fps", "30",
            "--quit-after", "9500", "--write-movie", str(avi)]
    if name=="Adventure": args+=["--","demo"]
    start = time.time()
    print(f"Starting {name}", flush=True)
    env = {k: v for k, v in os.environ.items() if not k.startswith("MT_")}
    res = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=700, env=env)
    report = relative(res.stdout.decode("utf8", "replace").replace("\r", ""))
    trace = [
        "Godot desktop movie. Scripted touch input and local rules.",
        "Test driver SHA256 " + hashlib.sha256(script.read_bytes()).hexdigest(),
        relative(subprocess.list2cmdline(args)), "Exit " + str(res.returncode), report,
    ]
    log_file.write_text("\n".join(trace), encoding="utf8")
    assert res.returncode == 0 and marker in report and avi.stat().st_size > 0, report[-500:]
    assert not any(token in report for token in ("ERROR:", "WARNING:", "FAIL ")), report[-500:]
    screens = re.findall(r"^scene ([\w-]+) t=", report, flags=re.M)
    assert len(set(screens)) >= n, screens
    n=len(set(screens))
    for stem in screens:
        image = OUT / "screens" / (stem + ".png")
        import shutil
        shutil.copy2(Path("tmp/chronicle32") / image.name,image)
        assert image.stat().st_mtime >= start - 1, image
        assert image.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n"
    print(f"Encoding {name} ({len(screens)} screens)", flush=True)
    enc = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-xerror", "-y", "-threads", "3",
           "-i", str(avi), "-vcodec", "libx264", "-threads", "5", "-preset", "veryfast",
           "-crf", "20", "-pix_fmt", "yuv420p", "-acodec", "aac", "-b:a", "144k",
           "-movflags", "+faststart", str(target)]
    subprocess.run(enc, check=True, timeout=300)
    probe = subprocess.check_output(["ffprobe", "-v", "error", "-show_format", "-show_streams",
                                     "-of", "json", str(target)])
    parsed = json.loads(probe)
    (LOGS / f"{name}.json").write_text(json.dumps(parsed, indent=2) + "\n", encoding="utf8")
    streams = {s["codec_type"]: s for s in parsed["streams"]}
    v, a = streams["video"], streams["audio"]
    assert v["codec_name"] == "h264" and a["codec_name"] == "aac"
    assert (v["width"], v["height"], v["avg_frame_rate"]) == (1280, 720, "30/1")
    assert int(v["nb_frames"]) == int(re.search(r"(\d+) frames at 30 FPS", report)[1])
    assert abs(float(v["duration"]) - float(a["duration"])) < 0.15
    check = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-xerror", "-threads", "5",
             "-i", str(target), "-f", "null", "-"]
    subprocess.run(check, check=True, timeout=200)
    sha = hashlib.sha256(target.read_bytes()).hexdigest()
    trace.extend([relative(subprocess.list2cmdline(enc)), subprocess.list2cmdline(check),
                  f"PASS MP4 decode, A/V length, frame count, {n} PNGs.",
                  f"SHA256 {sha}  {target.name}"])
    log_file.write_text("\n".join(trace) + "\n", encoding="utf8")
    print(name, "seconds", v["duration"], "bytes", target.stat().st_size, "PASS", flush=True)
    if avi.parent == TEMP.resolve() and avi.name == name + ".avi":
        avi.unlink()


if __name__ == "__main__":
    TEMP.mkdir(exist_ok=True, parents=True)
    (OUT / "screens").mkdir(exist_ok=True, parents=True)
    for route in sys.argv[1:] or ['Recruit','Adventure']:
        record(route)
