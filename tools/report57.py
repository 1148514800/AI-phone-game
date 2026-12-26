"""Summarize the RC playbacks. A dedicated ledger and no bearer tokens are required."""
import argparse
import csv
from collections import Counter
import json
import math
from pathlib import Path
import re
import sqlite3

from summarize56 import dump, summarize


def trace(folder, out):
    result, requests = summarize(folder, out)
    text = (folder/"play.log").read_text()
    if out:
        # Redact workstation path only. Preserve errors, frame counts and choices.
        path = out/(folder.name+"-play.txt")
        path.write_text(re.sub(r"Done recording movie at path: .*/journey.avi",
                               "Done recording movie at path: journey.avi", text))
    samples = [dict((k, int(v)) for k, v in re.findall(r"(\w+)=(\d+)", line))
               for line in text.splitlines() if line.startswith("sample57 ")]
    result["ranges"] = {k: [min(r[k] for r in samples), max(r[k] for r in samples)]
                        for k in ("nodes", "saves", "memory", "requests", "queue")}
    encounters = {}
    for stamp, name, info, hp, player, clock in re.findall(
            r"^wave57 (\d+) (\w+) (\[.*?\]) hp=(\d+) player=(\d+) game=([\d.]+)", text, re.M):
        phase, shell, pulse, ally, dead = json.loads(info)
        hit = encounters.setdefault(name, dict(start=int(stamp), start_s=float(clock), max_hp=int(hp),
                                               turns=[], assist=[], min_sample_hp=100))
        if phase and phase not in hit["turns"]:
            hit["turns"].append(phase)
        if ally and phase not in hit["assist"]:
            hit["assist"].append(phase)
        hit["min_sample_hp"] = min(int(player), hit["min_sample_hp"])
        if dead:
            hit.update(end=int(stamp), elapsed=round(float(clock)-hit["start_s"], 2))
    result["guardians"] = encounters
    result["pilot_alerts"] = [line for line in text.splitlines()
                              if line.startswith(("missing tap", "TIMEOUT", "SCRIPT ERROR", "ERROR:"))]
    return result, requests


def charges(db_path, out, observed, recorded):
    with sqlite3.connect(db_path.resolve().as_uri()+"?mode=ro", uri=True) as db:
        db.row_factory = sqlite3.Row
        rows = [dict(row) for row in db.execute("""
            SELECT account,request_id,model,created_utc,status,prompt,cached,completion,reasoning,
                   elapsed_ms,charge_nusd FROM calls ORDER BY created_utc""")]
    groups = {}
    for row in rows:
        rid = row["request_id"]
        if row.pop("account") == "mobile":
            row["group"] = "android"
        elif rid in observed:
            row["group"] = "return"
        elif rid in recorded:
            row["group"] = "long"
        else:
            row["group"] = "other"
        row.update(observed.get(rid, recorded.get(rid, {})))
    with (out/"calls.csv").open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, list(dict.fromkeys(k for r in rows for k in r)), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    for group in ["all", "android", "return", "long", "other"]:
        section = [r for r in rows if group == "all" or r["group"] == group]
        if not section:
            continue
        delays = sorted(r["elapsed_ms"] for r in section)
        totals = {k: sum(r[k] or 0 for r in section) for k in
                  ["prompt", "cached", "completion", "reasoning", "charge_nusd"]}
        # Only valid for the measured off-peak window of this RC session.
        offpeak = (totals["prompt"]-.98*totals["cached"]+4*totals["completion"])/1e6
        groups[group] = dict(count=len(section), statuses=Counter(r["status"] for r in section),
                             first=section[0]["created_utc"], last=section[-1]["created_utc"],
                             p50_ms=delays[math.ceil(len(delays)*.5)-1],
                             p95_ms=delays[math.ceil(len(delays)*.95)-1], max_ms=delays[-1],
                             estimate_offpeak_CNY=round(offpeak, 8), **totals)
    groups["missing_ids"] = sorted((set(observed) | set(recorded))-{r["request_id"] for r in rows})
    return groups


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", type=Path)
    parser.add_argument("--logs", type=Path, default=Path("tmp/57"))
    parser.add_argument("--out", type=Path, default=Path("evidence/phase57"))
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    report = {}
    for route in ("begin", "return"):
        report[route], ids = trace(args.logs/route, args.out)
    report["long"], recorded = trace(args.logs/"long", args.out)
    if args.db:
        report["gateway"] = charges(args.db, args.out, ids, recorded)
    dump(args.out/"routes.json", report)
