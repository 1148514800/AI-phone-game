"""Recompute the Phase 5.10 offline comparison from public evidence."""
from collections import Counter
from pathlib import Path
import report59 as previous

previous.base = Path(__file__).resolve().parents[1] / "evidence/phase510"
out = {}
for world in "ABC":
    folder = previous.base / "worlds" / world
    rows = previous.read(folder / "samples.jsonl")
    results = previous.world(world)
    results['seed'] = rows[-1]['seed']
    results['final_habit'] = {who: row['habit510'] for who,row in rows[-1]['people'].items()}
    results['samples_by_habit'] = Counter(p['habit510'] or 'unset' for row in rows for p in row['people'].values())
    results['per_person'] = {who: Counter(row['people'][who]['habit510'] or 'unset' for row in rows)
                             for who in results['final_habit']}
    out[world] = results
    end = results['hours'][8]
    print(world, results['cases'],results['audits'],results['relapses'],results['repairs'],
          end['mastered'],end['expert'],end['wealth'],end['shells'],end['ore'],end['bytes'],
          results['final_habit'],results['samples_by_habit'])
previous.write(previous.base / 'worlds/metrics.json',out)
