"""Summarize complete probe591 --keep-rendering profiles. No outlier exclusions.
Usage: python3 tools/measure60.py TMP_ROOT EVIDENCE_DIR
"""
from pathlib import Path
import csv, json, sys, gzip, shutil, math
from statistics import median

def quant(sorted_data, fraction):
    return sorted_data[max(0, math.ceil(len(sorted_data)*fraction)-1)]

def times(micro):
    values=sorted(micro)
    return dict(n=len(values),p95=quant(values,.95)/1000,p99=quant(values,.99)/1000,
                p999=quant(values,.999)/1000,max_ms=values[-1]/1000,
                over50=sum(i>50000 for i in values),over100=sum(i>100000 for i in values))

def arm(src,dst,required):
    summary=json.loads((src/'summary.json').read_text())
    assert summary['verified'] and not summary['error'] and summary['wall_ms']>=required*1000
    dst.mkdir(exist_ok=True,parents=True)
    with (src/'profile.csv').open() as f:
        reader=csv.DictReader(f)
        rows=list(reader)
    assert all(x.get('submitted') is not None and None not in x for x in rows)
    def col(name): return [int(x[name]) for x in rows]
    gap=col('frame_us')
    ts=col('elapsed_us')
    assert len(gap)==summary['render_ticks'] and abs(sum(gap)-ts[-1])<10000
    with (src/'host.csv').open() as f: host=list(csv.DictReader(f))
    rss=[int(r['rss_kb'])/1024 for r in host if float(r['elapsed_s'])>1]
    quarters=[]
    for i in range(4):
        span=[j for j,t in enumerate(ts) if min(3,t*4//ts[-1])==i]
        quarters.append(dict(times([gap[j] for j in span]),heap_end_mib=round(int(rows[span[-1]]['heap'])/1048576,2),
                             game_s=int(rows[span[-1]]['game_ms'])/1000))
    slow=[i for i,v in enumerate(gap) if v>50000]
    adj={}
    for key in ['save_us','sim_us','network_us','readback_us']:
        v=col(key)
        adj[key]={'max_us':max(v),'frames_with_activity':sum(bool(i) for i in v),
                  'slow_with_activity_pm1':sum(max(v[max(0,i-1):i+2])>0 for i in slow),
                  'slow_with_10ms_pm1':sum(max(v[max(0,i-1):i+2])>=10000 for i in slow)}
    spans={}
    for t,v in zip(ts,gap): spans.setdefault(t//60000000,[]).append(v)
    worst=min(1e6*len(v)/sum(v) for v in spans.values() if sum(v)>59e6)
    report=dict(times(gap),elapsed_s=ts[-1]/1e6,loop_hz=round(len(gap)*1e6/sum(gap),4),
                min_full_minute_hz=round(worst,3),foreground=sum(col('focused')),drawable=sum(col('drawable')),
                forced_no_swap=sum(col('forced')),missing_draws=col('submitted').count(0),
                submitted_intervals=sum(bool(n) for n in col('submitted')),missing_steps=col('steps').count(0),
                progress_s=(int(rows[-1]['game_ms'])-int(rows[0]['game_ms']))/1000,quarters=quarters,
                rss_mib={'first30_median':round(median(rss[:30]),2),'peak':round(max(rss),2),'last30_median':round(median(rss[-30:]),2)},
                intervals=adj,top=sorted(rows,key=lambda r:int(r['frame_us']),reverse=True)[:10])
    for k in ['render_cpu_ms','render_gpu_ms']:
        if k in rows[0]:
            data=sorted(float(x[k]) for x in rows)
            report[k]=dict(p99=quant(data,.99),positive=sum(v>0 for v in data))
    for file in ('host.csv','profile.csv','events.jsonl'):
        with (src/file).open('rb') as source, gzip.open(dst/(file+'.gz'),'wb') as target:
            shutil.copyfileobj(source,target)
    for file in ('summary.json','slow.jsonl','frames.csv'): shutil.copyfile(src/file,dst/file)
    print(src.name,report['loop_hz'],report['p99'],report['over100'],report['missing_draws'],report['forced_no_swap'])
    return report

if __name__=='__main__':
    root,dest=map(Path,sys.argv[1:])
    output={}
    for name,sec in [('endurance',7261),('record',465)]+[(v+s,65) for s in ['30-fixed','60-fixed','60-dense'] for v in ['prev-','rc-']]:
        output[name]=arm(root/name,dest/name,sec)
    (dest/'metrics.json').write_text(json.dumps(output,indent=2)+'\n')
