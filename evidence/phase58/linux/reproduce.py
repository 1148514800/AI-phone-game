"""Repeat the offline guest run on the original Windows host with its cached fixture."""
import ctypes as ct
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time
from datetime import datetime, timezone
from zipfile import ZipFile

REF = "8c61e45973f29763ea2f30eee901047fb1b7de9f"
BASE = "26f79dc887acc2a75bf56b9c684d68672de9cb05f129f27e92c586ff57eba70e"
KERNEL = "8ce908a8cb28d55adcacacf8a16609fa400e07a8826f0084ae5b13b8cb91b9ab"
QEMU = "c685be563d0e139596a8aa9ddb6be7236e205ab104b89a69a7798d1b319d11bc"
HERE = Path(__file__).resolve().parent
TEMP = Path(os.environ["TEMP"])
VM = TEMP / "MT573/posix"
ENV = {k: os.environ[k] for k in ("PATH", "WINDIR", "SYSTEMROOT", "COMSPEC",
                                  "SYSTEMDRIVE", "PROGRAMFILES", "NUMBER_OF_PROCESSORS")}
ENV.update(TEMP=str(HERE), TMP=str(HERE), MT_MODE="mock")
FLAGS = subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS


def digest(data):
    return hashlib.sha256(data).hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=HERE.parents[2], env=ENV, creationflags=FLAGS)


def performance_cores():
    kernel = ct.windll.kernel32
    needed = ct.c_ulong()
    kernel.GetSystemCpuSetInformation(None, 0, ct.byref(needed), None, 0)
    buf = ct.create_string_buffer(needed.value)
    if not kernel.GetSystemCpuSetInformation(buf, needed.value, ct.byref(needed), None, 0):
        raise OSError("Could not verify CPU sets")
    offsets = {}
    i = 0
    while i < needed.value:
        row = buf.raw[i:]
        size = int.from_bytes(row[:4], "little")
        if size < 20:
            raise OSError("Unexpected CPU set record")
        if row[12:14] == b"\x00\x00":
            offsets.setdefault(row[18], []).append(row[14])
        i += size
    group = list(range(8, 16))
    if len(offsets) < 2 or not set(group) <= set(offsets[max(offsets)]):
        raise OSError("This host does not match the original performance-core layout")
    mask = sum(1 << cpu for cpu in group)
    if not kernel.SetProcessAffinityMask(ct.c_void_p(-1), ct.c_size_t(mask)):
        raise OSError("Cannot set test process affinity")
    return group, mask


def rebuild(base, archive):
    # Preserve the kernel, guest test commands, packages and CPIO metadata.
    # Replace every embedded repository file with bytes from the frozen tree.
    output = bytearray()
    sources = {}
    changed = []
    i = 0
    while True:
        header = bytearray(base[i:i+110])
        if header[:6] != b"070701":
            raise ValueError("Unexpected newc header")
        length = int(header[54:62], 16)
        name_size = int(header[94:102], 16)
        name = base[i+110:i+109+name_size].decode()
        start = (i + 110 + name_size + 3) & ~3
        body = base[start:start+length]
        if name.startswith("repo/") and length:
            path = name[5:]
            new = archive.read(path)
            sources[path] = digest(new)
            if new != body:
                changed.append(path)
            body = new
            header[54:62] = f"{len(new):08x}".encode()
        output.extend(header)
        output.extend(base[i+110:start])
        output.extend(body)
        output.extend(b"\x00" * (-len(output) % 4))
        i = (start + length + 3) & ~3
        if name == "TRAILER!!!":
            break
    output.extend(b"\x00" * (-len(output) % 512))
    if changed != ["gateway/app.py"]:
        raise ValueError("Unexpected fixture source change")
    return output, sources, changed


