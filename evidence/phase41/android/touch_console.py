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

def walk(dx,dy,ms,label):
 # Start on the left joystick, drag in landscape pixels, release, then capture.
 assert -65<=dx<=65 and -65<=dy<=65 and 75<=ms<=16000
 api.log('Android console joystick delta landscape pixels and hold ms',dx,dy,ms,label)
 try:
  touch(0,98,348,True)
  time.sleep(.32)
  touch(0,98+dx,348+dy)
  time.sleep(ms/1000)
 finally: up(0)
 time.sleep(1.4)
 api.screen(label)
