"""Classify crash records using package and PID only. Suppress the actual system log."""
import re
import run as api
raw=api.run("logcat","-d","-v","threadtime","-s","godot","Godot","AndroidRuntime:E","ActivityManager:E",limit=0,timeout=180)
runtime,errors,anr,app_pids=[],[],[],set()
for line in raw.splitlines():
    if "AndroidRuntime:" in line and "Process:" in line:
        m=re.search(r'Process: ([\w.]+), PID: (\d+)',line)
        if m:
            pkg=m.group(1)
            runtime.append((pkg if pkg in [api.pkg,'com.android.inputmethod.latin'] else 'other-process',m.group(2)))
    if "ANR in "+api.pkg in line: anr.append(1)
    if "Godot Engine v" in line: app_pids.add(line.split()[2])
    if re.search(r"\b[EFA] [Gg]odot\s*:",line) or "SCRIPT ERROR" in line: errors.append(1)
api.log("Game process IDs by engine startup",sorted(app_pids))
api.log("Engine initialized in current log",bool(app_pids))
api.log("Engine error markers",len(errors))
api.log("Game ANR markers",len(anr))
failures=sum(1 for pkg,pid in runtime if pkg==api.pkg or pid in app_pids)
api.log("Game crash markers",failures)
assert not (errors or anr or failures), 'Check engine diagnostics'
assert app_pids, 'Engine startup marker missing'
