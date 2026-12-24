"""Structured planning over capabilities supplied by the authoritative world."""
import json
from pydantic import BaseModel, ConfigDict, Field, model_validator

class Program(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)
    goal: str = Field(min_length=2, max_length=64)
    steps: list[str] = Field(max_length=5)

    @model_validator(mode="after")
    def distinct(self):
        if len(set(self.steps)) != len(self.steps):
            raise ValueError("duplicate tool")
        return self


def messages(ctx):
    state = dict(ctx.status)
    tools = state.pop("tools")
    state.pop("利弊评分", None)
    data = {"人物": ctx.name, "性格": ctx.traits, "长期追求": ctx.goal, "现在": state,
            "记忆": ctx.memories, "可用工具": tools}
    return [{"role": "system", "content":
             "你在持续运行的冒险世界中扮演一个人。依据能力、关系、最近的失败和局势，自己决定当下值得追求的具体目标。"
             "工具没有优先次序。只使用工具表的英文代号。组合1至5个不同工具，按因果次序执行，先满足每一步的前提。"
             "走到工具所在地由引擎自动完成。只计划自己能做的事，不声称已经成功。可用空数组婉拒。"
             "严格返回一个JSON对象，仅有goal和steps两个字段。goal用一句中文说明目的，steps是英文代号字符串数组。不要解释。"},
            {"role": "user", "content": json.dumps(data, ensure_ascii=False, separators=(",", ":"))}]


def decode(content, tools, safe_line):
    # Reject duplicate JSON fields instead of letting the last one override a prior value.
    def unique(pairs):
        if len(dict(pairs)) != len(pairs):
            raise ValueError("duplicate field")
        return dict(pairs)
    p = Program.model_validate(json.loads(content, object_pairs_hook=unique))
    if not safe_line(p.goal) or "sk-" in p.goal.lower() or any(k not in tools for k in p.steps):
        raise ValueError("unavailable tool or text")
    if not p.steps:
        return {"action":"decline", "say":p.goal}
    return {"action":"compose", "say":p.goal, "steps":p.steps}
