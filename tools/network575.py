"""Run the desktop network matrix on a read-only revision in a hidden Windows desktop.

Requires tools/hidden575.py, pywin32 and cryptography in the launcher Python,
a gateway virtualenv and Godot 4.5.1. No provider configuration is passed.
The three owner-only POSIX tests must also be run on Linux, separately.
"""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import traceback
from zipfile import ZipFile

HERE = Path(__file__).resolve()
REPO = HERE.parents[1]
MODULES = ("test_app test_rc57 test_rc571 test_usb56 check_phase40 check_phase32 "
           "check_phase31 check_phase231 check_phase23 check_phase21 check_phase20").split()
POSIX = {"test_private_pair", "test_owner_files", "test_owner_credential_loading"}
TOOLS = ("ai574.gd ai574_tls.gd ai574_tls.py ai574_compare.py transport572.gd transport572.py rc571.gd "
         "prompt_compare572.gd prompt_compare572.py inquiry575_test.gd").split()


def compare_inquiries(engine):
    # Use both frozen encoders on identical synthetic inputs. This tests text
    # and JSON equivalence, not whether a model would make the same decision.
    sys.path[:0] = [str(Path.cwd()), str(Path.cwd() / "tools")]
    from gateway import app
    from prompt_compare572 import run_godot, normalize, canonical

    prompts = []
    for party in [True, False]:
        choices = ({"invite_seek_chime": "向同行的旅人提议去鸣铃林查哑铃树，等对方答应再改道",
                    "stay_course": "随旅人继续走"}
                   if party else
                   {"seek_chime": "去鸣铃林查哑铃树",
                    "invite_seek_chime": "先当面邀旅人，再去鸣铃林查哑铃树。被拒仍可独行"})
        prompts.append(dict(
            trigger="journey", kind="field", protocol=2, name="石遥", traits="采集者", goal="寻找安全道路",
            allowed=[*choices, "decline"], options=choices, memories=["亲眼见过鱼骨刻痕"],
            status={"inquiry": {"同行中": party, "候选调查": {"哑铃树": {"亲见": []}}},
                    "with_player": party, "life": 88, "food": 2}))
    answers = run_godot(engine, dict(prompts=prompts, replies=[], contexts={}))
    for raw, reply in zip(prompts, answers["messages"], strict=True):
        expected = app.messages(app.JourneyContext(**raw))
        if canonical(normalize(expected)) != canonical(normalize(reply)):
            raise SystemExit("FAIL prompt mismatch")
        print("PASS direct and gateway inquiry prompts match, with_player =", raw["status"]["with_player"])


