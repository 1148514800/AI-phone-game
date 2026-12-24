"""Loopback validation server. Real inference via local MLX, no outbound HTTP.
Run with python -m gateway.local51 /path/to/Qwen2.5-1.5B-Instruct-4bit.
Uses the gateway's cloud *protocol* with synthetic usage rates for receipt tests.
"""
import json
import os
import sys
import tempfile
import time
import httpx
import uvicorn
from mlx_lm import load, stream_generate
from .app import create_app


class MLXProvider(httpx.AsyncBaseTransport):
    def __init__(self, path):
        self.model, self.tok = load(path)
        list(stream_generate(self.model, self.tok, prompt="你好", max_tokens=2))

    async def handle_async_request(self, request):
        body = json.loads(request.content)
        messages = body["messages"]
        ctx = json.loads(messages[-1]["content"])
        prompt = self.tok.apply_chat_template(messages, tokenize=True, add_generation_prompt=True)
        started = time.monotonic()
        out = list(stream_generate(self.model, self.tok, prompt=prompt, max_tokens=body["max_tokens"]))
        message = "".join(r.text for r in out).strip()
        usage = {"prompt_tokens":out[-1].prompt_tokens, "completion_tokens":out[-1].generation_tokens}
        print("MLX", ctx.get("人物", ctx.get("name", "companion")), list(ctx.get("可用工具", ctx.get("options", {}))), message, usage,
              "seconds",round(time.monotonic()-started,3),flush=True)
        return httpx.Response(200, json={"usage":usage,"choices":[{
            "finish_reason": out[-1].finish_reason, "message":{"content":message}}]})


def serve(path, label):
    os.environ["HF_HUB_OFFLINE"]="1"
    with tempfile.TemporaryDirectory() as d:
        env = dict(MT_DB=d+"/test.db",MT_MODE="cloud",MT_CHAT_URL="https://in-process.invalid/v1/chat/completions",
                   MT_PROVIDER_KEY="unused-mlx-local-only",MT_MODEL=label,
                   MT_INPUT_USD="0.001",MT_OUTPUT_USD="0.001",MT_ACCOUNTS=json.dumps({"loop":{
                       "token":os.environ["MT_TEST_TOKEN"],"calls":64,"budget_micro_usd":100000}}))
        uvicorn.run(create_app(env,transport=MLXProvider(path)),host="127.0.0.1",port=18151)


if __name__ == "__main__":
    serve(sys.argv[1], "MLX-Qwen2.5-1.5B-4bit")
