"""Offline parity test for the Python gateway and Godot direct prompt codec.

From the repository root, use Python 3.11+ with gateway/requirements.txt installed.
    python -B tools/prompt_compare572.py --write-report
Use --godot PATH to select a Godot 4.5.1 executable. The default is the repository
Windows kit or godot4/godot on PATH. Omit --write-report for a read-only check.
"""
import argparse
import hashlib
import itertools
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from copy import deepcopy


ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / "tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe"
REPORT = ROOT / "evidence/phase572/prompt-comparison.txt"


def prompts():
    cases = {}
    for phase in (53, 54):
        source = ROOT / f"evidence/phase{phase}/inputs.json"
        for row in json.loads(source.read_text(encoding="utf-8")):
            cases[f"{phase}/{row['case']}/{row['id']}"] = row["input"]

    def journey(label, kind, state, options):
        cases[label] = dict(
            kind=kind, protocol=2, trigger="journey", name="岫", goal="研究织谱", traits="独立",
            allowed=[*options, "decline"], options=options, status=state,
            memories=["旅人答应一同查访海岸", "上次练习"], message="你准备去哪儿？" if kind == "chat" else "",
        )

    journey("shore", "chat", {"shore": True, "与旅人结伴": True, "同行目的地": "林中", "任务": "商",
            "同行现场": {}, "与旅人最近的经历": ["旅人答应一同查访海岸", "上次练习"]},
            {"talk": "交谈", "ration": "行粮"})
    journey("personal", "chat", {"growth": {"money": 0}, "company": "同行", "inventory": {},
            "checked_sites": [], "food": 0, "stock_personal": 0, "last_trade": "上次交易", "同行现场": {},
            "career": "123", "shipment": "123", "traveller": {"task": "abc"}}, {"talk": "交谈"})
    journey("destination", "chat", {"destination": "水井"}, {"talk": "交谈"})
    journey("career", "field", {"horizon": {"money": 0}}, {"career_trade": "商"})
    journey("negotiation", "field", {"negotiation": {"money": 0}}, {"counter": "分配"})
    journey("shore-offer", "field", {"shore": True, "关系": {"yan": 1}, "同伴提议": "yan", "利弊评分": 3},
            {"reserve": "考虑"})
    journey("invite", "plan", {"journey": "水井"}, {"well": "去水井", "invite_well": "先当面邀旅人，再去水井；被拒仍可独行"})
    cases["companion"] = dict(message="现在如何", allowed=["hold", "decline"], protocol=2, trigger="chat")
    return cases


def reply_cases(shore, sites):
    chat = deepcopy(shore)
    chat["status"]["同行现场"] = {"刚说过": ["我去渡口。"], "个人线索": ["亲见蓝沙脚印", "与旅人共研浮灯归巢"]}
    plan = dict(chat, kind="field", message="", options={"compose": "自主规划"}, allowed=["compose", "decline"],
                status={"agent53": True, "shore": True, "tools": {"salt": "采盐", "sell": "售盐"}})
    goal = dict(plan, status=dict(plan["status"], agent54=True, stage={"state": ""},
                                  metrics={"cash": "收入", "survey": "观察"}, caps={"cash": 1}))
    rows = {}

    def add(label, kind, proposal):
        # Keep JSON text on the wire so e.g. 1.0 vs 1 reaches both decoders unchanged.
        message = {"content": json.dumps(proposal, ensure_ascii=False)}
        rows[label] = [kind, {"choices": [{"finish_reason": "stop", "message": message}]}]

    program = dict(goal="攒一盐贝", steps=["salt", "sell"])
    bases = {"chat": dict(action="talk", say="卖点盐"), "plan": program,
             "goal": dict(program, decision="start", metric="cash", reason="留钱过夜", amount=1)}
    mutations = [
        0, 1, 2, 1.0, None, True, False, [], {}, ["salt"], ["salt", "salt"], ["sell"],
        ["sell", None], [1], ["mint"], "", "start", "continue", "abandon", "abc", "卖盐", "铜钱",
        "已　经拿到干粮。", "已\u00a0经拿到干粮。", "获得了２份干粮", "你已经拿到干粮了吗？",
        "你好\n你好", "然后" * 34, "出发" * 41,
    ]
    for kind, base in bases.items():
        add(kind, kind, base)
        for key in base:
            for i, value in enumerate(mutations):
                add(f"{kind}/{key}/{i}", kind, {**base, key: value})
    for a, b, link in itertools.product(sites, sites, ["指向", "并不通往", "。它通向", "带你去"]):
        add(f"trail/{a}/{b}/{link}", "chat", dict(action="talk", say=a+link+b))
    for i, line in enumerate(["我，去渡口！", "我从未亲眼见过蓝沙脚印。", "浮灯归巢，我们没研究过。",
                              "蓝沙脚印，我去看过。", "那是《蓝沙脚印》吗？"]):
        add(f"scene/{i}", "chat", dict(action="talk", say=line))
    return {"chat": chat, "plan": plan, "goal": goal}, rows


