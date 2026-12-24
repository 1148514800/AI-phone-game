"""Opt-in paid comparison, using an already budgeted loopback game account."""
import argparse
import copy
import json
import os
from pathlib import Path
import secrets
import time

import httpx


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--paid", action="store_true", required=True)
    p.add_argument("suite", choices=["inputs", "offers", "final"])
    p.add_argument("output", type=Path)
    args = p.parse_args()
    path = Path({"inputs":"evidence/phase54/inputs.json", "offers":"evidence/phase53/offers.json",
                 "final":"evidence/phase54/final-inputs.json"}[args.suite])
    cases = json.loads(path.read_text())
    if args.suite=="final":
        cases = [row for row in cases if row["case"] in (3,4,5,7)]
    results = []
    token = os.environ["MT_TEST_TOKEN"]
    with httpx.Client(base_url="http://127.0.0.1:18154", trust_env=False, timeout=15,
                      headers={"Authorization":"Bearer "+token}) as client:
        for order in ("forward","reverse"):
            for case in cases:
                ctx = copy.deepcopy(case["input"])
                if order=="reverse":
                    ctx["allowed"].reverse()
                    for mapping,key in [(ctx,"options"),(ctx["status"],"tools"),(ctx["status"],"metrics")]:
                        if key in mapping:
                            mapping[key]=dict(reversed(list(mapping[key].items())))
                q = dict(actor_id=case["id"], version=1, ttl=11, world_id="contrast54",
                         save_epoch="epoch", plan_id="test",request_id=secrets.token_hex(12), context=ctx)
                row = {"case":case["case"],"actor":case["id"],"order":order,"request_id":q["request_id"],
                       "structured":False, "say":"", "action":""}
                r = client.post("/v1/plan", json=q)
                row["http"] = r.status_code
                if r.status_code==200:
                    answer = r.json()
                    assert answer["source"]=="cloud" and answer["receipt"]["model"]=="deepseek-flash"
                    assert answer["request_id"]==q["request_id"] and token not in r.text
                    row.update(answer,goal=answer["say"],structured=True)
                else:
                    row["failure_code"]=r.json().get("detail","invalid")
                print(order, case["case"], row["http"],row["action"],row.get("steps"),row["say"],flush=True)
                results.append(row)
                args.output.write_text(json.dumps(results,ensure_ascii=False,indent=2)+"\n")
                if r.status_code in (401,403,429): return
                time.sleep(.45)


if __name__=="__main__":
    main()
