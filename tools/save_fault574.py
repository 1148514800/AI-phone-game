"""Offline transaction, interruption and compatibility tests.

Run with --base OLD_IMPORTED_GAME --candidate NEW_IMPORTED_GAME --godot GODOT
--out evidence/phase574/saves-faults.json. No operating-system storage quotas
are changed. Only disposable copies use an instrumented pending-file handle.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

from save_compare574 import digest, isolated


# Write real bytes up to a deterministic limit on the temporary file. Everything
# else (encoding, worker dispatch, verification, publishing, recovery, UI flags,
# ledger rollback and claims) continues through the game's original code.
LIMITED = """
extends RefCounted
var file
var left=4096
var path
var mode

func _init(tmp):
	path=tmp.get_base_dir()
	mode=OS.get_cmdline_user_args()[0]
	if mode=="header": left=8
	if mode=="second_copy" and not FileAccess.file_exists(path.path_join("000000000002.sav")):
		left=2147483647
	file=FileAccess.open(tmp,FileAccess.WRITE)

func store_buffer(data):
	var amount=mini(left,data.size())
	left-=amount
	if not file.store_buffer(data.slice(0,amount)): return false
	if amount==data.size(): return true
	file.flush()
	if mode=="partial": hold(path)
	# A silent short write must also fail via the independent readback.
	return mode=="silent_short"

func close():
	file.close()

static func hold(folder):
	var marker=FileAccess.open(folder.path_join("kill.here"),FileAccess.WRITE)
	marker.store_string("ready")
	marker.close()
	OS.delay_msec(30000)
