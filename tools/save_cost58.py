"""Measure storage latency with generated long-play data, no player files.

Use the exact archived 5.7.5 and release 5.8 game directories.
python tools/save_cost58.py --godot EXE --base OLD_PROJECT --candidate NEW_PROJECT --out NEW_JSON
"""
import argparse
import json
from pathlib import Path
import shutil
import statistics
import subprocess
import tempfile

from save_compare575 import digest, isolated


def main():
    parser = argparse.ArgumentParser()
    for key in ("base", "candidate", "godot", "out"):
        parser.add_argument("--" + key, type=Path, required=True)
    parser.add_argument("--affinity", type=lambda value: int(value, 0))
    parser.add_argument("--rounds", type=int, default=120)
    args = parser.parse_args()
    assert not args.out.exists() and args.rounds > 0
    if args.affinity:
        from save_compare58 import restrict_cpus
        restrict_cpus(args.affinity)
    work = Path(tempfile.mkdtemp(prefix="mt-cost58-"))
    script = Path(__file__).resolve().with_suffix(".gd")
    fixture = script.parents[1] / "evidence/phase575/session/snapshot/000000002804.sav"
    engine = args.godot.resolve().with_name(args.godot.name.replace("_console.exe", ".exe"))
    projects = {k: shutil.copytree(v, work/k) for k, v in [("A", args.base), ("B", args.candidate)]}
    env = isolated(work / "profile")
    rows = []
    evidence = {
        "method": "Offline, one mature raw game state. A=5.7.5 B=5.8. Each process warms 8 times and "
                  f"writes {args.rounds} generations, advancing only clock by .25. Costs of component calls "
                  "measured separately after each write, not additive. No model, no rendering.",
        "inherited_cpu_mask": args.affinity, "script": digest(script), "fixture": digest(fixture),
        "vault": {k: digest(game / "vault.gd") for k, game in projects.items()}, "runs": rows,
    }
    for i, tag in enumerate("ABBAAB"):
        case = work / f"slot{i}"
        cmd = [engine, "--headless", "--path", projects[tag], "--script", script, "--",
               fixture, case, str(args.rounds)]
        proc = subprocess.run(cmd, env=env, capture_output=True, timeout=150,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        output = (proc.stdout+proc.stderr).decode("utf8", "replace")
        if proc.returncode or any(x in output for x in ("ERROR:", "WARNING:", "FAIL ")):
            raise RuntimeError(output[:2000])
        row = json.loads(next(v[7:] for v in output.splitlines() if v.startswith("COST58 ")))
        assert row["match"] and row["generation"] == args.rounds + 8
        rows.append(row | {"version": tag})
        assert all(v["digest"] == row["digest"] for v in rows)
        print(tag, row["file_bytes"], row["timings"]["write"], flush=True)
    medians = evidence["medians"] = {}
    for tag in projects:
        selected = [r["timings"] for r in rows if r["version"] == tag]
        medians[tag] = {k: {q: statistics.median(row[k][q] for row in selected)
                            for q in first} for k, first in selected[0].items()}
    args.out.parent.mkdir(exist_ok=True, parents=True)
    args.out.write_bytes((json.dumps(evidence, indent=1) + "\n").encode())


if __name__ == "__main__":
    main()
