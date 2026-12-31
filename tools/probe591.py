"""Run a single isolated Godot performance arm, with no provider access."""
import argparse, os, sys, json, shutil, time, subprocess, csv
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('godot',type=Path)
p.add_argument('project',type=Path)
p.add_argument('out',type=Path)
p.add_argument('seconds',type=int)
p.add_argument('rate',type=int,choices=[30,60])
p.add_argument('route',choices=['fixed','idle','journey','dense'])
p.add_argument('--record',action='store_true')
p.add_argument('--cover',action='store_true')
p.add_argument('--sample',action='store_true')
p.add_argument('--stock',action='store_true',help='production focus handling, keep QA window visible')
p.add_argument('--minimized',action='store_true')
p.add_argument('--gpu',action='store_true')
p.add_argument('--keep-rendering',action='store_true',help='QA only: redraw suppressed frames without a swap; report these separately')
args=p.parse_args()
if args.stock and args.keep_rendering: p.error('use a separate QA arm for occlusion')
out=args.out.resolve()
out.mkdir(parents=True,exist_ok=False)
(out/'save').mkdir()
shutil.copy('evidence/phase575/session/snapshot/000000002804.sav',out/'save')
env=dict(os.environ,MT_PROFILE591='1',MT_RATE591=str(args.rate),MT_ROUTE591=args.route,MT_RECORD591=str(int(args.record)))
if args.stock and (args.minimized or args.cover): p.error('stock test expects foreground')
env.update(MT_RENDER60=str(int(args.keep_rendering)),MT_STOCK591=str(int(args.stock)), MT_HIDE591=str(int(args.minimized)), MT_GPU591=str(int(args.gpu)))
env.pop('MT_PROVIDER_KEY',None)
cmd=[str(args.godot.resolve()),'--path',str(args.project.resolve()),'--script',str(Path('tools/capture59.gd').resolve()),'--','mature',str(out),str(args.seconds),'offline']
with (out/'run.log').open('w') as log, (out/'host.csv').open('w') as host:
    game=subprocess.Popen(cmd,env=env,stdout=log,stderr=subprocess.STDOUT)
    start=time.monotonic()
    host.write('elapsed_s,cpu,rss_kb\n')
    covered=sampled=False
    while game.poll() is None:
        elapsed=time.monotonic()-start
        if elapsed>args.seconds+90:
            game.terminate()
            raise RuntimeError('duration exceeded')
        row=subprocess.run(['ps','-p',str(game.pid),'-o','%cpu=,rss='],capture_output=True,text=True).stdout.split()
        if len(row)==2:
            host.write('%.2f,%s,%s\n'%(elapsed,*row))
            host.flush()
        if args.cover and elapsed>=6 and not covered:
            cover=subprocess.Popen(['osascript','-l','JavaScript','-e',"""
ObjC.import('AppKit')
var app=$.NSApplication.sharedApplication
app.setActivationPolicy(1)
var w=$.NSWindow.alloc.initWithContentRectStyleMaskBackingDefer($.NSScreen.mainScreen.visibleFrame,1,2,false)
w.title="Godot QA · 遮挡对照"
w.makeKeyAndOrderFront(null)
app.activateIgnoringOtherApps(true)
$.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(12))
w.orderOut(null)
"""])
            covered=True
        if args.sample and elapsed>=(args.seconds*.75 if args.minimized else 9) and not sampled:
            subprocess.Popen(['sample',str(game.pid),'2','10','-file',str(out/'sample.txt')],stdout=log,stderr=log)
            sampled=True
        time.sleep(1)
if game.returncode or not (out/'summary.json').exists(): sys.exit('failed '+str(out))
s=json.loads((out/'summary.json').read_text())
assert s['verified'] and s['wall_ms']>=args.seconds*1000 and not s['error']
print(out.name,s['render_ticks'],s['wall_ms'],s['verified'])
