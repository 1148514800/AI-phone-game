"""Only GET /v1/status. Accept a player token from a private terminal, never argv."""
import getpass
import re
import secrets
import ssl
import sys

import httpx

from .app import CAST


def probe(url, token, *, verify=True, mode="cloud"):
    if (not re.fullmatch(r"https://[a-zA-Z0-9][a-zA-Z0-9.-]*(?::[0-9]{1,5})?(?:/[a-zA-Z0-9_.~-]+)*/?", url)
            or not re.fullmatch(r"[!-~]{1,256}", token) or token.lower().startswith("sk-")):
        raise ValueError("Invalid HTTPS endpoint or game token")
    nonce = secrets.token_hex(12)
    headers = {"Authorization": "Bearer " + token, "X-Mountain-Nonce": nonce}
    with httpx.Client(trust_env=False, verify=verify, timeout=5, follow_redirects=False) as client:
        result = client.get(url.rstrip("/") + "/v1/status", headers=headers)
        result.raise_for_status()
        data = result.json()
    if not (isinstance(data, dict) and data.get("nonce") == nonce and data.get("protocol") == 2
            and data.get("mode") == mode and data.get("model")
            and set(data.get("journey", [])) >= set(CAST)
            and set(data.get("journey_kinds", [])) >= {"plan", "field", "chat"}
            and set(data.get("actions", [])) >= {"assist", "follow", "retreat", "cover", "hold",
                                                  "scout", "gather", "rescue", "decline"}):
        raise ValueError("Unexpected status response")
    if mode == "cloud" and (
            any(data.get(k) is not True for k in ("agent53", "goals54", "social55"))
            or not isinstance(data.get("quota"), dict)
            or any(type(data["quota"].get(k)) is not int or data["quota"][k] < 0
                   for k in ("calls", "micro_usd"))):
        raise ValueError("Missing Phase 5.5 capabilities")
    return data.get("quota", {})


if __name__ == "__main__":
    if len(sys.argv) != 2 or not sys.stdin.isatty():
        raise SystemExit("Use a private terminal: python -m gateway.probe_https https://host:8443")
    try:
        quota = probe(sys.argv[1], getpass.getpass("Game token (hidden): ").strip())
    except httpx.HTTPStatusError as exc:
        raise SystemExit(f"Gateway status check failed: HTTP {exc.response.status_code}") from None
    except (ValueError, TypeError, httpx.HTTPError, httpx.InvalidURL, ssl.SSLError):
        raise SystemExit("Check HTTPS, certificate, token and gateway protocol.") from None
    print(f"OK HTTPS Phase 5.5, {len(CAST)} travellers, {quota['calls']} calls left. No model request sent.")
