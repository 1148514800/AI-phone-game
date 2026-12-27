"""Recheck the 5.7.5 camera change in independently imported Git archives.

Run from the repository with the GUI Godot executable and a fresh --out.
All engine processes are sequential and use hidden575's isolated desktop.
"""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile
import zipfile

import hall575
import hall575_layers
from hall575 import digest, hidden575, scripts

ROOT = Path(__file__).resolve().parents[1]
BUILDS = {"base": "c1536f4", "candidate": "06067b1"}


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT,
                                   creationflags=subprocess.CREATE_NO_WINDOW).decode("utf8").strip()


def prepare(engine, work):
    changed = git("diff", "--name-only", *BUILDS.values(), "--", "game").splitlines()
    assert changed == ["game/landscape.gd"], changed
    result = dict(changed=changed, builds={}, driver_sha256=digest(Path(__file__)))
    for key, short in BUILDS.items():
        commit = git("rev-parse", short+"^{commit}")
        path = work / (key + ".zip")
        tree = work / key / "game"
        print("Import", key, commit, flush=True)
        git("archive", "--format=zip", "--output="+str(path), commit, "game")
        with zipfile.ZipFile(path) as contents:
            contents.extractall(work / key)
        source = scripts(tree)
        log = work / (key + ".log")
        rc = hidden575.isolated([engine, "--headless", "--path", tree, "--import",
                                 "--audio-driver", "Dummy", "--log-file", log])
        text = log.read_text(encoding="utf8")
        if rc or "ERROR:" in text:
            raise RuntimeError(f"Import {rc}\n{text[-2000:]}")
        assert scripts(tree) == source
        result["builds"][key] = dict(commit=commit, archive_sha256=digest(path),
                                      scripts_sha256=source, landscape_sha256=digest(tree / "landscape.gd"))
    return result


def run(args, folder):
    args.root = folder
    args.out.mkdir(exist_ok=True, parents=True)
    cost = args.suite in ("all", "cost")
    frames = args.suite in ("all", "frames")
    if cost and any((args.out / name).exists() for name in ("summary.json", "layers.json")):
        raise FileExistsError("Choose a fresh directory for costs")
    if frames and (args.out / "frames.json").exists():
        raise FileExistsError("Choose a fresh directory for frames")
    archive = prepare(args.godot, folder)
    manifest = args.out / "archives.json"
    if manifest.exists():
        assert json.loads(manifest.read_text(encoding="utf8")) == archive
    else:
        manifest.write_text(json.dumps(archive, indent=1) + "\n", encoding="utf8")
    if cost:
        args.control = args.headless = 0
        args.gl = 4
        hall575.run(args, folder / "live")
        hall575_layers.run(args, folder / "frozen")
    if frames:
        import camera575_frames
        camera575_frames.run(args, folder / "frames")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot", type=Path)
    parser.add_argument("--out", type=Path, default=ROOT / "evidence/phase575/camera")
    parser.add_argument("--suite", choices=("all", "cost", "frames"), default="all")
    args = parser.parse_args()
    args.godot = args.godot.resolve()
    if args.godot.stem.endswith("_console"):
        parser.error("Use the GUI executable so processor affinity applies to Godot itself.")
    os.environ["MT_BENCH_MASK"] = "0xffff"
    with tempfile.TemporaryDirectory(prefix="camera575-") as temp:
        run(args, Path(temp))


if __name__ == "__main__":
    main()
