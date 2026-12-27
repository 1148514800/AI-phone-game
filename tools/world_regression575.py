"""Offline maintained suite on a temporary copy. Requires a candidate containing game/tests.
python tools/world_regression575.py GODOT_EXE CANDIDATE_GAME EMPTY_OUTPUT_DIR
"""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

def main():
    engine,game,work=map(lambda p: Path(p).resolve(),sys.argv[1:])
    root=Path(__file__).resolve().parents[1]
    work.mkdir(parents=True,exist_ok=False)
    shutil.copytree(game,work/"game",ignore=shutil.ignore_patterns(".godot"))
    for rel in ("tools/check57.py","tools/verify.py","tools/balance57.gd",
                "evidence/phase51/shore51.sav","evidence/phase52/harbor51.sav"):
        (work/rel).parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(root/rel,work/rel)
    profile=work/"profile"
    profile.mkdir()
    env=dict(os.environ,GODOT=str(engine),PYTHONUTF8='1',PYTHONIOENCODING='utf-8')
    for key in ("MT_PROVIDER_KEY","MT_TEST_TOKEN"):
        env.pop(key,None)
    for key in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"):
        env[key]=str(profile)
    logs=work/"regression.txt"
    failures=[]
    def run(name,command,marker):
        started=time.monotonic()
        raw=work/(name+".log")
        with raw.open('wb') as f:
            proc=subprocess.run(list(map(str,command)),cwd=work,env=env,stdout=f,stderr=subprocess.STDOUT,
                                creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
        output=raw.read_text("utf8",errors="replace")
        if name=="import":
            output="\n".join(line for line in output.splitlines() if "ERROR:" in line or "WARNING:" in line)
        ok=(not proc.returncode and marker in output and all(x not in output for x in ("FAIL ","ERROR:","WARNING:")))
        if not ok:
            failures.append(name)
        line=f"{name} exit={proc.returncode} {'PASS' if ok else 'FAIL'} elapsed_s={time.monotonic()-started:.2f}"
        print(line,flush=True)
        with logs.open('a',encoding="utf8") as f:
            f.write(line+'\n'+output.rstrip()+'\n')
    run("import",[engine,"--headless","--path","game","--import"],"")
    # The suite launches the Windows console engine in child processes too.
    # Keep its arguments, stdout, warning checks and exit codes intact.
    hidden=("import functools,subprocess,runpy,sys; "
            "subprocess.run=functools.partial(subprocess.run,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0)); "
            "sys.argv=['tools/check57.py','--long']; runpy.run_path(sys.argv[0],run_name='__main__')")
    run("suite",[sys.executable,"-B","-X","utf8","-u","-c",hidden],"Failed []")
    run("balance",[engine,"--headless","--path","game","--script",work/"tools/balance57.gd",
                   "--",work/"evidence/phase52/harbor51.sav"],"BALANCE57 failures=0")
    if failures:
        raise SystemExit(f"Failed {failures}")

if __name__=='__main__':
    main()
