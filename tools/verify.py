"""Windows desktop tests for Phase 4.1. No accounts, device or external network needed."""
from pathlib import Path
import hashlib
import datetime
import os
import platform
import re
import subprocess
import sys
import zipfile

root = Path(__file__).resolve().parents[1]
os.chdir(root)
output = Path('evidence/phase41')
output.mkdir(exist_ok=True,parents=True)
engine = Path('tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe')
python = Path('tmp/gateway/.venv/Scripts/python.exe')
apk = Path('dist/Phase4.1/MountainTraveler-Phase4.1.apk')
session = [datetime.datetime.now().astimezone().isoformat(), platform.platform()]
failures = []


def test(name, args, marker):
    result = subprocess.run([str(a) for a in args], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=240, env={**os.environ, "PYTHONUTF8":"1"})
    report = result.stdout.decode('utf-8', errors='replace')
    # TLS sends one unauthenticated request. A provider fixture returns one forbidden action.
    # Preserve the raw log, recognize only the two expected failures in that suite.
    checked = report
    if name == 'cloud20':
        checked = re.sub(r"(?m)^WARNING: +gateway status=401 code=auth elapsed_ms=[0-9]+\r?$", "", checked, count=1)
        checked = re.sub(r"(?m)^(test_unavailable_response_and_refusal [^\n]*)WARNING: +gateway status=502 code=model_action elapsed_ms=[0-9]+\r?$", r"\1", checked, count=1)
    ok = result.returncode == 0 and marker in report and not any(
        m in checked for m in ['ERROR:', 'FAIL ', 'WARNING:'])
    status = f"{name}  exit={result.returncode}  {'PASS' if ok else 'FAIL'}"
    if not ok:
        failures.append(name)
    print(status, flush=True)
    session.extend([status, subprocess.list2cmdline([str(a) for a in args]).replace(sys.executable,'python'), report.replace('\r','')])


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


for script, marker in [
    ('echo41_test','PASS echo41'), ('life41_test','PASS life41'),
    ('society40_test','PASS society40 checks=53 errors=0'), ('supply40_test','SUPPLY40 checks=37 failed=0'),
    ('vocation40_test','VOCATION40 pass=69 fail=0'),
    ('tales32_test','PASS tales32'), ('parley32_test','PARLEY32 pass=49 fail=0'), ('band32_test','BAND32 pass=49 fail=0'),
    ('study31_test','STUDY31 pass=56 fail=0'), ('elements31_test','ELEMENTS31 pass=54 fail=0'),
    ('apprentice31_test','APPRENTICE31 pass=49 fail=0'), ('facts31_test','FACTS31 pass=56 fail=0'),
    ('terrain30','23 legacy points · 0 failures'), ('reach30_test','REACH30 pass=65 fail=0'), ('roam30_test','ROAM30 pass=42 fail=0'), ('relations231_test','RELATIONS231 pass=38 fail=0'), ('dispatch231_test','DISPATCH231 pass=27 fail=0'), ('party23_test','PARTY23 pass=92 fail=0'), ('phase23_test','PHASE23 pass=69 fail=0'), ('long_walk','PASS long route with supply stops'), ('phase22_test','PHASE22 pass=40 fail=0'), ('vault_test', 'PASS recovery'), ('expedition_test', 'TOTAL pass=97 fail=0'),
                       ('combat_test', 'COMBAT pass=37 fail=0'),
                       ('experience_test','EXPERIENCE pass=44 fail=0'),
                       ('slot_test','SLOT failures=0'),
                       ('guild_test','GUILD pass=43 fail=0'), ('chapter_test','CHAPTER pass=84 fail=0'), ('boss_test','BOSS pass=78 fail=0'), ('phase21_test','PHASE21 pass=39 fail=0'), ('network_test', 'Failures: 0')]:
    test(script, [engine,'--path','game','--headless','--script',f'tests/{script}.gd'], marker)
