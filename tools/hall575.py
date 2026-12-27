"""Measure hall and crowd code paths on Windows without an interactive window.

Run with the GUI Godot executable and a folder containing imported base/game
and candidate/game. Only temporary copies are executed. No gameplay input,
network configuration, image readbacks or ongoing sessions are required.
"""
import argparse
import csv
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import statistics as st
import tempfile
import time

import hidden575

TOOL = Path(__file__).resolve()
PROBE = TOOL.with_suffix(".gd")
MARKET = TOOL.with_name("land574.gd")
SAVE = TOOL.parents[1] / "evidence/phase52/harbor51.sav"
DEST = TOOL.parents[1] / "evidence/phase575/hall"
BUILDS = ("base", "candidate")
PHASES = ("hall", "market")
GAP_MS = 4


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def scripts(project):
    # Fingerprint the complete gameplay script set in each imported tree.
    joined = "".join(f"{f.name} {digest(f)}\n" for f in sorted(project.glob("*.gd")))
    return hashlib.sha256(joined.encode("utf8")).hexdigest()


def measure(exe, project, output, mode, graphics):
    output.mkdir()
    log = output / "godot.log"
    command = [exe, "--path", project, "--resolution", "1280x720", "--audio-driver", "Dummy",
               "--fixed-fps", "60", "--disable-vsync", "--quit-after", "3500", "--log-file", log]
    if not graphics:
        command += ["--headless"]
    command += ["--script", PROBE, "--", output, SAVE, MARKET, mode, str(GAP_MS if graphics else 0)]
    proc = {}
    start = time.perf_counter()
    rc = hidden575.isolated(command, report=proc)
    proc["wall_s"] = round(time.perf_counter() - start, 4)
    text = log.read_text(encoding="utf8")
    if rc or any(s in text for s in ("ERROR:", "WARNING:")):
        raise RuntimeError(f"Exit {rc}\n{text[-2000:]}")
    info = json.loads((output / "conditions.json").read_text(encoding="utf8"))
    assert info["size"] == info["visible"] == "(1280, 720)" and (info["backend"] != "headless") == graphics, info
    assert info["hall"]["saves"] == 4 and info["market"]["saves"] == 0
    assert info["market"]["monsters"] == 36
    assert abs(info["hall"]["end"] - info["hall"]["start"] - 10) < .0001
    with (output / "samples.csv").open(encoding="utf8") as f:
        rows = [{k: v if k == "scene" else int(v) for k, v in r.items()} for r in csv.DictReader(f)]
    for scene in PHASES:
        group = [r for r in rows if r["scene"] == scene]
        assert [r["frame"] for r in group] == list(range(600))
        assert sum(r["save"] for r in group) == info[scene]["saves"]
        if mode == "timed":
            assert info[scene]["draws"] == 600 and all(r["land_us"] > 0 for r in group)
            if scene == "hall":
                assert info[scene]["hud_draws"] == 600
                assert all(r["hud_us"] > 0 and r["tick_us"] > 0 for r in group)
        if graphics:
            assert st.median(r["draw_calls"] for r in group) == (99 if scene == "hall" else 83)
            assert st.median(r["objects"] for r in group) == (1409 if scene == "hall" else 1496)
            assert all(r["render_us"] > 0 for r in group)
    info.update(proc)
    return info, rows


def summarize(rows):
    # Compare routine frames separately from snapshot publication.
    result = {}
    for scene in PHASES:
        group = [r for r in rows if r["scene"] == scene]
        normal = [r for r in group if not r["save"]]
        for r in normal:
            r["callbacks_us"] = r["prepare_us"] + r["land_us"] + r["hud_us"]
            r["remainder_us"] = r["elapsed_us"] - r["callbacks_us"] - r["render_us"] - r["after_render_us"]
        stats = result[scene] = {}
        for name in normal[0]:
            if name in ("scene", "frame", "save", "snapshot_us"):
                continue
            values = [r[name] for r in normal if name != "reference_us" or r[name]]
            stats[name] = st.median(values)
        stats["p95_us"] = sorted(r["elapsed_us"] for r in group)[int(len(group)*.95)]
        stats["all_us"] = st.median(r["elapsed_us"] for r in group)
        if scene == "hall":
            stats["snapshot_us"] = st.median(r["snapshot_us"] for r in group if r["save"])
    return result


