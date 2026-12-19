"""Windows desktop tests for Phase 2.0. No accounts, device or external network needed."""
from pathlib import Path
import hashlib
import datetime
import os
import platform
import subprocess
import sys
import zipfile

root = Path(__file__).resolve().parents[1]
os.chdir(root)
output = Path('evidence/phase20')
output.mkdir(exist_ok=True,parents=True)
engine = Path('tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe')
python = Path('tmp/gateway/.venv/Scripts/python.exe')
apk = Path('dist/Phase2.0/MountainTraveler-Phase2.0.apk')
session = [datetime.datetime.now().astimezone().isoformat(), platform.platform()]
failures = []


def test(name, args, marker):
    result = subprocess.run([str(a) for a in args], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=150, env={**os.environ, "PYTHONUTF8":"1"})
    report = result.stdout.decode('utf-8', errors='replace')
    ok = result.returncode == 0 and marker in report and not any(
        m in report for m in ['ERROR:', 'FAIL ', 'WARNING:'])
    status = f"{name}  exit={result.returncode}  {'PASS' if ok else 'FAIL'}"
    if not ok:
        failures.append(name)
    print(status, flush=True)
    session.extend([status, subprocess.list2cmdline([str(a) for a in args]).replace(sys.executable,'python'), report.replace('\r','')])


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


for script, marker in [('vault_test', 'PASS recovery'), ('expedition_test', 'TOTAL pass=97 fail=0'),
                       ('combat_test', 'COMBAT pass=37 fail=0'),
                       ('experience_test','EXPERIENCE pass=44 fail=0'),
                       ('slot_test','SLOT failures=0'),
                       ('guild_test','GUILD pass=39 fail=0'), ('chapter_test','CHAPTER pass=84 fail=0'), ('network_test', 'Failures: 0')]:
    test(script, [engine,'--path','game','--headless','--script',f'tests/{script}.gd'], marker)
test('gateway', [python,'-m','unittest','discover','-s','gateway','-v'], 'Ran 16 tests')
test('cloud20', [sys.executable,'tools/cloud20.py'],'PASS Cloud20 offline')
test('interruption', [sys.executable,'tools/interruption.py'], 'PASS restart')
test('touch_run', [engine,'--path','game','--script','tests/touch_run.gd','--fixed-fps','30',
                   '--resolution','1280x720','--disable-vsync','--quit-after','9000','--','fast'],
     'PASS live route')
test('watch_run', [engine,'--path','game','--script','tests/watch_run.gd','--fixed-fps','30',
                   '--resolution','1600x720','--disable-vsync','--quit-after','4400','--','fast'],
     'PASS field co-op')
test('performance', [engine,'--path','game','--script','tests/profile.gd',
                     '--resolution','1280x720','--disable-vsync','--quit-after','1500'],
     'PASS desktop frame sample')
if apk.exists():
    session.append('APK SHA-256 '+digest(apk))
    with zipfile.ZipFile(apk) as archive:
        files = archive.namelist()
        assert archive.testzip() is None
        assert not any('assets/tests/' in f or 'keystore' in f for f in files)
        assert all('assets/'+n in files for n in ['GodotLicense.txt','GodotThirdParty.txt','OFL.txt'])
        session.append('PASS APK CRC, license notices, no assets/tests or keystore')
inputs = []
for folder in ['game', 'gateway', 'tools']:
    for f in sorted(Path(folder).rglob('*')):
        if not f.is_file() or any(part in ['.godot','__pycache__','.venv'] for part in f.parts):
            continue
        if f.suffix in ('.sqlite3', '.env','.log','.keystore'): continue
        inputs.append(f'{digest(f)}  {f.as_posix()}')
(output/'inputs.sha256').write_text('\n'.join(inputs)+'\n', encoding='utf8')
session.append('Input manifest SHA-256 '+digest(output/'inputs.sha256'))
(output/'checks.txt').write_text('\n'.join(session)+'\n', encoding='utf8')
sys.exit(1 if failures else 0)
