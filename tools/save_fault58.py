"""Fault tests on an isolated 5.8 project in application and simulated storage variants.

python tools/save_fault58.py --godot GODOT --base OLD_IMPORTED_GAME \
    --candidate NEW_IMPORTED_GAME --out NEW_RESULTS_DIR
Uses the full existing save_fault574.py suite, plus paired delivery, corrupted
metadata, fresh 5.7.5 long-play fixtures and forced single-CPU branch coverage.
"""
import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from save_compare575 import digest, isolated


def fixture(game, folder, variant):
    target = shutil.copytree(game, folder / variant)
    vault = target / "vault.gd"
    source = vault.read_text("utf8")
    cores = "if OS.get_processor_count()>=3:"
    assert source.count(cores) == 1
    if variant == "legacy-writer":
        # Keep 5.8 world initialization and validation for an exact comparison
        # of historical migrations. Only replace the storage implementation.
        source = source.replace("var body=_pack(payload)", "var body=payload").replace(cores, "if false:")
    elif variant == "single":
        source = source.replace(cores, "if false:")
    else:
        assert variant == "mismatch"
        parse = "decoded.data=bytes_to_var(raw)"
        assert source.count(parse) == 1
        source = source.replace(cores, "if true:").replace(parse, parse + "\n\tdecoded.data.food+=1")
    vault.write_bytes(source.encode("utf8"))
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("base", "candidate", "godot", "out"):
        parser.add_argument("--" + key, type=Path, required=True)
    args = parser.parse_args()
    out = args.out
    out.mkdir(exist_ok=False, parents=True)
    work = Path(tempfile.mkdtemp(prefix="mt58-faults-"))
    env = isolated(work / "user")
    script = Path(__file__).resolve()
    root = script.parents[1]
    driver = script.with_suffix(".gd")
    engine = args.godot.resolve().with_name(args.godot.name.replace("_console.exe", ".exe"))
    standard = shutil.copytree(args.candidate, work / "standard")
    single = fixture(standard, work, "single")
    mismatch = fixture(standard, work, "mismatch")
    previous = fixture(standard, work, "legacy-writer")
    report = {"method": "Only new directories. No production slot or live server. The 574 suite "
              "compares migration to the same 5.8 schema with the raw writer, so additive fields "
              "do not invalidate exact equality. Extra: two 5.7.5 sessions, four carriers sharing a "
              "checkpoint, injected comparison failure. The single branch is synthetic, not a phone.",
              "candidate_vault": digest(standard / "vault.gd"),
              "base_vault": digest(args.base / "vault.gd"),
              "script": digest(driver), "checks": {}}
    envflags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    for game, method in [(standard, "standard"), (single, "single"), (mismatch, "mismatch")]:
        cases = [("crews", None)]
        if method == "standard":
            cases.append(("field", root / "evidence/phase575/session/snapshot/000000002804.sav"))
        for kind, seq in [("session", 2804), ("offline", 2752)]:
            src = root / "evidence" / "phase575" / kind / "snapshot" / ("%012d.sav" % seq)
            cases.append((kind, src))
        if method == "mismatch":
            cases = [("mismatch", None)]
        for case, src in cases:
            label = method + "-" + case
            args2 = ["old" if src and case != "field" else case, work / ("slot-" + label)]
            if src:
                args2.append(src)
            run = subprocess.run([engine, "--headless", "--path", game, "--script", driver, "--", *args2],
                                 env=env, capture_output=True, timeout=40, creationflags=envflags)
            log = (run.stdout + run.stderr).decode("utf8", "replace")
            if run.returncode or any(v in log for v in ("WARNING:", "ERROR:")):
                raise RuntimeError((label, log[:4500]))
            data = json.loads(next(row[7:] for row in log.splitlines() if row.startswith("SAVE58 ")))
            assert not data["errors"]
            if src:
                data["fixture_sha256"] = digest(src)
            report["checks"][label] = data
            print(label, len(data["checks"]), flush=True)
    (out / "checks.json").write_bytes((json.dumps(report, indent=1)+"\n").encode())
    # Existing force-exit and quota fixture, including the same strict
    # migration comparison as 5.7.5. Never signal unrelated processes.
    subprocess.run([sys.executable, "-X", "utf8", "-u", "-B", script.with_name("save_fault574.py"),
                    "--godot", engine, "--base", previous, "--candidate", standard,
                    "--out", out / "interruptions.json"], creationflags=envflags, check=True)


if __name__ == "__main__":
    main()
