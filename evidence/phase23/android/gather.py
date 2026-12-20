"""Gather Android test evidence from this isolated workspace only."""
from pathlib import Path
import contextlib, hashlib, io, re, shutil, struct
from movement import measure
home=Path(__file__).resolve().parent
stage=home/'evidence'
stage.mkdir(exist_ok=True)
for script in ('boot.ps1','run.py','touch_console.py','movement.py','gather.py','steps.py','baseline23.py','play23.py','upgrade.py','check_link.py','mock.py','start-mock.ps1'):
 if (home/script).exists():
  shutil.copyfile(home/script, stage/script)
def copy(label):
 src=home/label
 if not src.is_dir(): return
 dst=stage/label
 dst.mkdir(exist_ok=True)
 for path in src.glob("*.png"):
  if path.stat().st_size<35000 or struct.unpack(">II",path.read_bytes()[16:24])!=(768,432) or path.name.startswith("05-home"): continue
  shutil.copyfile(path, dst/path.name)
 for path in src.glob('*.txt'):
  text=path.read_text(encoding='utf8')
  if re.search(r'(?i)(?:[a-z]:[\\/](?:users|naijia)|sk-[\w-]{20,}|token=|password=)', text):
   raise RuntimeError('Log needs review '+str(path.name))
  (dst/path.name).write_text(text,encoding='utf8')
 buf=io.StringIO()
 with contextlib.redirect_stdout(buf):
  for x,y in [('45-team','08-quick'),('08-quick','07-held'),('07-held','07-console-release'),('05-resume','08-quick'),('08-quick','07-console-release'),('07-console-release','09-still')]:
   one=dst/(x+'.png')
   two=dst/(y+'.png')
   if one.exists() and two.exists():
    measure(one,two)
  if label=='baseline' and (dst/'08-quick.png').exists() and (dst/'02-inn.png').exists():
   measure(dst/'02-inn.png',dst/'08-quick.png')
  if label=='release':
   past=stage/'baseline'/'06-return.png'
   if past.exists():
    print('After HOME and reopen under v0.2.2',hashlib.sha256(past.read_bytes()).hexdigest())
    for current in sorted(dst.glob('01-launch*.png')):
     print('Fresh launch after in-place upgrade to v0.2.3',current.name,hashlib.sha256(current.read_bytes()).hexdigest())
     print('Byte identical',current.read_bytes()==past.read_bytes())
  for f in sorted(dst.glob('*.png')):
   print(hashlib.sha256(f.read_bytes()).hexdigest()+'  '+f.name)
 (dst/'comparison.txt').write_text(buf.getvalue(), encoding='utf8')
for label in ('baseline','release','connection','interaction'):
 copy(label)

for mock in ('mock.txt','mock-previous.txt'):
 if not (home/mock).exists():continue
 t=(home/mock).read_text(encoding='utf8')
 assert not any(q in t for q in ['token','credentials','password','Bearer ','sk-'])
 (stage/mock).write_text(t,encoding='utf8')