def run():
    group, mask = performance_cores()
    kernel = VM / "vmlinuz"
    qemu = VM / "qemu/qemu-system-x86_64.exe"
    if digest(kernel.read_bytes()) != KERNEL or digest(qemu.read_bytes()) != QEMU:
        raise ValueError("Unexpected cached kernel or emulator")
    for fixture in sorted(TEMP.glob("posix575-*/gateway575.cpio")):
        base = fixture.read_bytes()
        if digest(base) == BASE:
            break
    else:
        raise FileNotFoundError("Original phase 5.7.5 fixture unavailable")
    data = git("archive", "--format=zip", REF, "gateway", "evidence/phase53/inputs.json",
               "evidence/phase54/inputs.json")
    with ZipFile(io.BytesIO(data)) as archive:
        image, sources, changed = rebuild(base, archive)
    switches = ["-machine", "pc,accel=tcg", "-cpu", "max", "-smp", "2", "-m", "640",
                "-nic", "none", "-nodefaults", "-display", "none", "-serial", "stdio",
                "-monitor", "none", "-no-reboot"]
    boot = "console=ttyS0 quiet panic=1 loglevel=3 random.trust_cpu=on rdinit=/init"
    start = datetime.now(timezone.utc).isoformat(timespec="seconds")
    t = time.monotonic()
    with tempfile.TemporaryDirectory(prefix="guest-", dir=HERE) as tmp:
        path = Path(tmp) / "gateway58.cpio"
        path.write_bytes(image)
        cmd = [qemu, *switches, "-kernel", kernel, "-initrd", path, "-append", boot]
        with subprocess.Popen(cmd, cwd=VM, env=ENV, creationflags=FLAGS, stdin=subprocess.DEVNULL,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as child:
            try:
                actual, system = ct.c_size_t(), ct.c_size_t()
                if not ct.windll.kernel32.GetProcessAffinityMask(
                        ct.c_void_p(int(child._handle)), ct.byref(actual), ct.byref(system)) or actual.value != mask:
                    raise OSError("QEMU did not inherit the requested performance cores")
                raw, _ = child.communicate(timeout=300)
            except BaseException:
                child.kill()
                child.communicate()
                raise
    if re.search(rb"sk-[A-Za-z0-9_-]{16,}|BEGIN .*PRIVATE KEY|Bearer [A-Za-z0-9_-]{16,}", raw):
        raise ValueError("Unexpected sensitive output")
    output = re.sub(r"\x1b\[[\d;]*m", "", raw.decode("utf8", errors="replace"))
    output = "\n".join(line.rstrip() for line in output.splitlines() if line.strip()) + "\n"
    (HERE / "linux.txt").write_text(output, encoding="utf8", newline="\n")
    verified = [path for path, sha in sources.items() if f"{sha}  {path}" in output]
    timings = re.findall(r"^Ran (\d+) tests in ([0-9.]+)s$", output, re.M)
    success = (child.returncode == 0 and "GUEST_EXIT=0" in output and "uid=1000(mt)" in output
               and len(verified) == 7 and [n for n, _ in timings] == ["3", "69"]
               and output.count("\nOK\n") == 2)
    report = dict(revision=REF, gateway_tree=git("rev-parse", REF + ":gateway").decode().strip(),
                  started_utc=start, elapsed_seconds=round(time.monotonic() - t, 3),
                  qemu_sha256=QEMU, linux_sha256=KERNEL, template_sha256=BASE, cpio_sha256=digest(image),
                  result_sha256=digest(output.encode()), qemu_options=switches, kernel_command_line=boot,
                  host_logical_cpus=group, affinity_mask=hex(actual.value), host_priority="below normal",
                  guest_uid=1000, network="guest loopback only", verified_gateway_digests=len(verified),
                  source_sha256=sources, changed_from_template=changed,
                  timings_seconds={n: float(s) for n, s in timings}, qemu_exit=child.returncode,
                  passed=success, owner_subset=3 if success else None, full=69 if success else None)
    (HERE / "linux.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf8", newline="\n")
    return 0 if success else 1


if __name__ == "__main__":
    raise SystemExit(run())
