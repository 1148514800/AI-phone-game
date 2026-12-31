"""Reconcile world58 --ledger runs. No saved game, network or model access.

Store samples.jsonl and summary.json under evidence/phase512/economy/{510,511}/
or evidence/phase512/worlds/ for 5.12, each with A, B, C subdirectories.
The optional --extra names a longer run under worlds/.
"""
import argparse
import csv
import gzip
import hashlib
import json
import statistics
from collections import Counter
from itertools import groupby
from pathlib import Path

from progression511 import followup

BASE = Path(__file__).resolve().parents[1] / "evidence"
ECON = BASE / "phase512/economy"
WORLDS = BASE / "phase512/worlds"
SEEDS = dict(A="575057505750575057505750", B="285627566111048206684775", C="555988177132513295703042")


def read(file):
    return json.loads(file.read_text("utf8"))


def write(file, data):
    file.write_bytes((json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode("utf8"))


def series(folder):
    sample = folder / "samples.jsonl"
    raw = sample.read_bytes() if sample.is_file() else gzip.decompress(sample.with_suffix(".jsonl.gz").read_bytes())
    return [json.loads(line) for line in raw.splitlines()]


def history(v, name, summary, rows):
    folder = BASE / ("phase" + v) / "worlds" / name
    prior = read(folder / "summary.json")
    old = series(folder)
    assert len(old) == len(rows)
    for a, b in zip(old, rows):
        for key in ("seconds", "seed", "wealth", "shells", "goods_sent", "shops", "food",
                    "audit59", "orders_created", "loads", "sales", "commissions", "tide"):
            assert a[key] == b[key], (v, name, b["seconds"], key)
        for who in a["people"]:
            for key in ("ore59", "coin59", "items", "shipments", "trips", "habit510", "role"):
                assert a["people"][who][key] == b["people"][who][key]
    return {"economic_samples_matched": len(rows),
            "historical_digest_differences_at_s": [
                now["to"] for then, now in zip(prior["segments"], summary["segments"])
                if then["digest"] != now["digest"]]}


def graduated(p):
    return [k for k, a in p.get("expert511", {}).get("skills", {}).items()
            if len(a["deeds"]) >= 2 and a["drills"] >= 2 and a.get("route512", "legacy")]


def progress(row):
    people = list(row["people"].values())
    return dict(
        primary=Counter(p["expert511"].get("best", "") for p in people),
        learned_count=Counter(len(graduated(p)) for p in people),
        learned=sum(len(graduated(p)) for p in people),
        applied=sum(len(p.get("applied512", [])) for p in people),
        reports=sum(len(p.get("voyages512", {})) for p in people),
        reporters=sum(bool(p.get("voyages512", {})) for p in people),
        retrainings=sum(p["expert511"].get("changes", 0) for p in people))


def actors(rows, flow):
    result = {}
    for who, p in rows[-1]["people"].items():
        timeline = [r["people"][who] for r in rows]
        events = [x for x in flow if x.get("id") == who]
        previous = [x["habit510"] for x in timeline]
        record = p.get("expert511", {})
        learned = graduated(p)
        applied = p.get("applied512", [])
        assert not record.get("best") or record["best"] in learned
        assert set(applied) <= set(learned)
        stories = {}
        old = {}
        for row, point in zip(rows, timeline):
            reports = point.get("voyages512", {})
            for site, route in reports.items():
                stories.setdefault(site, {"route": route, "first_seen_s": row["seconds"]})
            assert {k: value["route"] for k, value in stories.items()} == reports
            now = point["expert511"]
            assert set(graduated(old)) <= set(graduated(point))
            assert set(old.get("applied512", [])) <= set(point.get("applied512", [])) <= set(graduated(point))
            assert not now.get("pick") and not (now.get("best") and now["best"] != point["habit510"])
            assert now.get("changes", 0) >= old.get("expert511", {}).get("changes", 0)
            for k, track in old.get("expert511", {}).get("skills", {}).items():
                current = now["skills"][k]
                assert track["drills"] <= current["drills"] <= 6
                assert set(track["deeds"]) <= set(current["deeds"])
            old = point
        counts = [0] + [point["shipments"] for point in timeline[11::12]]
        streak = max((len(list(block)) for job, block in groupby(q["job"] for q in timeline)
                      if job and job != "sleep"), default=0)
        result[who] = dict(
            role=p["role"], active=p["habit510"], primary=record.get("best", ""),
            learned=learned, applied=applied, retrainings=record.get("changes", 0),
            observed_changes=sum(a != b for a, b in zip(previous, previous[1:])),
            trips=p["trips"], shipments=p["shipments"], credit=p["credit"], shells=p["shells"],
            peak_credit=max(q["credit"] for q in timeline), final_ore=p["ore59"],
            peak_ore=max(q["ore59"] for q in timeline), peak_bag=max(q["items"] for q in timeline),
            ore_events=Counter(x["event"] for x in events), bought=sum(x.get("peer") == who for x in flow),
            max_static_s=max(q["longest_static_s"] for q in timeline),
            job_samples=Counter(q["job"] or "other" for q in timeline),
            longest_same_job_samples=streak, voyages=stories,
            hourly_shipments=[b-a for a, b in zip(counts, counts[1:])],
            operator_completed=p["complete"], operator_failed=p["fail"])
    return result


def commerce(events):
    # Ore from different drops has no persistent serial. Only match observable
    # handoffs and outcomes, never guess the identity of a piece in a pile.
    outcomes = Counter()
    delays, freight = [], []
    forge = load = delivery = None
    manifests = set()
    for i, e in enumerate(events):
        if e["event"] == "load":
            assert forge and forge["purpose"] == "station" and not delivery
            assert forge["t"] <= e["t"] and e["order"] not in manifests
            assert e["qty"] == 2 and 1 <= len(e["crew"]) <= 2
            manifests.add(e["order"])
            if load:
                outcomes["reloaded"] += 1
            load = e
        if e["event"] == "deliver":
            assert load and not delivery and load["t"] <= e["t"]
            assert (e["order"], e["crew"]) == (load["order"], load["crew"])
            assert e["fee"] == 4
            outcomes["freight_in_existing_contracts"] += e["fee"]
            delivery = e
        if e["event"] == "smelt":
            assert forge and forge["t"] <= e["t"]
            lag = round(e["t"] - forge["t"], 2)
            if forge["purpose"] == "station":
                assert delivery and delivery["t"] <= e["t"]
                freight.append(lag)
            else:
                assert lag <= 36.2 and not load and not delivery
                delays.append(lag)
            forge = load = delivery = None
        if e["event"] != "sale":
            continue
        outcomes["paid_credit"] += 2
        if e["purpose"] in ("forge", "station"):
            assert forge is None
            forge = e
        elif e["purpose"] == "survey":
            used = any(x["event"] == "bind" and x["n"] == e["n"] and x["id"] == e["peer"]
                       for x in events[i+1:])
            outcomes["buyer_bound_same_case" if used else "no_bind_same_case"] += 1
        else:
            x = events[i+1]
            assert x["event"] == "heal" and x["id"] == e["peer"] and x["t"] == e["t"]
            outcomes["treated_immediately"] += 1
    return dict(outcomes, station_to_cast_count=len(freight),
                station_to_cast_max_s=max(freight, default=0),
                station_to_cast_median_s=statistics.median(freight) if freight else 0,
                furnace_delay_max_s=max(delays, default=0),
                furnace_delay_median_s=statistics.median(delays) if delays else 0)


def resolutions(cases):
    # Count both sides of a recovery. Several misses may precede one repair
    # at a different station of the same phenomenon.
    table = {}
    open_misses = {}
    for x in cases.values():
        k = x["k"]
        assert (x["method"] == "pair") == (len(x["actors"]) == 2)
        party = "pair" if len(x["actors"]) == 2 else "solo" if x["actors"] else "absent"
        tags = (party, x["method"]) if x["method"] != party else (party,)
        for tag in tags:
            table.setdefault(tag, Counter())
        if "／需" not in x.get("follow", ""):
            for tag in tags:
                table[tag]["unreviewed"] += 1
            continue
        if "只暂缓" in x["follow"]:
            for tag in tags:
                table[tag]["partial"] += 1
            open_misses.setdefault(k, []).append(tags)
        else:
            previous = open_misses.pop(k, [])
            for tag in tags:
                table[tag]["passed"] += 1
                table[tag]["repair_actions"] += bool(previous)
            for failed in previous:
                for tag in failed:
                    table[tag]["eventually_repaired"] += 1
    return table


def evaluate(v, name, curves, extra=False, observer=None):
    folder = (WORLDS if v == "512" else ECON / v) / name
    driver = Path(__file__).with_name("world58.gd") if v == "512" else ECON / "baseline-driver/world58.gd"
    summary, rows = read(folder / "summary.json"), series(folder)
    if observer is not None: driver = observer
    assert summary["driver_sha256"] == hashlib.sha256(driver.read_bytes()).hexdigest()
    seconds = summary["seconds"]
    assert (seconds > 28800 if extra else seconds == 28800)
    hz = summary["hz"]
    assert hz == 10 and summary["chunk"] == 1800 and summary["ledger"]
    assert [r["seconds"] for r in rows] == list(range(300, seconds + 1, 300))
    assert len(summary["segments"]) == len(summary["restarts"]) == seconds // 1800
    assert not summary["warnings"] and summary["last_read"]["to"] == seconds
    for a, b in zip(summary["segments"], summary["restarts"]):
        assert a["digest"] == b["digest"] and a["seq"] == b["seq"] and a["to"] == b["seconds"]
        assert not a["errors"] and not b["changed"]
    last = rows[-1]
    seed = last["seed"]
    if not extra:
        assert seed == SEEDS[name]
    cases = {x["n"]: x for r in rows for x in r["recent59"]}
    assert list(cases) == list(range(1, last["completed"] + 1))
    assert all(not r["player"] and r["origin"] == "本地" for r in cases.values())
    if v == "512":
        write(folder / "archive.json", list(cases.values()))
    totals, events, sales = Counter(), [], Counter()
    inventory = Counter()
    pending = 0
    pressure = Counter()
    # Every sale must be backed by ore in the actual seller's bag. Transfers
    # change the owner, never the global balance. Check all 300-second closes.
    for row in rows:
        assert row["seed"] == seed and row["wealth"] == 2622 and row["shells"] == 2416
        e = row["economy"]
        assert not e["pump"]
        totals.update({"spawns": e["spawns"], "dry_steps": e["dry_steps"],
                       "unit_seconds": sum(e["held_unit_s"].values()),
                       "wound_seconds": e["wound_s"], "wound_with_stock_seconds": e["wound_with_spare_s"]})
        for event in e["flow"]:
            events.append(event)
            op, who = event["event"], event.get("id")
            totals[op] += 1
            if op == "survey":
                assert Counter(event["stock"]) == inventory
                assert cases[event["n"]]["actors"] == event["crew"]
                if event["need"] >= 0:
                    crew = set(event["crew"])
                    if event["strength"] + event["ward"] < event["need"]:
                        pressure["below_forecast"] += 1
                        if event["stock"] and not crew.intersection(event["stock"]):
                            pressure["ore_elsewhere_only"] += 1
                            if max(event["stock"].values()) > 1:
                                pressure["spare_elsewhere_only"] += 1
                    elif crew.intersection(event["stock"]):
                        pressure["sufficient_with_ore_left_in_crew"] += 1
                continue
            if op in ("load", "deliver", "smelt"):
                assert pending == 1
                pending -= int(op == "smelt")
                continue
            assert who in row["people"]
            if op == "drop":
                inventory[who] += 1
            else:
                assert op in ("bind", "heal", "sale") and inventory[who] >= 1
                inventory[who] -= 1
            if op == "sale":
                assert 0 <= event["distance"] <= 2.40001
                assert inventory[who] >= 1 and event["seller_after"] >= 2 and event["buyer_after"] >= 0
                sales[event["purpose"]] += 1
                peer = event["peer"]
                if peer:
                    assert not inventory[peer] and event["buyer_after"] >= 1
                    inventory[peer] += 1
                else:
                    assert event["purpose"] in ("forge", "station") and not pending
                    pending += 1
            assert inventory[who] == event["stock"]
        assert inventory == Counter({k: p["ore59"] for k, p in row["people"].items()})
        smelting = e.get("smelting", {})
        assert totals["smelt"] == smelting.get("cast", 0)
        assert sales["forge"] + sales["station"] == smelting.get("bought", 0)
        assert sales["station"] == smelting.get("station", 0)
        assert totals["deliver"] == smelting.get("sent", 0)
        stock = sum(inventory.values())
        assert totals["heal"] + totals["bind"] == row["audit59"][2]
        assert totals["drop"] == stock + pending + totals["smelt"] + row["audit59"][2]
        curves.append(dict(phase=v, world=name, seconds=row["seconds"], drops=totals["drop"],
                           sales=totals["sale"], to_wound=sales["wound"], to_field=sales["survey"],
                           to_forge=sales["forge"], to_station=sales["station"], delivered=totals["deliver"],
                           bound=totals["bind"], healed=totals["heal"], smelted=totals["smelt"],
                           awaiting_smelting=pending, in_bags=stock, total=stock + pending,
                           salt=row["tide"], dry_seconds=totals["dry_steps"] / hz, meals=row["food"],
                           ore_freight=row["goods_sent"]["ore"], salt_deliveries=row["sales"],
                           wealth=row["wealth"], shells=row["shells"], snapshot_bytes=row["snapshot_bytes"]))
    assert totals["survey"] == len(cases)
    assert totals["drop"] <= totals["spawns"]
    checks = followup(rows, cases.values())
    review = resolutions(cases)
    assert sum(review[k]["repair_actions"] for k in ("solo", "pair")) == last["audit59"][1]
    people = actors(rows, events)
    timed = [r["tick"] for r in rows]
    all_jobs = [s for s in rows if s["seconds"] % 3600 == 0]
    before = Counter()
    freight = []
    for row in all_jobs:
        current = Counter(row["goods_sent"])
        freight.append(dict(current - before))
        before = current
    static = [e for seg in summary["segments"] for e in seg["stationary_180s"]]
    result = dict(seed=seed, seconds=seconds, steps=sum(t["steps"] for t in timed),
                  segments=len(summary["restarts"]), game_sha256=summary["game_scripts_sha256"],
                  flow=totals, pressure=pressure, sales=sales, commerce=commerce(events), final_stock=stock + pending,
                  pending=pending, peak_bag_stock=max(sum(p["ore59"] for p in r["people"].values()) for r in rows),
                  held_distance_estimate=round(sum(sum(r["economy"]["carried_distance"].values()) for r in rows)),
                  dry_seconds=totals["dry_steps"] / hz, salt_delivery_runs=last["sales"],
                  wealth=last["wealth"], shells=last["shells"], credit_top_share_peak=round(max(
                      max(p["credit"] for p in r["people"].values()) /
                      max(sum(p["credit"] for p in r["people"].values()), 1) for r in rows), 4),
                  goods_sent=last["goods_sent"], hourly_freight=freight, orders=last["orders_created"],
                  made=last["economy"]["made"], used=last["economy"]["used"],
                  ore_manifest_units_not_night=last["goods_sent"]["ore"] - totals["deliver"],
                  cancelled=last["cancelled"], short_cash_samples=sum(bool(r["economy"]["short"]) for r in rows),
                  returns=last["economy"]["returns"], events=last["events"], commissions=last["commissions"],
                  active=Counter(p["active"] for p in people.values()), people=people,
                  progress_by_second={r["seconds"]: progress(r) for r in rows
                                      if r["seconds"] in (1800, 3600, 7200, 14400, 28800, 43200, 57600)},
                  stories=Counter(j["route"] for p in people.values() for j in p["voyages"].values()),
                  learned=Counter(k for p in people.values() for k in p["learned"]),
                  applied=Counter(k for p in people.values() for k in p["applied"]),
                  max_static_s=max(p["max_static_s"] for p in people.values()),
                  max_job_samples=max(p["longest_same_job_samples"] for p in people.values()),
                  stationary_180s=static, audits=last["audit59"][0], repairs=last["audit59"][1], review=review,
                  partial=sum("只暂缓" in x.get("follow", "") for x in cases.values()), cases=len(cases),
                  snapshot_bytes=last["snapshot_bytes"], snapshot_peak=max(r["snapshot_bytes"] for r in rows),
                  heap_peak=max(r["heap_bytes"] for r in rows), write_steps=sum(r["write_tick"]["steps"] for r in rows),
                  write_bytes=sum(s["writes_bytes"] for s in summary["segments"]),
                  median_p95_us=statistics.median(t["p95_us"] for t in timed),
                  median_p99_us=statistics.median(t["p99_us"] for t in timed),
                  max_step_us=max(t["max_us"] for t in timed),
                  max_write_step_us=max(r["write_tick"]["max_us"] for r in rows), **checks)
    assert result["steps"] == seconds * hz
    if v != "512":
        result.update(history(v, name, summary, rows))
    return result


def diagnosis():
    base = ECON / "diagnosis"
    summary = {}
    for version in ("511", "393921f", "station"):
        rows = [json.loads(r) for r in (base / (version+".jsonl")).read_bytes().splitlines()]
        assert [r["to"] for r in rows] == list(range(1800,57601,1800))
        assert {r["seed"] for r in rows} == {"512051205120512051205120"}
        if version == "393921f":
            frozen = read(base / version / "D" / "summary.json")
            assert [r["digest"] for r in rows] == [s["digest"] for s in frozen["segments"]]
        series = []
        for row in rows:
            forge = row["forge"]
            pending = forge.get("bought", 0) - forge.get("cast", 0)
            assert pending in (0, 1)
            series.append(dict(seconds=row["to"], total=sum(row["stock"].values()) + pending,
                               held=sum(row["stock"].values()), cast=forge.get("cast", 0),
                               field_and_healing=row["used"]))
        summary[version] = dict(series=series, scans_after_8h=sum(
            (Counter(r["scans"]) for r in rows[16:]), Counter()))
    return summary


def plot(curves, trials):
    """Use common axes for the three historical seeds. D has a longer horizon."""
    colors = {"510": "#798292", "511": "#b45320", "512": "#006f66"}
    comparison = trials and any(r["world"] == "D" for r in curves)
    maximum = max(r["total"] for r in curves)
    baseline_ceiling = max(10, ((max(r["total"] for r in curves if r["world"] in SEEDS) + 4) // 5) * 5)
    if comparison:
        maximum = max(maximum, max(p["total"] for x in trials.values() for p in x["series"]))
    ceiling = max(10, ((maximum + 4) // 5) * 5)
    doc = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 595" width="1000" height="595">',
           '<title>夜潮矿结存，含尚未开炉的库存。A、B、C 为历史种子，D 为独立测试。</title>',
           '<rect width="100%" height="100%" fill="#fff"/>',
           '<g font-family="Microsoft YaHei, Noto Sans CJK SC, sans-serif" font-size="15" fill="#243445">',
           '<text x="25" y="32" font-size="21" font-weight="bold">夜潮矿结存（份）</text>',
           '<text x="972" y="32" text-anchor="end">D 的旧版对照每 30 分钟记录，其余每 5 分钟记录 · 图例标注期末值</text>']
    for index, name in enumerate(dict.fromkeys(r["world"] for r in curves)):
        x, y = 56 + index % 2 * 493, 93 + index // 2 * 266
        series = {v: [r for r in curves if r["world"] == name and r["phase"] == v] for v in colors}
        end = series["512"][-1]["seconds"]
        doc.append(f'<text x="{x-27}" y="{y-16}" font-size="17" font-weight="bold">世界 {name}</text>')
        if comparison and name == "D":
            series = {"511": trials["511"]["series"], "393921f": trials["393921f"]["series"],
                      "512": series["512"]}
        scale = baseline_ceiling if name in SEEDS else ceiling
        for level in range(0, scale+1, 5 if scale <= 35 else 10):
            yy = y + 180 - 180 * level / scale
            doc.append(f'<path d="M{x} {yy:g}h409" stroke="#e4e8ed"/>')
            doc.append(f'<text x="{x-10}" y="{yy+5:g}" text-anchor="end">{level}</text>')
        for i in range(5):
            pos = x + 409*i/4
            label = f"{end*i//14400}" + (" 时" if i == 4 else "")
            doc.append(f'<text x="{pos:g}" y="{y+202}" text-anchor="middle">{label}</text>')
        for i, (v, data) in enumerate(series.items()):
            if not data:
                continue
            color = colors.get(v, "#925782")
            label = "初版" if v == "393921f" else "5." + v[1:]
            xx = x + 72 + i*117
            doc.append(f'<text x="{xx}" y="{y-16}" fill="{color}" font-weight="bold">'
                       f'{label} · {data[-1]["total"]}</text>')
            points = [f'{x},{y+180}'] + [
                f'{x+409*r["seconds"]/end:.1f},{y+180-180*r["total"]/scale:.1f}' for r in data]
            dash = {"510": ' stroke-dasharray="3 4"', "511": ' stroke-dasharray="8 3"',
                    "393921f": ' stroke-dasharray="3 4"', "512": ""}[v]
            doc.append(f'<polyline fill="none" stroke="{color}" stroke-width="2.5"{dash} '
                       f'stroke-linejoin="round" points="{" ".join(points)}"/>')
    doc.append("</g></svg>")
    (ECON / "stock.svg").write_bytes(("\n".join(doc) + "\n").encode("utf8"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", action="store_true", help="validate only the two historical cohorts")
    parser.add_argument("--extra", type=str, help="optional longer run under worlds/")
    args = parser.parse_args()
    curves, report = [], {}
    for v in ("510", "511") if args.baseline else ("510", "511", "512"):
        report[v] = {}
        for name in SEEDS:
            result = evaluate(v, name, curves)
            report[v][name] = result
            print(v, name, "drops", result["flow"]["drop"], "sales", sum(result["sales"].values()),
                  "remaining", result["final_stock"], "dry seconds", result["dry_seconds"])
        assert len({a["game_sha256"] for a in report[v].values()}) == 1
    if args.baseline:
        return
    if args.extra:
        name = args.extra
        assert name.isalnum() and name not in SEEDS
        result = evaluate("512", name, curves, extra=True)
        assert result["game_sha256"] == report["512"]["A"]["game_sha256"]
        report.setdefault("longer", {})[name] = result
    trials = diagnosis() if args.extra == "D" and result["seed"] == "512051205120512051205120" else {}
    if trials:
        write(ECON / "diagnosis" / "comparison.json", trials)
    write(ECON / "metrics.json", report)
    plot(curves, trials)
    with (ECON / "curves.csv").open("w", encoding="utf8", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=list(curves[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(curves)


if __name__ == "__main__":
    main()
