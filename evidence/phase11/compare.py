from pathlib import Path
import shutil, subprocess, json
GODOT=Path("tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe").resolve()
for old in [True,False]:
 dest=Path("tmp/combat/baseline" if old else "tmp/combat/latest")
 dest.mkdir(exist_ok=True,parents=True)
 for f in ['game/project.godot','game/travel.gd','game/expedition.gd','game/vault.gd','game/valley.gd']:
    (dest/Path(f).name).write_bytes(subprocess.check_output(['git','show','2f8adb8:'+f]) if old else Path(f).read_bytes())
 if not old:
    for f in Path('game').glob('*.gd'): shutil.copyfile(f,dest/f.name)
 shutil.copyfile("evidence/phase11/controlled.gd",dest/'controlled.gd')
 cmd=[str(GODOT),"--headless","--path",str(dest),"--script","controlled.gd"]
 result=subprocess.run(cmd,timeout=30,stderr=subprocess.STDOUT,stdout=subprocess.PIPE)
 log=result.stdout.decode("utf8","replace")
 print(log[:1400])
 (dest/'result.log').write_text(' '.join(cmd)+'\n'+log,encoding='utf8')