def paired(runs):
    result = {}
    for scene in PHASES:
        stats = result[scene] = {}
        for metric in runs[0]["routine_medians"][scene]:
            base, candidate = [[r["routine_medians"][scene][metric] for r in runs if r["build"] == b]
                               for b in BUILDS]
            changes = [c-b for b, c in zip(base, candidate)]
            stats[metric] = dict(base=st.median(base), candidate=st.median(candidate),
                                 paired_delta=st.median(changes), higher=sum(delta > 0 for delta in changes),
                                 minimum=min(changes), maximum=max(changes))
    return result


def run(args, folder):
    projects = {}
    for build in BUILDS:
        source = args.root / build / "game"
        projects[build] = shutil.copytree(source, folder / build)
        assert scripts(projects[build]) == scripts(source)
    data = {"source_sha256": {p.name: digest(p) for p in (TOOL, PROBE, MARKET, SAVE, Path(hidden575.__file__))},
            "scripts_sha256": {k: scripts(v) for k, v in projects.items()},
            "affinity": os.environ["MT_BENCH_MASK"], "groups": {}}
    raw = io.StringIO()
    writer = None
    # Reverse order every pair. A plain check exercises the same scenes
    # with the shipped classes, without the per-function timing wrappers.
    for tag, n in (("control", args.control), ("headless", args.headless), ("gl", args.gl)):
        if n == 0:
            continue
        runs = []
        for pair in range(n):
            for build in (BUILDS if pair % 2 == 0 else BUILDS[::-1]):
                key = f"{tag}-{pair+1:02d}-{build}"
                print(key, flush=True)
                info, rows = measure(args.godot, projects[build], folder / key,
                                     "plain" if tag == "control" else "timed", tag == "gl")
                if writer is None:
                    writer = csv.DictWriter(raw, fieldnames=["run", *rows[0]], lineterminator="\n")
                    writer.writeheader()
                for row in rows:
                    writer.writerow({"run": key, **row})
                medians = summarize(rows)
                runs.append(dict(key=key, pair=pair+1, build=build, info=info, routine_medians=medians))
                print([(s, medians[s]["elapsed_us"], medians[s]["prepare_us"],
                        medians[s]["land_us"], medians[s]["hud_us"]) for s in PHASES], flush=True)
        data["groups"][tag] = {"runs": runs, "paired": paired(runs)}
        for build in BUILDS:
            for scene in PHASES:
                checks = {r["info"][scene]["actors"] for group in data["groups"].values()
                          for r in group["runs"] if r["build"] == build}
                assert len(checks) == 1, (build, scene, checks)
        args.out.mkdir(parents=True, exist_ok=True)
        csv_file = args.out / "samples.csv.gz"
        csv_file.write_bytes(gzip.compress(raw.getvalue().encode("utf8"), mtime=0))
        data["samples_sha256"] = digest(csv_file)
        (args.out / "summary.json").write_text(json.dumps(data, indent=1) + "\n", encoding="utf8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot", type=Path)
    parser.add_argument("root", type=Path)
    parser.add_argument("--out", type=Path, default=DEST)
    parser.add_argument("--control", type=int, default=2)
    parser.add_argument("--headless", type=int, default=8)
    parser.add_argument("--gl", type=int, default=6)
    args = parser.parse_args()
    args.godot = args.godot.resolve()
    if args.godot.stem.endswith("_console"):
        parser.error("Use the Godot GUI executable directly so the mask applies to the engine.")
    if any(n < 0 or n % 2 for n in (args.control, args.headless, args.gl)):
        parser.error("Use an even number of pairs in every group.")
    if (args.out / "summary.json").exists():
        parser.error("Specify a fresh output directory.")
    os.environ["MT_BENCH_MASK"] = "0xffff"
    with tempfile.TemporaryDirectory(prefix="hall575-") as temp:
        run(args, Path(temp))


if __name__ == "__main__":
    main()
