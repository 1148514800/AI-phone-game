"""Temporary, local-only companion gateway for the Phase 1.1 playtest."""
import getpass
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import uvicorn
from app import create_app

HOST="https://www.sub-coco.org/v1/chat/completions"
MODEL="deepseek-v4.1-flash"

def usb():
    here=Path(__file__).resolve().parent
    adb=shutil.which("adb")
    for folder in [here,*here.parents[:4]]:
        candidate=folder/"tmp/android/sdk/platform-tools/adb.exe"
        if candidate.is_file():
            adb=str(candidate)
            break
    if not adb:
        print("找不到 Android 平台工具。可以在电脑上使用这个网关。")
        return None
    listing=subprocess.run([adb,"devices"],text=True,capture_output=True,timeout=25)
    phones=[line.split()[0] for line in listing.stdout.splitlines()
            if line.endswith("\tdevice") and not line.startswith("emulator-") and ":" not in line]
    if len(phones)!=1:
        print("请只连接一台已授权 USB 调试的手机。电脑端仍可使用。")
        return None
    return [adb,"-s",phones[0],"reverse"]

def main():
    if not sys.stdin.isatty():
        raise SystemExit("请在有输入保护的本机终端启动。")
    print("夏芒的伙伴网关  /  仅限本机或已授权的 USB 手机")
    print("1  真实云端     2  模拟演示（无模型调用）")
    choice=input("请选择 1 或 2  ").strip()
    if choice not in ("1","2"): return
    pair=input("用 USB 连接手机？输入 y 连接，直接回车仅使用电脑  ").strip().lower()=="y"
    bridge=usb() if pair else None
    session=secrets.token_hex(12)
    folder=Path(os.environ.get("LOCALAPPDATA",str(Path.home())))/"SnowGarden-Companion"
    folder.mkdir(parents=True,exist_ok=True)
    settings={"MT_MODE":"mock","MT_DB":str(folder/"usage.sqlite3")}
    if choice=="1":
        print("服务地址",HOST,"模型",MODEL)
        print("仅输入此服务新签发的专用密钥。会发送游戏现场与商量内容，最多 20 次。")
        print("请在供应商处设置消费限额。账本仅按示例价格估算。")
        secret=getpass.getpass("服务端密钥（不回显，关闭窗口后失效的是游戏连接令牌）  ").strip()
        if not secret: return
        limits={"test-"+secrets.token_hex(6):{"token":session,"calls":20,"budget_micro_usd":50000}}
        settings.update(MT_MODE="cloud",MT_CHAT_URL=HOST,MT_MODEL=MODEL,MT_PROVIDER_KEY=secret,
                        MT_THINKING="disabled",MT_INPUT_USD="0.5",MT_OUTPUT_USD="2",MT_ACCOUNTS=json.dumps(limits))
    else:
        session="mountain-local"
    app=create_app(settings)
    tunnel=False
    try:
        if bridge:
            tunnel=subprocess.run([*bridge,"--no-rebind","tcp:8787","tcp:8787"],timeout=20).returncode==0
            if not tunnel: print("手机连接未建立，请检查 USB 授权或已有的端口映射。")
        print("游戏内打开暂停 → 伙伴连接 → 本机 / USB，输入下方游戏令牌并连接。")
        print("游戏令牌",session)
        print("保留此窗口，按 Ctrl+C 停止。")
        uvicorn.run(app,host="127.0.0.1",port=8787,access_log=False,log_level="warning")
    finally:
        if tunnel:
            subprocess.run([*bridge,"--remove","tcp:8787"],timeout=15)

if __name__=="__main__":
    main()
