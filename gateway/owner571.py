"""Provision one private game account. Never print or accept secrets on argv."""
import argparse
import getpass
import json
import os
from pathlib import Path
import secrets
import stat
import sys

import httpx

from .probe_https import probe
from .ledger import Account
from .app import Config

NAME = "traveller571"


def write_private(path, value):
    if path.resolve().is_relative_to(Path(__file__).resolve().parents[1]):
        raise ValueError("Use a directory outside the source tree")
    if path.parent.stat().st_mode & 0o077:
        raise ValueError("Use a private parent directory")
    with open(path, "x", opener=lambda name, flags: os.open(name, flags, 0o600)) as f:
        f.write(value)


def create(path):
    data = {NAME: dict(token=secrets.token_hex(24), calls=40, budget_micro_usd=25000)}
    write_private(path, json.dumps(data))


def read(path):
    st = path.lstat()
    if not stat.S_ISREG(st.st_mode) or st.st_mode & 0o077 or st.st_uid != os.geteuid():
        raise ValueError("Bad account file")
    accounts = json.loads(path.read_text())
    if list(accounts) != [NAME]:
        raise ValueError("Expected the single game account")
    account = Account.model_validate(accounts[NAME])
    token = account.token.get_secret_value()
    if (len(token) != 48 or any(c not in "0123456789abcdef" for c in token)
            or account.calls != 40 or account.budget_micro_usd != 25000 or account.profile):
        raise ValueError("Unexpected account")
    return accounts


def configure(path, target):
    accounts = read(path)
    if not sys.stdin.isatty():
        raise ValueError("Private terminal required")
    settings = dict(MT_CHAT_URL="https://api.deepseek.com/chat/completions", MT_MODEL="deepseek-flash",
                    MT_INPUT_USD="0.30", MT_CACHED_USD="0.006", MT_OUTPUT_USD="1.20",
                    MT_PROVIDER_KEY=getpass.getpass("Provider credential (server only): ").strip(),
                    MT_ACCOUNTS=accounts)
    if not settings["MT_PROVIDER_KEY"]:
        raise ValueError("Missing provider credential")
    # Validate before publishing the configuration, without making a network call.
    Config({**settings, "MT_MODE": "cloud", "MT_ACCOUNTS": json.dumps(accounts)})
    write_private(target, json.dumps(settings))


def pair(path, target, url):
    token = read(path)[NAME]["token"]
    quota = probe(url, token)
    if quota["calls"] <= 0 or quota["micro_usd"] <= 0:
        raise ValueError("No budget")
    write_private(target, url.rstrip("/") + " " + token)


if __name__ == "__main__":
    os.umask(0o077)
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["create", "configure", "pair"])
    parser.add_argument("account", type=Path)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--url")
    args = parser.parse_args()
    try:
        if args.action == "create":
            create(args.account)
        elif args.action == "configure" and args.out:
            configure(args.account, args.out)
        elif args.action == "pair" and args.out and args.url:
            pair(args.account, args.out, args.url)
        else:
            parser.error("Supply --out for configure and --out and --url for pair")
    except (OSError, ValueError, TypeError, httpx.HTTPError, httpx.InvalidURL):
        raise SystemExit("Failed. Verify private files, credentials, permissions, endpoint and quota.") from None
    print("Done. Keep the resulting file private.")
