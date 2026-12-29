"""python tools/packages512.py FOLDER_WITH_Standalone_AND_Regular_APK_AND_LOG"""
import hashlib
import json
from pathlib import Path
import re
import sys
from zipfile import ZipFile

base=Path(sys.argv[1])
out={"source":"9c599e71d9511320dc49a9fedd25350bf7a51fb8",
     "test_certificate":"eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1",
     "version":"0.5.12","code":32,"build":"tools/build.ps1 -WindowsTrial (also -Personal for Standalone)",
     "packages":[]}
for stem,prefix in [('Standalone','personal'),('Regular','phase2')]:
    apk=base/(stem+'.apk')
    log=(base/(stem+'.log')).read_text('utf16')
    digest=hashlib.sha256(apk.read_bytes()).hexdigest()
    assert digest in log.lower()
    rows=[s.strip() for s in log.splitlines() if re.match(r'PASS Android Keystore|Verified using v|Signer #1 certificate SHA-256|package: name|sdkVersion:|targetSdkVersion:|uses-permission:|native-code:|A: android:allowBackup',s.strip())]
    pkg='org.mountaintraveler.snowgarden.'+prefix+'.windows'
    assert any(out['test_certificate'] in s for s in rows)
    assert any(f"name='{pkg}' versionCode='32' versionName='0.5.12'" in s for s in rows)
    assert all(any("v"+v+" scheme" in s and "true" in s for s in rows) for v in "23")
    assert any("PASS Android Keystore" in s for s in rows)
    with ZipFile(apk) as z:
        assert not z.testzip()
        for n in z.namelist():
            data=z.read(n)
            assert not re.search(rb'sk-[a-zA-Z0-9_-]{20,}',data)
            # mbedTLS embeds PEM boundary strings. Reject key material in every
            # binary, and any such header at all outside the engine itself.
            if re.search(rb'BEGIN [A-Z ]*PRIVATE KEY',data):
                assert n.endswith('/libgodot_android.so')
                assert not re.search(rb'BEGIN [A-Z ]*PRIVATE KEY-----\s+[a-zA-Z0-9+/]{32}',data)
            assert not n.endswith(('.sav','.keystore','.jks','.pem')) and not n.startswith('assets/tests/')
        for unit in ['voyages512','traveler512','encounters512','cast511','creatures511','expertise511','relief511','sunlit511','voice511','direct_client','direct_prompt','direct_meter','ai','vault','currents58','hud']:
            assert f'assets/{unit}.gdc' in z.namelist()
    out["packages"].append(dict(name='MountainTraveler-5.12-'+stem+'-Windows.apk',package=pkg,sha256=digest,
                                 bytes=apk.stat().st_size,entries=len(z.namelist()),key_pattern_hits=0,checks=rows))
print(json.dumps(out,ensure_ascii=False,indent=2))
