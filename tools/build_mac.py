"""Export ARM phone build using the local Godot 4.5.1 toolchain described in docs/android.md."""
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import shutil
import sys
from link_build import verify
from signature import check

root = Path(__file__).resolve().parents[1]
tools = root / "tmp/android"
sdk = tools / "sdk"
bin_dir = sdk / "build-tools/35.0.0"
jdk = tools / "jdk/Contents/Home"
godot = tools / "engine/Godot.app/Contents/MacOS/Godot"
target = root / "dist/Phase6.0-RC/MountainTraveler-Phase6.0-RC.apk"

def build(personal=False):
    os.environ.setdefault("MT_EXPECTED_CERT_SHA256","6b4440660401530ecf1a0df7dccf5a9672d29595c578ea453355153de0011283")
    output=target.with_name(target.stem+'-Standalone.apk') if personal else target
    package='org.mountaintraveler.snowgarden.personal' if personal else 'org.mountaintraveler.snowgarden.phase2'
    target.parent.mkdir(exist_ok=True, parents=True)
    env = dict(os.environ, JAVA_HOME=str(jdk), ANDROID_HOME=str(sdk), ANDROID_SDK_ROOT=str(sdk))
    keys = {"GODOT_ANDROID_KEYSTORE_RELEASE_PATH": str(tools / "debug.keystore"),
            "GODOT_ANDROID_KEYSTORE_RELEASE_USER": "androiddebugkey",
            "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD": "android"}
    if not any(k in env for k in keys):
        env.update(keys)
    if not all(env.get(k) for k in keys) or not Path(env["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"]).is_file():
        raise ValueError("Provide the full signing configuration and an existing keystore")
    project = Path(subprocess.check_output([sys.executable, root / "tools/link_build.py", "prepare",
                                            root / "game", tools, "--stock", *(["--personal"] if personal else [])], text=True).strip())
    with TemporaryDirectory(dir=tools) as tmp:
        apk = Path(tmp) / output.name
        for args in [["--import"], ["--export-release", "Android", apk]]:
            subprocess.run([godot, "--headless", "--path", project, *args], check=True, env=env)
        verify(apk)
        check(jdk / "bin/java", bin_dir / "lib/apksigner.jar", apk)
        subprocess.run([bin_dir / "zipalign", "-c", "-P", "16", "4", apk], check=True)
        info = subprocess.check_output([bin_dir / "aapt", "dump", "badging", apk], text=True)
        print(info.splitlines()[0])
        if (f"name='{package}' versionCode='33' versionName='0.6.0-rc'" not in info
                or "arm64-v8a" not in info or "application-debuggable" in info):
            raise ValueError("Unexpected manifest")
        shutil.copyfile(apk, output)
    shutil.rmtree(project.parent)

if __name__ == "__main__":
    build()
    build(True)
