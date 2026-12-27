"""Interleave retained commands and explicit CanvasItem redraws on a frozen frame."""
import argparse
import csv
import gzip
import io
import json
import os
from pathlib import Path
import shutil
import statistics as st
import tempfile

from hall575 import BUILDS, DEST, MARKET, PHASES, SAVE, TOOL, digest, hidden575, scripts

DRIVER = Path(__file__).resolve()
PROBE = DRIVER.with_suffix(".gd")


def sample(exe, project, folder, reverse):
    folder.mkdir()
    log = folder / "godot.log"
    command = [exe, "--path", project, "--resolution", "1280x720", "--audio-driver", "Dummy",
               "--fixed-fps", "60", "--disable-vsync", "--quit-after", "1200", "--log-file", log,
               "--script", PROBE, "--", folder, SAVE, MARKET, "reverse" if reverse else "forward"]
    rc = hidden575.isolated(command)
    text = log.read_text(encoding="utf8")
    if rc or any(s in text for s in ("ERROR:", "WARNING:")):
        raise RuntimeError(f"Exit {rc}\n{text[-2000:]}")
    with (folder / "layers.csv").open(encoding="utf8") as f:
        rows = [{k: v if k in ("scene", "redraw") else int(v) for k, v in r.items()}
                for r in csv.DictReader(f)]
    assert len(rows) == 576
    result = {}
    for scene in PHASES:
        groups = result[scene] = {}
        modes = ["hold", "land", "hud", "both"] if scene == "hall" else ["hold", "land"]
        for mode in modes + ["camera", "scale", "position"]:
            group = [r for r in rows if r["scene"] == scene and r["redraw"] == mode]
            assert len(group) == 48
            for r in group:
                assert sum(v for k, v in r.items() if k.endswith("_us") and k != "elapsed_us") == r["elapsed_us"]
                assert (r["land_us"] > 0) == (mode not in ("hold", "hud"))
                assert (r["hud_us"] > 0) == (scene == "hall" and mode not in ("hold", "land"))
                assert r["render_us"] > 0
            groups[mode] = {k: st.median(r[k] for r in group) for k in group[0]
                            if k not in ("scene", "frame", "redraw", "cpu", "gpu")}
            groups[mode].update({k+"_monitor_us": st.median(r[k] for r in group) for k in ("cpu", "gpu")})
            assert groups[mode]["cpu_monitor_us"] > 0
        for key in ("calls", "objects"):
            counts = {v[key] for v in groups.values()}
            assert len(counts) == 1 and min(counts) > 0, (scene, key, counts)
    return rows, result


def run(args, work):
    projects = {k: shutil.copytree(args.root / k / "game", work / k) for k in BUILDS}
    report = {"affinity": os.environ["MT_BENCH_MASK"], "gap_ms": 4,
              "scripts_sha256": {k: scripts(v) for k, v in projects.items()},
              "source_sha256": {p.name: digest(p) for p in (DRIVER, PROBE, TOOL, MARKET, SAVE, Path(hidden575.__file__))},
              "runs": []}
    raw = io.StringIO()
    writer = None
    for pair in range(4):
        for build in (BUILDS if pair % 2 == 0 else BUILDS[::-1]):
            key = f"{pair+1:02d}-{build}"
            rows, result = sample(args.godot, projects[build], work / key, pair % 2 == 1)
            print(key, [(s, v["hold"]["calls"], v["hold"]["objects"],
                         [r["elapsed_us"] for r in v.values()]) for s, v in result.items()], flush=True)
            if writer is None:
                writer = csv.DictWriter(raw, fieldnames=["run", *rows[0]], lineterminator="\n")
                writer.writeheader()
            for row in rows:
                writer.writerow({"run": key, **row})
            report["runs"].append(dict(key=key, pair=pair+1, build=build, medians=result))
    report["medians"] = {}
    for build in BUILDS:
        result = report["medians"][build] = {}
        for scene in PHASES:
            group = [r["medians"][scene] for r in report["runs"] if r["build"] == build]
            result[scene] = {m: {k: st.median(g[m][k] for g in group) for k in group[0][m]}
                             for m in group[0]}
    args.out.mkdir(parents=True, exist_ok=True)
    path = args.out / "layers.csv.gz"
    path.write_bytes(gzip.compress(raw.getvalue().encode("utf8"), mtime=0))
    report["samples_sha256"] = digest(path)
    (args.out / "layers.json").write_text(json.dumps(report, indent=1) + "\n", encoding="utf8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot", type=Path)
    parser.add_argument("root", type=Path)
    parser.add_argument("--out", type=Path, default=DEST)
    args = parser.parse_args()
    args.godot = args.godot.resolve()
    if args.godot.stem.endswith("_console") or (args.out / "layers.json").exists():
        parser.error("Use the GUI executable and a fresh output directory.")
    os.environ["MT_BENCH_MASK"] = "0xffff"
    with tempfile.TemporaryDirectory(prefix="hall575-layers-") as temp:
        run(args, Path(temp))


if __name__ == "__main__":
    main()
