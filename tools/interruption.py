"""Terminate only the isolated Godot test instance started by this harness."""
import os
import subprocess
import uuid
from pathlib import Path

root = Path(__file__).resolve().parents[1]
godot = root / "tmp/android/engine/Godot_v4.5.1-stable_win64.exe"
args = [str(godot), "--path", "game", "--headless", "--script", "tests/interruption.gd",
        "--", uuid.uuid4().hex]
with subprocess.Popen(args + ["save"], cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                      creationflags=subprocess.CREATE_NO_WINDOW) as child:
    try:
        for line in child.stdout:
            if b'READY_TO_INTERRUPT' in line:
                print('Snapshot acknowledged; force-stopping child PID', child.pid)
                break
        else:
            raise RuntimeError('no ready signal')
    finally:
        if child.poll() is None:
            child.kill()
        child.wait(timeout=10)
result = subprocess.run(args + ["load"], cwd=root, capture_output=True, timeout=30)
print(result.stdout.decode(errors="replace"))
assert result.returncode == 0 and b'PASS restart' in result.stdout
