"""Companion to camera575.py. Measure moving cameras, then compare raw pixels."""
import csv
import gzip
import hashlib
import io
import json
import math
import os
from pathlib import Path
import shutil
import statistics as st

from PIL import Image, ImageChops
from hall575 import BUILDS, MARKET, SAVE, digest, hidden575, scripts

DRIVER = Path(__file__).resolve()
PROBE = DRIVER.with_suffix(".gd")
MOTION = {"still": 0, "quarter": 60, "walking": 240}
VIEWS = {"still": 24, "quarter": 24, "walking": 24, "ties": 26, "watch": 24,
         "shot": 24, "spells": 24, "spells_low": 24, "hall": 36}


def compressed(path, rows):
    stream = io.StringIO()
    writer = csv.DictWriter(stream, fieldnames=rows[0].keys(), lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    path.write_bytes(gzip.compress(stream.getvalue().encode("utf8"), mtime=0))
    return digest(path)


def measure(exe, project, folder, capture):
    folder.mkdir()
    log = folder / "godot.log"
    command = [exe, "--path", project, "--resolution", "1280x720", "--audio-driver", "Dummy",
               "--fixed-fps", "60", "--disable-vsync", "--quit-after", "1800", "--log-file", log,
               "--script", PROBE, "--", folder, SAVE, MARKET, "capture" if capture else "timing"]
    rc = hidden575.isolated(command)
    text = log.read_text(encoding="utf8")
    if rc or "ERROR:" in text or "WARNING:" in text:
        raise RuntimeError(f"Exit {rc}\n{text[-2000:]}")
    with (folder / "motion.csv").open(encoding="utf8") as f:
        rows = [{k: v if k == "scene" else int(v) for k, v in r.items()} for r in csv.DictReader(f)]
    results = {}
    for scene, n in MOTION.items():
        group = [r for r in rows if r["scene"] == scene]
        assert [r["frame"] for r in group] == list(range(240))
        assert sum(r["changed"] for r in group) == n
        assert all(r["elapsed_us"] >= r["prepare_us"] > 0 for r in group)
        stats = results[scene] = {}
        for k in ("elapsed_us", "prepare_us", "calls", "objects"):
            stats[k] = st.median(r[k] for r in group)
        stats["p95_us"] = sorted(r["elapsed_us"] for r in group)[228]
        if n:
            stats["moving_us"] = st.median(r["elapsed_us"] for r in group if r["changed"])
        if n < 240:
            stats["unchanged_us"] = st.median(r["elapsed_us"] for r in group if not r["changed"])
    return rows, results


def paired(runs):
    result = {}
    for scene in MOTION:
        group = result[scene] = {}
        for metric in runs[0]["medians"][scene]:
            base, candidate = [[r["medians"][scene][metric] for r in runs if r["build"] == b] for b in BUILDS]
            deltas = [c-b for b, c in zip(base, candidate)]
            group[metric] = dict(base=st.median(base), candidate=st.median(candidate),
                                 delta=st.median(deltas), differences=deltas)
    return result


def compare(folders, dest, report):
    with (folders[0] / "views.csv").open(encoding="utf8") as a, (folders[1] / "views.csv").open(encoding="utf8") as b:
        rows = list(csv.DictReader(a))
        assert rows == list(csv.DictReader(b)), "Camera, time or object counts differ"
    assert [(r["scene"], int(r["frame"])) for r in rows] == [(s, i) for s, n in VIEWS.items() for i in range(n)]
    shots = dest / "shots"
    shots.mkdir(exist_ok=True)
    for r in rows:
        scene, frame = r["scene"], int(r["frame"])
        for axis in ("x", "y"):
            raw = float(r["source_"+axis])
            assert int(r["offset_"+axis]) == math.copysign(math.floor(abs(raw)+.5), raw)
        name = f"{scene}_{frame:03d}.png"
        pixels = []
        for key, src in zip(BUILDS, folders):
            with Image.open(src / name) as png:
                assert png.size == (1280, 720)
                raw = png.convert("RGBA")
                assert max(hi-lo for lo, hi in raw.getextrema()) > 50
                pixels.append(raw.tobytes())
                r[key+"_rgba_sha256"] = hashlib.sha256(pixels[-1]).hexdigest()
        r["different_pixels"] = 0
        if pixels[0] != pixels[1]:
            a, b = [Image.frombytes("RGBA", (1280, 720), p) for p in pixels]
            diff = ImageChops.difference(a, b)
            r["different_pixels"] = sum(px != (0, 0, 0, 0) for px in diff.getdata())
            shutil.copyfile(folders[0] / name, shots / ("base_" + name))
        if frame == 12 or (scene == "ties" and frame in (3, 4, 5, 17)) or r["different_pixels"]:
            shutil.copyfile(folders[1] / name, shots / name)
    report["images"] = sums = {}
    for scene in VIEWS:
        group = [r for r in rows if r["scene"] == scene]
        offsets = [(r["offset_x"], r["offset_y"]) for r in group]
        images = [r["candidate_rgba_sha256"] for r in group]
        sums[scene] = dict(frames=len(group), distinct_images=len(set(images)),
                           distinct_offsets=len(set(offsets)),
                           half_pixel_frames=sum(any(abs(float(r["source_"+k])) % 1 == .5 for k in "xy") for r in group),
                           changed_at_fixed_offset=sum(offsets[i] == offsets[i-1] and images[i] != images[i-1]
                                                       for i in range(1, len(group))),
                           different_pixels=sum(r["different_pixels"] for r in group))
        print(scene, sums[scene], flush=True)
    report["shots"] = {f.name: digest(f) for f in sorted(shots.glob("*.png"))}
    report["views_sha256"] = compressed(dest / "views.csv.gz", rows)


def run(args, folder):
    folder.mkdir()
    projects = {k: args.root / k / "game" for k in BUILDS}
    report = {"affinity": os.environ["MT_BENCH_MASK"], "gap_ms": 5,
              "scripts_sha256": {k: scripts(v) for k, v in projects.items()},
              "source_sha256": {p.name: digest(p) for p in (DRIVER, PROBE, MARKET, SAVE, Path(hidden575.__file__))},
              "runs": []}
    rows = []
    inputs = {}
    for pair in range(4):
        for build in (BUILDS if pair % 2 == 0 else BUILDS[::-1]):
            key = f"{pair+1:02d}-{build}"
            samples, medians = measure(args.godot, projects[build], folder / key, pair == 0)
            print(key, [(s, m["elapsed_us"]) for s, m in medians.items()], flush=True)
            for r in samples:
                controls = (r["dx"], r["dy"], r["changed"], r["calls"], r["objects"])
                assert inputs.setdefault((r["scene"], r["frame"]), controls) == controls
                rows.append(dict(run=key, **r))
            report["runs"].append(dict(key=key, pair=pair+1, build=build, medians=medians))
        if pair == 0:
            compare([folder / ("01-"+k) for k in BUILDS], args.out, report)
    report["paired"] = paired(report["runs"])
    report["motion_sha256"] = compressed(args.out / "motion.csv.gz", rows)
    (args.out / "frames.json").write_text(json.dumps(report, indent=1) + "\n", encoding="utf8")
