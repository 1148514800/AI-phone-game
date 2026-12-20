from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
from subprocess import run, STDOUT, PIPE
apk = Path('dist/Phase4.1/MountainTraveler-Phase4.1.apk')
driver = "journey41_run"
pack = Path('tmp/ph41/verify-pack.zip')
with ZipFile(apk) as src, ZipFile(pack, "w") as out:
    for n in src.namelist():
        if n.startswith("assets/"):
            out.writestr(n[7:], src.read(n))
    out.write("game/tests/touch_run.gd","tests/touch_run.gd")
    out.write("game/tests/journey41_run.gd","tests/journey41_run.gd")
cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(pack),"--script","tests/journey41_run.gd","--fixed-fps","10","--resolution","1024x576","--disable-vsync","--quit-after","29200","--","fast"]
x=run(cmd,stdout=PIPE,stderr=STDOUT,timeout=950)
log = f"APK resource replay on desktop, no Android VM. {sha256(apk.read_bytes()).hexdigest()}\n{' '.join(cmd)}\nExit {x.returncode}\n" + x.stdout.decode("utf8","replace").replace("\r","")
Path("evidence/phase41/replay.txt").write_text(log, encoding="utf8")
print(log[-450:])

assert x.returncode==0 and "PASS journey41" in log and not any(i in log for i in ("FAIL ", "ERROR:", "WARNING:"))
