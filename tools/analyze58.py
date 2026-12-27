"""Reconstruct the two desktop sessions. No network, credentials, replay or injected actions.
Usage: python tools/analyze58.py evidence/phase58
"""
import csv
import json
import sys
from collections import Counter
from pathlib import Path
from statistics import median


def read(path):
    return json.loads(path.read_text(encoding="utf8"))


def put(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf8", newline="\n")


def span(values):
    return dict(first=values[0], last=values[-1], min=min(values), max=max(values), median=median(values))


def summarize(folder):
    events = [json.loads(line) for line in (folder/"events.jsonl").read_text("utf8").splitlines()]
    assert events[0]["event"] == "start" and events[0]["live"]
    requests, cases, assigned, turns, replies = {}, {}, [], {}, []
    for e in events:
        name = e["event"]
        if name == "plan":
            investigation = e["context"]["异象调查"]
            requests[e["id"]] = [investigation["序"], investigation["局面"], e["who"], e["ms"]]
        if name == "facts":
            turns[e["id"]] = e["question"]
        if name == "current":
            case = cases.setdefault(e["n"], dict(n=e["n"], cause=e["cause"], samples=[]))
            case["samples"].append({k: e[k] for k in ["ms", "phase", "read", "target", "signed", "source", "choice"]})
            case["samples"][-1]["party"] = [p[:5] for p in e["participants"]]
            if "result" in e:
                assert "result" not in case and e["result"]["n"] == e["n"]
                case["result"] = e["result"]
        if name == "result":
            r = e["outcome"]
            assert r["mode"] == "cloud"
            replies.append(r)
            if r["id"] in requests:
                n, stage, who, sent = requests[r["id"]]
                assert r["actor"] == who
                assigned.append(dict(case=n, stage=stage, sent=sent, reply=r))
    assert len(set(r["id"] for r in replies)) == len(replies)
    for a in assigned:
        if a["case"] in cases:
            cases[a["case"]].setdefault("responses", []).append(a)
    outcome = [c["result"] for c in cases.values() if "result" in c]
    times = [r["latency_ms"] for r in replies]
    snapshot = {
        "last_ms": events[-1]["ms"], "replies": len(replies),
        "last_usage": [x["usage"] for x in events if x.get("usage")][-1],
        "requests_by_person": Counter(r["actor"] for r in replies),
        "reason": Counter(r["reason"] for r in replies),
        "latency_ms": span(times),
        "field_inputs": len(requests),
        "cases_started": len(cases),
        "completed_by_method": Counter(o["method"] for o in outcome),
        "opening_source": Counter(o["origin"] or "unassigned" for o in outcome),
        "player_participated": sum(o["player"] for o in outcome),
        "field_outcomes": outcome,
        "turns": [{"question": turns[r["id"]], "reply":r} for r in replies if r["id"] in turns],
    }
    if folder.name == "session":
        last = events[-1]
        assert last["event"] == "end" and last["verified"] and last["live"] and last["wall_ms"] >= 7200000
        assert not last["error"] and last["saved"] and last["pending"] == 0
        assert last["outcomes"] == replies and last["accepted"] == snapshot["reason"]["ok"]
        assert last["usage"]["calls"] <= 110 and last["usage"]["spent"] <= 207147
        assert last["usage"]["calls"]-81 == len(replies)
        minute = [r for r in events if r["event"] == "minute"]
        moves = [r for r in events if r["event"] == "progress"] + [last]
        snapshot["play"] = {
            "minutes": len(minute), "ticks": last["render_ticks"], "fps": last["render_ticks"]*1000/last["wall_ms"],
            "frame_summary_by_minute": {k: span([m[k] for m in minute]) for k in ["p50","p95","p99","max","fps","nodes","heap"]},
            "over_50ms": sum(m["over50"] for m in minute), "saves": last["saves"]-moves[0]["saves"],
            "actions": last["actions"], "fight_inputs": last["fights"], "walk_inputs": last["walks"],
            "game_s": round(last["game_sec"]-moves[0]["game_sec"],2), "chats": last["chats"],
            "place_samples": Counter(e["area"] for e in moves),
            "areas_changed": sum(i["area"] != j["area"] for i,j in zip(moves,moves[1:])),
            "new_margins": list(set(last["margins"]) - set(moves[0]["margins"])),
            "last_paid_result_ms":replies[-1]["wall_ms"],
        }
        samples = list(csv.DictReader((folder/"process.csv").open("r", encoding="ascii")))
        snapshot["process"] = {k: span([int(s[k]) for s in samples]) for k in samples[0]}
        snapshot["process"]["cpu_logical_cores"] = round(
            (int(samples[-1]["cpu_ms"])-int(samples[0]["cpu_ms"])) /
            (1000*(int(samples[-1]["s"])-int(samples[0]["s"]))), 4)
    put(folder/"cases.json", list(cases.values()))
    put(folder/"analysis.json", snapshot)
    print(folder.name, snapshot["reason"], "closures", len(outcome))


if __name__ == "__main__":
    root = Path(sys.argv[1])
    summarize(root/"interrupted")
    if (root/"session"/"summary.json").exists():
        summarize(root/"session")
