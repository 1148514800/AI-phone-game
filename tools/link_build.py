"""Build the Android Keystore bridge using the Android SDK already used by Godot."""
from pathlib import Path
from zipfile import ZipFile
import re
import shutil
import subprocess
import sys
import tempfile

MARKER = b'Lorg/mountaintraveler/link/SecureLink;'


def prepare(project, tools, stock):
    stage = Path(tempfile.mkdtemp(prefix="link-", dir=tools))
    java = tools / ("jdk/Contents/Home/bin" if sys.platform=="darwin" else "jdk/bin")
    suffix = ".exe" if sys.platform=="win32" else ""
    platform = tools / "sdk/platforms/android-35/android.jar"
    compiler = tools / "sdk/build-tools/35.0.0/lib/d8.jar"
    source = Path(__file__).resolve().parent / "android_link/SecureLink.java"
    subprocess.run([java/("javac"+suffix), "--release", "8", "-encoding", "UTF-8", "-classpath", platform,
                    "-d", stage, source], check=True, stdout=sys.stderr)
    subprocess.run([java/("java"+suffix), "-cp", compiler, "com.android.tools.r8.D8",
                    "--release", "--min-api", "24", "--lib", platform, "--output", stage,
                    stage/"org/mountaintraveler/link/SecureLink.class"], check=True, stdout=sys.stderr)
    if stock:
        # Don't edit a preset or binary in the developer's working tree.
        project = Path(shutil.copytree(project, stage/"project", ignore=shutil.ignore_patterns("tests", ".godot")))
        template = tools/"engine/editor_data/export_templates/4.5.1.stable/android_release.apk"
    else:
        # compat.py has prepared an isolated project and template.
        if project.parent != tools or not project.name.startswith("export-game-"):
            raise ValueError("Expected the temporary compatibility build folder")
        template = tools/"low-uniforms.apk"
    custom = stage/"link-template.apk"
    dex = (stage/"classes.dex").read_bytes()
    if MARKER not in dex:
        raise ValueError("Keystore class missing from D8 output")
    with ZipFile(template) as source_zip, ZipFile(custom, "w") as out:
        names = [n for n in source_zip.namelist() if re.fullmatch(r"classes\d*\.dex", n)]
        if names != ["classes.dex"]:
            raise ValueError("Unexpected Godot 4.5.1 Android class layout")
        for item in source_zip.infolist():
            out.writestr(item, source_zip.read(item))
        out.writestr("classes2.dex", dex)
    preset = project/"export_presets.cfg"
    settings = preset.read_text(encoding="utf8")
    settings = re.sub(r'(?m)^custom_template/release=.*$', '', settings)
    settings += '\ncustom_template/release="'+custom.as_posix()+'"\n'
    if "--personal" in sys.argv:
        settings = settings.replace('package/unique_name="org.mountaintraveler.snowgarden.phase2"',
                                    'package/unique_name="org.mountaintraveler.snowgarden.personal"')
        settings = settings.replace('package/name="山外旅人 2"', 'package/name="山外旅人 直连"')
    if "--windows-trial" in sys.argv:
        settings, count = re.subn(r'(?m)^(package/unique_name="org\.mountaintraveler\.snowgarden\.(?:personal|phase2))"$',
                                  r'\1.windows"', settings)
        if count != 1:
            raise ValueError("Trial package must not reuse an existing package")
        settings = settings.replace('package/name="山外旅人 直连"', 'package/name="山外旅人 直连试游"')
        settings = settings.replace('package/name="山外旅人 2"', 'package/name="山外旅人 试游"')
    preset.write_text(settings, encoding="utf8")
    print(project)


def verify(apk):
    with ZipFile(apk) as release:
        if MARKER not in release.read("classes2.dex") or "assets/secure_link.gdc" not in release.namelist():
            raise ValueError("Missing secure connection bridge in APK")
    print("PASS Android Keystore DEX and secure_link.gdc bundled")


if __name__ == "__main__":
    if sys.argv[1] == "verify":
        verify(Path(sys.argv[2]))
    elif sys.argv[1] == "prepare":
        prepare(Path(sys.argv[2]).resolve(), Path(sys.argv[3]).resolve(), "--stock" in sys.argv[4:])
    else:
        raise SystemExit("expected prepare or verify")
