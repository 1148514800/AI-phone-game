"""Read-only comparison of available historical releases. Add SDK tools to PATH."""
from pathlib import Path
import hashlib
import json
import re
import subprocess
import sys

def inspect(apk):
    info=subprocess.check_output(["aapt","dump","badging",apk],text=True)
    sig=subprocess.check_output(["apksigner","verify","--verbose","--print-certs",apk],text=True)
    sha=hashlib.sha256()
    with apk.open('rb') as f:
        for chunk in iter(lambda:f.read(1024*1024),b''): sha.update(chunk)
    match=re.search("package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'",info)
    return dict(file=str(apk),sha256=sha.hexdigest(),bytes=apk.stat().st_size,
                package=match[1],code=int(match[2]),version=match[3],
                certs=re.findall(r"Signer #\d+ certificate SHA-256 digest: (\w+)",sig),
                abis=next(s for s in info.splitlines() if s.startswith("native-code:")),
                debug="application-debuggable" in info,
                permissions=[s.split("'")[1] for s in info.splitlines() if s.startswith("uses-permission:")])

if __name__=="__main__":
    results=[]
    for apk in sorted(Path('dist').glob('Phase*/*.apk')):
        try:
            results.append(inspect(apk))
        except (subprocess.CalledProcessError,StopIteration,TypeError) as e:
            results.append(dict(file=str(apk),error=type(e).__name__))
    Path(sys.argv[1]).write_text(json.dumps(results,indent=2,ensure_ascii=False)+'\n')
