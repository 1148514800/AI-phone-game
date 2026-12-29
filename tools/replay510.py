"""Replay captured viewport coordinates with the screen-only runner. No save edits."""
from pathlib import Path
import os, sys, subprocess, shutil, time
game, source, destination, count, *fixture = sys.argv[1:]
out = Path(destination).resolve()
out.mkdir(parents=True, exist_ok=False)
(out/'save').mkdir()
if fixture:
    shutil.copy(fixture[0], out/'save')
engine = Path(os.environ['GODOT']).resolve()
with (out/'run.log').open('w') as log:
    proc = subprocess.Popen([engine, '--path', game, '--audio-driver', 'Dummy', '--script',
                            Path(__file__).with_name('eyes510.gd').resolve(), '--', out],
                            stdout=log, stderr=subprocess.STDOUT)
    try:
        for n in range(int(count)+1):
            marker = out/f"{n:03d}.ready"
            end = time.monotonic()+60
            while not marker.exists():
                if time.monotonic()>end or proc.poll() is not None:
                    raise RuntimeError(marker)
                time.sleep(.05)
            dst = marker.with_suffix('.json')
            tmp = marker.with_suffix('.tmp')
            if n<int(count):
                shutil.copy(Path(source)/dst.name,tmp)
            else:
                tmp.write_text("[]")
            tmp.rename(dst)
        if proc.wait(timeout=10):
            raise RuntimeError('screen runner failed')
    finally:
        if proc.poll() is None: proc.terminate()
assert 'ERROR' not in (out/'run.log').read_text()
print('Replay finished', source, count)
