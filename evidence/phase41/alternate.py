from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
import os, subprocess

folder=Path(__file__).resolve().parent
os.chdir(folder.parents[1])
apk=Path("dist/Phase4.1/MountainTraveler-Phase4.1.apk")
pack=Path("tmp/ph41/alternate.zip")
pack.parent.mkdir(parents=True,exist_ok=True)
driver=folder/"alternate.gd"
with ZipFile(apk) as a, ZipFile(pack,"w") as z:
    for n in a.namelist():
        if n.startswith("assets/"): z.writestr(n[7:],a.read(n))
    z.write(driver,"tests/alternate.gd")
cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(pack),"--script","tests/alternate.gd","--quit-after","200"]
r=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=80)
log=r.stdout.decode("utf8","replace").replace("\r","")
(folder/"alternate.txt").write_text("Desktop fixture using positioning. APK SHA-256 "+sha256(apk.read_bytes()).hexdigest()+"\nDriver SHA-256 "+sha256(driver.read_bytes()).hexdigest()+"\n"+" ".join(cmd)+"\nExit "+str(r.returncode)+"\n"+log,encoding="utf8")
print(log[-660:])
assert r.returncode==0 and "ALTERNATE checks=16 failed=0" in log and not any(x in log for x in ("WARNING:","ERROR:","FAIL "))
