"""Export only reviewed landscape game captures and diagnostics, never private device files."""
from pathlib import Path
import hashlib, re, shutil, struct, io
from contextlib import redirect_stdout
from movement import measure
from compare import pause_details
work=Path(__file__).resolve().parent
assert work.name=='mobile31' and work.parent.name=='tmp'
dest=work/'evidence'
dest.mkdir(exist_ok=True)
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def reviewed_text(src,dst):
    data=src.read_text('utf-8')
    assert not re.search(r'(?i)(?:[a-z]:[\\/](?:users|naijia)|sk-[\w-]{20,}|token=|password=|bearer[ ]|mountain-local|ANDROID_ID=|Authorization:|https?://(?!godotengine.org))',data),src.name
    dst.write_text(data,encoding='utf-8')
for name in ('clone.ps1','boot.ps1','run.py','touch_console.py','walk.py','paths.py','compare.py','check.py','movement.py','target.sha256','shots.txt','pairs.txt'):
    reviewed_text(work/name,dest/name)
shutil.copyfile(work/'collect.py',dest/'collect.py')
for label in ['baseline','release','interaction','route','final','return']:
    src=work/label
    if not src.exists():continue
    folder=dest/label
    folder.mkdir(exist_ok=True)
    reviewed_text(src/'actions.txt',folder/'actions.txt')
    log=(folder/'actions.txt').read_text(encoding='utf-8')
    for shot in (work/'shots.txt').read_text('ascii').splitlines():
        if not shot.startswith(label+'/'):continue
        f=work/(shot+'.png')
        assert f.parent==src
        b=f.read_bytes()
        assert len(b)>35000 and b.startswith(b'\x89PNG') and struct.unpack('>II',b[16:24])==(768,432)
        assert sha(f) in log
        shutil.copyfile(f,folder/f.name)
buf=io.StringIO()
with redirect_stdout(buf):
    for pair in (work/'pairs.txt').read_text('ascii').splitlines():
        if not pair.strip():continue
        a,b=[dest/(name+'.png') for name in pair.split()]
        assert a.is_file() and b.is_file()
        if 'pause' in pair:
            print('Pause screens byte identical',a.relative_to(dest),b.relative_to(dest),a.read_bytes()==b.read_bytes())
            pause_details(a,b)
        else: measure(a,b)
    for f in sorted(dest.rglob('*.png')):
        print(sha(f)+'  '+f.relative_to(dest).as_posix())
(dest/'comparison.txt').write_text(buf.getvalue(),encoding='utf-8')
print(buf.getvalue())
