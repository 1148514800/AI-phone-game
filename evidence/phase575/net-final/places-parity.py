"""Offline only. Compare the frozen Godot and Python chat encoders on named places."""
import os
import sys
from pathlib import Path

os.environ.update(MT_MODE="mock", MT_MOCK_DELAY_MS="0", PYTHONDONTWRITEBYTECODE="1")
root = Path(sys.argv[1]).resolve()
sys.path[:0] = [str(root), str(root / "tools")]
from gateway import app
from prompt_compare572 import run_godot, normalize, canonical

cases = []
for area, marks, title in [
        ("溪谷", ["鱼骨刻痕", "逆泉眼"], "逆游的银鱼"),
        ("鸣铃林", ["哑铃树", "悬钟桩"], "林中无声钟"),
        ("白帆渡", ["蓝沙脚印", "沉船肋骨"], "浮灯归巢")]:
    for count in range(3):
        focus = {"地名": area, "亲眼所见": marks[:count], "与旅人共研": title if count == 2 else "无记录",
                 "答复范围": "只按此处记录回忆。异地见闻分开说，不能合并。"}
        cases.append(dict(trigger="journey", kind="chat", protocol=2,
                          name="石遥", traits="采集者", goal="寻找安全道路",
                          message=f"你在{area}亲眼见过哪些线索？", allowed=["talk", "decline"],
                          options={"talk": "只回应"}, memories=[],
                          status={"同行现场": {"本次只问此地": focus, "个人线索": ["亲见"+m for m in marks[:count]]},
                                  "with_player": False, "life": 88, "food": 2}))
actual = run_godot(sys.argv[2], dict(prompts=cases, replies=[], contexts={}))
for row, messages in zip(cases, actual["messages"], strict=True):
    expected = normalize(app.messages(app.JourneyContext(**row)))
    direct = normalize(messages)
    if canonical(expected) != canonical(direct):
        raise SystemExit("FAIL mismatch")
    target = row["status"]["同行现场"]["本次只问此地"]
    if direct[1]["content"]["status"]["同行现场"]["本次只问此地"] != target:
        raise SystemExit("FAIL supplement omitted or changed")
    print("PASS", target["地名"], len(target["亲眼所见"]), target["与旅人共研"])
print("SCOPED_CHAT cases=9 direct/gateway mismatches=0 provider_calls=0")
