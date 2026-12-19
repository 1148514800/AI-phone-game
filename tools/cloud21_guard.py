"""Local verification only. No external endpoints, provider keys or app saves."""
from pathlib import Path
import os
import socket
import subprocess
import sys
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
PYTHON = ROOT / "tmp/gateway/.venv/Scripts/python.exe"
GODOT = ROOT / "tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe"


def main():
    os.chdir(ROOT)
    for name in list(os.environ):
        if name.startswith("MT_"):
            del os.environ[name]
    os.environ["PYTHONUTF8"] = "1"
    if Path(sys.executable).resolve() != PYTHON.resolve():
        return subprocess.call([str(PYTHON), __file__])
    sys.path.insert(0, str(ROOT))
    import uvicorn
    from gateway.app import create_app
    print("Offline API interception and loopback Mock only. No real model.", flush=True)
    unit = subprocess.run([sys.executable, "-m", "unittest", "gateway.check_phase21", "-v"], timeout=40)
    if unit.returncode:
        return 1
    with tempfile.TemporaryDirectory(prefix="cloud21-") as temp, socket.socket() as sock:
        config = {"MT_MODE":"mock", "MT_MOCK_DELAY_MS":"140", "MT_DB":str(Path(temp)/"mock.sqlite3")}
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
        server = uvicorn.Server(uvicorn.Config(create_app(config), log_level="error", access_log=False))
        thread = threading.Thread(target=server.run, kwargs={"sockets": [sock]}, daemon=True)
        thread.start()
        try:
            until = time.monotonic() + 6
            while not server.started:
                if not thread.is_alive() or time.monotonic() >= until:
                    raise SystemExit("Cannot start isolated loopback server")
                time.sleep(0.04)
            run = subprocess.run([GODOT, "--headless", "--path", "game", "--script",
                                  "tests/cloud21_guard.gd", "--", str(port)],
                                 timeout=40, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            data = run.stdout.decode("utf8", errors="replace").replace("\r","")
            print(data, flush=True)
            ok = not run.returncode and "Cloud21 guard failures=0" in data and "ERROR:" not in data
        finally:
            server.should_exit = True
            thread.join(8)
            if thread.is_alive():
                raise SystemExit("Mock did not close")
    print("PASS Cloud21 offline" if ok else "FAIL Cloud21 offline")
    return int(not ok)


if __name__ == "__main__":
    raise SystemExit(main())
