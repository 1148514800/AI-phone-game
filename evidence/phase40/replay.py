from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
from subprocess import run, STDOUT, PIPE
apk = Path('dist/Phase4.0/MountainTraveler-Phase4.0.apk')
driver = "ledger40_test"
pack = Path('tmp/ph40/verify-pack.zip')
with ZipFile(apk) as src, ZipFile(pack, "w") as out:
    for n in src.namelist():
        if n.startswith("assets/"):
            out.writestr(n[7:], src.read(n))
    out.write("game/tests/touch_run.gd","tests/touch_run.gd")
    out.write("game/tests/ledger40_test.gd","tests/ledger40_test.gd")
cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--main-pack",str(pack),"--script","tests/ledger40_test.gd","--fixed-fps","30","--resolution","1600x720","--disable-vsync","--quit-after","9000","--","fast","demo"]
x=run(cmd,stdout=PIPE,stderr=STDOUT,timeout=300)
log = f"APK resource replay on desktop, no Android VM. {sha256(apk.read_bytes()).hexdigest()}\n{' '.join(cmd)}\nExit {x.returncode}\n" + x.stdout.decode("utf8","replace").replace("\r","")
Path("evidence/phase40/replay.txt").write_text(log, encoding="utf8")
print(log[:1800])

assert x.returncode==0 and "PASS ledger40 local journey" in log and "ERROR:" not in log
