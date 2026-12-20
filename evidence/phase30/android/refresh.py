"""Install the final 0.3.0 APK over the tested 0.3.0 candidate, without removing app data."""
import re,zipfile,hashlib
import run as api
assert api.label=='final' and api.serial=='emulator-5596'
def original_install(info):
    assert 'versionCode=8 ' in info and 'versionName=0.3.0' in info
    return re.search(r'firstInstallTime=([0-9: -]+)',info).group(1).strip()

first=original_install(api.details())
assert (api.work/'route'/'21-pause.png').stat().st_size>35000
assert api.run('shell','getprop','sys.boot_completed')=='1'
digest=hashlib.sha256(api.apk.read_bytes()).hexdigest()
assert digest==(api.work/'final.sha256').read_text('ascii').strip()
api.log(api.apk.name,api.apk.stat().st_size,digest)
with zipfile.ZipFile(api.apk) as z:
    assert z.testzip() is None
    assert 'lib/x86_64/libgodot_android.so' in z.namelist() and 'classes2.dex' in z.namelist()
    assert not any(f.startswith('assets/tests/') for f in z.namelist())
api.run('push',str(api.apk),'/data/local/tmp/sorrel30final.apk',timeout=350)
assert 'Success' in api.run('shell','pm','install','-r','/data/local/tmp/sorrel30final.apk',timeout=350)
api.verify()
assert original_install(api.details())==first
api.log('Same version APK replaced, first installation preserved',first)
api.launch()
api.screen('22-pause')
api.run('shell','pidof',api.pkg)
