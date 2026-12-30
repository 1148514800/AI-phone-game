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
p.add_argument("route",choices=["fixed","dense","journey","film","late512","trace512"])
a=p.parse_args()
engine=a.engine.resolve(strict=True)
game=a.game.resolve(strict=True)
if not (game/'project.godot').is_file():
    p.error("expected a Godot project")
out=a.out.resolve()
out.mkdir(exist_ok=False,parents=True)
(out/"save").mkdir()
late = a.route in ("late512","trace512")
capture = root/"tools/capture59.gd"
if late:
    # Match the guard in capture59 to the new fixture. Keep its original generation.
    fixture=root/"evidence/phase511/perf/continuity/000000005682.sav"
    data=capture.read_bytes()
    assert data.count(b"000000002804.sav")==1 and data.count(b"vault.seq!=2804")==1
    capture=out/"late_capture.gd"
    data=data.replace(b"000000002804.sav",fixture.name.encode()).replace(b"vault.seq!=2804",b"vault.seq!=5682")
    if a.route=="trace512":
        # Sample signal boundaries in the disposable driver only, not in the game.
        # Pair the last pre/post draw marks with the previous process_frame.
        text=data.decode().replace("\r\n","\n")
        def inject(anchor, replacement):
            global text
            assert text.count(anchor)==1
            text=text.replace(anchor,replacement)
        inject("var diag\n", """var diag
var edges512
var input512=0
var pre512=0
var post512=0
func before_draw512():
    pre512=Time.get_ticks_usec()
func after_draw512():
    post512=Time.get_ticks_usec()
""".replace("    ","\t"))
        inject("\tfor warmup in 4:", """    edges512=FileAccess.open(out+"/edges.csv",FileAccess.WRITE)
    edges512.store_line("elapsed_us,frame_us,driver_us,until_pre_us,draw_us,after_post_us")
    RenderingServer.frame_pre_draw.connect(before_draw512)
    RenderingServer.frame_post_draw.connect(after_draw512)
    for warmup in 4:""".replace("    ","\t"))
        inject("\tif previous_us:\n", """    if previous_us:
        edges512.store_line(",".join([stamp-start,stamp-previous_us,input512-previous_us,pre512-input512,post512-pre512,stamp-post512]))
""".replace("    ","\t"))
        inject("\t\trendered+=1\n", "\t\trendered+=1\n\t\tinput512=Time.get_ticks_usec()\n")
        inject("\tprofile.close()", "\tprofile.close()\n\t\tedges512.close()")
        data=text.encode()
    capture.write_bytes(data)
else:
    fixture=root/"evidence/phase575/session/snapshot/000000002804.sav"
shutil.copyfile(fixture,out/"save"/fixture.name)
short=a.route in ("fixed","dense")
record=a.route=="film"
seconds=65 if short else 465 if record else 180 if late else 7260
env=dict(os.environ,APPDATA=str(out),LOCALAPPDATA=str(out),MT_MODE="offline",
         MT_PROFILE591="1",MT_RATE591="60" if short else "30",
         MT_GPU591=str(int(short or late)),MT_RECORD591=str(int(record)),
         MT_ROUTE591=a.route if short else "journey")
for key in ("MT_PROVIDER_KEY","MT_TEST_TOKEN","MT_TEST_METER"):
    env.pop(key,None)
stats={}
code=isolated([str(engine),"--path",str(game),"--resolution","960x540","--audio-driver","Dummy",
               "--disable-vsync","--log-file",str(out/"game.log"),"--script",str(capture),
               "--","mature",str(out),str(seconds),"offline"],env,stats)
(out/"cpu.json").write_text(json.dumps(stats),encoding="utf8")
if code:
    raise SystemExit(code)
data=json.loads((out/"summary.json").read_bytes())
assert data["verified"] and data["wall_ms"]>=seconds*1000 and not data["live"] and not data["error"]
print(a.route,data["wall_ms"],data["render_ticks"])
