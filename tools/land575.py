"""Compare the two imported games on the same isolated stress fixtures.

python tools/land575.py GODOT ROOT_WITH_BASE_AND_CANDIDATE
The two projects live in ROOT/base/game and ROOT/candidate/game.
"""
import argparse
import csv
import gzip
import hashlib
import io
import json
import shutil
import statistics
import hidden575
import tempfile
from pathlib import Path

from PIL import Image

SCRIPT = Path(__file__).resolve().with_name("land574.gd")
DEST = SCRIPT.parents[1] / "evidence/phase575/land"
BUILDS = {"base": "5.7.4", "candidate": "5.7.5"}
SCENES = ["market", "spells", "spells_low"]
ORDER = ["baseA", "candidateA", "candidateB", "baseB", "baseC", "candidateC"]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def collect(engine, project, output):
    output.mkdir()
    log = output / "godot.log"
    command = [str(engine), "--path", str(project), "--resolution", "1280x720",
               "--audio-driver", "Dummy", "--disable-vsync", "--fixed-fps", "60",
               "--log-file", str(log), "--script", str(SCRIPT), "--", str(output)]
    assert hidden575.isolated(command)==0
    lines = log.read_text("utf-8")
    if any(word in lines for word in ("ERROR:", "WARNING:")):
        raise RuntimeError(lines[-2000:])
    device = json.loads((output / "device.json").read_text("utf-8"))
    assert device["viewport"] == "(1280, 720)"
    with (output / "samples.csv").open(encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    assert len(rows) == len(SCENES)*device["samples"]
    results = {}
    for scene in SCENES:
        with Image.open(output / (scene + ".png")) as png:
            assert png.size == (1280, 720) and png.convert("RGB").getbbox() is not None
        group = [r for r in rows if r["scene"] == scene]
        assert [int(r["frame"]) for r in group] == list(range(device["samples"]))
        stats = results[scene] = {}
        for name in ("frame_us", "draw_calls", "objects", "render_cpu_ms", "render_gpu_ms"):
            values = sorted(float(r[name]) for r in group)
            if name == "frame_us":
                values = [x / 1000 for x in values]
                name = "frame_ms"
                stats["over_16_667_ms"] = sum(x > 16.667 for x in values)
            stats[name] = [round(x, 5) for x in (statistics.mean(values), statistics.median(values),
                           values[int(0.95*len(values))], values[int(0.99*len(values))], values[-1])]
        assert stats["draw_calls"][1] > 0 and stats["frame_ms"][1] > 0
        for name in ("heap_bytes", "texture_bytes"):
            stats[name] = max(int(r[name]) for r in group)
    return device, results, rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", type=Path)
    parser.add_argument("root", type=Path)
    parser.add_argument("--out", type=Path, default=DEST)
    args = parser.parse_args()
    root = args.root.resolve()
    args.out.mkdir(exist_ok=True, parents=True)
    report = {"versions": BUILDS, "run_order": ORDER, "fixture_sha256": digest(SCRIPT),
              "series": ["mean", "median", "p95", "p99", "max"], "runs": {}, "medians": {},
              "landscape_sha256": {k: digest(root / k / "game/landscape.gd") for k in BUILDS}}
    samples = io.StringIO()
    writer = None
    with tempfile.TemporaryDirectory(prefix="mt575-stress-") as temp:
        for name in ORDER:
            print(name, flush=True)
            output = Path(temp) / name
            device, results, rows = collect(args.engine.resolve(), root / name[:-1] / "game", output)
            assert report.setdefault("device", device) == device
            report["runs"][name] = results
            if writer is None:
                writer = csv.DictWriter(samples, fieldnames=["run", *rows[0]], lineterminator="\n")
                writer.writeheader()
            for row in rows:
                writer.writerow({"run": name, **row})
            print([(k, v["frame_ms"][1], v["draw_calls"][1]) for k, v in results.items()], flush=True)
            if name.endswith("A"):
                for scene in SCENES:
                    filename = f"{scene}-{BUILDS[name[:-1]]}.png"
                    shutil.copyfile(output / (scene + ".png"), args.out / filename)
                    report.setdefault("final_frame_sha256", {})[filename] = digest(args.out / filename)
    for build in BUILDS:
        groups = [r for name, r in report["runs"].items() if name.startswith(build)]
        assert len(groups) == 3
        result = report["medians"][build] = {}
        for scene in SCENES:
            stats = result[scene] = {}
            for metric in groups[0][scene]:
                values = [run[scene][metric] for run in groups]
                if isinstance(values[0], list):
                    stats[metric] = [statistics.median(v) for v in zip(*values)]
                else:
                    stats[metric] = statistics.median(values)
    raw = args.out / "samples.csv.gz"
    raw.write_bytes(gzip.compress(samples.getvalue().encode("utf-8"), mtime=0))
    report["samples_sha256"] = digest(raw)
    (args.out / "stress.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
