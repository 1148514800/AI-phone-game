"""A model proposes an intent. Progress and proof stay inside the game."""
import json
from typing import Literal
from pydantic import BaseModel, ConfigDict, Field

METRICS = {"practice","cash","relief","sale","field","tide","pact","rest","cargo","survey","trip","skill","food","health"}
OPEN = {"active", "review", "paused", "waiting"}
SHORE_HINT = ("按志向和眼下困难选一个metric，steps优先取路线示例中对应的一条，勿拼接、嵌套。"
              "start/revise建议amount=1且不超caps。续行不可达可改目标或暂停。"
              "只信亲历和对应回执。sale售盐，cash扣费后净增盐贝，勿写灯铢、铜钱或公会交差。")


class Goal(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)
    goal: str = Field(min_length=2, max_length=64)
    metric: str
    amount: int = Field(ge=1, le=3)
    decision: Literal["start","continue","revise","pause","abandon"]
    reason: str = Field(min_length=2, max_length=64)
    steps: list[str] = Field(max_length=5)


def validate(state):
    metrics, stage = state.get("metrics"), state.get("stage")
    if "caps" in state and (not isinstance(state["caps"], dict) or
            any(k not in METRICS or type(v) is not int or not 1 <= v <= 3 for k, v in state["caps"].items())):
        raise ValueError("invalid metric bounds")
    if (state.get("agent53") is not True or not isinstance(metrics, dict) or not metrics
            or not set(metrics) <= METRICS or not isinstance(stage, dict)
            or not isinstance(stage.get("state"), str)
            or stage["state"] not in OPEN | {"","won","abandoned"}
            or stage["state"] in OPEN and (not isinstance(stage.get("metric"), str)
                or stage["metric"] not in metrics or stage.get("amount") not in (1,2,3))):
        raise ValueError("invalid objective context")


def messages(ctx):
    state = dict(ctx.status)
    state.pop("利弊评分", None)
    data = {"人物":ctx.name, "性格":ctx.traits, "人生追求":ctx.goal,
            "记忆":ctx.memories, "现况":state}
    # Looking at a price board is information gathering, not a life goal.
    if "caps" in state:
        state["规划要求"] = ("上一回执只证明对应指标。售盐不等于公会交差。目标不要写多个承诺或超出数量。"
                         "岛上的cash只看盐贝。采盐售盐的货款是盐贝，不能写成灯铢或铜钱。""优先推进人生志向，写明如何推进或解决什么当下难题。只把亲历视作事实。"
                         "start或revise的metric须在metrics及caps中，amount不得超过caps对应数字。"
                         "续行保留原数量，若已经不可达可改换指标或暂缓。")
    if state.get("shore"):
        state["metrics"] = dict(state["metrics"])
        if state["stage"].get("metric") != "survey":
            state["metrics"].pop("survey",None)
        effects = {"practice":["practice"], "pact":["consult"], "cash":["labor","sell"], "sale":["sell"],
                   "relief":["feed"], "field":["north","south","copy"], "rest":["rest","feed"], "tide":["study"],
                   "cargo":["salt"]}
        if "路线示例" in state and "caps" in state:
            state["规划要求"] = SHORE_HINT
        else:
            state["能直接促成各项成果的工具"] = {
                k:[tool for tool in available if tool in state["tools"]]
                for k,available in effects.items() if k in state["metrics"]}
        # A previous route can mention actions which have since become illegal.
        if state["stage"]["state"] in OPEN:
            state["本次不可再用的旧工具"] = [k for k in state["stage"].get("previous","").split(",")
                                          if k and k not in state["tools"]]
    state["本轮允许的decision"] = ["continue","revise","pause","abandon"] if state["stage"]["state"] in OPEN else ["start"]
    schema = {key: val["type"] for key, val in Goal.model_json_schema()["properties"].items()}
    schema["decision"] = "string (单选 " + " / ".join(state["本轮允许的decision"]) + ")"
    schema["steps"] = "array of distinct strings from tools"
    return [{"role":"system","content":
             "在持续运转的世界里扮演此人。看重性格、个人经历和当前难题，传闻需核对。自己提出一个具体可验证的阶段目标。起点看现在，不得把历史和传闻当作持有的货物。"
             "只设一个能落地的目标，描述严格对应指标，别许诺没有工具完成的事。调查只是手段。先在心里核算每步库存和钱。只返回JSON对象。严格使用6个字段名，不要嵌套字段。goal 是中文目的。metric 从metrics取一个英文键。amount 为整数1至3表示相对起点增加多少（单次事件用1）。"
             "decision 为英文决策。reason 是简短中文权衡或反思。steps 是英文工具名数组。不得添加字段，amount 是数字，metric 必须使用英文键。两段中文各2至40字，不声称成功。"
             "stage.state为空或won或abandoned必须start。否则优先continue保留原metric和amount，结合失败原因与已有成果改换做法，不照抄失败路线。"
             "改变指标选revise。暂缓pause或放弃abandon须保留原指标和数量，仅这两项steps为空。"
             "旧路线只作反思，当前不可用的工具严禁调用。按因果顺序用tools中1至5种不同能力，满足每步资源前提。切勿只看顺序。目标以实际成果验收。"
             "若在岛上，出售须有盐，船社可能扣款，体力不足先恢复，休息有钱会花一贝。共勘邀请须放最后且不保证获同意。字段名及类型 "+json.dumps(schema)},
            {"role":"user", "content":json.dumps(data,ensure_ascii=False,separators=(",",":"))}]


def unique(pairs):
    if len(dict(pairs)) != len(pairs):
        raise ValueError("duplicate field")
    return dict(pairs)


def decode(content,state,safe):
    p = Goal.model_validate(json.loads(content,object_pairs_hook=unique))
    stage = state["stage"]
    if (any(not safe(t) or "sk-" in t.lower() for t in (p.goal,p.reason))
            or (state.get("shore") and "caps" in state and p.metric in ("cash","sale")
                and any(unit in p.goal for unit in ("灯铢","铜钱")))
            or ("caps" in state and p.decision in ("start", "revise") and p.amount > state["caps"].get(p.metric,0))
            or p.metric not in state["metrics"] or len(p.steps)!=len(set(p.steps))
            or any(k not in state["tools"] for k in p.steps)
            or (stage["state"] in OPEN) == (p.decision == "start")
            or (p.decision in ("pause","abandon")) != (not p.steps)
            or p.decision in ("continue","pause","abandon") and
               (p.metric!=stage["metric"] or p.amount!=stage["amount"])
            or p.decision=="revise" and p.metric==stage["metric"]
            or p.decision=="continue" and stage["state"]=="review" and not stage.get("advanced",False) and
               ",".join(p.steps)==stage.get("previous")):
        raise ValueError("invalid objective")
    return {"action":"compose","say":p.goal,"contract":p.model_dump(exclude={"goal","steps"}),"steps":p.steps}
