"""Touch helper for the 800x450 QA viewport; the logical canvas is 1280x720."""
from pathlib import Path
import json,sys,os,runpy
os.environ["TEMP"]=str(Path("tmp/510").resolve())
os.environ["MT_BLIND"]=sys.argv.pop(1)
if len(sys.argv)>1:
    sys.argv[1]=json.dumps([[row[0]]+[v*1.6 for v in row[1:]] for row in json.loads(sys.argv[1])])
runpy.run_path(str(Path(__file__).with_name("eyes575.py")))
