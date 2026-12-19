"""Standalone TLS listener. Keep certificate material and the ledger outside the checkout."""
import os
from pathlib import Path
import ssl

import uvicorn

if __package__:
    from .app import create_app
else:
    from app import create_app


def configuration(env):
    host = env.get("MT_BIND", "127.0.0.1")
    port = int(env.get("MT_PORT", "8443"))
    if not 0 < port < 65536:
        raise ValueError("MT_PORT must be in 1..65535")
    if host not in ("127.0.0.1", "::1") and env.get("MT_MODE") != "cloud":
        raise ValueError("Mock must stay on loopback")
    cert = Path(env["MT_TLS_CERT_FILE"]).resolve(strict=True)
    key = Path(env["MT_TLS_KEY_FILE"]).resolve(strict=True)
    if not cert.is_file() or not key.is_file() or cert == key:
        raise ValueError("Expected separate certificate chain and private key files")
    return uvicorn.Config(create_app(env), host=host, port=port, workers=1,
                          ssl_certfile=str(cert), ssl_keyfile=str(key),
                          ssl_version=ssl.PROTOCOL_TLS_SERVER,
                          access_log=False, proxy_headers=False, server_header=False,
                          limit_concurrency=32, timeout_keep_alive=5)


if __name__ == "__main__":
    uvicorn.Server(configuration(os.environ)).run()
