"""Export ARM phone build using the local Godot 4.5.1 toolchain described in docs/android.md."""
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import shutil
import sys
from link_build import verify

root = Path(__file__).resolve().parents[1]
tools = root / "tmp/android"
sdk = tools / "sdk"
bin_dir = sdk / "build-tools/35.0.0"
jdk = tools / "jdk/Contents/Home"
godot = tools / "engine/Godot.app/Contents/MacOS/Godot"
target = root / "dist/Phase5.0/MountainTraveler-Phase5.0.apk"

def build():
    target.parent.mkdir(exist_ok=True, parents=True)
    env = dict(os.environ, JAVA_HOME=str(jdk), ANDROID_HOME=str(sdk), ANDROID_SDK_ROOT=str(sdk),
               GODOT_ANDROID_KEYSTORE_RELEASE_PATH=str(tools / "debug.keystore"),
               GODOT_ANDROID_KEYSTORE_RELEASE_USER="androiddebugkey", GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="android")
    project = Path(subprocess.check_output([sys.executable, root / "tools/link_build.py", "prepare",
                                            root / "game", tools, "--stock"], text=True).strip())
    with TemporaryDirectory(dir=tools) as tmp:
        apk = Path(tmp) / target.name
        for args in [["--import"], ["--export-release", "Android", apk]]:
            subprocess.run([godot, "--headless", "--path", project, *args], check=True, env=env)
        verify(apk)
        subprocess.run([jdk / "bin/java", "-jar", bin_dir / "lib/apksigner.jar", "verify", "--verbose", apk], check=True)
        subprocess.run([bin_dir / "zipalign", "-c", "-P", "16", "4", apk], check=True)
        info = subprocess.check_output([bin_dir / "aapt", "dump", "badging", apk], text=True)
        print(info.splitlines()[0])
        if ("name='org.mountaintraveler.snowgarden.phase2' versionCode='14' versionName='0.5.0'" not in info
                or "arm64-v8a" not in info or "application-debuggable" in info):
            raise ValueError("Unexpected manifest")
        shutil.copyfile(apk, target)
    shutil.rmtree(project.parent)

if __name__ == "__main__":
    build()
