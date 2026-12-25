"""Short-lived HTTPS endpoint on the development host, reachable via adb reverse.
Use only with a local, authenticated game gateway. No provider secret here.
"""
import argparse
import asyncio
import base64
import getpass
import os
from pathlib import Path
import secrets
import ssl
import subprocess
import tempfile
import time

import httpx
import uvicorn
from fastapi import FastAPI, Request, Response

PORT = 18156


def credentials(folder):
    # Isolated CA for this session only. Godot checks the server chain and DNS name.
    def openssl(*args):
        subprocess.run(["openssl", *args], cwd=folder, check=True, stdout=subprocess.DEVNULL)
    for name in ("root", "server"):
        openssl("ecparam", "-genkey", "-name", "prime256v1", "-noout", "-out", name+".key")
    (folder/"ca.cnf").write_text("""[req]
distinguished_name=dn
[dn]
[ca]
basicConstraints=critical,CA:TRUE,pathlen:0
keyUsage=critical,keyCertSign,cRLSign
subjectKeyIdentifier=hash
""")
    openssl("req", "-x509", "-new", "-key", "root.key", "-out", "ca.pem", "-subj",
            "/CN=Traveler USB "+secrets.token_hex(8), "-days", "1", "-sha256",
            "-config", "ca.cnf", "-extensions", "ca")
    openssl("req", "-new", "-key", "server.key", "-out", "server.csr", "-subj", "/CN=localhost")
    (folder/"server.ext").write_text("""basicConstraints=critical,CA:FALSE
subjectAltName=DNS:localhost,IP:127.0.0.1
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
""")
    openssl("x509", "-req", "-in", "server.csr", "-CA", "ca.pem", "-CAkey", "root.key",
            "-CAcreateserial", "-out", "server.pem", "-days", "1", "-sha256", "-extfile", "server.ext")
    (folder/"root.key").unlink()
    der = ssl.PEM_cert_to_DER_cert((folder/"ca.pem").read_text())
    return base64.urlsafe_b64encode(der).decode().rstrip("=")


def bridge(upstream, game_token, session, limit, expires):
    app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
    left = limit

    @app.get("/v1/status")
    @app.post("/v1/plan")
    async def relay(request: Request):
        nonlocal left
        path = request.url.path
        if (time.monotonic() >= expires or
                not secrets.compare_digest(request.headers.get("authorization", "").encode(),
                                           ("Bearer "+session).encode())):
            return Response(status_code=401)
        body = bytearray()
        async for block in request.stream():
            if len(body)+len(block)>65536:
                return Response(status_code=413)
            body.extend(block)
        if path == "/v1/plan":
            if left < 1:
                return Response(status_code=429)
            left -= 1
        headers = {"authorization": "Bearer "+game_token,
                   "x-mountain-nonce": request.headers.get("x-mountain-nonce",""),
                   "content-type": "application/json"}
        try:
            async with httpx.AsyncClient(trust_env=False, timeout=15.0) as client:
                r = await client.request(request.method, f"http://127.0.0.1:{upstream}"+path,
                                         headers=headers, content=bytes(body))
        except httpx.HTTPError:
            return Response(status_code=503)
        print(path, r.status_code, "session calls left", left, flush=True)
        return Response(r.content, status_code=r.status_code, media_type="application/json")

    return app


async def serve(args, folder, game_token):
    public_ca = credentials(folder)
    session = secrets.token_hex(18)
    app = bridge(args.port, game_token, session, args.calls, time.monotonic()+args.seconds)
    config = uvicorn.Config(app, host="127.0.0.1", port=PORT, access_log=False, log_level="warning",
                            ssl_certfile=str(folder/"server.pem"), ssl_keyfile=str(folder/"server.key"))
    server = uvicorn.Server(config)
    task = asyncio.create_task(server.serve())
    try:
        while not server.started and not task.done():
            await asyncio.sleep(.05)
        if not server.started:
            raise RuntimeError("No HTTPS listener")
        with args.pair.open("x") as out:
            out.write(f"https://127.0.0.1:{PORT} {session} {public_ca}")
        try:
            print("USB HTTPS session ready. Pairing file is private.", flush=True)
            await asyncio.wait([task], timeout=args.seconds)
        finally:
            args.pair.unlink(missing_ok=True)
    finally:
        server.should_exit = True
        await task


if __name__ == "__main__":
    os.umask(0o077)
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=18155)
    parser.add_argument("--calls", type=int, default=3)
    parser.add_argument("--seconds", type=int, default=600)
    parser.add_argument("--pair", type=Path, required=True)
    parser.add_argument("--token-file", type=Path)
    args = parser.parse_args()
    if args.calls not in range(1, 101) or not 10 <= args.seconds <= 3600 or args.port==PORT:
        parser.error("Invalid budget or port")
    token = args.token_file.read_text().strip() if args.token_file else getpass.getpass("Local game token: ")
    if not token or token.lower().startswith("sk-"):
        parser.error("Use a game token")
    with tempfile.TemporaryDirectory() as folder:
        try:
            asyncio.run(serve(args, Path(folder), token))
        except KeyboardInterrupt:
            pass
