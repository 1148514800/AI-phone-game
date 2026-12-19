"""Generate a previous-format test journey using v0.1.1 source. No installed saves are opened."""
from pathlib import Path
from hashlib import sha256
import tempfile, subprocess, zipfile, os

root=Path(__file__).resolve().parents[2]
os.chdir(root)
engine=Path("tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe").resolve()
trial=Path(tempfile.mkdtemp(dir="tmp",prefix="journey20-")).resolve()
former=trial/"original"
former.mkdir()
archive=Path("dist/Phase1.1/MountainTraveler-Phase1.1-Source.zip")
expected="ed2cb472a6bc8ee35721295f83f7388e4dfe17d90f6a19731000b9bfed77f837"
assert expected==sha256(archive.read_bytes()).hexdigest()
with zipfile.ZipFile(archive) as z:
    for name in z.namelist():
        if name.startswith("MountainTraveler/game/") and len(name.split("/"))==3 and name.endswith((".gd","project.godot")):
            (former/Path(name).name).write_bytes(z.read(name))
lines=["Desktop model of save migration. Baseline v0.1.1 archive "+expected]
def run(folder,name,script,extra=()):
    path=trial/(name+".gd")
    path.write_text('extends SceneTree\nconst Game=preload("res://expedition.gd")\nfunc _init():\n\tvar args=OS.get_cmdline_user_args()\n\tvar g=Game.new(args[0])\n\tvar s=g.s\n'+script.replace('    ','\t'),encoding="utf8")
    result=subprocess.run([str(engine),"--headless","--path",str(folder),"--script",str(path),"--",str(trial/"snapshot"),*extra],
                          timeout=30,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    text=result.stdout.decode("utf8","replace").replace("\r","")
    lines.append(name+" exit "+str(result.returncode)+"\n"+text)
    assert result.returncode==0 and "FAIL" not in text and "ERROR:" not in text and "PASS" in text
    return text
old=run(former,"old",'''
    s.p.pos=g.CAMP
    var ok=g.meet(true,35)
    s.p.pos=g.Valley.POINTS.storm[0]
    g.unseal("storm")
    s.p.pos=g.Valley.POINTS.pipe[0]
    g.interact("pipe")
    s.trust=3
    s.power=1
    s.food=6
    s.pack.append("ore4")
    ok=ok and g.save() and s.schema==2 and not s.has("folk") and s.skills.has("bolt") and s.done.has("pipe")
    print("old world ",s.world)
    print("PASS old schema 2: party, chest, evidence, inventory" if ok else "FAIL")
    quit(0 if ok else 1)
''')
world=old.split("old world ")[1].splitlines()[0]
files={p:sha256(p.read_bytes()).hexdigest() for p in (trial/"snapshot").glob("*.sav")}
run(root/"game","current",'''
    var ok=s.world==args[1] and s.schema==3 and s.folk.size()==5 and s.monsters.size()==22 and s.joined and s.p.pos==Vector2(60,87)
    ok=ok and s.power==1 and s.trust==3 and s.food==6 and s.pack==["ore4"] and s.skills==["fire","bolt"] and s.done.has("pipe") and s.done.has("storm")
    ok=ok and g.save()
    var other=Game.new(args[0])
    ok=ok and other.s==s
    print("PASS new schema 3: same world, location, pact, inventory and rewards, 5 people, stable after resave" if ok else "FAIL")
    quit(0 if ok else 1)
''',[world])
assert all(sha256(p.read_bytes()).hexdigest()==h for p,h in files.items())
lines.append("PASS preceding generations unchanged. Archived source and fresh temporary snapshots only.")
report="\n".join(lines)
print(report)
Path("evidence/phase20/migration.txt").write_text(report,encoding="utf8")