test('slow41', [engine,'--path','game','--headless','--script','tests/network_test.gd','--','slow'],'Failures: 0')
test('race41', [sys.executable,'-B','tools/race41.py'],'PASS Race41 loopback only')
test('storage', [engine,'--path','game','--headless','--script','../tools/android_link/fallback.gd'],'PASS session-only fallback')
test('gateway', [python,'-m','unittest','discover','-s','gateway','-v'], 'Ran 16 tests')
test('budget30',[python,'-B','tools/budget30.py'],'PASS Budget30 loopback only')
test('pool231',[sys.executable,'tools/pool231.py'],'PASS independent loopback requests')
test('gateway40',[python,'-m','unittest','gateway.check_phase40','-v'],'Ran 3 tests')
test('gateway32',[python,'-m','unittest','gateway.check_phase32','-v'],'Ran 3 tests')
test('gateway31',[python,'-m','unittest','gateway.check_phase31','-v'],'Ran 3 tests')
test('gateway231',[python,'-m','unittest','gateway.check_phase231','-v'],'Ran 4 tests')
test('gateway23',[python,'-m','unittest','gateway.check_phase23','-v'],'Ran 5 tests')
test('cloud20', [sys.executable,'tools/cloud20.py'],'PASS Cloud20 offline')
test('cloud21',[sys.executable,'tools/cloud21_guard.py'],'PASS Cloud21 offline')
test('interruption', [sys.executable,'tools/interruption.py'], 'PASS restart')
for w,h in ((768,432),(1600,720)):
    test('ledger40_'+str(w),[engine,'--path','game','--script','tests/ledger40_test.gd','--fixed-fps','30',
        '--resolution',f'{w}x{h}','--disable-vsync','--quit-after','1800','--','fast'],'PASS ledger40 touch')
test('chronicle32',[engine,'--path','game','--script','tests/chronicle32_test.gd','--fixed-fps','30',
    '--resolution','768x432','--disable-vsync','--quit-after','600','--','fast'],'PASS chronicle32 touch')
for scene,marker in [('forms31_run','PASS mastered elements touch'),('school31_run','PASS school route')]:
    test(scene, [engine,'--path','game','--script',f'tests/{scene}.gd','--fixed-fps','30',
            '--resolution','1280x720','--disable-vsync','--quit-after','9500','--','fast'],marker)
test('touch_run', [engine,'--path','game','--script','tests/touch_run.gd','--fixed-fps','30',
                   '--resolution','1280x720','--disable-vsync','--quit-after','9000','--','fast'],
     'PASS live route')
test('east30_run', [engine,'--path','game','--script','tests/east30_run.gd','--fixed-fps','30',
                   '--resolution','1280x720','--disable-vsync','--quit-after','9000','--','fast'],
     'PASS eastern touch journey')
test('watch_run', [engine,'--path','game','--script','tests/watch_run.gd','--fixed-fps','30',
                   '--resolution','1600x720','--disable-vsync','--quit-after','4400','--','fast'],
     'PASS field co-op')
for width,height in [(768,432),(1280,720),(1600,720)]:
    test('atlas_'+str(width), [engine,'--path','game','--script','tests/atlas_test.gd','--fixed-fps','30',
              '--resolution',f'{width}x{height}','--disable-vsync','--quit-after','600','--','capture'],
              'PASS Atlas navigation')
for script,marker in [('team23_run','PASS touch follow'),('boss_run','PASS two boss duels'),('letters_run','PASS local guild interaction')]:
    test(script,[engine,'--path','game','--script',f'tests/{script}.gd','--fixed-fps','30',
                '--resolution','1280x720','--disable-vsync','--quit-after','3500','--','fast'],marker)
test('performance', [engine,'--path','game','--script','tests/profile.gd',
                     '--resolution','1280x720','--disable-vsync','--quit-after','1500'],
     'PASS desktop frame sample')
test('eastern_profile', [engine,'--path','game','--script','tests/eastern_profile.gd',
                     '--resolution','1280x720','--disable-vsync','--quit-after','1800'],
     'PASS eastern frame sample')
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
