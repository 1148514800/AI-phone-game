from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
import subprocess, os
p=Path(__file__).resolve().parent
os.chdir(p.parents[1])
apk=Path("dist/Phase3.2/MountainTraveler-Phase3.2.apk")
pack=Path("tmp/ph32/local.zip")
pack.parent.mkdir(exist_ok=True,parents=True)
with ZipFile(apk) as a, ZipFile(pack,"w") as b:
    for name in a.namelist():
        if name.startswith("assets/"): b.writestr(name[7:],a.read(name))
    b.write(p/"local.gd","tests/local.gd")
cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(pack),"--script","tests/local.gd"]
proc=subprocess.run(cmd,stderr=subprocess.STDOUT,stdout=subprocess.PIPE,timeout=120)
log=proc.stdout.decode("utf8","replace").replace("\r","")
(p/"local.txt").write_text("Desktop Godot, APK SHA256 "+sha256(apk.read_bytes()).hexdigest()+"\nDriver SHA256 "+sha256((p/"local.gd").read_bytes()).hexdigest()+"\n"+" ".join(cmd)+"\nExit "+str(proc.returncode)+"\n"+log,encoding="utf8")
print(log[-160:])
assert proc.returncode==0 and "PASS offline" in log and "ERROR:" not in log
