"""Validate and summarize two separate real-time desktop captures, without playing or calling the API."""
import csv, hashlib, json, statistics, sys
from pathlib import Path


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def summarize(root):
    meta = json.loads((root / "movie.json").read_text("utf8"))
    end = json.loads((root / "summary.json").read_text("utf8"))
    events = [json.loads(row) for row in (root / "events.jsonl").read_text("utf8").splitlines()]
    minutes = [row for row in events if row["event"] == "minute"]
    progress = [row for row in events if row["event"] == "progress"] + [end]
    outcomes = [row["outcome"] for row in events if row["event"] == "result"]
    with (root / "frames.csv").open(encoding="utf8") as file:
        frames = list(csv.DictReader(file))
    assert len(frames) == meta["sample_count"] == end["frames"] == 43560
    assert all(index == int(row["frame"]) for index, row in enumerate(frames))
    assert end["verified"] and end["saved"] and not end["error"] and not end["pending"]
    assert meta["live"] == end["live"] == bool(outcomes)
    assert outcomes == end["outcomes"] and end["resolved"] == len(outcomes)
    if end["live"]:
        assert all(row["mode"] == "cloud" for row in outcomes)
    else:
        assert all(not row["usage"]["calls"] for row in progress)
    assert 7260000 <= end["wall_ms"] < 7261000 and len(minutes) == 121
    assert end["relics"] == [5, 5, 5] and "settled" in end["done"]
    times = [int(row["ms"]) for row in frames]
    gaps = [b - a for a, b in zip(times, times[1:])]
    assert min(gaps) > 0 and max(gaps) < 10000
    file = root / "snapshot" / ("%012d.sav" % end["saves"])
    first_seen = {}
    for row in progress:
        for key in row["margins"]:
            first_seen.setdefault(key, row["wall_ms"])
    groups = [progress[0]] + [next(v for v in progress if v["wall_ms"] >= limit * 60000)
                              for limit in [30, 60, 90]] + [end]
    windows = []
    for prev, last in zip(groups, groups[1:]):
        window = {"to_ms": last["wall_ms"]}
        for field in ("actions", "walks", "fights", "annals", "distance", "saves", "resolved"):
            window[field] = round(last[field] - prev[field], 2)
        window["areas_observed"] = len({v["area"] for v in progress
                                        if prev["wall_ms"] <= v["wall_ms"] <= last["wall_ms"]})
        windows.append(window)
    output = {key: end[key] for key in ("wall_ms", "game_sec", "render_ticks", "actions", "distance", "walks",
                                       "fights", "saves", "annals", "mem_count", "resolved", "accepted", "max_page_ms")}
    output.update(areas=len({v["area"] for v in progress}), frames=len(frames), gap_max_ms=max(gaps),
                  first_margin_observation_ms=first_seen, windows=windows, save_bytes=file.stat().st_size,
                  save_sha256=digest(file), fps=end["render_ticks"] * 1000 / end["wall_ms"],
                  frame_over50=sum(v["over50"] for v in minutes), frame_peak_ms=max(v["max"] for v in minutes))
    for name in ("p95", "p99", "heap", "nodes", "fps"):
        data = [v[name] for v in minutes]
        output[name + "_per_min"] = dict(first=data[0], median=statistics.median(data), last=data[-1],
                                         peak=max(data), tail_median=statistics.median(data[-30:]))
    return output


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    stats = {name: summarize(folder / name) for name in ("session", "offline")}
    (folder / "wall.json").write_text(json.dumps(stats, indent=2) + "\n", encoding="utf8")
