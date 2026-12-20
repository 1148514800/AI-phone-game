"""Offline isolated action regression for the field timings in first/model. Does not replay model calls."""
import json, hashlib, subprocess
from pathlib import Path
from zipfile import ZipFile

folder=Path("evidence/phase22")
events=[json.loads(line[6:]) for line in (folder/"first/model/engine.txt").read_text(encoding="utf8").splitlines() if line.startswith("TRACE ")]
events=[e for e in events if e["kind"] in ("player_question","accepted","end")]
events=[{k:e[k] for k in ("kind","game_s","actor","say","choice","mode") if k in e} for e in events]
def check(apk):
    pack=Path("tmp/ph22/outcomes.zip")
    pack.parent.mkdir(parents=True,exist_ok=True)
    with ZipFile(apk) as src, ZipFile(pack,"w") as out:
        for file in src.namelist():
            if file.startswith("assets/"): out.writestr(file[7:],src.read(file))
        out.writestr("events.json",json.dumps(events,ensure_ascii=False))
        out.write(folder/"outcomes.gd","outcomes.gd")
    game=subprocess.run(["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(pack),"--script","outcomes.gd"],capture_output=True,timeout=40)
    log=hashlib.sha256(apk.read_bytes()).hexdigest()+"\n"+(game.stdout+game.stderr).decode("utf8").replace("\r","")
    print(log)
    assert "ERROR:" not in log
    return game.returncode,log

header="Final APK resources. Offline, controlled scenarios using decisions from the initial run. No network or model.\n"
code,log=check(Path("dist/Phase2.2/MountainTraveler-Phase2.2.apk"))
(folder/"outcomes.txt").write_text(header+log,encoding="utf8")
assert code==0 and "PASS full set" in log
