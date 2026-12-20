from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
from subprocess import run, STDOUT, PIPE
apk = Path('dist/Phase3.2/MountainTraveler-Phase3.2.apk')
driver = "chronicle32_test"
pack = Path('tmp/ph32/verify-pack.zip')
with ZipFile(apk) as src, ZipFile(pack, "w") as out:
    for n in src.namelist():
        if n.startswith("assets/"):
            out.writestr(n[7:], src.read(n))
    out.write("game/tests/touch_run.gd","tests/touch_run.gd")
    out.write("game/tests/chronicle32_test.gd","tests/chronicle32_test.gd")
cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--main-pack",str(pack),"--script","tests/chronicle32_test.gd","--fixed-fps","30","--resolution","1600x720","--disable-vsync","--quit-after","9000","--","fast","demo"]
x=run(cmd,stdout=PIPE,stderr=STDOUT,timeout=160)
log = f"APK resource replay on desktop, no Android VM. {sha256(apk.read_bytes()).hexdigest()}\n{' '.join(cmd)}\nExit {x.returncode}\n" + x.stdout.decode("utf8","replace").replace("\r","")
Path("evidence/phase32/replay.txt").write_text(log, encoding="utf8")
print(log[:1800])

assert x.returncode==0 and "PASS chronicle32 local team journey" in log and "ERROR:" not in log
