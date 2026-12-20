"""Landscape AVD input harness for the locally signed Phase 3.1 APK."""
import sys,time
import run as api
import touch_console as slot

def walk(x,y,hold,name,dash=False):
    api.log('Stick displacement',x,y,'hold',hold,'second finger dash',dash)
    try:
        slot.touch(0,96,334,True)
        time.sleep(.5)
        slot.touch(0,96+x,334+y)
        time.sleep(hold)
        if dash:
            api.screen(name+'-stick',attempts=1)
            slot.touch(1,611,375,True)
            time.sleep(1.6)
            api.screen(name+'-both',attempts=1)
        else:
            api.screen(name+'-moving',attempts=1)
    finally:
        if dash: slot.up(1)
        slot.up(0)
    time.sleep(2.0)
    api.screen(name+'-up')
    if dash:
        time.sleep(3)
        api.screen(name+'-still')

if __name__=='__main__':
    for task in sys.argv[2:]:
        tag,*args=task.split(':')
        if tag=='tap': slot.tap(int(args[0]),int(args[1]),args[2])
        elif tag=='shot': api.screen(args[0])
        elif tag=='wait': time.sleep(float(args[0]))
        elif tag in ('dash','walk'): walk(int(args[0]),int(args[1]),float(args[2]),args[3],tag=='dash')
        elif tag=='status': api.status()
        elif tag=='back':
            slot.send('1:158:1')
            time.sleep(.25)
            slot.send('1:158:0')
            time.sleep(1.7)
            api.screen(args[0])
        else: raise RuntimeError(task)
