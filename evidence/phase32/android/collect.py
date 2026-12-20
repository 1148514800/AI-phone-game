"""Collect only reviewed landscape PNGs and minimal diagnostics from a dedicated Sorrel AVD run."""
from pathlib import Path
import contextlib,hashlib,io,re,shutil,struct
from compare import pause_details

if not __debug__: raise RuntimeError("Run without -O")
work=Path(__file__).resolve().parent
assert work.name=="mobile32" and work.parent.name=="tmp"
dest=work/"evidence"
dest.mkdir(exist_ok=True)
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def reviewed(src,dst):
    data=src.read_text("utf-8-sig")
    assert not re.search(r"(?i)(?:[a-z]:[\\/](?:users|naijia)|sk-[\w-]{20,}|token=|password=|bearer[ ]|mountain-local|ANDROID_ID=|Authorization:|https?://(?!godotengine.org))",data),src.name
    dst.write_text("\n".join(x.rstrip() for x in data.splitlines()).rstrip()+"\n",encoding="utf-8",newline="\n")
for name in ("clone.ps1","boot.ps1","ports.ps1","ports.txt","run.py","touch_console.py","paths.py","compare.py","check.py","target.sha256","shots.txt","pairs.txt","README.md"):
    reviewed(work/name,dest/name)
shutil.copyfile(work/"collect.py",dest/"collect.py")
for label in ["baseline","release","guild","team","rumors","route","return","final"]:
    src=work/label
    if not src.exists(): continue
    folder=dest/label
    folder.mkdir(exist_ok=True)
    reviewed(src/"actions.txt",folder/"actions.txt")
    log=(folder/"actions.txt").read_text(encoding="utf-8")
    for name in (work/"shots.txt").read_text("ascii").splitlines():
        if not name.startswith(label+"/"): continue
        f=work/(name+".png")
        assert f.parent==src
        b=f.read_bytes()
        assert len(b)>35000 and b.startswith(b"\x89PNG") and struct.unpack(">II",b[16:24])==(768,432)
        assert sha(f) in log and f.name in log
        shutil.copyfile(f,folder/f.name)
shots=[dest/(name+".png") for name in (work/"shots.txt").read_text("ascii").splitlines()]
assert sorted(shots)==sorted(dest.rglob("*.png"))
buf=io.StringIO()
with contextlib.redirect_stdout(buf):
    for pair in (work/"pairs.txt").read_text("ascii").splitlines():
        if not pair.strip(): continue
        a,b=[dest/(name+".png") for name in pair.split()]
        assert a in shots and b in shots
        print("Pause screens byte identical",a.relative_to(dest),b.relative_to(dest),a.read_bytes()==b.read_bytes())
        pause_details(a,b)
    print("Reviewed landscape screens",len(shots))
    for f in shots: print(sha(f)+"  "+f.relative_to(dest).as_posix())
(dest/"comparison.txt").write_text(buf.getvalue(),encoding="utf-8",newline="\n")
print(buf.getvalue())