def run_godot(engine, fixtures):
    with tempfile.TemporaryDirectory(prefix="prompt572-") as folder:
        src, dst = Path(folder) / "in.json", Path(folder) / "out.json"
        src.write_text(json.dumps(fixtures, ensure_ascii=False), encoding="utf-8")
        cmd = [engine, "--headless", "--path", ROOT / "game", "--log-file", Path(folder) / "godot.log",
               "--script", Path(__file__).with_suffix(".gd").resolve(), "--quit-after", "120",
               "--", src.as_posix(), dst.as_posix()]
        result = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120,
                                encoding="utf-8", errors="replace")
        # Godot may exit successfully after a runtime script error.
        if result.returncode or "ERROR:" in result.stdout or not dst.is_file():
            raise SystemExit(f"Godot failed (exit {result.returncode})\n{result.stdout}")
        return json.loads(dst.read_text(encoding="utf-8"))


def normalize(messages):
    system, user = messages
    text, marker, schema = system["content"].partition("字段名及类型 ")
    if marker:
        system = dict(system, content=[text + marker, json.loads(schema)])
    return [system, dict(user, content=json.loads(user["content"]))]


def canonical(value):
    # Godot parses JSON numbers as floats. Keep booleans distinct from 0/1.
    def number(s):
        n = float(s)
        return int(n) if n.is_integer() else n

    normalized = json.loads(json.dumps(value, allow_nan=False), parse_float=number)
    return json.dumps(normalized, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", help="Path to Godot 4.5.1")
    parser.add_argument("--write-report", action="store_true", help="Record the result under evidence/phase572")
    args = parser.parse_args()
    engine = args.godot or (ENGINE if ENGINE.is_file() else shutil.which("godot4") or shutil.which("godot"))
    if not engine:
        parser.error("Pass --godot PATH or install the repository Godot kit.")

    # app.py creates an ASGI app at import. Force mock configuration, never
    # enter its lifespan, and call only the pure prompt and decoder functions.
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(ROOT))
    os.environ.update(MT_MODE="mock", MT_MOCK_DELAY_MS="0")
    from gateway import app

    examples = prompts()
    contexts, replies = reply_cases(examples["shore"], app.EVIDENCE)
    if (len(examples), len(replies)) != (24, 1198):
        raise SystemExit("Unexpected fixture counts. Check the source snapshots and clue catalogue.")
    actual = run_godot(engine, {"prompts": list(examples.values()), "contexts": contexts,
                                "replies": list(replies.values())})
    fingerprints = hashlib.sha256()
    errors = []

    def compare(label, expected, got):
        reference = canonical(expected)
        if reference != canonical(got):
            errors.append(label)
        fingerprints.update((label + "\n" + reference + "\n").encode())

    for (label, raw), pair in zip(examples.items(), actual["messages"], strict=True):
        cls = app.JourneyContext if raw["trigger"] == "journey" else app.Context
        compare(label, normalize(app.messages(cls(**raw))), normalize(pair))

    parsed = {k: app.JourneyContext(**v) for k, v in contexts.items()}
    counts = Counter()
    for (label, (kind, reply)), answer in zip(replies.items(), actual["proposals"], strict=True):
        ctx = parsed[kind]
        try:
            expected = app.parse_choice(reply, ctx.allowed, ctx)
        except app.ModelError as exc:
            expected = {"code": str(exc)}
        except ValueError:
            expected = {"code": "model_format"}
        counts[expected.get("code", "accepted")] += 1
        compare(label, expected, answer)
    if errors:
        raise SystemExit(f"FAIL {len(errors)} mismatches. First cases: {errors[:10]}")

    report = "\n".join([
        "Phase 5.7.2 | Offline prompt and response comparison",
        "Run from the repository root with gateway/requirements.txt installed.",
        "python -B tools/prompt_compare572.py --write-report",
        "Use --godot PATH to override Godot discovery.",
        f"Python {sys.version.split()[0]} | Godot {actual['godot']}",
        "Reference gateway/app.py messages and parse_choice | Candidate game/direct_prompt.gd build and parse",
        "Compared message roles and prose verbatim, decoded embedded JSON, sorted object keys, and normalized equal numbers.",
        "PASS 24 prompt pairs | phase53/54 snapshots 16 | additional contexts 8",
        "PASS 1198 replies | proposals and field mutations 293 | clue pairs 900 | scene facts 5",
        "Reference outcomes | " + " | ".join(f"{key} {counts[key]}" for key in sorted(counts)),
        "Mismatches 0 | Network calls 0",
        f"SHA-256 of matching normalized results with case labels {fingerprints.hexdigest()}",
    ]) + "\n"
    print(report, end="")
    if args.write_report:
        REPORT.parent.mkdir(parents=True, exist_ok=True)
        REPORT.write_text(report, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