def worker(work, engine):
    root = work / "archive"
    out = work / "reports"
    out.mkdir()
    tests = {}
    python = root / "tmp/gateway/.venv/Scripts/python.exe"

    def test(name, cmd, marker="", windows=False):
        result = subprocess.run(cmd, cwd=root, timeout=180, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        text = result.stdout.decode("utf-8", errors="replace").replace("\r", "")
        text = re.sub(r"\x1b\[[\d;]*m", "", text)
        text = text.replace(str(work), "<scratch>").replace(work.as_posix(), "<scratch>")
        text = text.replace(str(Path.home()), "<home>")
        if re.search(r"sk-[A-Za-z0-9_-]{16,}|BEGIN .*PRIVATE KEY|Bearer [A-Za-z0-9_-]{16,}", text):
            raise ValueError("unexpected credential-like string in " + name)
        (out / (name + ".txt")).write_text(text, "utf-8", newline="\n")
        row = {"exit": result.returncode, "assertion_lines": len(re.findall("^PASS ", text, re.M))}
        checks = re.search(r"checks=(\d+) failures=0", text)
        if checks:
            row["checks"] = int(checks[1])
        failed = re.findall(r"^(?:FAIL|ERROR): (\w+)", text, re.M)
        if windows and result.returncode and set(failed) == POSIX and len(failed) == len(POSIX) and "Ran 69 tests" in text:
            row.update(status="POSIX_REQUIRED", failing_tests=sorted(failed))
        elif result.returncode or marker not in text or re.search(r"^FAIL\b|SCRIPT ERROR|ERROR:|Traceback", text, re.M):
            row.update(status="FAIL")
        else:
            row.update(status="PASS")
        tests[name] = row

    test("windows", [python, "-B", "-m", "unittest", "-v", *["gateway." + m for m in MODULES]],
         "Ran 69 tests", windows=True)
    headless = [engine, "--headless", "--path", root / "game"]
    test("import", [*headless, "--import"])
    for name, script, marker, args in [
        ("direct572", "direct572", "DIRECT572 checks=39 failures=0", []),
        ("direct_prompt", "direct_prompt_test", "failures=0", []),
        ("ai573", "ai573", "AI573 checks=26 failures=0", []),
        ("ai574", root / "tools/ai574.gd", "AI574 checks=71 failures=0", []),
        ("rc571", root / "tools/rc571.gd", "PASS late speech cannot contradict", [root / "evidence/phase52/harbor51.sav"]),
        ("inquiry575", root / "tools/inquiry575_test.gd", "INQUIRY575 failures=0", []),
        ("allocation575", HERE.with_name("allocation575.gd"), "ALLOCATION575 checks=17 failures=0", []),
        ("network", "network_test", "Mock only, no live model. Failures: 0", []),
        ("slow", "network_test", "Mock only, no live model. Failures: 0", ["slow"]),
    ]:
        location = script if isinstance(script, Path) else "res://tests/" + script + ".gd"
        test(name, [*headless, "--log-file", work / (name + ".log"), "--script", location, "--", *args], marker)
    test("parity", [python, "-B", "tools/prompt_compare572.py", "--godot", engine], "Mismatches 0")
    test("agent_parity", [python, "-B", "tools/ai574_compare.py", "--godot", engine],
         "PASS six private provider failures, six duplicate IDs rejected")
    test("inquiry_parity", [python, "-B", HERE, "--parity", engine], "with_player = False")
    test("transport", [sys.executable, "-B", "tools/transport572.py", "--godot", engine],
         "PASS server observed only the expected POSTs")
    for delay in [9, 20]:
        test(f"tls{delay}", [sys.executable, "-B", "tools/ai574_tls.py", "--godot", engine,
                             "--delay", str(delay)], "TLS574 checks=19 failures=0")
    summary = {"revision": (work / "revision").read_text(), "platform": sys.platform,
               "live_provider_calls": 0, "tests": tests,
               "test_harness_sha256": {file.name: hashlib.sha256(file.read_bytes()).hexdigest()
                                       for file in [HERE, HERE.with_name("allocation575.gd")]}}
    (out / "desktop.json").write_text(json.dumps(summary, indent=2) + "\n", "utf-8", newline="\n")
    return int(any(row["status"] == "FAIL" for row in tests.values()))


def main():
    if sys.argv[1:2] == ["--parity"]:
        compare_inquiries(sys.argv[2])
        return 0
    if sys.argv[1:2] == ["--worker"]:
        try:
            return worker(Path(sys.argv[2]), sys.argv[3])
        except Exception:
            (Path(sys.argv[2]) / "worker-error.txt").write_text(traceback.format_exc(), "utf-8")
            raise
    from hidden575 import isolated
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--venv", type=Path, default=REPO / "tmp/gateway/.venv")
    parser.add_argument("--out", type=Path, required=True, help="New directory for plain text results")
    args = parser.parse_args()
    if args.out.exists():
        parser.error("Use a new report directory")
    work = Path(tempfile.mkdtemp(prefix="MT575net-"))
    print("Scratch:", work, flush=True)
    env = {key: os.environ[key] for key in ("PATH", "HOMEDRIVE", "HOMEPATH", "USERPROFILE", "USERNAME",
           "WINDIR", "SYSTEMROOT", "SYSTEMDRIVE", "PROGRAMFILES", "COMSPEC", "NUMBER_OF_PROCESSORS",
           "OPENSSL_CONF") if key in os.environ}
    conf = Path(sys.base_prefix) / "Library/ssl/openssl.cnf"
    if conf.is_file():
        env["OPENSSL_CONF"] = str(conf)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP"):
        (work / key).mkdir()
        env[key] = str(work / key)
    env.update(TMP=env["TEMP"], PYTHONUTF8="1", PYTHONDONTWRITEBYTECODE="1", MT_MODE="mock")

    def git(*args):
        return subprocess.check_output(["git", *args], cwd=REPO, env=env,
                                       creationflags=subprocess.CREATE_NO_WINDOW)

    revision = git("rev-parse", "--verify", "--end-of-options", args.ref + "^{commit}").decode().strip()
    (work / "revision").write_text(revision)
    paths = ["game", "gateway", "evidence/phase52/harbor51.sav", "evidence/phase53/inputs.json",
             "evidence/phase54/inputs.json", *["tools/" + tool for tool in TOOLS]]
    with ZipFile(io.BytesIO(git("archive", "--format=zip", revision, *paths))) as archive:
        archive.extractall(work / "archive")
    shutil.copytree(args.venv, work / "archive/tmp/gateway/.venv", ignore=shutil.ignore_patterns("__pycache__"))
    code = isolated([sys.executable, "-B", HERE, "--worker", work, args.godot.resolve(strict=True)], env)
    if (work / "reports/desktop.json").is_file():
        shutil.copytree(work / "reports", args.out)
        print((work / "reports/desktop.json").read_text())
    return code


if __name__ == "__main__":
    sys.exit(main())
