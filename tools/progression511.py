"""Recompute the 5.10/5.11 offline comparison from captured worlds.

Copy each isolated world58 run's samples.jsonl and summary.json to
evidence/phase511/worlds/{A,B,C}/ before invoking this script.
"""
import json
import statistics
from collections import Counter
from pathlib import Path

from report59 import growth

ROOT = Path(__file__).resolve().parents[1] / "evidence"


def write(file, data):
    file.write_bytes((json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode("utf8"))


def followup(rows, cases):
    """Read the last observed outcome of each case. Cold boots can
    leave an audit in the next process, so do not score pending cases."""
    consecutive = Counter()
    longest = Counter()
    resolved = Counter()
    methods = Counter()
    trials = 0
    energy = 0
    for case in cases:
        key, line = case["k"], case.get("follow", "")
        for trial in case.get("trials", ()):
            assert trial["who"] in case["actors"] and trial["spent"] == 26
            trials += 1
            energy += trial["spent"]
        if "／需" not in line:
            continue
        failed = "只暂缓" in line
        methods[(case["method"] + "_miss") if failed else case["method"]] += 1
        if not failed and consecutive[key]:
            resolved[key] += 1
        consecutive[key] = consecutive[key] + 1 if failed else 0
        longest[key] = max(longest[key], consecutive[key])
    assert sum(methods.values()) == rows[-1]["audit59"][0]
    return {
        "method_audits": methods,
        "max_consecutive_misses": longest,
        "open_miss_streak": consecutive,
        "resolved_streaks": resolved,
        "trials": trials,
        "trial_energy": energy,
        "zero_salt_samples": sum(s["tide"] == 0 for s in rows),
        "zero_camp_food_samples": sum(s["food"] == 0 for s in rows),
        "wallet_peak_share": max(growth(s)["largest_share"] for s in rows),
        "max_pages": max(s["pages"] for s in rows),
        "max_memories": max(p["mem"] for s in rows for p in s["people"].values()),
    }


def growth_comparison(rows, actors):
    """Short habits are calculated from the same six acts as 5.10.
    Mark them as observations, never simulate hypothetical actions."""
    histories = [[r["people"][who]["recent511"] for r in rows] for who in actors]
    for who in actors:
        prev = {}
        for row in rows:
            cur = row["people"][who]["expert511"]
            assert cur.get("changes", 0) >= prev.get("changes", 0)
            for skill, prior in prev.get("skills", {}).items():
                track = cur["skills"][skill]
                assert prior["drills"] <= track["drills"] <= 6
                assert set(prior["deeds"]).issubset(track["deeds"])
            prev = cur
    return {
        "short_habits": Counter(a["habit"] for a in actors.values()),
        "habit_only_changes": sum(a != b for h in histories for a, b in zip(h, h[1:])),
        "habit_differs_from_primary": sum(a["habit"] != a["primary"] for a in actors.values()),
        "learned_count": Counter(len(p["learned"]) for p in actors.values()),
        "unlocked_by_hour": {
            i: sum(len(t["deeds"]) >= 2 and t["drills"] >= 2
                   for p in rows[i * 12 - 1]["people"].values()
                   for t in p["expert511"].get("skills", {}).values()) for i in range(1, 9)
        },
    }


def stats(folder, current):
    entries = [json.loads(x) for x in (folder / "samples.jsonl").read_text("utf8").splitlines()]
    summary = json.loads((folder / "summary.json").read_text("utf8"))
    assert [x["seconds"] for x in entries] == list(range(300, 28801, 300))
    assert summary["hz"] == 10 and len(summary["segments"]) == len(summary["restarts"]) == 16
    assert not summary["warnings"] and summary["last_read"]["to"] == 28800
    for saved, loaded in zip(summary["segments"], summary["restarts"]):
        assert saved["digest"] == loaded["digest"] and saved["seq"] == loaded["seq"]
        assert not saved["errors"] and not loaded["changed"]
    last = entries[-1]
    cases = {r["n"]: r for x in entries for r in x["recent59"]}
    assert sorted(cases) == list(range(1, last["completed"] + 1))
    if current:
        write(folder / "archive.json", list(cases.values()))
    failed = [r for r in cases.values() if "只暂缓" in r.get("follow", "")]
    participants = Counter(who for r in cases.values() for who in r["actors"])
    actors = {}
    for who, p in last["people"].items():
        timeline = [r["people"][who]["habit510"] for r in entries]
        item = {
            "primary": p["habit510"],
            "observed_changes": sum(a != b for a, b in zip(timeline, timeline[1:])),
            "appearances": participants[who],
            "samples_by_style": dict(Counter(timeline)),
            "shipments": p["shipments"], "trips": p["trips"], "role": p["role"],
            "proofs": sum(x["proof"] for x in p["lab59"].values()),
        }
        if current:
            data = p["expert511"]
            learned = {k: evidence["deeds"] for k, evidence in data.get("skills", {}).items()
                       if len(evidence["deeds"]) >= 2 and evidence["drills"] >= 2}
            assert not data.get("pick")
            assert not data.get("best") or (data["best"] in learned and data["best"] == p["habit510"])
            item.update(learned=learned, specialty=data.get("best", ""), habit=p["recent511"],
                        retrainings=data.get("changes", 0), primary_since=round(data.get("since", 0)))
        actors[who] = item
    jobs = list(cases.values())
    assert all(not r.get("player") and r.get("origin") == "本地" for r in jobs)
    result = {
        "seed": last["seed"], "participants": actors,
        "active": Counter(a["primary"] for a in actors.values()),
        "cases": len(cases), "audits": last["audit59"][0],
        "relapses": len(failed), "repairs": last["audit59"][1],
        "by_method": Counter(r["method"] for r in jobs),
        "relapses_by_site": Counter(r["k"] for r in failed),
        "by_hour": {h: {
            "arrivals": sum((h - 1) * 3600 <= r["t"] < h * 3600 for r in jobs),
            "relapses": sum((h - 1) * 3600 <= r["t"] < h * 3600 for r in failed),
        } for h in range(1, 9)},
        "hours": {s["seconds"] // 3600: growth(s) for s in entries if s["seconds"] % 7200 == 0},
        "active_samples": Counter(f["habit510"] for s in entries for f in s["people"].values()),
        "observed_changes": sum(p["observed_changes"] for p in actors.values()),
        "max_still_s": max(f["longest_static_s"] for s in entries for f in s["people"].values()),
        "max_bag": max(f["items"] for s in entries for f in s["people"].values()),
        "stationary_180s": sum(len(seg["stationary_180s"]) for seg in summary["segments"]),
        "final_heap": last["heap_bytes"], "max_heap": max(s["heap_bytes"] for s in entries),
        "max_snap": max(s["snapshot_bytes"] for s in entries), "final_snap": last["snapshot_bytes"],
        "final_uncompressed": last["raw_bytes"], "final_wealth": last["wealth"],
        "final_shells": last["shells"], "goods_sent": last["goods_sent"],
        "events": last["events"], "commission_count": last["commissions"],
        "world_steps": sum(row["tick"]["steps"] for row in entries),
        "write_steps": sum(row["write_tick"]["steps"] for row in entries),
        "written_bytes": sum(seg["writes_bytes"] for seg in summary["segments"]),
        "median_of_300s_p95_us": statistics.median(s["tick"]["p95_us"] for s in entries),
        "median_of_300s_p99_us": statistics.median(s["tick"]["p99_us"] for s in entries),
        "max_step_us": max(s["tick"]["max_us"] for s in entries),
        "max_write_step_us": max(s["write_tick"]["max_us"] for s in entries),
        "steps_over_16667us": sum(s["tick"]["above_16ms"] for s in entries),
        "write_steps_over_16667us": sum(s["write_tick"]["above_16ms"] for s in entries),
        "peak_ore_stock": max(growth(s)["ore"] for s in entries),
        "top_ore_stock": max(f["ore59"] for s in entries for f in s["people"].values()),
    }
    result.update(followup(entries, jobs))
    if current:
        result.update(growth_comparison(entries, actors))
        result.update(specialties=Counter(a["specialty"] for a in actors.values()),
                      retrainings=sum(a["retrainings"] for a in actors.values()))
    return result


if __name__ == "__main__":
    worlds = ROOT / "phase511/worlds"
    out = {}
    for world in "ABC":
        before = stats(ROOT / "phase510/worlds" / world, False)
        after = stats(worlds / world, True)
        assert before["seed"] == after["seed"]
        out[world] = {"510": before, "511": after}
        print(world, before["active"], after["specialties"], after["relapses"], after["audits"])
    write(worlds / "metrics.json", out)
