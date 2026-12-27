"""Storage comparison using the 5.7.5 autonomous-world workload. All runs offline.

python tools/save_compare58.py --godot EXE --project IMPORTED_GAME --out NEW_FILE
    [--storage-only NEW_VAULT] [--seconds 28800] [--hz 60] [--reference OLD_RESULT]
Use --paired with --storage-only and a new output directory for an ABBA
interleaved run. --paired without --storage-only keeps 5.8 world logic
and uses its legacy raw writer as the left control. On Windows,
--affinity 0xff00 restricts only the test process and its children.
For --storage-only provide the 5.7.5 game and 5.8 vault.gd. The old game does
not have the new current events, so that one validation call is not applicable.
"""
import argparse
import json
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

from save_compare575 import digest, isolated


def driver(path, paired=False):
    # Capture statistics on actual files; world575.snapshot_bytes is the
    # hypothetical size *before* compression. Timers still cover only tick().
    source = Path(__file__).with_name("world575.gd").read_text("utf8")
    for old, new in [
        ("var bytes_written=0", "var bytes_written=0\nvar publications=0\nvar last_size=0\nvar all_writes=[]"),
        ("writes.append(elapsed)", "writes.append(elapsed)\n\t\t\tall_writes.append(elapsed)"),
        ("bytes_written+=file.get_length()", "last_size=file.get_length()\n\t\t\t\t\tpublications+=1\n\t\t\t\t\tbytes_written+=last_size"),
        ('print("SAMPLE ",JSON.stringify(row))',
         'row.generation_bytes=last_size\n\trow.digest=g.vault.digest(var_to_bytes(s)).hex_encode()\n\tprint("SAMPLE ",JSON.stringify(row))'),
        ('print("RESULT ",JSON.stringify(info))',
         'info.published_in_ticks=publications\n\tinfo.write_ticks=timing(all_writes)\n\tprint("RESULT ",JSON.stringify(info))'),
    ]:
        assert source.count(old) == 1, old
        source = source.replace(old, new)
    if paired:
        before = "\tfor i in duration*hz:\n"
        after = "\t\t\tsample(g,i+1)\n"
        assert source.count(before) == source.count(after) == 1
        # Gate only at 5-minute boundaries, never within a world tick.
        source = source.replace(before,
            "\tvar side = int(OS.get_environment(\"MT_SIDE\"))\n"
            "\tvar turn = side\n"
            "\tif duration and not previous_finished(turn): quit(1); return\n" + before)
        source = source.replace(after, after +
            "\t\t\tvar mark = FileAccess.open(turn_path(turn),FileAccess.WRITE)\n"
            "\t\t\tif not mark: quit(1); return\n"
            "\t\t\tmark.close()\n"
            "\t\t\tvar window = floori(float(i+1)/(300*hz))\n"
            "\t\t\tturn = 2*window + (window+side)%2 if i+1<duration*hz else 2*window\n"
            "\t\t\tif not previous_finished(turn): quit(1); return\n")
        source += """
func turn_path(turn):
	return OS.get_environment("MT_TURNS").path_join(str(turn))

func previous_finished(turn):
	var deadline = Time.get_ticks_msec()+240000
	while turn>0 and not FileAccess.file_exists(turn_path(turn-1)):
		if Time.get_ticks_msec()>=deadline or FileAccess.file_exists(turn_path("error")): return false
		OS.delay_msec(20)
	return true
"""
    path.write_bytes(source.encode("utf8"))


