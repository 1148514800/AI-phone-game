"""Summarise the untrimmed capture59.csv stream, including slow frames and zero gaps."""
from pathlib import Path
from array import array
from collections import Counter
import csv, gzip, json, math, shutil, statistics, sys

def stats(values):
    a=sorted(values)
    if not a:
        return {}
    return dict(n=len(a),mean=round(statistics.fmean(a),4),p50=a[(len(a)-1)//2],
                p95=a[math.ceil(len(a)*.95)-1],p99=a[math.ceil(len(a)*.99)-1],peak=a[-1])

def check(src,dst):
    summary=json.loads((src/"summary.json").read_bytes())
    assert not summary["live"] and not summary["recording"]
    assert summary["wall_ms"]>=summary["target_s"]*1000 and not summary['error']
    with (src/'profile.csv').open(encoding='utf8') as f:
        reader=csv.DictReader(f)
        cols={name:array('d') for name in reader.fieldnames if name!='page'}
        for row in reader:
            for name,buf in cols.items():
                buf.append(float(row[name]))
    fr=cols["frame_us"]
    result=dict(verified=summary['verified'],source=src.name,frames=len(fr),seconds=summary["wall_ms"]/1000,
                fps=round(len(fr)*1e6/sum(fr),4),over_16_67=sum(x>16667 for x in fr),
                over_33_33=sum(x>33333 for x in fr),over_50=sum(x>50000 for x in fr),
                over_100=sum(x>100000 for x in fr),no_focus=cols["focused"].count(0),
                missing_draw=cols["drawable"].count(0),readback=sum(x>0 for x in cols['readback_us']))
    for col in ("frame_us","process_us","sim_us","draw_calls","render_cpu_ms","render_gpu_ms","steps","network_us"):
        if col in cols:result[col]=stats(cols[col])
    for col in ("save_us","encode_us","validate_us","compare_us","io_us"):
        result[col]=stats(x for x in cols[col] if x>0)
    result["heaviest"]=[dict(frame=i, **{k:cols[k][i] for k in ("elapsed_us","frame_us","steps","sim_us","save_us","io_us","draw_calls")}) for i in sorted(range(len(fr)),key=fr.__getitem__,reverse=True)[:5]]
    ev=[json.loads(l) for l in (src/"events.jsonl").read_bytes().splitlines()]
    progress=[x for x in ev if x.get("event")=="progress"]
    result["events"]=Counter(e.get("event","end") for e in ev)
    result["heap_mib"]=dict(zip(("first","last","max"),[round(v/1048576,3) for v in (cols['heap'][0],cols['heap'][-1],max(cols['heap']))]))
    result["heap_mib_by_quarter"]=[round(statistics.median(cols["heap"][i*len(fr)//4:(i+1)*len(fr)//4])/1048576,3) for i in range(4)]
    result["nodes"]=stats(r["nodes"] for r in progress)
    for field in ("actions","distance","fights","chats","saves","pending","render_ticks"):
        result[field]=summary[field]
    result["save_bytes"]={p.name:p.stat().st_size for p in (src/"save").glob('*.sav')}
    result["cpu_s_including_launch"]=json.loads((src/"cpu.json").read_bytes())['cpu_s']
    dst.mkdir(parents=True,exist_ok=True)
    for fn in ('summary.json','events.jsonl','profile.csv','slow.jsonl'):
        b=(src/fn).read_bytes()
        assert b'sk-' not in b.lower() and b'Bearer ' not in b
        if len(b)>125000:
            (dst/(fn+'.gz')).write_bytes(gzip.compress(b,compresslevel=6,mtime=0))
        else:(dst/fn).write_bytes(b)
    (dst/'stats.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print(src.name,result['verified'],result['fps'],result['frame_us'],result['over_50'],result['save_us'],result['heap_mib'])

if __name__=="__main__":
    for folder in sys.argv[1:]:
        p=Path(folder)
        check(p,Path('evidence/phase511/perf')/p.name)
