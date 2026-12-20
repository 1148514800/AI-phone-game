"""Optional console touch test with measured emulated input device geometry.
Run only after landscape launch. event type 3 is EV_ABS, slot protocol. REL is sent in a finally clause.
"""
import run as api
import sys, time
def point(x,y):
 return round((431-y)*32767/431),round(x*32767/767)
def send(*codes):
 api.run('emu','event','send',*codes,'0:0:0')
def touch(i,x,y,first=False):
 a,b=point(x,y)
 codes=['3:47:'+str(i)]
 if first:codes+=['3:57:'+str(i+1)]
 codes+=['3:53:'+str(a),'3:54:'+str(b),'3:58:600','3:48:4','3:49:4']
 send(*codes)
def up(i):
 send('3:47:'+str(i),'3:57:-1')
def tap(x,y,label):
 api.log('Android console touch slot 0 landscape',x,y,label)
 try:
  touch(0,x,y,True)
  time.sleep(.45)
 finally:up(0)
 time.sleep(1.2)
 api.screen(label)
def snap(name):
 directory=api.out/name
 directory.mkdir(exist_ok=True)
 api.run('emu','screenrecord','screenshot',str(directory))
def quick():
 # One console batch issues down, left drag and up with a sync for every frame.
 x0,y0=point(96,334)
 x1,y1=point(20,334)
 api.log('Batched left swipe from (96,334) to (20,334)')
 send('3:47:0','3:57:1','3:53:'+str(x0),'3:54:'+str(y0),'3:58:600','3:48:4','3:49:4','0:0:0',
      '3:47:0','3:53:'+str(x1),'3:54:'+str(y1),'3:58:600','0:0:0','3:47:0','3:57:-1')
 time.sleep(2.0)
 api.screen('08-quick')
def drag(fire=False,north=False):
 try:
  touch(0,96,334,True)
  time.sleep(.6)
  touch(0,113 if north else 163 if api.base else 51,254 if north else 288 if api.base else 364)
  time.sleep(.4)
  touch(0,125 if north else 203 if api.base else 27,197 if north else 264 if api.base else 375)
  time.sleep(2.7 if north else 1.0)
  if fire:
   touch(1,688,283,True)
   time.sleep(.65)
  snap('held')
  if not api.base:api.screen('07-held',attempts=1)
 finally:
  if fire:up(1)
  up(0)
 time.sleep(1.5)
 snap('released')
 api.screen('07-console-release')
 if not api.base:
  time.sleep(2)
  api.screen('09-still')
if __name__=='__main__':
 if sys.argv[2]=='guild':
  tap(692,86,'10-board')
  tap(142,183,'11-route')
 if sys.argv[2]=='open_close':
  tap(692,86,'10-board')
  tap(524,362,'14-return')
 if sys.argv[2]=='second':
  tap(722,33,'15-pause')
  tap(226,349,'16-book')
  tap(503,285,'17-second-title')
  tap(158,319,'18-second-start')
 if sys.argv[2]=='watch':
  tap(226,int(sys.argv[3]),'12-watch')
  time.sleep(2)
  api.screen('13-watch-later')
  tap(692,37,'14-return')
 if sys.argv[2]=='both_quick':
  quick()
  drag(True)
 if sys.argv[2]=='north':
  quick()
  drag(True,True)
 if sys.argv[2]=='quick':quick()
 if sys.argv[2]=='drag':drag()
 if sys.argv[2]=='both':drag(True)
 if sys.argv[2]=='snap':snap(sys.argv[3])
 if sys.argv[2]=='tap':
  try:
   touch(0,int(sys.argv[3]),int(sys.argv[4]),True)
   time.sleep(.35)
  finally:up(0)
 if sys.argv[2]=='back':
  send('1:158:1')
  time.sleep(.25)
  send('1:158:0')
