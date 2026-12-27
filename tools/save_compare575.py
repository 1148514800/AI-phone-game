"""Compare two imported game directories using offline, private Godot processes.

python tools/save_compare575.py --base .../base/game --candidate .../candidate/game \
    --godot .../Godot_v4.5.1-stable_win64_console.exe --out .../saves-comparison.json
"""
import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time


def isolated(directory):
    directory.mkdir(parents=True)
    # Do not inherit service credentials, account settings or game saves.
    keep = {"SYSTEMROOT", "SYSTEMDRIVE", "WINDIR", "COMSPEC", "NUMBER_OF_PROCESSORS",
            "PROCESSOR_ARCHITECTURE", "PATH", "PATHEXT", "TMP", "TEMP", "LANG", "LC_ALL"}
    env = {k: v for k, v in os.environ.items() if k.upper() in keep}
    for key in ("APPDATA", "LOCALAPPDATA", "HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME"):
        env[key] = str(directory)
    return env


def probe_copy(src, dst):
    """Count issuance sites on a separate run. Do not use its timings."""
    shutil.copytree(src, dst)
    mark = re.compile(r"\b(g\.)?(save_next|world_dirty)\s*=\s*true\b")
    for path in dst.glob("*.gd"):
        code = path.read_text(encoding="utf-8")
        lines = code.splitlines(keepends=True)
        for i, line in enumerate(lines):
            def site(match):
                key = f"{path.name}:{i+1} {match[2]}"
                return f'{match[1] or ""}count_request574("{key}");' + match[0]
            lines[i] = mark.sub(site, line)
        if path.name == "travel.gd":
            lines.append("""
func count_request574(site):
	if not has_meta("requests"): set_meta("requests",{})
	var counts=get_meta("requests")
	counts[site]=counts.get(site,0)+1
""")
        if code != "".join(lines):
            path.write_bytes("".join(lines).encode("utf-8"))


def evaluate(godot, project, env, mode, seconds, hz):
    script = Path(__file__).with_name("save_profile574.gd").resolve()
    engine = godot.with_name(godot.name.replace("_console.exe",".exe"))
    command = [engine, "--headless", "--path", project, "--script", script,
               "--", mode, str(seconds), str(hz)]
    start = time.monotonic()
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          env=env, creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0)) as proc:
        try:
            output = proc.communicate(timeout=900)[0].decode("utf-8", errors="replace")
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
            raise
        wall_seconds = time.monotonic()-start
        if os.name=="nt":
            stamps = [ctypes.c_uint64() for _ in range(4)]
            handle = ctypes.c_void_p(int(proc._handle))
            if not ctypes.windll.kernel32.GetProcessTimes(handle, *(ctypes.byref(t) for t in stamps)):
                raise ctypes.WinError()
            cpu_seconds = (stamps[2].value+stamps[3].value)*1e-7
    if proc.returncode or any(k in output for k in ("ERROR:", "WARNING:", "FAIL ")):
        raise RuntimeError(output[:4000])
    row = json.loads(next(s[8:] for s in output.splitlines() if s.startswith("SAVE574 ")))
    if row["errors"]:
        raise RuntimeError(row["errors"])
    row["process_wall_s"] = round(wall_seconds,5)
    if os.name=="nt":
        row["process_cpu_s"] = round(cpu_seconds,5)
    return row


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("base", "candidate", "godot", "out"):
        parser.add_argument("--"+name, type=Path, required=True)
    args = parser.parse_args()
    work = Path(tempfile.mkdtemp(prefix="mt-compare575-"))
    projects = {k: shutil.copytree(v, work / ("game"+k))
                for k, v in {"A": args.base, "B": args.candidate}.items()}
    env = isolated(work / "user")
    runs = []
    evidence = {
        "method": "Headless offline, fixed world. A=5.7.4, B=5.7.5. Different life/stock rules; require determinism within each build and identical starting fixture. Separate fresh slots. "
                  "One tick includes all of its real writes. Generation sizes and full state "
                  "hashes sampled outside timers. No final manual save in counts. "
                  "Process CPU and wall seconds include startup, checks and exit. "
                  "Request sites use separate instrumented 300 s, 10 Hz runs, "
                  "not the previously recorded live session.",
        "driver_sha256": digest(Path(__file__).with_name("save_profile574.gd")),
        "sources": {k: {p.name: digest(p) for p in sorted(v.glob("*.gd"))}
                    for k, v in projects.items()},
        "runs": runs, "request_sites": {},
    }
    hashes = {}
    for mode, seconds, hz, sequence in [
        ("world", 300, 10, "ABBAAB"), ("battle", 30, 60, "BAABBA"),
        ("world", 3660, 60, "ABBAAB"),
    ]:
        for tag in sequence:
            row = evaluate(args.godot, projects[tag], env, mode, seconds, hz)
            row["build"] = tag
            runs.append(row)
            key = (mode, seconds, hz, tag)
            reference = hashes.setdefault(key, row)
            for field in ("state_sha256", "activity", "final_payload_bytes"):
                if row[field] != reference[field]:
                    raise RuntimeError(f"World diverged: {key} {tag} {field}")
            print(tag, key, row["generations_in_ticks"], row["ticks"]["total_us"], flush=True)
    # Instrumented copies must reproduce the unmodified run exactly.
    for tag, project in projects.items():
        probe_copy(project, work / tag)
        probe = evaluate(args.godot, work / tag, env, "world", 300, 10)
        for field in ("state_sha256", "generations_in_ticks", "published_bytes_in_ticks"):
            if probe[field] != next(r[field] for r in runs if r["build"] == tag):
                raise RuntimeError(f"Probe perturbed {tag} {field}")
        evidence["request_sites"][tag] = probe["requests"]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes((json.dumps(evidence, ensure_ascii=False, indent=2)+"\n").encode("utf8"))


if __name__ == "__main__":
    main()
