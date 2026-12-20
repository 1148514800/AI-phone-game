"""Extra run west. Capture dash cooldown before either Android touch ID is released."""
import time, run as api, touch_console as finger
if __name__ == '__main__':
    assert api.label == 'interaction'
    finger.tap(613,88,'13-return')
    try:
        finger.touch(0,96,334,True)
        time.sleep(.45)
        finger.touch(0,23,342)
        time.sleep(1.8)
        api.screen('14-west',attempts=1)
        finger.touch(1,611,375,True)
        time.sleep(2.4)
        api.screen('15-double',attempts=1)
        api.screen('16-hold',attempts=1)
    finally:
        finger.up(1)
        finger.up(0)
    time.sleep(2.3)
    api.screen('17-up')
    time.sleep(3.5)
    api.screen('18-stop')
    finger.tap(692,86,'50-guild')
    finger.tap(504,181,'51-xia')
    api.status()
