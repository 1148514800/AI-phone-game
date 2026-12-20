"""Isolated Android 7 acceptance harness. Use only under tmp/mobile41 on the dedicated Sorrel AVD."""
import re, datetime as dt, hashlib, subprocess as sp, os, sys, time, pathlib, zipfile, struct
if not __debug__: raise RuntimeError('Assertions required')
work=pathlib.Path(__file__).resolve().parent
assert work.name=='mobile41' and work.parent.name=='tmp'
root=work.parents[1]
sdk=root/'tmp'/'android'/'sdk'
adb=sdk/'platform-tools'/'adb.exe'
assert (work/'avd'/'Sorrel.avd').resolve()==work/'avd'/'Sorrel.avd'
assert 'path='+str(work/'avd'/'Sorrel.avd') in (work/'avd'/'Sorrel.ini').read_text().splitlines()
params=(work/'avd'/'Sorrel.avd'/'emu-launch-params.txt').read_text().splitlines()
assert params[0]==str(work) and params[-2:]==['-port','5604'] and 'restrict=on' in params
os.environ.pop('ADB_VENDOR_KEYS',None)
os.environ.update(HOME=str(work),USERPROFILE=str(work),ANDROID_SDK_HOME=str(work),ADB_MDNS_AUTO_CONNECT='0',TEMP=str(work),TMP=str(work),ANDROID_HOME=str(sdk),ANDROID_SDK_ROOT=str(sdk),ANDROID_USER_HOME=str(work),ANDROID_AVD_HOME=str(work/'avd'),ANDROID_EMULATOR_HOME=str(work),ANDROID_ADB_SERVER_PORT='5075',ADB_SERVER_SOCKET='tcp:localhost:5075')
serial='emulator-5604'
dev=[str(adb),'-P','5075','-s',serial]
label=sys.argv[1]
assert label in ('baseline','release','guild','rumors','map','route','focus','return','order','final')
out=work/label
out.mkdir(exist_ok=True)
logfile=(out/'actions.txt').open('a',encoding='utf8')
base=label.startswith('baseline')
apk=root/'dist'/('Phase4.0/MountainTraveler-Phase4.0.apk' if base else 'Phase4.1/MountainTraveler-Phase4.1.apk')
pkg='org.mountaintraveler.snowgarden.phase2'
activity=pkg+'/com.godot.game.GodotApp'
def log(*s):
 msg=' '.join([dt.datetime.now().astimezone().isoformat(timespec='milliseconds')]+list(map(str,s))).replace(str(root),'[repo]')
 print(msg,flush=True)
 print(msg,file=logfile,flush=True)
def run(*args,timeout=90,limit=380,required=True):
 log(*args)
 try:
  p=sp.run(dev+list(args),capture_output=True,timeout=timeout)
 except sp.TimeoutExpired:
  log('TIMEOUT',timeout)
  if required: raise
  return ''
 text=(p.stdout+p.stderr).decode('utf8','replace').strip()
 log('exit',p.returncode,text[:limit])
 if required and p.returncode: raise RuntimeError(text[:50])
 return text
def boot():
 log('API 24 x86_64 Sorrel emulator-5604 ADB 5075, one core TCG, SwiftShader indirect, no snapshots')
 run('wait-for-device',timeout=420)
 for i in range(64):
  if run('shell','getprop','sys.boot_completed',required=False)=='1': break
  time.sleep(4)
 else: raise RuntimeError('boot timeout')
 assert run('shell','getprop','ro.build.version.sdk')=='24'
 run('shell','getprop','ro.build.display.id')
 assert run('shell','getprop','ro.build.version.release')=='7.0'
 assert run('shell','getprop','ro.product.cpu.abi')=='x86_64'
 run('shell','getprop','ro.opengles.version')
 run('shell','wm','size')
 isolated()
def isolated():
 if run('emu','avd','name').splitlines()[0]!='Sorrel':raise RuntimeError('Not Sorrel')
 if run('shell','getprop','ro.kernel.qemu')!='1' or run('shell','getprop','ro.build.version.sdk')!='24':raise RuntimeError('Not isolated API24')
def details():
 info=run('shell','dumpsys','package',pkg,limit=0)
 for line in info.splitlines():
  if any(k in line for k in ['versionCode=','versionName=','firstInstallTime=','lastUpdateTime=']): log(line.strip())
 return info
def signature(path):
 java=sdk.parent/'jdk'/'bin'/'java.exe'
 tool=sdk/'build-tools'/'35.0.0'/'lib'/'apksigner.jar'
 result=sp.run([str(java),'-jar',str(tool),'verify','--verbose','--print-certs',str(path)],
               capture_output=True,check=True,timeout=180).stdout.decode('utf-8','replace')
 log('apksigner verify --verbose --print-certs',path.name,'exit 0')
 assert 'Number of signers: 1' in result
 for line in result.splitlines():
  if line.startswith(('Verified using v1 ', 'Verified using v2 ', 'Number of signers:')): log(line)
 digest=re.findall('Signer #1 certificate SHA-256 digest: ([a-f0-9]{64})',result)
 assert len(digest)==1
 log('Signing certificate SHA-256',digest[0])
 return digest[0]
