"""Build a compact set of reproducible logs, unedited frames and measured deltas."""
from pathlib import Path
import hashlib, shutil,sys,io,contextlib
from movement import measure
home=Path(__file__).resolve().parent
stage=home/'evidence'
stage.mkdir(exist_ok=True)
for src in ['boot.ps1','run.py','touch_console.py','movement.py','gather.py']:
 shutil.copyfile(home/src,stage/src)
def save(source,omit=()):
 src=home/source
 dst=stage/source
 dst.mkdir(exist_ok=True)
 for path in src.glob('*.png'):
  if path.stat().st_size>35000 and not path.name in omit:shutil.copyfile(path,dst/path.name)
 for path in src.glob('*.txt'):
  if path.stat().st_size>0:
   text=path.read_text(encoding='utf8')
   assert not any(e in text for e in [':\\','C:/','H:/','password=','token='])
   (dst/path.name).write_text(text,encoding='utf8')
 for ext in ['held','released']:
  for frame in (src/ext).glob('*.png'):
   shutil.copyfile(frame,dst/(ext+'-'+frame.name))
 with contextlib.redirect_stdout(io.StringIO()) as report:
  for a,b in [('02-inn','03-walk'),('03-walk','05-resume'),('05-resume','08-quick'),('08-quick','08-quick-2'),('08-quick' if (dst/'08-quick.png').exists() else '05-resume','07-console-release'),('07-console-release','09-still')]:
   if source=='release' and (a,b) in [('03-walk','05-resume'),('05-resume','08-quick')]:continue
   first=dst/(a+'.png')
   last=dst/(b+'.png')
   if first.exists() and last.exists():measure(first,last)
  if (dst/'06-return.png').exists() and source=='baseline':
   last=max(dst.glob('01-launch*.png'),key=lambda p:(src/p.name).stat().st_mtime_ns)
   before=(dst/'06-return.png').read_bytes()
   after=last.read_bytes()
   print('On resuming Android from HOME vs restarting after force-stop:',last.name,'identical' if before==after else 'different, visually inspect')
  if source=='release':
   measure(dst/'05-resume.png',dst/'03-walk.png')
   measure(dst/'03-walk.png',dst/'05-resume-2.png')
   measure(dst/'05-resume-2.png',dst/'08-quick.png')
   before=stage/'candidate/06-return.png'
   last=min(dst.glob('01-launch*.png'),key=lambda p:(src/p.name).stat().st_mtime_ns)
   print('Candidate last screen vs replacement restart',last.name,'identical' if before.read_bytes()==last.read_bytes() else 'different, visually inspect')
 for p in sorted(dst.glob('*.png')):
  print(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}",file=report)
 (dst/'comparison.txt').write_text(report.getvalue(),encoding='utf8')
 print(source,report.getvalue().split('overlap pixels')[0][:200])
for name in sys.argv[1:]:save(name)
