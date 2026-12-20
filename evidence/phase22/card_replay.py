"""Offline UI regression for the field timings in first/model. Does not replay model calls."""
import json, hashlib, subprocess
from pathlib import Path
from zipfile import ZipFile

folder=Path("evidence/phase22")
events=[json.loads(line[6:]) for line in (folder/"first/model/engine.txt").read_text(encoding="utf8").splitlines() if line.startswith("TRACE ")]
events=[e for e in events if e["kind"] in ("player_question","accepted","end")]
events=[{k:e[k] for k in ("kind","game_s","actor","say","choice","mode") if k in e} for e in events]
def check(apk):
    pack=Path("tmp/ph22/cards.zip")
    pack.parent.mkdir(parents=True,exist_ok=True)
    with ZipFile(apk) as src, ZipFile(pack,"w") as out:
        for file in src.namelist():
            if file.startswith("assets/"): out.writestr(file[7:],src.read(file))
        out.writestr("events.json",json.dumps(events,ensure_ascii=False))
        out.write(folder/"card_replay.gd","card_replay.gd")
    game=subprocess.run(["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(pack),"--script","card_replay.gd"],capture_output=True,timeout=40)
    log=hashlib.sha256(apk.read_bytes()).hexdigest()+"\n"+(game.stdout+game.stderr).decode("utf8").replace("\r","")
    print(log)
    assert "ERROR:" not in log
    return game.returncode,log

header="Offline card timing regression on exported APK resources. No model requests.\n"
first=Path("tmp/ph22/prepatch/MountainTraveler-Phase2.2.apk")
if first.is_file():
    code,log=check(first)
    (folder/"first/cards.txt").write_text(header+log,encoding="utf8")
code,log=check(Path("dist/Phase2.2/MountainTraveler-Phase2.2.apk"))
(folder/"cards.txt").write_text(header+log,encoding="utf8")
assert code==0 and "13/13" in log
