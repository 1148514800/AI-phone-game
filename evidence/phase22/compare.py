"""Run the same controlled combat and resource policies on 2.1 and 2.2."""
from pathlib import Path
import os, subprocess, tempfile, shutil, hashlib, json, zipfile
os.chdir(Path(__file__).resolve().parents[2])
engine=Path("tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe")
out=Path("evidence/phase22/balance")
out.mkdir(exist_ok=True)
prior=Path(tempfile.mkdtemp(dir="tmp",prefix="phase21-baseline-")).relative_to(Path.cwd())
archive=Path("dist/Phase2.1/MountainTraveler-Phase2.1-Source.zip")
with zipfile.ZipFile(archive) as z:
    for n in z.namelist():
        if n.startswith('MountainTraveler/game/') and n.count('/')==2 and n.endswith(('.gd','project.godot')):
            (prior/Path(n).name).write_bytes(z.read(n))
        if n.startswith("MountainTraveler/game/tiles/") and n.endswith((".png",".import")):
            (prior/"tiles").mkdir(exist_ok=True)
            (prior/"tiles"/Path(n).name).write_bytes(z.read(n))
subprocess.run([str(engine),"--headless","--path",str(prior),"--import"],check=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=90)
for script in ("resource_trial","boss_compare"):
    file=Path("game/tests")/(script+".gd")
    shutil.copyfile(file,prior/file.name)
    for project,tag in [(prior,"2.1"),(Path("game"),"2.2")]:
        cmd=[str(engine),"--headless","--path",str(project),"--script",file.name if tag=="2.1" else "tests/"+file.name]
        res=subprocess.run(cmd,capture_output=True,timeout=60)
        results=(res.stdout+res.stderr).decode('utf8','replace').replace('\r','')
        report=f"{' '.join(cmd)}\nExit {res.returncode}\nSHA-256 script {hashlib.sha256(file.read_bytes()).hexdigest()}\nBaseline source archive {hashlib.sha256(archive.read_bytes()).hexdigest()}\n"+results
        (out/(script+"-"+tag+".txt")).write_text(report,encoding="utf8")
        rows=[json.loads(t.split(" ",1)[1]) for t in results.splitlines() if t.startswith(("SIM ","SAMPLE "))]
        print(tag,script,len(rows),flush=True)
        if script=="resource_trial": print(rows)
        assert res.returncode==0 and len(rows)==(24 if script=="boss_compare" else 3) and not "ERROR" in report
