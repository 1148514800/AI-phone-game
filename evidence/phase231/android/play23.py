"""Touch stages on the dedicated landscape emulator. Check the displayed screen between stages."""
import sys,time,run as api
import touch_console as touch
def stage(name):
 if name=='book':
  touch.tap(226,349,'40-book')
  touch.tap(503,285,'41-other')
 elif name=='begin':
  api.log('Start a new journey, enter the guild before the first departure')
  try:
   touch.touch(0,158,319,True)
   time.sleep(.35)
  finally:touch.up(0)
  time.sleep(.9)
  touch.tap(692,86,'43-guild')
  touch.tap(142,183,'44-shi')
 elif name=='follow':
  api.log('Move east, then stop and observe follower')
  try:
   touch.touch(0,96,334,True)
   time.sleep(.4)
   touch.touch(0,175,330)
   time.sleep(2.25)
   api.screen('46-walk',attempts=1)
  finally:
   touch.up(0)
  time.sleep(2.2)
  api.screen('47-follow')
 elif name=='board':
  touch.tap(692,86,'48-board')
  touch.tap(142,183,'49-shi')
 elif name=='back':
  touch.send('1:158:1')
  time.sleep(.3)
  touch.send('1:158:0')
  time.sleep(1.5)
  api.screen('50-back')
 elif name=='pause':touch.tap(722,33,'51-pause')
 elif name=='touch':
  touch.tap(542,349,'05-resume')
  touch.quick()
  touch.drag(True,True)
 elif name.startswith('tap:'):
  _,x,y,label=name.split(':')
  touch.tap(int(x),int(y),label)
 elif name.startswith('shot:'):api.screen(name.split(':')[1])
 elif name=='status':api.status()
 else: raise ValueError(name)
if __name__=='__main__':
 for item in sys.argv[2:]: stage(item)
