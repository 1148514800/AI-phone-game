"""Join the RC571 desktop requests with a dedicated two-account QA ledger."""
from pathlib import Path
import argparse
import csv
import re

from report57 import trace, charges, dump

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--logs", type=Path, default=Path("tmp/571"))
    parser.add_argument("--out", type=Path, default=Path("evidence/phase571"))
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    desktop, ids = trace(args.logs / "desktop", args.out)
    evidence = (args.out / "retest.txt").read_text()
    fixtures = set(re.findall(r"^live ([0-9a-f]+) ", evidence, re.M))
    bills = charges(args.logs / "ledger.sqlite3", args.out, ids, {})
    report = args.out / "calls.csv"
    with report.open() as f:
        rows = list(csv.DictReader(f))
    assert fixtures == {r["request_id"] for r in rows if r["group"] == "other"}
    assert not bills["missing_ids"]
    with report.open("w", newline="") as f:
        writer = csv.DictWriter(f, list(rows[0]), lineterminator="\n")
        writer.writeheader()
        for group, label in [("return", "desktop"), ("other", "position_fixture")]:
            bills[label] = bills.pop(group)
            for row in rows:
                if row["group"] == group:
                    row["group"] = label
        writer.writerows(rows)
    dump(args.out / "results.json", dict(desktop=desktop, gateway=bills))
