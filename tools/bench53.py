"""Recompute the two controlled experiments on a Mac, writing only to tmp/."""
import argparse
import json
import os
from pathlib import Path
import statistics
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
out = root / "tmp" / "bench53"
seed = root / "evidence/phase52/harbor51.sav"


def run(script, *files):
    subprocess.run([os.environ.get("GODOT", "godot"), "--headless", "--path", root / "game",
                    "--script", "tests/" + script + ".gd", "--", seed, *files],
                   cwd=root, check=True, timeout=360)


def benchmark(tag, model, script, suffix):
    key = tag + suffix
    inputs = out / (script + ".json")
    proposals = out / (key + "-raw.json")
    results = out / (key + ".json")
    if tag == "offline":
        run(script, inputs)
    command = [sys.executable, "-m", "gateway.compare53", proposals, "--inputs", inputs]
    if model is not None:
        command.extend(["--model", model.resolve(strict=True)])
    subprocess.run(command, check=True, cwd=root)
    run(script, results, proposals)
    rows = json.loads(results.read_text())
    expected = 8 if model is None else (16 if suffix else 80)
    if len(rows) != expected:
        raise RuntimeError("missing responses for " + key)
    fields = ["applied", "consistent", "pact"] if suffix else ["legal", "executed", "fit", "achieved", "balanced"]
    if model is not None:
        fields.append("structured")
    if not suffix and not all(r["balanced"] for r in rows):
        raise RuntimeError("ledger or reload mismatch")
    print(key, len(rows), "median ms", statistics.median(r["ms"] for r in rows),
          {col: sum(r[col] for r in rows) for col in fields}, flush=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--small", type=Path, help="Qwen2.5-1.5B-Instruct-4bit")
    cli.add_argument("--strong", type=Path, help="Qwen3-4B-Instruct-2507-4bit")
    args = cli.parse_args()
    out.mkdir(parents=True, exist_ok=True)
    for tag, path in (("offline", None), ("small", args.small), ("strong", args.strong)):
        if path is not None or tag == "offline":
            benchmark(tag, path, "eval53", "")
            benchmark(tag, path, "parley53", "-pact")
