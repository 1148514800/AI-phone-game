"""Compare the entire two marathon profiles, retaining slow frames irrespective of cause."""
import csv, gzip, json, math, statistics
from pathlib import Path
from array import array
root = Path(__file__).resolve().parents[1] / "evidence"
profiles = {"511": root/"phase511/perf/continuity", "512": root/"phase512/perf/marathon512"}
fields = ("elapsed_us","frame_us","draw_calls","sim_us","save_us","io_us","steps","network_us")
def measure(src):
    data = {k:array("q") for k in fields}
    with gzip.open(src/"profile.csv.gz","rt",encoding="utf-8") as f:
        for row in csv.DictReader(f):
            for k in fields:
                data[k].append(int(row[k]))
    t = data["frame_us"]
    save = data["save_us"]
    slow = [i for i,x in enumerate(t) if x>50000]
    count = len(t)
    near=lambda i:range(max(0,i-1),min(count,i+2))
    out = dict(frames=count,over50=len(slow),over100=sum(t[i]>100000 for i in slow),
        same_save=sum(save[i]>0 for i in slow),
        within_one_of_save=sum(any(save[j]>0 for j in near(i)) for i in slow),quarters=[])
    for i in range(4):
        q=slice(i*count//4,(i+1)*count//4)
        values=sorted(t[q])
        costs=sorted(y for y in save[q] if y>0)
        out["quarters"].append(dict(frames=len(values),
            over50=sum(x>50000 for x in values),
            p99=values[math.ceil(.99*len(values))-1],
            p999=values[math.ceil(.999*len(values))-1],peak=values[-1],
            saves=len(costs),save_p99=costs[math.ceil(.99*len(costs))-1],
            mean_draw=round(statistics.mean(data["draw_calls"][q]),2)))
    out["slow_neighbours"]=[dict(index=i,rows=[{k:data[k][j] for k in fields} for j in near(i)]) for i in slow]
    return out
if __name__=="__main__":
    d = {version:measure(path) for version,path in profiles.items()}
    for k,x in d.items():
        s=json.loads((profiles[k]/"stats.json").read_text(encoding="utf8"))
        assert x["over50"]==s["over_50"] and x["over100"]==s["over_100"] and x["frames"]==s["frames"]
    (profiles["512"].parent/"tails.json").write_bytes((json.dumps(d,indent=2)+"\n").encode())
