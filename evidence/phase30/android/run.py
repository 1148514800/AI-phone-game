"""Isolated Android 7 acceptance harness. Use only under tmp/mobile30 on the dedicated Sorrel AVD."""
import datetime as dt, hashlib, subprocess as sp, os, sys, time, pathlib, re, zipfile, struct
if not __debug__: raise RuntimeError('Assertions required')
work=pathlib.Path(__file__).resolve().parent
assert work.name=='mobile30' and work.parent.name=='tmp'
root=work.parents[1]
sdk=root/'tmp'/'android'/'sdk'
adb=sdk/'platform-tools'/'adb.exe'
os.environ.update(ANDROID_HOME=str(sdk),ANDROID_SDK_ROOT=str(sdk),ANDROID_USER_HOME=str(work),ANDROID_AVD_HOME=str(work/'avd'),ANDROID_EMULATOR_HOME=str(work),ANDROID_ADB_SERVER_PORT='5067',ADB_SERVER_SOCKET='tcp:localhost:5067')
serial='emulator-5596'
dev=[str(adb),'-P','5067','-s',serial]
label=sys.argv[1]
assert label in ('baseline','release','route','interaction','final','return')
out=work/label
out.mkdir(exist_ok=True)
logfile=(out/'actions.txt').open('a',encoding='utf8')
base=label.startswith('baseline')
apk=root/'dist'/('Phase2.3.1/MountainTraveler-Phase2.3.1.apk' if base else 'Phase3.0/MountainTraveler-Phase3.0.apk')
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
 log('API 24 x86_64 Sorrel emulator-5596 ADB 5067, one core TCG, SwiftShader indirect, no snapshots')
 run('wait-for-device',timeout=420)
 for i in range(64):
  if run('shell','getprop','sys.boot_completed',required=False)=='1': break
  time.sleep(4)
 else: raise RuntimeError('boot timeout')
 assert run('shell','getprop','ro.build.version.sdk')=='24'
 run('shell','getprop','ro.build.display.id')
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
def verify():
 isolated()
 apk_path=run('shell','pm','path',pkg).partition('package:')[2]
 assert apk_path.startswith('/data/app/'+pkg+'-') and apk_path.endswith('/base.apk')
 digest=hashlib.sha256(apk.read_bytes()).hexdigest()
 log(apk.name,apk.stat().st_size,digest)
 if not base: assert digest==(work/('final.sha256' if label in ('final','return') else 'target.sha256')).read_text('ascii').strip()
 if base: assert digest=='2343e2ce42a31803b68600435ce23c546042b1abdd648c5b01b3077509638226'
 assert ('versionCode='+('7' if base else '8')+' ') in details()
 verify_hash=''
 if not verify_hash.startswith(digest+' '):
  image=sp.run(dev+['exec-out','cat',apk_path],capture_output=True,timeout=240,check=True)
  log('exec-out cat base.apk SHA256',hashlib.sha256(image.stdout).hexdigest())
  assert hashlib.sha256(image.stdout).hexdigest()==digest
def install():
 isolated()
 assert label=='release'
 assert 'versionCode=7 ' in details()
 assert (work/'baseline'/'08-pause.png').stat().st_size>35000
 assert run('shell','getprop','sys.boot_completed')=='1'
 assert run('shell','getprop','ro.build.version.sdk')=='24'
 with apk.open('rb') as f: digest=hashlib.file_digest(f,'sha256').hexdigest()
 log(apk.name,apk.stat().st_size,digest)
 assert digest==(work/('final.sha256' if label in ('final','return') else 'target.sha256')).read_text('ascii').strip()
 with zipfile.ZipFile(apk) as z:
  assert z.testzip()==None
  assert 'lib/x86_64/libgodot_android.so' in z.namelist()
  assert 'classes2.dex' in z.namelist()
  assert not any(f.startswith('assets/tests/') for f in z.namelist())
 run('push',str(apk),'/data/local/tmp/sorrel30.apk',timeout=350)
 assert 'Success' in run('shell','pm','install','-r','/data/local/tmp/sorrel30.apk',timeout=350)
 assert '/base.apk' in run('shell','pm','path',pkg)
 info=run('shell','dumpsys','package',pkg,limit=0)
 for line in info.splitlines():
  if any(k in line for k in ['versionCode=','versionName=','firstInstallTime=','lastUpdateTime=']): log(line.strip())
def screen(name,expected=35000,attempts=4):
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
 time.sleep(9)
 screen('01-launch',attempts=15)
def input_event(*args):
 run('shell','input',*map(str,args))
def status():
 run('shell','pidof',pkg)
 info=run('logcat','-d','-s','godot','Godot','AndroidRuntime:E','ActivityManager:E',limit=0)
 for line in info.splitlines():
  if any(k in line for k in ['Godot Engine','SCRIPT ERROR','AndroidRuntime','ANR in '+pkg,'FATAL EXCEPTION','E godot']): log(line[:275] if 'Godot Engine' in line else 'Error marker detected, review required')
if __name__!='__main__' or len(sys.argv)<3 or sys.argv[2]!='boot':isolated()
if __name__=='__main__':
 for cmd in sys.argv[2:]:
  if cmd=='boot':boot()
  elif cmd=='verify':verify()
  elif cmd=='install':install()
  elif cmd=='launch': launch()
  elif cmd=='begin':
   input_event('tap',158,319)
   time.sleep(2)
   screen('02-inn')
  elif cmd=='walk':
   input_event('swipe',96,334,233,242,2450)
   time.sleep(1)
   screen('03-walk')
  elif cmd=='back':
   input_event('keyevent',4)
   time.sleep(1)
   screen('04-back')
  elif cmd=='resume':
   input_event('tap',542,349)
   time.sleep(1)
   screen('05-resume')
  elif cmd=='home':
   input_event('keyevent',3)
   time.sleep(5)
  elif cmd=='reopen':
   run('shell','am','start','-n',activity)
   time.sleep(5)
   screen('06-return')
  elif cmd=='status':status()
  elif cmd=='stop':run('shell','am','force-stop',pkg)
  elif cmd=='shutdown':
   run('emu','kill')
   time.sleep(5)
   sp.run([str(adb),'-P','5067','kill-server'],timeout=15)
  elif cmd.startswith('shot:'):screen(cmd.split(':')[1])
  elif cmd.startswith('wait:'):time.sleep(float(cmd.split(':')[1]))
  elif cmd.startswith('touch:') and cmd.split(':')[1] in ['tap','swipe','keyevent']:input_event(*cmd.split(':')[1:])
  else:raise RuntimeError(cmd)
 logfile.close()
