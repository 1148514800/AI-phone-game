"""Start a game test on an isolated Windows desktop, never made interactive."""
from pathlib import Path
import os,sys,subprocess,uuid
import win32process as proc,win32service as svc,win32event as evt,win32con as con
def isolated(args,env=None,report=None):
    name="TravelerProof_"+uuid.uuid4().hex
    desktop=svc.CreateDesktop(name,0,0x10000000,None)
    info=proc.STARTUPINFO()
    info.lpDesktop=name
    info.dwFlags=con.STARTF_USESHOWWINDOW
    info.wShowWindow=con.SW_HIDE
    h,thread,pid,tid=proc.CreateProcess(str(args[0]),subprocess.list2cmdline(list(map(str,args))),None,None,False,0x08000000|0x400,env,None,info)
    thread.Close()
    # Optional processor group for paired benchmark children only. No change to the host or game.
    if os.environ.get('MT_BENCH_MASK'):
        proc.SetProcessAffinityMask(h,int(os.environ['MT_BENCH_MASK'],0))
    if env is not None: env.pop("MT_PROVIDER_KEY",None)
    try:
        evt.WaitForSingleObject(h,0xffffffff)
        if report is not None:
            import ctypes, ctypes.wintypes as wt
            times=[ctypes.c_uint64() for _ in range(4)]
            if not ctypes.windll.kernel32.GetProcessTimes(wt.HANDLE(int(h)),*[ctypes.byref(t) for t in times]):
                raise ctypes.WinError()
            report["cpu_s"]=(times[2].value+times[3].value)*1e-7
        return proc.GetExitCodeProcess(h)
    finally:
        h.Close()
        del desktop
if __name__=="__main__":
    e=Path(os.environ['TEMP'])/"MT572Kit/Godot_v4.5.1-stable_win64.exe"
    sys.exit(isolated([e,*sys.argv[1:]]))