def storage_only(root, vault):
    text = vault.read_text("utf8")
    line = '\tif data.has("currents") and (data.schema!=3 or not preload("res://currents58.gd").valid(data)): return {}\n'
    assert line in text and not (root / "currents58.gd").exists()
    (root / "vault.gd").write_bytes(text.replace(line, "").encode("utf8"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for k in ("godot", "project", "out"):
        parser.add_argument("--" + k, type=Path, required=True)
    parser.add_argument("--storage-only", type=Path)
    parser.add_argument("--reference", type=Path)
    parser.add_argument("--paired", action="store_true")
    parser.add_argument("--affinity", type=lambda value: int(value, 0))
    parser.add_argument("--seconds", type=int, default=28800)
    parser.add_argument("--hz", type=int, default=60)
    parser.add_argument("--seed", default="575057505750575057505750")
    args = parser.parse_args()
    assert not args.out.exists() and args.seconds >= 300 and args.hz in (10, 60)
    assert len(args.seed) == 24 and args.seed.isascii() and args.seed.isdigit()
    if args.affinity:
        restrict_cpus(args.affinity)
    if args.paired:
        assert not args.reference and args.seconds % 300 == 0
        return paired(args)
    run(args)


def restrict_cpus(mask):
    import ctypes
    # Temporary command process only. Child processes inherit its allowed CPU set.
    win = ctypes.windll.kernel32
    current = ctypes.c_void_p(-1)
    cpus = ctypes.c_size_t(mask)
    if not win.SetProcessAffinityMask(current, cpus):
        raise ctypes.WinError()
    process, system = ctypes.c_size_t(), ctypes.c_size_t()
    if not win.GetProcessAffinityMask(current, ctypes.byref(process), ctypes.byref(system)):
        raise ctypes.WinError()
    assert process.value == cpus.value


def paired(args):
    import concurrent.futures
    import copy

    turns = Path(tempfile.mkdtemp(prefix="mt58-handoff-"))
    args.out.mkdir(exist_ok=False, parents=True)
    print("turns", turns, flush=True)

    def submit(side):
        case = copy.copy(args)
        case.out = args.out / ("raw.json" if side == 0 else "packed.json")
        try:
            if side == 0:
                if not args.storage_only:
                    from save_fault58 import fixture
                    case.project = fixture(args.project, turns, "legacy-writer")
                case.storage_only = None
            return run(case, turns, side)
        except BaseException:
            (turns / "error").touch()
            raise

    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        before, after = list(pool.map(submit, (0, 1)))
    assert all((turns / str(i)).is_file() for i in range(2*(args.seconds//300)))
    compare(before, after)
    print("MATCH", len(after["windows"]), "windows", after["sim"]["digest"])


def run(args, turns=None, side=0):
    work = Path(tempfile.mkdtemp(prefix="mt58-store-"))
    print("isolated profile", work, flush=True)
    game = shutil.copytree(args.project, work / "game")
    if args.storage_only:
        storage_only(game, args.storage_only)
    env = isolated(work / "user")
    engine = args.godot.resolve().with_name(args.godot.name.replace("_console.exe", ".exe"))
    script = work / "comparison.gd"
    if turns:
        env.update(MT_TURNS=turns.as_posix(), MT_SIDE=str(side))
    driver(script, bool(turns))
    if args.seed != "575057505750575057505750":
        script.write_bytes(script.read_bytes().replace(b"575057505750575057505750", args.seed.encode()))
    report = {"mode": "offline, fixed game time, zero input, auto-publish, no rendering",
              "seconds": args.seconds, "hz": args.hz, "seed": args.seed,
              "same_game_storage_only": bool(args.storage_only), "engine": engine.name,
              "driver_sha256": digest(script), "vault_sha256": digest(game / "vault.gd"),
              "sources": {p.name: digest(p) for p in sorted(game.glob("*.gd"))}}
    if args.affinity:
        report["inherited_cpu_mask"] = args.affinity
    if turns:
        report["interleaved"] = {"side": "AB"[side], "order": "ABBA", "game_seconds_per_turn": 300,
                                  "elapsed_note": "wall includes partner waits, tick timers exclude them"}
    args.out.parent.mkdir(exist_ok=True, parents=True)
    for label, offset, duration in (("sim", 0, args.seconds), ("reload", args.seconds, 0)):
        logfile = work / (label + ".log")
        cmd = [engine, "--headless", "--path", game, "--script", script, "--log-file", logfile,
               "--", work / "slot", str(offset), str(duration), str(args.hz)]
        start = time.monotonic()
        result = subprocess.run(cmd, env=env, timeout=4800, capture_output=True,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        log = logfile.read_text("utf8") if logfile.exists() else result.stdout.decode("utf8", "replace")
        if result.returncode or any(v in log for v in ("ERROR:", "WARNING:", "FAIL ")):
            raise RuntimeError([v[:200] for v in log.splitlines() if not v.startswith("SAMPLE ")][:15])
        records = [json.loads(v[7:]) for v in log.splitlines() if v.startswith("RESULT ")]
        assert len(records) == 1 and not records[0]["errors"]
        report[label] = records[0] | {"elapsed_s": round(time.monotonic() - start, 3)}
        if duration:
            windows = [json.loads(v[7:]) for v in log.splitlines() if v.startswith("SAMPLE ")]
            report["windows"] = [{k: row[k] for k in ("seconds", "bytes_written", "seq", "generation_bytes",
                "snapshot_bytes", "tick", "write_tick", "wealth", "shells", "digest", "households",
                "events", "battles", "loads", "goods_sent", "commissions", "objects", "heap_bytes",
                "resource_count", "nodes", "pages")} for row in windows]
            assert report["windows"][-1]["seconds"] == args.seconds
            assert report["sim"]["published_in_ticks"] > 0
            assert report["sim"]["writes_bytes"] == report["windows"][-1]["bytes_written"]
            assert not report["sim"]["stationary_180s"]
        else:
            loaded = [json.loads(v[5:]) for v in log.splitlines() if v.startswith("LOAD ")]
            assert len(loaded) == 1 and loaded[0]["digest"] == report["sim"]["digest"]
            report["cold_read"] = loaded[0]
    if args.reference:
        ref = json.loads(args.reference.read_text("utf8"))
        compare(ref, report)
        report["matching_reference"] = {"sha256": digest(args.reference), "windows": len(report["windows"])}
    args.out.write_bytes((json.dumps(report, indent=1) + "\n").encode("utf8"))
    print(json.dumps(report["sim"]), flush=True)
    return report


def compare(ref, report):
    for field in ("seed", "hz", "seconds", "driver_sha256"):
        assert ref[field] == report[field]
    for field in ("digest", "published_in_ticks", "new_contracts"):
        assert ref["sim"][field] == report["sim"][field], field
    assert len(ref["windows"]) == len(report["windows"])
    for a, b in zip(ref["windows"], report["windows"]):
        for k in ("seconds", "seq", "snapshot_bytes", "digest", "wealth", "shells", "events", "loads", "goods_sent"):
            assert a[k] == b[k], (k, a["seconds"])


if __name__ == "__main__":
    main()
