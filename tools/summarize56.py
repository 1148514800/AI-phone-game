"""Summarize play56 logs and the dedicated test account ledger. Never copy credentials."""
import argparse
from collections import Counter
import csv
import json
import math
from pathlib import Path
import re
import sqlite3

ROOT = Path(__file__).resolve().parents[1]
SECRET = re.compile(r"sk-[a-zA-Z0-9_-]{24,}|BEGIN .*PRIVATE KEY|Bearer\s+\S{20,}", re.I)


def dump(path, data):
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def summarize(directory, out):
    content = (directory / "play.log").read_text(encoding="utf-8")
    if SECRET.search(content):
        raise ValueError("Log must be redacted")
    name = directory.name
    end = re.search(r"^end frames=(\d+) wall_ms=(\d+) world_sec=([\d.]+) ledger=(\d+) shells=(\d+) save=true reload=true", content, re.M)
    if not end or "SCRIPT ERROR" in content:
        raise ValueError(f"Run incomplete or script error in {name}")
    frames, wall, seconds, money, shells = end.groups()
    frames = int(frames)
    times = Counter()
    pages = Counter()
    commands = Counter()
    events = []
    inputs = []
    views = []
    http = {}
    cloud = []
    milestones = []
    trouble = []
    facts = set()
    for line in content.splitlines():
        tokens = line.split(" ", 2)
        if len(tokens) != 3:
            continue
        kind, stamp, body = tokens
        if kind == "input":
            inputs.append((int(stamp), json.loads(body)))
        elif kind == "view":
            page = body.split(" ", 2)[1] or "field"
            views.append((int(stamp), page))
        elif kind == "event55":
            ref, category, ids, record = json.loads(body)
            events.append(dict(frame=int(stamp), page=ref, kind=category, participants=ids, **record))
        elif kind == "http":
            rid, actor, lane, code, reason, delay = body.split()
            http[rid] = dict(frame=int(stamp), actor=actor, lane=lane, http=code, reason=reason,
                             client_ms=int(delay.removesuffix("ms")))
        elif kind == "choice" and body.startswith("云端 "):
            cloud.append(line)
        elif kind == "aim56":
            milestones.append([int(stamp), body])
        elif kind.startswith("TIMEOUT") or kind == "ERROR:":
            trouble.append(line)
        elif kind == "ledger":
            facts.add(stamp+" "+body)
    for i, (at, row) in enumerate(inputs):
        span = (inputs[i+1][0] if i+1 < len(inputs) else frames)-at
        key = "wait" if len(row) < 2 else row[1] if isinstance(row[1], str) else "move+touch" if len(row) > 5 else "move"
        commands[key] += 1
        times[key] += span
    for i, (at, key) in enumerate(views):
        pages[key] += (views[i+1][0] if i+1 < len(views) else frames)-at
    stats = re.findall(r"^stats56 (\d+) walks=(\d+) fights=(\d+) menus=(\d+) dist=([\d.]+)", content, re.M)
    last = list(map(float, stats[-1]))
    final = re.search(r"^finish56 (.+)$", content, re.M)
    finish = json.loads(final.group(1) if final else re.findall(r"^stats56 .* trails=(.+) done=", content, re.M)[-1])
    trail = [e for e in events if e["kind"] == "遗迹"]
    if out:
        (out / (name+"-play.txt")).write_text(content, encoding="utf-8")
        dump(out / (name+"-relics.json"), trail)
        dump(out / (name+"-goals.json"), milestones)
        if cloud:
            (out / (name+"-cloud.txt")).write_text("\n".join(cloud)+"\n", encoding="utf-8")
    report = dict(frames=frames, duration_s=round(frames / 30, 2), wall_ms=int(wall), world_s=round(float(seconds), 2),
                  ledger=[int(money), int(shells)], observed_ledgers=sorted(facts), saved_and_reloaded=True,
                  field_s=round(pages["field"]/30, 2), page_s={k: round(v/30, 2) for k,v in pages.most_common()},
                  commands=commands, move_interval_s=round((times["move"]+times["move+touch"])/30, 2),
                  last_sample=dict(frame=int(last[0]), walk_calls=int(last[1]), fight_calls=int(last[2]),
                                   menu_calls=int(last[3]), field_distance_estimate=round(last[4],1)),
                  wild_sample_frame=frames if final else int(last[0]), issues=trouble, events=Counter(e["kind"] for e in events), wild=finish,
                  responses=Counter(r["reason"] for r in http.values()), cloud_choices=len(cloud))
    return report, http


def ledger(path, out, requests):
    # This DB was created solely for play56 and two Android TLS sessions.
    with sqlite3.connect(path.resolve().as_uri()+"?mode=ro", uri=True) as db:
        db.row_factory = sqlite3.Row
        query = """SELECT request_id,model,created_utc,status,prompt,cached,completion,reasoning,
                   elapsed_ms,charge_nusd FROM calls ORDER BY created_utc"""
        rows = [dict(row) for row in db.execute(query)]
    for row in rows:
        row.update(requests.get(row["request_id"], {}))
    with (out / "calls.csv").open("w", encoding="utf-8", newline="") as fp:
        writer = csv.DictWriter(fp, list(dict.fromkeys(k for r in rows for k in r)))
        writer.writeheader()
        writer.writerows(rows)
    summary = {}
    for group, sample in [("all", rows), ("desktop", [r for r in rows if "frame" in r]),
                          ("other", [r for r in rows if "frame" not in r])]:
        if not sample:
            continue
        delays = sorted(r["elapsed_ms"] for r in sample)
        summary[group] = dict(count=len(sample), statuses=Counter(r["status"] for r in sample),
                              first=sample[0]["created_utc"], last=sample[-1]["created_utc"],
                              gateway_p50_ms=delays[math.ceil(len(delays)*.5)-1],
                              gateway_p95_ms=delays[math.ceil(len(delays)*.95)-1],
                              gateway_max_ms=delays[-1], **{k: sum(r[k] or 0 for r in sample)
                              for k in ["prompt","cached","completion","reasoning","charge_nusd"]})
    summary["unbilled_client_ids"] = sorted(set(requests)-{r["request_id"] for r in rows})
    return summary


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", type=Path)
    parser.add_argument("--logs", type=Path, default=ROOT/"tmp/56")
    parser.add_argument("--out", type=Path, default=ROOT/"evidence/phase56")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    summary = {}
    for name in ["begin", "return"]:
        summary[name], observed = summarize(args.logs/name, args.out)
    if args.db:
        summary["gateway"] = ledger(args.db, args.out, observed)
    dump(args.out/"routes.json", summary)
