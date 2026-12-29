"""Headless, offline simulation in a new temporary profile. No game user data.

python tools/world58.py GODOT_EXE IMPORTED_GAME NEW_OUTPUT_DIR --hz 10
Runs in separate half-hour game-time processes, plus one final cold read.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time

SCRIPT = Path(__file__).with_suffix(".gd").resolve()


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot", type=Path)
    parser.add_argument("project", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--hz", type=int, choices=(10, 60), default=10)
    parser.add_argument("--seconds", type=int, default=8*3600)
    parser.add_argument("--chunk", type=int, default=1800)
    parser.add_argument("--seed", default="575057505750575057505750")
    parser.add_argument("--ledger", action="store_true", help="Observe individual night ore receipts, wounds, freight and salt shortages")
    args = parser.parse_args()
    assert len(args.seed) == 24 and all(i in "0123456789abcdef" for i in args.seed)
    assert args.seconds >= 300 and args.chunk >= 300
    game = args.project.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    profile = out / 'profile'
    profile.mkdir()
    env = dict(os.environ, MT_SEED58=args.seed)
    env["MT_LEDGER512"] = "1" if args.ledger else ""
    for k in ('MT_PROVIDER_KEY', 'MT_TEST_TOKEN'):
        env.pop(k, None)
    for k in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        env[k] = str(profile)
    totals = {"hz":args.hz, "seconds":args.seconds, "chunk":args.chunk,
              "mode":"headless offline, no player input", "driver_sha256":sha(SCRIPT),
              "game_scripts_sha256":hashlib.sha256("".join(f.name+sha(f) for f in sorted(game.glob("*.gd"))).encode()).hexdigest(),
              "segments":[], "restarts":[], "warnings":[]}
    if args.ledger:
        totals["ledger"] = True
    started = time.monotonic()
    for n in list(range(0,args.seconds,args.chunk)) + [args.seconds]:
        seconds = min(args.chunk, args.seconds-n)
        name = str(n)
        log = out / (name+'.log')
        cmd = [str(args.godot.resolve()),'--headless','--path',str(game),'--log-file',str(log),
               '--script',str(SCRIPT),'--',str(out/'slot'),name,str(seconds),str(args.hz)]
        stamp = time.monotonic()
        proc = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=1600,
                              creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
        text = log.read_text('utf-8') if log.is_file() else proc.stdout.decode('utf-8','replace')
        results = []
        if proc.returncode or any(x in text for x in ('FAIL ', 'ERROR:', 'WARNING:')):
            raise RuntimeError(name+' exit '+str(proc.returncode)+' '+str([v[:180] for v in text.splitlines() if v and not v.startswith('SAMPLE ')][:10]))
        with (out / 'samples.jsonl').open('a', encoding='utf8') as samples:
            for line in text.splitlines():
                head, _, data = line.partition(' ')
                if head=='LOAD':
                    item = json.loads(data)
                    previous=totals["segments"][-1]
                    assert item['seconds']==previous['to'] and item['seq']==previous['seq'] and item['digest']==previous['digest']
                    totals['restarts'].append(item)
                    if item['changed']:
                        totals['warnings'].append(["reinitialized",n,item["changed"]])
                if head=='SAMPLE':
                    samples.write(data+'\n')
                if head=='RESULT':
                    results.append(json.loads(data))
        assert len(results)==1 and not results[0]['errors'] and results[0]['to']==n+seconds
        item=results[0]
        assert item['seed']==args.seed
        item['wall_s']=round(time.monotonic()-stamp,3)
        if seconds:
            totals["segments"].append(item)
        else:
            totals["last_read"]=item
        totals["elapsed_s"]=round(time.monotonic()-started,3)
        assert len(totals["restarts"]) == len(totals["segments"]) - int(seconds>0)
        (out/'summary.json').write_text(json.dumps(totals,indent=1,ensure_ascii=False)+'\n',encoding='utf8')
        print('offline', args.hz, item['to'], 'saved', item['seq'], 'process_s',item['wall_s'],
              'stops',len(item['stationary_180s']),'cold boots',len(totals["restarts"]),flush=True)


if __name__=='__main__':
    main()
