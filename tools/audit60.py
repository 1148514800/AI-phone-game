"""Reconcile three historical seeds, freight, ore, pan loads and stock at every shift."""
import sys,json
from pathlib import Path
import economy512 as audit
root=Path(sys.argv[1]).resolve()
audit.WORLDS=root
table={}
for world in 'ABC':
    report=audit.evaluate('512',world,[],observer=Path(__file__).with_name('world60.gd'))
    segments=audit.read(root/world/'summary.json')['segments']
    rows=[i['salt60'] for i in segments]
    prev=0
    for row in rows:
        assert prev+row['loads']==row['delivered']+row['cargo']
        prev=row['cargo']
    report['salt60']={k:sum(x[k] for x in rows) for k in rows[0] if k!='cargo'}
    report['salt60']['cargo']=prev
    table[world]=report
    print(world,report['salt60'],report['final_stock'],report['cases'])
audit.write(root/'rc.json',table)