"""


def fault_copy(game, dst):
    shutil.copytree(game, dst)
    (dst/"quota_fixture.gd").write_bytes(LIMITED.encode("utf8"))
    path = dst/"vault.gd"
    src = path.read_text(encoding="utf8")
    pending = "var file = FileAccess.open(tmp,FileAccess.WRITE)"
    publish = "var dest = folder.path_join("
    assert src.count(pending) == src.count(publish) == 1
    src = src.replace(pending, 'var file = preload("res://quota_fixture.gd").new(tmp)')
    path.write_bytes(src.encode("utf8"))


def hook_staged(game, dst):
    # Let the original writer and validator finish. Stop only before publication.
    shutil.copytree(game, dst)
    (dst/"quota_fixture.gd").write_bytes(LIMITED.encode("utf8"))
    path = dst/"vault.gd"
    src = path.read_text(encoding="utf8")
    publish = "var dest = folder.path_join("
    assert src.count(publish) == 1
    src = src.replace(publish, 'preload("res://quota_fixture.gd").hold(folder)\n\t'+publish)
    path.write_bytes(src.encode("utf8"))


def valid(path):
    raw = path.read_bytes()
    return len(raw) >= 40 and hashlib.sha256(raw[32:]).digest() == raw[:32]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("base", "candidate", "godot", "out"):
        parser.add_argument("--"+key, type=Path, required=True)
    args = parser.parse_args()
    script = Path(__file__).with_suffix(".gd").resolve()
    root = script.parents[1]
    work = Path(tempfile.mkdtemp(prefix="mt-fault574-"))
    env = isolated(work/"user")
    old = shutil.copytree(args.base, work/"old")
    new = shutil.copytree(args.candidate, work/"new")
    limited, staged = work/"limited_project", work/"staged_project"
    fault_copy(new, limited)
    hook_staged(new, staged)
    godot = args.godot.resolve()
    # On Windows the console launcher spawns a second process. Launch the actual
    # engine directly so kill() cannot leave an orphan writing into a slot.
    engine = godot.with_name(godot.name.replace("_console.exe", ".exe"))
    results = {}
    evidence = {
        "test_sha256": digest(script),
        "vault_sha256": digest(new/"vault.gd"),
        "vault_unchanged_from_base": digest(old/"vault.gd") == digest(new/"vault.gd"),
        "method": "Local headless Godot. Force-stop only the launched engine PID. "
                  "Quota is injected on a copy at the pending file handle (8 or 4096 bytes), "
                  "not a physically full volume. Partial writes flush before kill. "
                  "All restarts use uninstrumented game code. No power-loss or fsync claim.",
        "results": results,
    }

    def run(game, name, folder, *params, kill=False):
        cmd = [engine, "--headless", "--path", game,
               "--script", script, "--", name, str(folder), *map(str, params)]
        if kill:
            target = folder/"kill.here"
            assert not target.exists()
            log_path = work/(name+".log")
            with log_path.open("wb") as log, subprocess.Popen(
                    cmd, env=env, stdout=log, stderr=log,
                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)) as child:
                end = time.monotonic()+20
                while child.poll() is None and time.monotonic()<end:
                    if target.exists() and target.stat().st_size==5:
                        child.kill()
                        break
                    time.sleep(.01)
                else:
                    if child.poll() is None:
                        child.kill()
                    child.wait(timeout=15)
                    raise RuntimeError(f"Missed {name} interruption: {log_path.read_bytes()[:1200]}")
                child.wait(timeout=15)
                raw = log_path.read_bytes()
                if child.returncode==0 or b"ERROR:" in raw:
                    raise RuntimeError(raw[:1200])
                return {"forced_process_exit": True}
        proc = subprocess.run(cmd, env=env, capture_output=True, timeout=30,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        log = (proc.stdout+proc.stderr).decode("utf8", errors="replace")
        if proc.returncode or "ERROR:" in log or "WARNING:" in log:
            raise RuntimeError(f"{name} {params} {log[:3000]}")
        report = json.loads(next(s[8:] for s in log.splitlines() if s.startswith("SAVE574 ")))
        if report.pop("errors"):
            raise RuntimeError(log)
        return report

    seed = work/"seed"
    run(new, "seed", seed)
    first = "000000000001.sav"
    assert valid(seed/first)
    for mode, seq in [("partial", 1), ("staged", 1), ("first", 2), ("acknowledged", 3),
                      ("header", 1), ("body", 1), ("silent_short", 1), ("second_copy", 2)]:
        folder = shutil.copytree(seed, work/mode)
        project = new if mode in ("first", "acknowledged") else staged if mode=="staged" else limited
        report = run(project, mode, folder, kill=mode in ("first", "acknowledged", "partial", "staged"))
        files = sorted(folder.glob("*.sav"))
        assert len(files)==seq and all(valid(f) for f in files) and digest(seed/first)==digest(folder/first)
        report["published_before_restart"] = len(files)
        tmp = folder/"pending"
        if tmp.exists():
            report["pending_bytes"] = tmp.stat().st_size
            report["pending_digest_ok"] = valid(tmp)
            if mode=="staged":
                assert valid(tmp)
            else:
                assert not valid(tmp) and tmp.stat().st_size==(8 if mode=="header" else 4096)
        else:
            assert mode in ("first", "acknowledged")
        report["restart"] = run(new, "inspect", folder, seq, "normal")["checks"]
        results[mode] = report
        print(mode, "PASS", flush=True)
    folder = shutil.copytree(work/"acknowledged", work/"corrupt")
    newest = sorted(folder.glob("*.sav"))[-1]
    broken = bytearray(newest.read_bytes())
    broken[-1] ^= 1
    newest.write_bytes(broken)
    assert not valid(newest)
    results["checksum_recovery"] = run(new, "inspect", folder, 3, "recovered")
    for f in folder.glob("*.sav"):
        f.write_bytes(broken[:17])
    before = {f.name: digest(f) for f in folder.iterdir()}
    results["all_damaged"] = run(new, "damaged", folder)
    assert before == {f.name: digest(f) for f in folder.iterdir()}
    for name in ("scheduler","freight"):
        results[name] = run(new, name, work/name)
        print(name, "PASS", flush=True)
    for src in ["schema1","schema2", *sorted((root/"evidence").glob("phase*/*.sav"))]:
        label = src.name if isinstance(src, Path) else src
        comparison = []
        for project in (old,new):
            slot = work/(label+"-"+project.name)
            slot.mkdir()
            if isinstance(src, Path):
                shutil.copyfile(src, slot/first)
            comparison.append(run(project, "historic", slot, label))
            if isinstance(src, Path):
                assert digest(src)==digest(slot/first)
        assert comparison[0] == comparison[1], f"Different migration for {label}"
        results[label] = comparison[1]
        results[label]["same_as_base"] = True
        if isinstance(src, Path):
            results[label]["fixture_sha256"] = digest(src)
        print(label, "PASS", flush=True)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes((json.dumps(evidence, ensure_ascii=False, indent=2)+"\n").encode("utf8"))


if __name__ == "__main__":
    main()
