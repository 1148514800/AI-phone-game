"""Optional Windows x64 playtest build using the same Godot templates archive."""
from pathlib import Path
import zipfile
import shutil
import subprocess
import tempfile
import hashlib
import os

root = Path(__file__).resolve().parents[2]
os.chdir(root)
engine = Path("tmp/android/engine")
godot = engine / "Godot_v4.5.1-stable_win64_console.exe"
templates = engine / "editor_data/export_templates/4.5.1.stable"
with zipfile.ZipFile("tmp/android/templates.zip") as z:
    for n in ("windows_release_x86_64.exe", "windows_release_x86_64_console.exe"):
        (templates/n).write_bytes(z.read("templates/"+n))
build = Path(tempfile.mkdtemp(dir="tmp"))
shutil.copytree("game",build/"game",ignore=shutil.ignore_patterns("tests"))
(build/"game/export_presets.cfg").write_text("""[preset.0]
name="Windows"
platform="Windows Desktop"
export_filter="all_resources"
include_filter="*.txt,*.json"
[preset.0.options]
binary_format/embed_pck=false
binary_format/architecture="x86_64"
application/modify_resources=false
debug/export_console_wrapper=0
""",encoding="utf-8")
cmd=[str(godot),"--headless","--path",str(build/"game")]
out = build/"SnowGarden.exe"
for flags in (["--export-release","Windows",str(out)],):
    subprocess.run(cmd+flags, check=True)
assert out.exists() and out.with_suffix(".pck").exists()
startup=subprocess.STARTUPINFO()
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow=0
check=subprocess.run([str(out),"--verbose","--log-file",str(build/"smoke.txt"),"--quit-after","180"],startupinfo=startup,timeout=100)
log=(build/"smoke.txt").read_text(encoding="utf8")
assert check.returncode==0 and "ERROR:" not in log
artifact = Path("dist/Phase2.3.1/Windows-Preview.zip")
with zipfile.ZipFile(artifact,"w",zipfile.ZIP_DEFLATED,compresslevel=5) as z:
    for source in [out, out.with_suffix(".pck"),Path("docs/phase231-play.md"),Path("game/OFL.txt"),Path("game/GodotLicense.txt"),Path("game/GodotThirdParty.txt")]:
        z.write(source,source.name)
with zipfile.ZipFile(artifact) as z: assert z.testzip() is None
Path("evidence/phase231/windows.txt").write_text("Windows graphics release smoke --verbose --quit-after 180. Exit 0.\n"+log+"\n"+hashlib.sha256(artifact.read_bytes()).hexdigest(),encoding="utf8")
