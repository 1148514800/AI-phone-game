"""Replay reviewed taps only on this 768 x 432 test instance. Coordinates are landscape pixels."""
import re, sys, time
import run as api
import touch_console as slot
if len(sys.argv)<3: raise SystemExit("python -B paths.py guild 685,86,04-guild 451,304,05-roster")
for command in sys.argv[2:]:
    if re.fullmatch(r"wait=[0-9]{1,3}",command):
        api.log("Wait seconds",command[5:])
        time.sleep(int(command[5:]))
    elif re.fullmatch(r"shot=[a-z0-9_-]+",command):
        api.screen(command[5:])
    elif re.fullmatch(r"[0-9]+,[0-9]+,[a-z0-9_-]+",command):
        x,y,name=command.split(",")
        if not (0<=int(x)<768 and 0<=int(y)<432): raise ValueError(command)
        slot.tap(int(x),int(y),name)
    else:
        raise ValueError(command)
