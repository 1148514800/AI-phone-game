"""Run the paired benchmarks, stability playthrough or film on an invisible Windows desktop.

Use a previously imported disposable project, absolute game and engine paths, a fresh output
directory, and set MT_BENCH_MASK to an available mask for the child process if desired.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
from hidden575 import isolated

root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser(description=__doc__)
p.add_argument("engine",type=Path)
p.add_argument("game",type=Path)
p.add_argument("out",type=Path)
p.add_argument("route",choices=["fixed","dense","journey","film"])
a=p.parse_args()
engine=a.engine.resolve(strict=True)
game=a.game.resolve(strict=True)
if not (game/'project.godot').is_file():
    p.error("expected a Godot project")
out=a.out.resolve()
out.mkdir(exist_ok=False,parents=True)
(out/"save").mkdir()
shutil.copyfile(root/"evidence/phase575/session/snapshot/000000002804.sav",out/"save/000000002804.sav")
short=a.route in ("fixed","dense")
record=a.route=="film"
seconds=65 if short else 465 if record else 7260
env=dict(os.environ,APPDATA=str(out),LOCALAPPDATA=str(out),MT_MODE="offline",
         MT_PROFILE591="1",MT_RATE591="60" if short else "30",
         MT_GPU591=str(int(short)),MT_RECORD591=str(int(record)),
         MT_ROUTE591=a.route if short else "journey")
for key in ("MT_PROVIDER_KEY","MT_TEST_TOKEN","MT_TEST_METER"):
    env.pop(key,None)
stats={}
code=isolated([str(engine),"--path",str(game),"--resolution","960x540","--audio-driver","Dummy",
               "--disable-vsync","--log-file",str(out/"game.log"),"--script",str(root/"tools/capture59.gd"),
               "--","mature",str(out),str(seconds),"offline"],env,stats)
(out/"cpu.json").write_text(json.dumps(stats),encoding="utf8")
if code:
    raise SystemExit(code)
data=json.loads((out/"summary.json").read_bytes())
assert data["verified"] and data["wall_ms"]>=seconds*1000 and not data["live"] and not data["error"]
print(a.route,data["wall_ms"],data["render_ticks"])
