"""Timestamped scripted touch paths for the Sorrel upgrade rehearsal.
Use from tmp/mobile31 after manually checking each previous screen.
"""
import sys,time
import run as api
import touch_console as slot
assert __debug__ and len(sys.argv) > 2

def tap(x,y,tag):
    api.log('Planned tap', x,y,tag)
    slot.tap(x,y,tag)
def spellbook():
    tap(542,349,'03-guild')
    tap(62,145,'04-fire')
    for name,y in [('05-spike',183),('06-bolt',243),('07-gale',302),('08-quake',362)]:
        tap(130,y,name)
    tap(438,57,'09-weapon')
    for name,y in [('10-arc',167),('11-guard',217),('12-shell',267),('13-lens',317),('14-trail',367)]:
        tap(130,y,name)
    tap(331,57,'15-quake')
    tap(642,315,'16-pin')
    time.sleep(3)
    api.screen('17-pinned')
def companion():
    tap(70,86,'18-shi')
def observe():
    tap(542,349,'35-resumed')
    tap(60,145,'36-codex')
    tap(130,362,'37-quake')
    tap(697,57,'38-guild')
    tap(70,86,'39-shi')
for case in sys.argv[2:]:
    api.log('Path',case)
    if case=='spellbook' and api.label=='release': spellbook()
    elif case=='companion' and api.label=='interaction': companion()
    elif case=='observe' and api.label=='return': observe()
    else: raise ValueError(case)
