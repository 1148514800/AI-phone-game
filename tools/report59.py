"""Rebuild the numerical tables from checked-in, offline evidence."""
import collections
import csv
import json
from pathlib import Path

base = Path(__file__).resolve().parents[1] / "evidence/phase59"


def read(path):
    return [json.loads(line) for line in path.read_text().splitlines()]


def write(path, data):
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False)+"\n")


def growth(s):
    people = list(s["people"].values())
    wallet = [f["coin59"] for f in people]
    notes = [a for f in people for a in f["lab59"].values()]
    mastered = [a for a in notes if a["seen"]+a["lesson"] and a["proof"]>=2]
    return {
        "skills":sum(f["skill_count"] for f in people),
        "mastered":len(mastered),
        "expert":sum(a["proof"]>=5 and a["seen"]+a["lesson"]>=2 for a in mastered),
        "proofs":sum(a["proof"] for a in notes),
        "lessons":sum(a["lesson"] for a in notes),
        "activations":sum(a["used"] for a in notes),
        "ore":sum(f["ore59"] for f in people),
        "used":s["audit59"][2],
        "wallet":sum(wallet),
        "largest_share":round(max(wallet)/max(1,sum(wallet)),3),
        "salt":s["tide"],
        "bytes":s["snapshot_bytes"],
        "heap":s["heap_bytes"],
        "wealth":s["wealth"],
        "shells":s["shells"]}


def world(w):
    folder=base/"worlds"/w
    data=read(folder/"samples.jsonl")
    summary=json.loads((folder/"summary.json").read_text())
    assert len(summary["restarts"])==16 and summary["last_read"]["to"]==28800
    book={r["n"]:r for s in data for r in s["recent59"]}
    last=data[-1]
    assert len(book)==last["completed"] and last["seconds"]==28800
    write(folder/"archive.json",list(book.values()))
    history=collections.Counter(i for r in book.values() for i in r["actors"])
    failed=[r for r in book.values() if "只暂缓" in r["follow"]]
    return {"cases":len(book),"audits":last["audit59"][0],"relapses":len(failed),
            "repairs":last["audit59"][1],"participations":history,
            "relapses_by_site":collections.Counter(r["k"] for r in failed),
            "max_ore":max(growth(s)["ore"] for s in data),
            "max_single_bag":max(f["items"] for s in data for f in s["people"].values()),
            "max_seconds_unchanged":max(f["longest_static_s"] for s in data for f in s["people"].values()),
            "hours":{int(s["seconds"]/3600):growth(s) for s in data if not s["seconds"]%7200}}


def bench(name):
    rows=list(csv.DictReader((base/"perf"/(name+".csv")).open()))
    assert len(rows)==3600
    t=sorted(int(row["total_us"]) for row in rows)
    return {"p50":t[1800],"p95":t[3420],"p99":t[3564],"max":t[-1],
            "over50":sum(v>50000 for v in t),"over100":sum(v>100000 for v in t),
            "slowest":max(rows,key=lambda r:int(r["total_us"])),
            "max_stages":{k:max(int(r[k]) for r in rows) for k in ("simulation","network_intro","save","encode","compare","validate","wait_io","record")}}


def session():
    minutes=[r for r in read(base/"session/events.jsonl") if r["event"]=="minute"]
    slow=read(base/"session/slow.jsonl")
    return {"minutes":len(minutes),"over50":len(slow),"over100":sum(r[1]>100000 for r in slow),
            "over250":sum(r[1]>250000 for r in slow),"worst":max(slow,key=lambda r:r[1],default=None),
            "slow_during_save":sum(bool(r[4][0]) for r in slow),
            "slow_with_10ms_save":sum(r[4][0]>=10000 for r in slow),
            "slow_with_10ms_simulation":sum(r[3][1]>=10000 for r in slow),
            "slow_with_10ms_capture":sum(r[5]>=10000 for r in slow),
            "peak_heap":max(r["heap"] for r in minutes),
            "not_saving_or_recording":sum(not r[4][0] and not r[5] for r in slow)}


if __name__=="__main__":
    write(base/"worlds/results.json",{w:world(w) for w in "ABC"})
    write(base/"perf/results.json",{v+"-"+m:bench(v+"-"+m) for v in ("58","59") for m in ("plain","record")})
    if (base/"session/summary.json").exists():
        write(base/"session/stalls.json",session())
