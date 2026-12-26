"""Single-host accounting. The database never holds game state or dialogue."""
import sqlite3
from contextlib import closing
from dataclasses import dataclass
from pathlib import Path

from fastapi import HTTPException
from pydantic import BaseModel, ConfigDict, Field, SecretStr


class Account(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)
    token: SecretStr
    calls: int = Field(ge=1, le=1000000)
    budget_micro_usd: int = Field(ge=0, le=1000000000)
    profile: str | None = Field(default=None, pattern=r"^[a-z0-9_-]{1,32}$")


@dataclass(frozen=True)
class Usage:
    prompt: int
    cached: int
    completion: int
    reasoning: int

    @classmethod
    def parse(cls, data):
        cached = (data.get("prompt_tokens_details") or {}).get("cached_tokens", 0)
        reasoning = (data.get("completion_tokens_details") or {}).get("reasoning_tokens", 0)
        p, c = data["prompt_tokens"], data["completion_tokens"]
        h = data.get("prompt_cache_hit_tokens", cached)
        if (any(type(n) is not int or not 0 <= n <= 10000000 for n in (p, c, h, reasoning))
                or not p or h > p or reasoning > c or data.get("total_tokens", p + c) != p + c):
            raise ValueError("unusable usage")
        return cls(p, h, c, reasoning)


@dataclass(frozen=True)
class Rates:
    # Integer nano USD per token. Reasoning is a subset of completion tokens.
    prompt: int
    cached: int
    completion: int

    def charge(self, u: Usage) -> int:
        return ((u.prompt - u.cached) * self.prompt + u.cached * self.cached
                + u.completion * self.completion)


class Ledger:
    def __init__(self, path: Path):
        self.path = path
        with closing(sqlite3.connect(path)) as db, db:
            db.execute("""CREATE TABLE IF NOT EXISTS calls (
                account TEXT, request_id TEXT, model TEXT, created_utc TEXT DEFAULT CURRENT_TIMESTAMP,
                reserve_nusd INTEGER, charge_nusd INTEGER, status TEXT DEFAULT 'reserved',
                prompt INTEGER, cached INTEGER, completion INTEGER, reasoning INTEGER, elapsed_ms INTEGER,
                PRIMARY KEY(account, request_id)
            )""")

    @staticmethod
    def totals(db, name):
        return db.execute("""
            SELECT count(*), coalesce(sum(coalesce(charge_nusd,reserve_nusd)),0)
            FROM calls WHERE account=?""", (name,)).fetchone()

    def snapshot(self, name, limits):
        # Count inserts and finalizations in the same SQLite read snapshot.
        # Two concurrent calls can settle with identical remaining call counts.
        with closing(sqlite3.connect(self.path, timeout=0.5)) as db:
            calls, spent, settled = db.execute("""
                SELECT count(*), coalesce(sum(coalesce(charge_nusd,reserve_nusd)),0),
                       count(CASE WHEN status!='reserved' THEN 1 END)
                FROM calls WHERE account=?""", (name,)).fetchone()
        return ({"calls": max(0, limits.calls - calls),
                 "micro_usd": max(0, limits.budget_micro_usd - (spent + 999) // 1000)},
                calls + settled)

    def remaining(self, name, limits):
        return self.snapshot(name, limits)[0]

    def reserve(self, name: str, limits: Account, rid: str, model: str, amount: int):
        # Prevent two requests passing the same remaining-balance check.
        with closing(sqlite3.connect(self.path)) as db, db:
            db.execute("BEGIN IMMEDIATE")
            if db.execute("SELECT 1 FROM calls WHERE account=? AND request_id=?", (name, rid)).fetchone():
                raise HTTPException(409, "duplicate request")
            calls, spent = self.totals(db, name)
            if calls >= limits.calls or spent + amount > limits.budget_micro_usd * 1000:
                raise HTTPException(429, "account quota exhausted")
            db.execute("INSERT INTO calls(account,request_id,model,reserve_nusd) VALUES(?,?,?,?)",
                       (name, rid, model, amount))

    def finish(self, name, rid, status, elapsed_ms, usage: Usage | None, rates: Rates):
        # Null charge retains the whole reservation, including on restart.
        with closing(sqlite3.connect(self.path)) as db, db:
            db.execute("""
                UPDATE calls SET status=?,elapsed_ms=?,charge_nusd=?,prompt=?,cached=?,
                                 completion=?,reasoning=?
                WHERE account=? AND request_id=? AND status='reserved'""",
                       (status, elapsed_ms, rates.charge(usage) if usage else None,
                        usage and usage.prompt, usage and usage.cached, usage and usage.completion,
                        usage and usage.reasoning, name, rid))
