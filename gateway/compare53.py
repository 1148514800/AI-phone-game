"""Offline controlled inference. No network and no game writes."""
import argparse
import json
import os
from pathlib import Path
import time
from .app import JourneyContext, messages, parse_choice


def trials(input_path, model_path):
    if model_path:
        os.environ["HF_HUB_OFFLINE"] = "1"
        from mlx_lm import load, stream_generate
        model, tokenizer = load(str(model_path.resolve()))
        list(stream_generate(model, tokenizer, prompt="你好", max_tokens=2))
    for case in json.loads(input_path.read_text()):
        n = case["case"]
        ctx = JourneyContext.model_validate(case["input"])
        program = ctx.status.get("agent53") is True
        tools = ctx.status["tools"] if program else ctx.options
        keys = sorted(tools)
        # Latin rotation, no scores or reference plan passed to the provider.
        for i in range(len(keys) if model_path else 1):
            order = keys[i:] + keys[:i]
            if program:
                ctx.status["tools"] = {k: tools[k] for k in order}
            else:
                ctx.options = {k: tools[k] for k in order}
                ctx.allowed = order + ["decline"]
            row = {"case": n, "id":case["id"], "order":order, "trial":i}
            if model_path:
                prompt = tokenizer.apply_chat_template(messages(ctx), tokenize=True, add_generation_prompt=True)
                start = time.perf_counter()
                out = list(stream_generate(model, tokenizer, prompt=prompt, max_tokens=240))
                text = "".join(x.text for x in out).strip()
                row.update(ms=round((time.perf_counter()-start)*1000, 2), raw=text,
                           prompt=out[-1].prompt_tokens, completion=out[-1].generation_tokens)
                try:
                    answer = parse_choice({"choices":[{"finish_reason":out[-1].finish_reason,
                                            "message":{"content":text}}]},ctx.allowed,ctx)
                    if program:
                        row.update(structured=True, goal=answer["say"], steps=answer.get("steps",[]))
                    else:
                        row.update(structured=True, **answer)
                except (KeyError, ValueError, TypeError) as err:
                    row.update(structured=False, error=type(err).__name__, steps=[])
            else:
                row.update(case["offline"], ms=case["local_us"]/1000)
            yield row


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("output", type=Path)
    p.add_argument("--model", type=Path)
    p.add_argument("--inputs", type=Path, default=Path("evidence/phase53/inputs.json"))
    args = p.parse_args()
    rows = []
    for row in trials(args.inputs, args.model):
        rows.append(row)
        args.output.write_text(json.dumps(rows, indent=2, ensure_ascii=False)+"\n")
        print(row["case"], row["trial"], row["ms"], row.get("raw", row.get("steps",row.get("action"))), flush=True)
