"""Offline, read-only export of a dedicated QA ledger. No player data or tokens."""
import json
import math
from pathlib import Path
import re
import sqlite3
import statistics
import sys

OUT = Path("evidence/phase54")


def read(name):
    return json.loads((OUT/name).read_text())


def website_stats(rows):
    times = sorted(r["elapsed_ms"] for r in rows)
    return {
        "count": len(rows),
        "ok": sum(r["status"]=="ok" for r in rows),
        "p50_ms": statistics.median(times),
        "p95_ms": times[math.ceil(.95*len(times))-1],
        "unknown_charge": sum(r["charge_nusd"] is None for r in rows),
        **{k:sum(r[k] or 0 for r in rows) for k in ["prompt","cached","completion","charge_nusd"]}
    }


def export(ledger):
    with sqlite3.connect(ledger.resolve().as_uri()+"?mode=ro",uri=True) as db:
        db.row_factory = sqlite3.Row
        rows = [dict(row) for row in db.execute(
            "SELECT model,created_utc,status,prompt,cached,completion,reasoning,elapsed_ms,"
            "charge_nusd,reserve_nusd,request_id FROM calls ORDER BY rowid")]
    assert not any(r["status"]=="reserved" for r in rows)
    labels = {}
    for group in ["plans","plans2","offers","final-plans"]:
        for r in read(group+".json"):
            labels[r["request_id"]]=group
    details = {}
    for group in ["shock1","shock2","shock3","shock4","shock5","shock6","shock7","pilot-play","play"]:
        text = (OUT/(group+".log")).read_text()
        for rid in re.findall(r'(?:^http \d+ |"id": ")([a-f0-9]{24})',text,re.M):
            labels[rid]=group
        if group.endswith("play"):
            lines = re.findall(r"^http (\d+) (\w+) (\w+) (\w+) (\d+) (\w+)",text,re.M)
            details[group]=dict(delivered=len(lines),applied=sum(x[-1]=="ok" for x in lines),
                                compose=len(re.findall("^choice .* 云端 .* compose ",text,re.M)))
    for i,row in enumerate(rows):
        row["label"]=labels.get(row["request_id"],"pilot" if i==0 else "unmatched")
    summary = {"usage":website_stats(rows),"client":details}
    for group in sorted({r["label"] for r in rows}):
        summary[group]=website_stats([r for r in rows if r["label"]==group])
    for group in ["scores","scores2","final-scores"]:
        cases = read(group+".json")
        summary[group]={k:sum(bool(r[k]) for r in cases) for k in
                        ["structured","legal","executed","achieved","balanced"]}
        summary[group]["objective"]=sum(r["arc"]["state"]=="won" for r in cases)
    for k, data in [("billing",rows),("summary",summary)]:
        (OUT/(k+".json")).write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n")
    print(summary["usage"],summary["client"])


if __name__=="__main__":
    export(Path(sys.argv[1]))
