"""Two independent Android touch slots. Hold the left stick while dodging on the right."""
import time
import run as api
import touch_console as finger
if __name__ == '__main__':
    assert api.label == 'interaction'
    api.log('Quick left swipe, followed by simultaneous joystick and dash')
    finger.quick()
    try:
        finger.touch(0,96,334,True)
        time.sleep(.45)
        finger.touch(0,157,328)
        time.sleep(.85)
        api.screen('09-walk',attempts=1)
        finger.touch(1,611,375,True)
        time.sleep(.56)
        api.screen('10-two-held',attempts=1)
    finally:
        finger.up(1)
        finger.up(0)
    time.sleep(2.3)
    api.screen('11-release')
    time.sleep(3.5)
    api.screen('12-still')
