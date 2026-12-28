"""Rebuild frame summaries from probe591.py directories or archived CSVs."""
import argparse
import csv
import gzip
import json
import math
from pathlib import Path


def read(path):
    if path.is_file():
        return path.open()
    return gzip.open(str(path)+".gz", "rt")


def pct(data, fraction):
    return round(data[max(0, math.ceil(len(data)*fraction)-1)], 3)


def summarize(rows):
    ms = sorted(row['frame_us']/1000 for row in rows)
    sec = sum(ms)/1000
    slow = [r for r in rows if r['frame_us']>50000]
    result = dict(n=len(ms), seconds=round(sec, 3), fps=round(len(ms)/sec, 3),
                  draws_per_s=round(sum(min(r['rendered'],1) for r in rows)/sec, 3),
                  focused=sum(r['focused'] for r in rows), drawable=sum(r['drawable'] for r in rows),
                  forced=sum(r['forced'] for r in rows), p50=pct(ms,.50), p95=pct(ms,.95),
                  p99=pct(ms,.99), worst=ms[-1],
                  heap_mib=[round(r['heap']/1048576,2) for r in (rows[0],rows[-1])],
                  over50=len(slow), over100=sum(v>100 for v in ms), over250=sum(v>250 for v in ms),
                  steps=sum(r['steps'] for r in rows))
    for key in ['sim_us','network_us','save_us','readback_us','io_us','render_cpu_ms','render_gpu_ms']:
        if key not in rows[0]: continue
        samples=sorted(r[key]/(1 if key.endswith('ms') else 1000) for r in rows if r[key])
        if not samples: continue
        result[key]=dict(nonzero=len(samples), p99_ms=pct(samples,.99), peak_ms=round(samples[-1],3),
                         during_slow=sum(bool(r[key]) for r in slow))
    return result


def report(directory):
    with read(directory/'profile.csv') as f:
        rows=[{k:(v if k=='page' else float(v) if k.endswith('_ms') else int(v))
               for k,v in row.items()} for row in csv.DictReader(f)]
    with read(directory/'host.csv') as f:
        host=list(csv.DictReader(f))
    rss=[int(r['rss_kb']) for r in host]
    cpu=sorted(float(r['cpu']) for r in host)
    summary=json.loads((directory/'summary.json').read_text())
    assert summary['verified'] and len(rows)==summary['render_ticks'] and not summary['error']
    data=summarize(rows)
    data.update(dict(host_peak_mib=round(max(rss)/1024,2),cpu_median=pct(cpu,.5),cpu_p95=pct(cpu,.95),
                     worst_frames=sorted(rows,key=lambda r:-r['frame_us'])[:8]))
    for label,test in [('focused',lambda r:r['focused']),('hidden',lambda r:not r['drawable']),
                       ('unfocused_visible',lambda r:not r['focused'] and r['drawable'])]:
        part=list(filter(test,rows))
        if part and len(part)!=len(rows): data[label+'_stats']=summarize(part)
    return data


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('root',type=Path)
    parser.add_argument('dest',type=Path)
    args=parser.parse_args()
    out={}
    for path in sorted(args.root.iterdir()):
        if not (path/'summary.json').is_file() or not list(path.glob('profile.csv*')): continue
        d=out[path.name]=report(path)
        print(path.name,*(d[k] for k in ['fps','p95','p99','over50','over100','worst','focused','drawable','n']))
    args.dest.write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n')
