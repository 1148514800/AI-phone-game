"""Interactive UI steps used on the isolated Android emulator. The only service is local Mock."""
import run as api, time, sys
import touch_console as touch
def snapshot(name):
 api.screen(name)
def hits(x,y,stage):
 touch.tap(round(x*.6),round(y*.6),stage)
def mockstate():
 lines=(api.work/'mock.txt').read_text(encoding='utf8').splitlines()
 api.log('Local mock', 'status200',sum('GET /v1/status 200' in line for line in lines),'plan200',sum('POST /v1/plan 200' in line for line in lines))
def step(name):
 if name=="bind":
  api.run("reverse","--no-rebind","tcp:8787","tcp:19831")
  api.run("reverse","--list")
  mockstate()
 elif name=="unbind":api.run("reverse","--remove","tcp:8787")
 elif name=="state":mockstate()
 elif name=="network":hits(640,503,"20-connection")
 elif name=="remember":hits(378,319,"21-remember")
 elif name=="mock":hits(955,319,"22-mock")
 elif name=="connect":
  hits(966,233,"23-checking")
  time.sleep(3)
  snapshot("24-connected")
  mockstate()
 elif name=="launch":
  old=api.run("shell","pidof",api.pkg)
  api.run("shell","am","force-stop",api.pkg)
  time.sleep(2)
  api.run("shell","am","start","-W","-n",api.activity,timeout=180)
  time.sleep(9)
  api.screen("25-reopen",attempts=15)
  time.sleep(3)
  snapshot("26-restored")
  assert old != api.run("shell","pidof",api.pkg)
  mockstate()
 elif name=="forget":
  hits(640,580,"27-forget")
  time.sleep(2)
  snapshot("28-forgot")
  mockstate()
 elif name=="offline":hits(340,580,"32-once")
 elif name=="retry":hits(677,319,"33-retry")
 elif name=="leave":hits(939,580,"29-leave")
 elif name=="pause":
  api.input_event('keyevent',4)
  time.sleep(2)
  snapshot("30-pause")
 elif name=="wait":
  time.sleep(4)
  snapshot("31-final")
  mockstate()
 elif name=="status":api.status()
 elif name.startswith("tap:"):
  mark,x,y,stage=name.split(":")
  touch.tap(int(x),int(y),stage)
 elif name.startswith("shot:"):snapshot(name.split(":")[1])
 else:raise ValueError(name)
if __name__=="__main__":
 for item in sys.argv[2:]:step(item)
