"""Runs one step at once. Inspect each screen before authorizing follow-up steps."""
import run as api
import touch_console as touch
import sys,time
def step(name):
 if name=='start_game':touch.tap(158,319,'02-inn')
 elif name=='resume':touch.tap(542,349,'05-resume')
 elif name=='quick':touch.quick()
 elif name=='combat':touch.drag(True,True)
 elif name=='map':touch.tap(385,35,'10-map')
 elif name=='person':
  touch.tap(524,330,'11-tracking')
 elif name=='overview':
  touch.tap(364,381,'12-overview')
 elif name=='story':
  touch.tap(576,170,'13-story')
 elif name=='leave_map':
  touch.tap(635,386,'14-map-close')
 elif name=='guild':touch.tap(692,86,'15-guild')
 elif name=='mi':touch.tap(264,184,'16-mi')
 elif name=='open_chat':touch.tap(225,295,'17-exchange')
 elif name=='ask':
  touch.tap(553,357,'18-answer')
  api.screen('19-return')
 elif name=='history':
  touch.tap(692,86,'20-guild')
  touch.tap(605,285,'21-history')
 elif name=='close_history':touch.tap(633,69,'22-after')
 elif name=='pause':
  api.input_event('keyevent',4)
  time.sleep(1.5)
  api.screen('04-back')
 elif name=='sleep':
  api.input_event('keyevent',3)
  time.sleep(5)
 elif name=='reopen':
  api.run('shell','am','start','-n',api.activity)
  time.sleep(4)
  api.screen('06-return')
 else: raise ValueError(name)
if __name__=='__main__':
 for name in sys.argv[2:]: step(name)
