#!/bin/bash
# Godot 4.5.1. Run from repo root on a desktop with a display.
set -eu
engine="$1"
out="$2"
mkdir "$out"
out=$(cd "$out" && pwd)
mkdir "$out/prev"
git archive 7c3664b game | tar -xf - -C "$out/prev"
# Instrument the old revision without enabling pre-warming or worker validation.
python3 - "$out/prev/game" <<'PY'
import sys
from pathlib import Path
dst=Path(sys.argv[1])
for name in ("vault.gd","main.gd"):
    s=Path("game",name).read_text()
    if name=="main.gd":
        s=s.replace("\tatlas.warm(g)\n","")
    else:
        s=s.replace(",parallel_social=false","").replace(",parallel_social) ",") ")
        s=s.replace("validate_people(data,normalize,parallel_social)","validate_people(data,normalize)")
        s=s.replace("not parallel_social and not ","not ")
        s="\n".join(l for l in s.split("\n") if "decoded.social=" not in l)
        s=s.replace("_checked(state,false,true)","_checked(state)").replace(' and decoded.get("social",false)','')
        assert "parallel_social" not in s
    (dst/name).write_text(s)
PY
"$engine" --headless --path "$out/prev/game" --import > "$out/import.log" 2>&1
for tag in 58-plain 59-plain 59-record 58-record; do
  dir="$out/$tag"
  mkdir -p "$dir/save"
  cp evidence/phase575/session/snapshot/000000002804.sav "$dir/save/"
  project=game
  if [[ "$tag" = 58-* ]]; then project="$out/prev/game"; fi
  "$engine" --path "$project" --script "$PWD/tools/bench59.gd" -- "$dir" "${tag#*-}" > "$dir/log" 2>&1
  grep '^END ' "$dir/log"
done
