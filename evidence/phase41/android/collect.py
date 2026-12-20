"""Collect only reviewed landscape PNGs and minimal diagnostics from a dedicated Sorrel AVD run."""
from pathlib import Path
import contextlib,hashlib,io,re,shutil,struct
from compare import pause_details

if not __debug__: raise RuntimeError("Run without -O")
work=Path(__file__).resolve().parent
assert work.name=="mobile41" and work.parent.name=="tmp"
dest=work/"evidence"
dest.mkdir(exist_ok=True)
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def reviewed(src,dst):
    data=src.read_text("utf-8-sig")
    assert not re.search(r"(?i)(?:[a-z]:[\\/](?:users|naijia)|sk-[\w-]{20,}|token=|password=|bearer[ ]|mountain-local|ANDROID_ID=|Authorization:|https?://(?!godotengine\.org|127\.0\.0\.1:1\x27))",data),src.name
    dst.write_text("\n".join(x.rstrip() for x in data.splitlines()).rstrip()+"\n",encoding="utf-8",newline="\n")
for name in ("clone.ps1","boot.ps1","ports.ps1","ports.txt","run.py","touch_console.py","paths.py","compare.py","check.py","target.sha256","shots.txt","pairs.txt","README.md"):
    reviewed(work/name,dest/name)
shutil.copyfile(work/"collect.py",dest/"collect.py")
for label in ["baseline","release","guild","rumors","map","route","focus","return","order","final"]:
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

# Validate the report and installation logs before producing the index.
for link in re.findall(r"\]\(([^)]+)\)",(dest/"README.md").read_text("utf-8")):
    assert (dest/link).is_file(), link
first_install=set()
certs=set()
for label,version,code,digest in [
        ("baseline","0.4.0",11,"abd5884198f070ac87738982416ff22b7fcfd579d2c70126c21a7e15ab00c8fa"),
        ("release","0.4.1",12,(work/"target.sha256").read_text().strip())]:
    recorded=(dest/label/"actions.txt").read_text()
    assert f"versionName={version}" in recorded and f"versionCode={code} " in recorded
    assert "exec-out cat base.apk SHA256 "+digest in recorded
    first_install.update(re.findall(r"firstInstallTime=(.{19})", recorded))
    current=set(re.findall(r"Signing certificate SHA-256 ([a-f0-9]{64})",recorded))
    assert len(current)==1
    certs.update(current)
assert len(certs)==1
assert len(first_install)==1
assert "exit 0 Success" in recorded and "pm install -r" in recorded
assert "TCP listeners closed on 5075, 5604, 5605" in (dest/"ports.txt").read_text()
for label in ["baseline","return"]:
    recorded=(dest/label/"actions.txt").read_text()
    assert "Engine initialized in current log True" in recorded
    for key in ["Engine error","Game crash","Game ANR"]:
        assert key+" markers 0" in recorded
recorded=(dest/"focus"/"actions.txt").read_text()
assert 'shell input keyevent KEYCODE_HOME' in recorded
assert 'Game in focus False' in recorded and 'Foreground and background PID unchanged' in recorded
pid=re.search('Foreground and background PID unchanged (\\d+)',recorded).group(1)
recorded=(dest/"return"/"actions.txt").read_text()
assert 'shell am force-stop' in recorded and 'shell am start -W' in recorded
steps=recorded.split('shell am force-stop',1)[1].split('shell am start -W',1)
assert 'shell pidof org.mountaintraveler.snowgarden.phase2' in steps[0] and 'exit 1' in steps[0]
new_pid=re.search(r"shell pidof org\.mountaintraveler\.snowgarden\.phase2\n.*?exit 0 (\d+)",steps[1]).group(1)
assert pid!=new_pid
print("Foreground PID",pid,"Cold-start PID",new_pid)
