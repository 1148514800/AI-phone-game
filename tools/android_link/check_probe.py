"""Exercise an isolated bridge APK. Explicit private emulator ports only, no player package changes."""
import hashlib
import pathlib
import re
import subprocess as sp
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
APK = ROOT / "tmp/link22/probe.apk"
PKG = "org.mountaintraveler.snowgarden.phase2.linkprobe"
ADB = ROOT / "tmp/android/sdk/platform-tools/adb.exe"
if len(sys.argv) != 3 or not sys.argv[1].isdigit() or not re.fullmatch("emulator-[0-9]+", sys.argv[2]):
    raise SystemExit("Supply isolated adb server port and Android emulator serial")
port, serial = sys.argv[1:]
if port == "5037":
    raise SystemExit("Use the test-only isolated adb server")


def command(*args, timeout=90):
    result = sp.run([str(ADB), "-P", port, "-s", serial, *args], capture_output=True, timeout=timeout)
    if result.returncode and args[:3] in (("shell","pm","path"),("shell","pidof",PKG)) and not result.stdout:
        return ""
    if result.returncode:
        raise RuntimeError("adb command failed: " + args[0])
    return result.stdout.decode("utf8", "replace").strip()


def run():
    print("Isolated emulator", serial, "API", command("shell", "getprop", "ro.build.version.sdk"), flush=True)
    print("Synthetic test package", PKG, hashlib.sha256(APK.read_bytes()).hexdigest(), flush=True)
    command("push", str(APK), "/data/local/tmp/gateway-bridge-probe.apk", timeout=180)
    result = command("shell", "pm", "install", "-r", "/data/local/tmp/gateway-bridge-probe.apk", timeout=240)
    if "Success" not in result:
        raise RuntimeError("Isolated package could not be installed")
    print("Installed",flush=True)
    for stage in ("FIRST", "SECOND", "THIRD"):
        command("shell", "am", "start", "-n", PKG + "/com.godot.game.GodotApp")
        end = time.monotonic() + 100
        pid = ""
        while time.monotonic() < end:
            time.sleep(2)
            if not pid:
                pid = command("shell", "pidof", PKG)
                if not pid.isdigit():
                    continue
                print(stage, "test process", pid, flush=True)
            output = command("logcat", "-d", "-v", "brief", "-t", "500", "-s", "godot", "Godot")
            events = [line.split("GATEWAY_PROBE ")[-1] for line in output.splitlines()
                      if "GATEWAY_PROBE " in line and re.search(r"\(\s*"+pid+r"\)",line)]
            if ("DONE "+stage) in events or any("FAIL" in e for e in events):
                print("\n".join(events), flush=True)
                assert ("DONE "+stage) in events
                break
        else:
            raise RuntimeError("Missing probe completion event")
        command("shell", "am", "force-stop", PKG)
        time.sleep(1)
    print("PASS synthetic Android Keystore probe across three cold launches")


if __name__ == "__main__":
    run()
