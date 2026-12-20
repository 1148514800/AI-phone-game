"""Standalone TLS listener. Keep certificate material and the ledger outside the checkout."""
import json
import os
from pathlib import Path
import ssl

import uvicorn

if __package__:
    from .app import create_app
else:
    from app import create_app


def service_environment(env):
    """Optional read-only systemd credential. Never load it into os.environ."""
    if "MT_CLOUD_FILE" not in env:
        return env
    settings = json.loads(Path(env["MT_CLOUD_FILE"]).read_text(encoding="utf-8"))
    required = {"MT_CHAT_URL", "MT_MODEL", "MT_PROVIDER_KEY", "MT_INPUT_USD",
                "MT_OUTPUT_USD", "MT_ACCOUNTS"}
    fields = required | {"MT_CACHED_USD", "MT_PROFILES", "MT_THINKING",
                         "MT_OUTPUT_FIELD", "MT_JSON_OBJECT", "MT_REASONING_EFFORT"}
    if not isinstance(settings, dict) or not required <= settings.keys() <= fields:
        raise ValueError("Invalid cloud credential fields")
    for field, value in settings.items():
        if field in ("MT_ACCOUNTS", "MT_PROFILES") and isinstance(value, dict):
            settings[field] = json.dumps(value)
        elif not isinstance(value, str) or not value.strip():
            raise ValueError("Missing cloud configuration")
    return {**env, **settings, "MT_MODE": "cloud"}


def configuration(env):
    env = service_environment(env)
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
    try:
        settings = configuration(os.environ)
    except (KeyError, ValueError, OSError, ArithmeticError):
        raise SystemExit("Invalid gateway configuration. Check credentials, rates and TLS files.") from None
    uvicorn.Server(settings).run()
