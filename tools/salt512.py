"""Replay the port and check every 30-minute digest and every 5-minute dry total.

Pass --audit alone to validate all archived replays and summarize their effects.
"""
import argparse
import gzip
import json
import os
import subprocess
import sys
import time
from pathlib import Path
from economy512 import series, read, write, ECON, WORLDS


def summarize(records, source):
    summary = read(source / "summary.json")
    rows = series(source)
    assert [a["digest"] for a in records] == [a["digest"] for a in summary["segments"]]
    assert [n for a in records for n in a["dry_steps"]] == [r["economy"]["dry_steps"] for r in rows]
    cases = {x["n"]: x for r in rows for x in r["recent59"]}
    episodes = []
    for record in records:
        for start, stop in record["empty_intervals"]:
            if episodes and episodes[-1][1] == start:
                episodes[-1][1] = stop
            else:
                episodes.append([start, stop])
    assert sum(b-a for a, b in episodes) == sum(r["economy"]["dry_steps"] for r in rows)
    longest = max(episodes, key=lambda x: x[1]-x[0])
    streak = peak = prev = 0
    missing = [m for a in records for m in a["short_shifts"]]
    for shift, units in missing:
        assert shift > prev and 1 <= units <= 5
        streak = streak + 1 if shift == prev + 1 else 1
        peak = max(streak, peak)
        prev = shift
    assert sum(x[1] for x in missing) == sum(a["units_missing"] for a in records)
    issues = {}
    for record in records:
        for item in record["issues"]:
            issues.setdefault((item["t"], item["id"]), item)
    labor = [x for x in issues.values() if "码头搬货受阻" in x["line"]]
    empty = [x for x in labor if x["stock"] == 0 and x["bank"] >= 1 and x["effort"] >= 1 and x["due"]]
    full = [x for x in issues.values() if "盐栈放不下" in x["line"]]
    wake = [x for a in records for x in a["wake_openings"]]
    without = [n for n, stock, load in wake if stock == 0]
    checked = [n for n in without if "／需" in cases.get(n, {}).get("follow", "")]
    result = {key: sum(a[key] for a in records) for key in
              ("units_requested", "units_missing", "club_orders", "emergency_orders", "labor_paid", "extra_harvest")}
    return dict(result, digests_matched=len(records), stock_samples_matched=len(rows),
                dry_s=sum(b-a for a, b in episodes) / 10, dry_spells=len(episodes),
                longest_start_s=longest[0]/10, longest_end_exclusive_s=longest[1]/10,
                longest_dry_s=(longest[1]-longest[0])/10,
                shifts=rows[-1]["seconds"]//20,
                short_shifts=len(missing), consecutive_short_shifts_max=peak,
                blocked_patrons=[dict(id=x["id"], second=x["t"]/10, outcome=x["line"]) for x in empty],
                scheduled_labor_blocked=len(labor), blocked_by_stock_alone=len(empty),
                blocked_but_existing_goal_met=sum("阶段达成" in x["line"] for x in empty),
                sale_blocked_full=len(full), other_sale_issues=len(issues)-len(labor)-len(full),
                wake_openings=len(wake), wake_empty=len(without), wake_empty_reviewed=len(checked),
                wake_empty_partial=sum("只暂缓" in cases[n]["follow"] for n in checked))


def audit():
    base = ECON / "salt"
    report = {}
    for path in sorted(base.glob("*.json.gz")):
        v, name = path.name.split(".")[0].split("-")
        source = (WORLDS if v == "512" else ECON / v) / name
        data = json.loads(gzip.decompress(path.read_bytes()))
        result = summarize(data, source)
        report.setdefault(v, {})[name] = result
        print(v, name, result)
    assert len(report["511"]) == 3 and len(report["512"]) == 4
    write(ECON / "salt.json", report)


def pack(records, path):
    data = json.dumps(records, ensure_ascii=False, separators=(",", ":")).encode("utf8")
    path.write_bytes(gzip.compress(data, mtime=0))
    assert json.loads(gzip.decompress(path.read_bytes())) == records


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot", type=Path)
    parser.add_argument("game", type=Path)
    parser.add_argument("world", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--phase", default="512", choices=("511", "512"))
    args = parser.parse_args()
    folder = args.out.resolve()
    folder.mkdir(parents=True, exist_ok=False)
    env = dict(os.environ)
    for k in ("MT_PROVIDER_KEY", "MT_TEST_TOKEN"):
        env.pop(k, None)
    for k in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        env[k] = str(folder)
    info = read(args.world / "summary.json")
    seed = info["segments"][0]["seed"]
    records = []
    assert info["chunk"] == 1800 and info["hz"] == 10
    for i in range(info["seconds"] // 1800):
        cmd = [str(args.godot.resolve()), "--headless", "--path", str(args.game.resolve()), "--script",
               str(Path(__file__).resolve().with_suffix(".gd")), "--", str(folder / "slot"),
               str(i*1800), seed, args.phase]
        proc = subprocess.run(cmd, env=env, capture_output=True, timeout=200,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        message = (proc.stdout + proc.stderr).decode("utf8", "replace")
        if proc.returncode or "ERROR" in message or "WARNING:" in message:
            raise RuntimeError(message[:1200])
        item = json.loads(next(line[5:] for line in message.splitlines() if line.startswith("SALT ")))
        records.append(item)
        print(args.world.name, item["to"], "replayed", flush=True)
        write(folder / "segments.json", records)
    # A fresh reference and its independent salt replay may run concurrently.
    for _ in range(600):
        try:
            if read(args.world / "summary.json").get("last_read", {}).get("to") == info["seconds"]:
                break
        except json.JSONDecodeError:
            pass  # the reference is writing its latest checkpoint
        time.sleep(2)
    print(summarize(records, args.world), flush=True)
    pack(records, folder / f"{args.phase}-{args.world.name}.json.gz")


if __name__ == "__main__":
    if sys.argv[1:] == ["--audit"]:
        audit()
    else:
        main()
