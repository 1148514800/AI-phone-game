"""Audit isolated test receipts. No provider requests, game credentials or player saves."""
from collections import Counter, defaultdict
import json
import math
from pathlib import Path
import re
import sqlite3
from statistics import median
import sys

OUT = Path("evidence/phase55")


def store(name, obj):
    (OUT / name).write_text(json.dumps(obj, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")


def stats(rows):
    times = sorted(r["elapsed_ms"] for r in rows)
    return {"count":len(rows), "gateway":dict(Counter(r["status"] for r in rows)),
            "p50_ms":median(times), "p95_ms":times[math.ceil(.95*len(times))-1],
            "unknown":sum(r["charge_nusd"] is None for r in rows),
            **{k:sum(r[k] or 0 for r in rows) for k in
               ("prompt","cached","completion","reasoning","charge_nusd")}}


def events(text):
    stories = defaultdict(list)
    for stamp, blob in re.findall(r"^event55 (\d+) (.+)$", text, re.M):
        thread, name, cast, node = json.loads(blob)
        history = stories[thread]
        assert node["prev"] == (history[-1]["seq"] if history else 0)
        assert history or thread == node["seq"]
        history.append(dict(node, frame=int(stamp), cast=cast, kind=name))
    return stories


def audit(db_file):
    with sqlite3.connect(db_file.resolve().as_uri()+"?mode=ro",uri=True) as db:
        db.row_factory = sqlite3.Row
        rows = [dict(r) for r in db.execute(
            "SELECT model,created_utc,status,prompt,cached,completion,reasoning,elapsed_ms,"
            "charge_nusd,reserve_nusd,request_id FROM calls ORDER BY rowid")]
    assert rows and not any(r["status"]=="reserved" for r in rows)
    labels, client = {}, {}
    for name in ("interrupted.log", "cloud-pairs.txt", "play.log"):
        text = (OUT/name).read_text(encoding="utf-8")
        outcomes = {}
        if name.endswith(".log"):
            for frame, rid, who, kind, http, why in re.findall(
                    r"^http (\d+) (\w+) (\w+) (\w+) (\d+) (\w+)", text, re.M):
                outcomes[rid] = dict(actor=who, frame=int(frame), kind=kind, http=int(http), reason=why)
            story = events(text)
            store(name[:-4]+"-stories.json", story)
        else:
            for row in text.splitlines():
                if row.startswith("reply55 "):
                    obj, _ = json.JSONDecoder().raw_decode(row[8:])
                    outcomes[obj.pop("id")]=obj
        for rid, details in outcomes.items():
            assert rid not in labels
            labels[rid]=(name,details)
        client[name] = {"reasons":dict(Counter(r["reason"] for r in outcomes.values())),
                        "actors":dict(Counter(r["actor"] for r in outcomes.values())),
                        "decisions":dict(Counter(re.findall(r"^choice \d+ 云端 \w+ \w+ (\w+)",text,re.M)))}
    for r in rows:
        r["run"],r["client"]=labels.get(r["request_id"],("unmatched",{}))
    summary = {"total":stats(rows), "client":client}
    for group in sorted({r["run"] for r in rows}):
        summary[group]=stats([r for r in rows if r["run"]==group])
    store("billing.json",rows)
    store("summary.json",summary)
    print(summary["total"],summary["client"]["play.log"])


if __name__ == "__main__":
    audit(Path(sys.argv[1]))
