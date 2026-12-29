"""Play the recorded screen-only actions in a fresh isolated desktop, without observers' pauses."""
import sys,os,shutil
from pathlib import Path
from hidden575 import isolated
engine,game,out=map(Path,sys.argv[1:4])
route=sys.argv[4]
assert route in ('pilgrim','season','season2','pilgrim2') and not out.exists()
root=Path(__file__).resolve().parents[1]
(out/'save').mkdir(parents=True)
(out/'frames').mkdir()
if route!='pilgrim':
    shutil.copy(root/'evidence/phase58/interrupted/000000003289.sav',out/'save')
env=dict(os.environ,APPDATA=str(out),LOCALAPPDATA=str(out),MT_MODE='offline')
for k in ('MT_PROVIDER_KEY','MT_TEST_METER','MT_TEST_TOKEN'):env.pop(k,None)
args=[engine,'--path',game,'--resolution','800x450','--audio-driver','Dummy','--disable-vsync','--log-file',out/'game.log',
      '--script',Path(__file__).with_suffix('.gd').resolve(),'--',out,root/'evidence/phase512/blind'/route]
sys.exit(isolated(args,env))
