"""Offline 5.7 Godot checks. Writes into tmp/ only. Set GODOT to the engine binary."""
import ast
import os
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
os.chdir(root)
godot = os.getenv("GODOT", "godot")
out = root / "tmp/checks57"
out.mkdir(exist_ok=True, parents=True)
failed = []


def run(name, marker, *args, project="game"):
    tag = name + "-" + Path(project).name
    cmd = [godot, "--path", project, "--headless", "--script", f"tests/{name}.gd"]
    if args:
        cmd.extend(["--", *args])
    proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=1200 if name in ("world55", "twins55") else 240)
    log = proc.stdout.decode(errors="replace")
    (out / (tag + ".txt")).write_text(log)
    ok = proc.returncode == 0 and marker in log and not any(
        word in log for word in ("FAIL ", "ERROR:", "WARNING:"))
    if not ok:
        failed.append(tag)
    print(tag, "PASS" if ok else "FAIL", log.strip().splitlines()[-1][:120] if log else "", flush=True)
    return log


# Reuse the maintained test names and markers without running the Windows release steps.
suite = ast.parse(Path("tools/verify.py").read_text(encoding="utf-8-sig"))
cases = next(ast.literal_eval(n.iter) for n in suite.body if isinstance(n, ast.For)
             and isinstance(n.target, ast.Tuple) and n.target.elts[0].id == "script")
for case in cases + [("atlas_test", "PASS Atlas"), ("first42_test", "FIRST42 failures=0"),
                     ("sea50_test", "SEA50 failures=0"), ("choices52", "moved_and_restored=4")]:
    run(*case)
run("shore52", "SHORE52 failures=0", str(root / "evidence/phase52/harbor51.sav"))
run("social55_test", "SOCIAL55 failures=0", str(root / "evidence/phase52/harbor51.sav"))
run("relics56_test", "RELICS56 failures=0", str(root / "evidence/phase52/harbor51.sav"))
run("rc57", "RC57 failures=0", str(root / "evidence/phase52/harbor51.sav"))
if "--long" in sys.argv:
    run("twins55", "TWINS55 failures=0", str(root / "evidence/phase52/harbor51.sav"))
    run("world55", "WORLD50 failures=0", "long")
bridge = ("bridge51", "BRIDGE51 errors=0", str(root / "evidence/phase51/shore51.sav"))
run(*bridge)
run("agent53", "AGENT53 failures=0", str(root / "evidence/phase52/harbor51.sav"))
run("goals54", "GOALS54 failures=0", str(root / "evidence/phase52/harbor51.sav"))
print("Failed", failed)
sys.exit(int(bool(failed)))
