"""Package offline probe data only. Never copy a user folder or a provider ledger."""
import argparse
import csv
import gzip
import json
import re
from pathlib import Path
from summarize591 import report


def safe_copy(src, dst):
    raw=src.read_bytes()
    if re.search(rb'(?i)(sk-[a-z0-9]{10}|authorization:|/Users/|bearer )',raw):
        raise ValueError(src)
    dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.suffix==".gz":
        raw=gzip.compress(raw,compresslevel=6,mtime=0)
    dst.write_bytes(raw)


def archive(src,root):
    for path in sorted(src.iterdir()):
        if not (path/'profile.csv').is_file() or not (path/'summary.json').is_file(): continue
        info=json.loads((path/'summary.json').read_text())
        assert not info["live"] and info["verified"] and not info["error"]
        folder=root/path.name
        for name in ['summary.json','host.csv','slow.jsonl','profile.csv','events.jsonl','frames.csv']:
            safe_copy(path/name,folder/(name+(".gz" if name=='profile.csv' else "")))
        if (path/'sample.txt').exists():
            # Include only the main thread portion, without system inventory.
            sample=(path/'sample.txt').read_text()
            body=sample[sample.index("Call graph:"):]
            body=re.split(r"\n    \d+ Thread_",body,maxsplit=2)
            if len(body)>1:
                (folder/'cpu.txt').write_text(("Main thread\n"+body[1]).strip()+"\n")
        if path.name in ['long','record','trip60']:
            logs=(path/'run.log').read_text().splitlines()
            assert not any('SCRIPT ERROR' in t or t.startswith('ERROR:') for t in logs)
            inputs=[t for t in logs if t.startswith('input ')]
            (folder/'inputs.txt.gz').write_bytes(gzip.compress(('\n'.join(inputs)+'\n').encode(),mtime=0))
    safe_copy(src/'long-wall.log', root/'long-wall.log')


def compare(root):
    results={}
    for path in sorted(root.iterdir()):
        if not (path/'summary.json').exists(): continue
        results[path.name]=report(path)
    (root/'metrics.json').write_text(json.dumps(results,indent=2,ensure_ascii=False)+'\n')


if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument("run_root",type=Path)
    p.add_argument("out_root",type=Path)
    args=p.parse_args()
    archive(args.run_root,args.out_root)
    compare(args.out_root)
