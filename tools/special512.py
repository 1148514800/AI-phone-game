"""Run the independent offline probes in a clean APPDATA. No provider requests."""
import os,sys,re,json,subprocess,tempfile
from pathlib import Path
from argparse import ArgumentParser

root=Path(__file__).resolve().parents[1]
ev=root/'evidence'
p=ArgumentParser()
p.add_argument('engine',type=Path)
p.add_argument('game',type=Path)
p.add_argument('out',type=Path)
p.add_argument('only',nargs='*')
args=p.parse_args()
game=args.game.resolve()
logs=args.out/'special'
logs.mkdir(exist_ok=True,parents=True)
a=ev/'phase575/session/snapshot/000000002804.sav'
b=ev/'phase58/interrupted/000000003289.sav'
c=ev/'phase511/growth/legacy510/000000000289.sav'
d=ev/'phase511/perf/continuity/000000005682.sav'
extras=dict(branches58=[a],branches58_recovery=[ev/'phase58/life/frozen/recovery','after'],
            facts58=[a.parent],field59_test=[a],peer58=[b,'after'],phase510=[a],relief511_test=[a],
            migrate591=[a,b,c,d],expertise511=[c],growth512=[d])
suite=list(json.loads((ev/'phase511/tests/special.json').read_bytes()))+['voyage_check512','art512','growth512','economy512']
results={}
failed=[]
for name in args.only or suite:
    assert name in suite
    gd=game/'tests'/(name+'.gd')
    if not gd.exists():gd=root/'tools'/gd.name
    argv=[args.engine,'--headless','--path',game,'--script',gd,'--',*extras.get(name,[])]
    with tempfile.TemporaryDirectory() as profile:
        env=dict(os.environ,MT_MODE='offline',APPDATA=profile,LOCALAPPDATA=profile,XDG_DATA_HOME=profile)
        for key in ('MT_TEST_TOKEN','MT_PROVIDER_KEY','MT_TEST_METER'):env.pop(key,None)
        res=subprocess.run(argv,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=420,
                           env=env,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
    text=res.stdout.decode('utf8','replace').replace('\r\n','\n')
    assert not re.search(r'sk-[A-Za-z0-9_-]{20,}',text)
    (logs/(name+'.txt')).write_bytes(text.encode())
    if res.returncode!=0 or not text.strip() or re.search('FAIL |ERROR:|WARNING:',text):
        failed.append(name)
    results[name]=dict(exit=res.returncode,ok=name not in failed,last=text.strip().splitlines()[-1][:450] if text.strip() else '')
    print(name,results[name]['ok'],results[name]['last'][:70],flush=True)
    (args.out/'special.json').write_text(json.dumps(results,indent=2,ensure_ascii=False),encoding='utf8')
print('Failed',failed)
sys.exit(int(bool(failed)))
