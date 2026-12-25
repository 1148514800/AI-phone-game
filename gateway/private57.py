"""Private Wi-Fi or emulator HTTPS endpoint. Never binds all interfaces."""
import argparse
import ipaddress
import json
import os
from pathlib import Path
import secrets
import tempfile

import uvicorn

from .app import create_app
from .serve_https import service_environment
from .usb56 import credentials

NETWORKS = tuple(ipaddress.ip_network(s) for s in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"))


def endpoint(host):
    if host == "127.0.0.1":
        return "10.0.2.2"   # Android Emulator NAT, no ADB reverse
    if not any(ipaddress.IPv4Address(host) in net for net in NETWORKS):
        raise ValueError("Specify one RFC1918 interface address")
    return host


def server(env, host, folder, pair, account):
    address = endpoint(host)
    if env.get("MT_MODE") != "cloud":
        raise ValueError("An authorized cloud service configuration is required")
    cfg = dict(env)
    accounts = json.loads(cfg["MT_ACCOUNTS"])
    # No reusable upstream or operator credential goes into the pairing string.
    token = secrets.token_hex(24)
    cfg["MT_ACCOUNTS"] = json.dumps({account: dict(accounts[account], token=token)})
    app = create_app(cfg)
    public = credentials(folder)
    conf = uvicorn.Config(app, host=host, port=18157, log_level="warning", access_log=False,
                          ssl_certfile=str(folder/"server.pem"), ssl_keyfile=str(folder/"server.key"))
    with open(pair, "x", opener=lambda path, flags: os.open(path, flags, 0o600)) as output:
        output.write(f"https://{address}:18157 {token} {public}")
    return uvicorn.Server(conf)


if __name__ == "__main__":
    os.umask(0o077)
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--pair", type=Path, required=True)
    parser.add_argument("--account", required=True)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        listener = server(service_environment(os.environ), args.host, Path(folder), args.pair, args.account)
        try:
            listener.run()
        except KeyboardInterrupt:
            pass
        finally:
            args.pair.unlink(missing_ok=True)
