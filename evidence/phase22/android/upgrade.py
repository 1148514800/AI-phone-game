from pathlib import Path
import run as api
import time,hashlib
assert api.label=="release"
assert hashlib.sha256(api.apk.read_bytes()).hexdigest()=="cf3daa73a331f546d07a968888c6ba90270c1f42099ab98dcd1fb9676f4065d8"
assert "versionCode=4 " in api.run("shell","dumpsys","package",api.pkg,limit=0)
before=api.work/"baseline"/"06-return.png"
assert before.stat().st_size>35000
api.install()
api.launch()
api.status()
print("byte-identical:",any(p.read_bytes()==before.read_bytes() for p in api.out.glob("01-launch*.png")))
