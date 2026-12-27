"""Read-only reduction of the frame and live run telemetry. No credentials or network."""
from collections import Counter
import json, statistics as st, sys
from pathlib import Path

def loads(path):
    return json.loads(path.read_text('utf8'))

def lines(path):
    return [json.loads(v) for v in path.read_text('utf8').splitlines() if v]

def profile(data):
    results={}
    for build in ['base','candidate']:
        runs=[d for d in data if d['name'].startswith(build)]
        assert len(runs)==3
        row=results[build]={'cpu_s':st.median(d['cpu_s'] for d in runs),'first_ms':st.median(d['device']['init_first_frame_ms'] for d in runs),'launch_ms':st.median(d['device']['startup_ms'] for d in runs)}
        for i in range(5):
            group=[d['scenes'][i] for d in runs]
            assert len({(x['scene'],x['page'],x['pos'],x['saves']) for x in group})==1
            item=row[group[0]['scene']]={}
            for k in ['ms','draw','objects','gpu','cpu']:
                item[k]=[st.median(x[k][i] for x in group) for i in range(5)]
            for k in ['over16','over33','heap','texture','nodes','saves']:
                item[k]=st.median(x[k] for x in group)
    return results

def calls(events,limit,carry=None):
    rows=[v['outcome'] for v in events if v['event']=='result' and v['ms']<=limit]
    ms=sorted(r['latency_ms'] for r in rows)
    usage=[v['usage'] for v in events if v['ms']<=limit and 'usage' in v][-1]
    if carry: usage={k:usage[k]-carry.get(k,0) for k in usage}
    count=Counter(r['reason'] for r in rows)
    return dict(count=len(rows),ok=count['ok'],ratio=count['ok']/len(rows),median=st.median(ms),
                p95=ms[int(len(ms)*.95)],max=max(ms),reasons=count,actors=Counter(r['actor'] for r in rows),
                kinds=Counter(r['kind'] for r in rows),usage=usage)

def session(folder):
    events=lines(folder/'session/events.jsonl')
    minutes=[v for v in events if v['event']=='minute']
    previous=lines(folder.parent/'phase574/session/events.jsonl')
    t=loads(folder.parent/'phase574/session/summary.json')['wall_ms']
    report=loads(folder/'session/summary.json')
    assert report['verified'] and len(minutes)>=120
    carry=loads(folder/'interrupted.json')['meter']
    result={'calls':calls(events,report['wall_ms'],carry),'prior_ledger':carry,'paired_window_ms':t,'previous':calls(previous,t),'first_window':calls(events,t,carry)}
    result['fps']=report['render_ticks']*1000/report['wall_ms']
    result['frames_over_50ms']=sum(m['over50'] for m in minutes)
    for k in ['p95','p99','max','heap','nodes','fps']:
        sample=[r[k] for r in minutes]
        result[k+'_minutes']=[min(sample),st.median(sample),max(sample),sample[-1]]
    result['areas']={}
    for e in events:
        if e['event']=='progress':result['areas'].setdefault(e['area'],e['ms'])
    result['choices']=Counter(e['outcome'].get('choice','-') for e in events if e['event']=='result')
    result['traces']=sum(1 for e in events if e['event']=='evidence')
    result['survey_calls']=sum(1 for e in events if e['event']=='result' and e['outcome'].get('survey'))
    return result

if __name__=='__main__':
    where=Path(sys.argv[1])
    for tag in ['','quiet']:
        target=where/(tag+'profile.json')
        if target.is_file():
            (where/(tag+'medians.json')).write_text(json.dumps(profile(loads(target)),indent=2),'utf8')
    if (where/'session/summary.json').exists():
        (where/'live-stats.json').write_text(json.dumps(session(where),ensure_ascii=False,indent=2),'utf8')
