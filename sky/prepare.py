"""Stage a standalone Godot project using the actual dependencies from game/."""
from pathlib import Path
import shutil, re
here=Path(__file__).resolve().parent
root=here.parent
out=root/"tmp"/"harbor52"
out.mkdir(exist_ok=True,parents=True)
shutil.copytree(here,out,dirs_exist_ok=True,ignore=shutil.ignore_patterns(".godot","*.sh","*.py"))
seen=set()
def import_rule(rel):
    if rel in seen: return
    seen.add(rel)
    src=root/"game"/rel
    dest=out/rel
    dest.parent.mkdir(exist_ok=True,parents=True)
    assert not (here/rel).exists(),rel
    shutil.copyfile(src,dest)
    if src.suffix==".gd":
        for name in re.findall(r'(?:preload|load)\("res://([^"]+)"\)',src.read_text()):
            import_rule(name)
import_rule("expedition.gd")
import_rule("travel.gd")
import_rule("ai.gd")
import_rule("link_session.gd")
shutil.copyfile(root/"game/tests/bridge51.gd",out/"tests/bridge51.gd")
shutil.copyfile(root/"evidence/phase52/harbor51.sav",out/"harbor51.sav")
print(out,len(seen),"dependencies copied")
