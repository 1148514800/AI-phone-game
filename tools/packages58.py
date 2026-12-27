"""Verify APK archive contents against the previous signing certificate and frozen export logs."""
from pathlib import Path
import sys,hashlib,re,json,zipfile
release=Path('dist/Phase5.8')
logs=Path(sys.argv[1])
p=Path("evidence/phase58")
p.mkdir(exist_ok=True,parents=True)
out={"commit":sys.argv[2],"packages":[]}
prior=json.loads((p.parent/"phase575/packages.json").read_text("utf8"))
for k in ("regular","personal"):
    file=release/("MountainTraveler-Phase5.8"+("-Standalone" if k=="personal" else "")+".apk")
    digest=hashlib.sha256(file.read_bytes()).hexdigest()
    log=(logs/(k+".log")).read_text("utf16")
    assert digest in log.lower()
    rows=[v.strip() for v in log.splitlines() if re.match(r"PASS Android Keystore|Verified using v|Signer #1 certificate SHA-256 digest|package: name|sdkVersion:|targetSdkVersion:|uses-permission:|native-code:|A: android:allowBackup",v.strip())]
    out[k]=rows
    assert any("certificate SHA-256 digest" in v and v in prior['regular'] for v in rows)
    assert all(any("v"+v+" scheme" in l and "true" in l for l in rows) for v in "23")
    assert any("PASS Android Keystore" in v for v in rows)
    assert any("versionName='0.5.8'" in v and "versionCode='27'" in v and ("snowgarden."+("personal" if k=="personal" else "phase2")) in v for v in rows)
    with zipfile.ZipFile(file) as z:
        assert z.testzip() is None
        hits=sum(bool(re.search(rb'sk-[A-Za-z0-9_-]{23,}',z.read(n))) for n in z.namelist())
        for unit in ['currents58','current_ui58','facts58','purpose58','inquiry575','memory575','margins575','direct_client','secure_link']:
            assert f'assets/{unit}.gdc' in z.namelist()
        assert not hits
        out["packages"].append(dict(name=file.name,sha256=digest,bytes=file.stat().st_size,files=len(z.namelist()),key_pattern_hits=hits))
(p/'packages.json').write_text(json.dumps(out,indent=2)+"\n",'utf8')
print(out["packages"])