def verify():
 isolated()
 apk_path=run('shell','pm','path',pkg).partition('package:')[2]
 assert apk_path.startswith('/data/app/'+pkg+'-') and apk_path.endswith('/base.apk')
 with apk.open('rb') as f: digest=hashlib.file_digest(f,'sha256').hexdigest()
 log(apk.name,apk.stat().st_size,digest)
 if not base: assert digest==(work/'target.sha256').read_text('ascii').strip()
 if base: assert digest=='abd5884198f070ac87738982416ff22b7fcfd579d2c70126c21a7e15ab00c8fa'
 signature(apk)
 info=details()
 assert ('versionCode='+('11' if base else '12')+' ') in info
 assert ('versionName='+('0.4.0' if base else '0.4.1')) in info
 image=sp.run(dev+['exec-out','cat',apk_path],capture_output=True,timeout=240,check=True)
 log('exec-out cat base.apk SHA256',hashlib.sha256(image.stdout).hexdigest())
 assert hashlib.sha256(image.stdout).hexdigest()==digest
def artifact():
 assert label=='release'
 with apk.open('rb') as f: digest=hashlib.file_digest(f,'sha256').hexdigest()
 log(apk.name,apk.stat().st_size,digest)
 assert digest==(work/'target.sha256').read_text('ascii').strip()
 aapt=sdk/'build-tools'/'35.0.0'/'aapt.exe'
 package=sp.run([str(aapt),'dump','badging',str(apk)],capture_output=True,check=True).stdout.decode('utf8','replace').splitlines()[0]
 log("aapt dump badging",package[:200])
 assert package.startswith("package: name='%s' versionCode='12' versionName='0.4.1'"%pkg)
 earlier=root/'dist'/'Phase4.0'/'MountainTraveler-Phase4.0.apk'
 assert signature(earlier)==signature(apk)
 log('Both APKs have the same verified signing certificate')
def install():
 isolated()
 assert label=='release'
 artifact()
 prior=details()
 assert 'versionCode=11 ' in prior
 origin=next(l.strip() for l in prior.splitlines() if 'firstInstallTime=' in l)
 assert (work/'baseline'/'02-pause.png').stat().st_size>35000
 assert run('shell','getprop','sys.boot_completed')=='1'
 assert run('shell','getprop','ro.build.version.sdk')=='24'
 with apk.open('rb') as f: digest=hashlib.file_digest(f,'sha256').hexdigest()
 log(apk.name,apk.stat().st_size,digest)
 assert digest==(work/'target.sha256').read_text('ascii').strip()
 with zipfile.ZipFile(apk) as z:
  assert z.testzip() is None
  assert 'lib/x86_64/libgodot_android.so' in z.namelist()
  assert 'classes2.dex' in z.namelist()
  assert not any(f.startswith('assets/tests/') for f in z.namelist())
 run('push',str(apk),'/data/local/tmp/sorrel41.apk',timeout=350)
 assert 'Success' in run('shell','pm','install','-r','/data/local/tmp/sorrel41.apk',timeout=350)
 assert '/base.apk' in run('shell','pm','path',pkg)
 assert origin in details()
 log('Original package first install timestamp retained',origin)
def screen(name,expected=35000,attempts=4):
 assert re.fullmatch('[a-z0-9_-]+',name)
 for i in range(attempts):
  output=out/(name+'.png')
  n=1
  while output.exists():
   n+=1
   output=out/(name+'-'+str(n)+'.png')
  log('exec-out screencap -p',output.name)
  p=sp.run(dev+['exec-out','screencap','-p'],capture_output=True,timeout=90)
  b=p.stdout
  if b.startswith(b'\x89PNG'):
   size=struct.unpack('>II',b[16:24])
   output.write_bytes(b)
   log('image',output.name,size,len(b),hashlib.sha256(b).hexdigest())
   if len(b)>expected and size==(768,432):return
  time.sleep(3)
 log('Frame pending visual check')
def launch():
 isolated()
 run('shell','am','start','-W','-n',activity,timeout=180)
 run('shell','pidof',pkg,required=False)
 time.sleep(18)
 screen('01-launch',attempts=15)
def focus():
 def active():
  window=run('shell','dumpsys','window','windows',limit=0)
  status=next((s for s in window.splitlines() if 'mCurrentFocus=' in s),'')
  if not status or 'null' in status: return None
  return pkg in status
 def check(want):
  for i in range(12):
   if active()==want:
    log('Game in focus',want)
    return
   time.sleep(1)
  raise RuntimeError('Unexpected focus')
 isolated()
 check(True)
 pid=run('shell','pidof',pkg)
 run('shell','input','keyevent','KEYCODE_HOME')
 time.sleep(4)
 check(False)
 assert run('shell','pidof',pkg)==pid
 run('shell','am','start','-W','-n',activity,timeout=150)
 time.sleep(6)
 check(True)
 assert run('shell','pidof',pkg)==pid
 log('Foreground and background PID unchanged',pid)
if __name__!='__main__' or len(sys.argv)<3 or sys.argv[2]!='boot':isolated()
if __name__=='__main__':
 for cmd in sys.argv[2:]:
  if cmd=='boot':boot()
  elif cmd=='verify':verify()
  elif cmd=='artifact':artifact()
  elif cmd=='install':install()
  elif cmd=='launch': launch()
  elif cmd=='focus': focus()
  elif cmd=='stop':
   run('shell','am','force-stop',pkg)
   time.sleep(2)
   if run('shell','pidof',pkg,required=False): raise RuntimeError('App still running')
  elif cmd=='shutdown':
   run('emu','kill')
   time.sleep(5)
   sp.run([str(adb),'-P','5075','kill-server'],timeout=15)
  elif cmd.startswith('shot:'):screen(cmd.split(':')[1])
  elif cmd.startswith('wait:'):time.sleep(float(cmd.split(':')[1]))
  else:raise RuntimeError(cmd)
 logfile.close()
