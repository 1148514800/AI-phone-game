"""Local-only temporary Mock gateway. No provider connection, no sensitive logging."""
from pathlib import Path
import json,hashlib,datetime,sys,os,socket,threading,time
sys.dont_write_bytecode=True
for var in list(os.environ):
 if var.startswith("MT_"): del os.environ[var]
work=Path(__file__).resolve().parent
sys.path.insert(0,str(work.parents[1]))
import uvicorn
from gateway.app import create_app
app=create_app({"MT_MODE":"mock","MT_DB":str(work/"mock.sqlite3")})
def log(*args):
 print(datetime.datetime.now().astimezone().isoformat(timespec="milliseconds"),*args,flush=True)
@app.middleware("http")
async def report(request,call):
 response=await call(request)
 path=request.url.path
 log("MOCK",request.method,path if path in ["/v1/status","/v1/plan"] else "[other]",response.status_code)
 return response


async def audited_app(scope,receive,send):
 # Transparent ASGI receive. Do not log user input, world or request IDs, headers or raw bodies.
 if scope['type']!='http' or scope['path']!='/v1/plan':
  return await app(scope,receive,send)
 data=bytearray()
 async def observe():
  event=await receive()
  if event['type']=='http.request' and len(data)<=16384:
   data.extend(event.get('body',b''))
  return event
 await app(scope,observe,send)
 try:
  q=json.loads(data)
  c=q['context']
  actor=q.get('actor_id')
  kind=c.get('kind')
  if actor not in ('shi','mi','wu','xia','tao') or kind not in ('chat','plan','field'): return
  status=c.get('status',{})
  companion=status.get('with_player') is True
  player=status.get('actual_partner')=='\u65c5\u4eba'
  log('MOCK',actor,kind,'with_player',companion,'actual_partner_is_player',player,'consistent',companion==player)
 except (ValueError,KeyError,TypeError,AttributeError):
  log('Unavailable status')
 finally:
  data.clear()
def run():
 with socket.socket() as sock:
  sock.bind(("127.0.0.1",19831))
  log("Listening on loopback. Mock only.")
  for filename in ["app.py","ledger.py"]:
   log(filename,"sha256",hashlib.sha256((work.parents[1]/"gateway"/filename).read_bytes()).hexdigest())
  cfg=uvicorn.Config(audited_app,log_level="error",access_log=False)
  server=uvicorn.Server(cfg)
  def stop():
   end=time.monotonic()+3600
   while time.monotonic()<end and not (work/"mock-finished").exists():time.sleep(1)
   server.should_exit=True
  threading.Thread(target=stop,daemon=True).start()
  server.run(sockets=[sock])
  log("Stopped")
if __name__=="__main__":run()
