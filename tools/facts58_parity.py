"""Headless-only codec comparison using facts58_size.gd output, no API calls."""
import json
import os
from pathlib import Path
import sys

os.environ.update(MT_MODE="mock", MT_MOCK_DELAY_MS="0", PYTHONDONTWRITEBYTECODE="1")
root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root))
from gateway import app
from prompt_compare572 import run_godot, normalize, canonical


def field(state, choices):
    return dict(name="夏芒", traits="勘察学徒", goal="保护山泉", trigger="journey",
                kind="field", protocol=2, status=state, memories=["实地查过水闸"],
                options=choices, allowed=[*choices, "decline"])


def main(engine, source):
    cases = json.loads(Path(source).read_text(encoding="utf-8"))
    assert len(cases) == 8
    for choices in [
        dict(solo_ward="施法", solo_trace="亲自勘察", seek_peer_wu="邀乌澈同行", ask_traveler="邀旅人同行"),
        dict(assist_field="自己备粮", share_field="与领队分粮"),
        dict(take_reading="按印记行动", hold_ward="用自己的法术"),
    ]:
        cases.append(field({"异象调查": {"地点": "白帆渡", "条件": "到场再说收获"},
                            "规则": "尊重同行者的选择", "food": 2}, choices))
    cases.append(field({"horizon": {"长期志向": "研究水道"}}, {"career_research": "研究", "career_venture": "探索"}))
    result = run_godot(engine, dict(prompts=cases, replies=[], contexts={}))
    for index, (case, raw) in enumerate(zip(cases, result["messages"], strict=True)):
        query = app.Query(world_id="fixture", save_epoch="fixture", request_id="fixture",
                          actor_id=next(k for k, name in app.CAST.items() if name == case["name"]),
                          plan_id="fixture", version=1, ttl=12, context=case)
        gateway = normalize(app.messages(query.context))
        client = normalize(raw)
        assert canonical(gateway) == canonical(client), f"mismatch {index}"
        body = client[1]["content"]
        if case["kind"] == "chat":
            lens = case["status"]["同行现场"].get("核对依据")
            if lens:
                assert body["核对依据"] == lens and "memories" not in body
            else:
                assert "status" in body and "memories" in body
        elif "异象调查" in case["status"]:
            assert body["status"]["异象调查"] == case["status"]["异象调查"]
        else:
            assert "下一阶段" in client[0]["content"] and "长期方向" in client[0]["content"]
        assert body["allowed"] == case["allowed"] and body["options"] == case["options"]
        print("PASS", index + 1, case["kind"], "choices", len(case["allowed"]))
    print("FACTS58_PARITY cases=12 direct_gateway_mismatches=0 provider_calls=0")


if __name__ == "__main__":
    main(*sys.argv[1:])
