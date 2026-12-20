from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
from subprocess import run, STDOUT, PIPE
apk = Path('dist/Phase3.0/MountainTraveler-Phase3.0.apk')
driver = "east30_run"
pack = Path('tmp/ph30/verify-pack.zip')
with ZipFile(apk) as src, ZipFile(pack, "w") as out:
    for n in src.namelist():
        if n.startswith("assets/"):
            out.writestr(n[7:], src.read(n))
    out.write("game/tests/touch_run.gd","tests/touch_run.gd")
    out.write("game/tests/east30_run.gd","tests/east30_run.gd")
cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--main-pack",str(pack),"--script","tests/east30_run.gd","--fixed-fps","30","--resolution","1600x720","--disable-vsync","--quit-after","9000","--","fast"]
x=run(cmd,stdout=PIPE,stderr=STDOUT,timeout=160)
log = f"APK resource replay on desktop, no Android VM. {sha256(apk.read_bytes()).hexdigest()}\n{' '.join(cmd)}\nExit {x.returncode}\n" + x.stdout.decode("utf8","replace")
Path("evidence/phase30/replay.txt").write_text(log, encoding="utf8")
print(log[:1800])

assert x.returncode==0 and "PASS eastern touch journey" in log and "ERROR:" not in log
