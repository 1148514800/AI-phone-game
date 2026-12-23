"""Install a tenth traveller in an isolated copy, using data only."""
import json
from pathlib import Path
import os, shutil, subprocess, sys, tempfile

root=Path(__file__).resolve().parents[1]
engine=os.environ.get("GODOT","godot")
with tempfile.TemporaryDirectory() as td:
    p=Path(td)
    shutil.copytree(root/"game",p/"game",ignore=shutil.ignore_patterns(".godot"))
    (p/"tools").mkdir()
    shutil.copy(root/"tools/roster.py",p/"tools/roster.py")
    (p/"gateway").mkdir()
    data=json.loads((root/"gateway/people.json").read_text())
    data.append(dict(id="rei",name="岭",role="踏勘员",goal="查明北门的水位",nature="沉稳",weapon="木尺",home=[35,118]))
    (p/"gateway/people.json").write_text(json.dumps(data))
    subprocess.run([sys.executable,p/"tools/roster.py"],check=True)
    cmd=[engine,"--headless","--path",p/"game"]
    subprocess.run(cmd+["--import"],check=True,stdout=subprocess.DEVNULL)
    subprocess.run(cmd+["--script","tests/roster51.gd","--","added"],check=True)
