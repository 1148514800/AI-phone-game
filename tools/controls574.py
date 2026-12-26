"""Bake the game's HUD glyphs into one RGBA atlas. Uses Pillow, no fonts/assets."""
from pathlib import Path
import math
from PIL import Image, ImageDraw, ImageColor
N=144
atlas=Image.new("RGBA",(N*8,N*4))
ivory="#FFF4D7"
gold="#FFCF7B"
jade="#95EECD"
def tile(index,kind,bg=None,scale=1.0,dim=False):
    image=Image.new("RGBA",(N*3,N*3))
    d=ImageDraw.Draw(image)
    if bg:
        d.ellipse((9,18,423,432),fill="#0b1e34a8")
        d.ellipse((12,9,420,417),fill="#0d2b34ed")
        d.ellipse((18,15,414,411),fill=gold if kind=="sword" else "#fed99b" if not dim else "#76ada9")
        c=ImageColor.getrgb("#17333d" if dim else bg)
        for r in range(189,0,-2):
            v=(1-r/189)*.22
            rgb=tuple(min(255,round(x*(.86+v))) for x in c)
            d.ellipse((216-r,213-r,216+r,213+r),fill=rgb+(248,))
        d.arc((35,32,397,394),202,331,fill="#ffffff58",width=4)
        d.arc((38,35,394,391),35,145,fill="#06162670",width=6)
    def point(p):
        return tuple(round(216+scale*3*v) for v in p)
    def line(points,c=ivory,width=4):
        d.line([point(p) for p in points],c,max(2,round(width*3*scale)),joint="curve")
    def poly(points,c=ivory):
        d.polygon([point(p) for p in points],fill=c)
    def disk(x,y,r,c):
        d.ellipse([point((x-r,y-r)),point((x+r,y+r))],fill=c)
    if kind=="sword":
        poly([(-10,4),(11,-18),(23,-22),(20,-10),(-4,11)])
        poly([(-6,7),(23,-22),(20,-10),(-4,11)],"#ffc782")
        line([(-9,10),(-20,21)],ivory,6)
        line([(-19,0),(1,20)],gold,5)
        disk(-9,10,3,"#703132")
        disk(-9,10,1.7,jade)
        line([(1,5),(16,-13)],"#9e4934",1.5)
    elif kind=="dash":
        for x in (-7,7):line([(x-10,-15),(x+5,-2),(x-10,11)],ivory if x>0 else jade,6)
    elif kind=="food":
        poly([(-17,11),(-16,1),(-6,-14),(4,-15),(17,4),(15,13),(-12,15)])
        poly([(-6,5),(6,4),(6,16),(-6,16)],"#163439")
        line([(0,-10),(4,-6)],gold,2)
    elif kind=="fire":
        poly([(-19,2),(-14,-14),(-10,-8),(-4,-29),(6,-20),(10,-10),(16,-17),(19,1),(13,11),(0,17),(-14,12)],"#ffb33c")
        poly([(-10,5),(0,-14),(9,5),(5,12),(0,14),(-6,12)],"#fffde4")
    elif kind=="bolt":
        poly([(2,-28),(16,-28),(4,-8),(17,-8),(-10,19),(-3,0),(-17,0)],"#fff5a2")
    elif kind=="gale":
        for i in range(3):
            y=(i-1)*10-5
            line([(-18+4*i,y+5),(3,y),(18-i*3,y-8)],jade,5)
    elif kind in ("spike","quake"):
        for i in (-1,0,1):
            x=i*15
            if kind=="spike":
                tip=(x,abs(i)*7-27)
                poly([(i*8-6,12),tip,(i*8+6,12),(i*8,16)],"#b5f0ff")
                line([tip,(i*8,12)],"white",2)
            else:
                h=abs(i)*12-24
                poly([(x-6,9),(x-5,h+5),(x+2,h),(x+6,h+6),(x+6,10)],"#ffd67f")
                line([(x-7,11),(x,15),(x+7,11)],ivory,3)
    elif kind=="water":
        poly([(0,-20),(-12,1),(12,1)])
        disk(0,5,13,ivory)
        line([(-8,5),(-6,10),(-1,13)],"#3582aa",3)
    elif kind=="ice":
        for j in range(6):
            a=j*math.pi/3
            def vec(u,v):return (u*math.cos(a)-v*math.sin(a),u*math.sin(a)+v*math.cos(a))
            line([(0,0),vec(20,0)],ivory,3)
            line([vec(16,5),vec(10,0),vec(16,-5)],ivory,3)
    elif kind=="pause":
        for x in (-6,6):line([(x,-13),(x,13)],ivory,7)
    elif kind=="book":
        line([(-14,-16),(13,-16),(13,16),(-14,16),(-14,-16)],ivory,3)
        line([(-6,-16),(-6,16)],ivory,3)
        line([(0,-6),(8,-6)],gold,3)
    elif kind=="map":
        line([(-18,-12),(-6,-17),(6,-12),(18,-17),(18,12),(6,17),(-6,12),(-18,17),(-18,-12)],ivory,3)
        for x in (-6,6):line([(x,-17 if x<0 else -12),(x,12 if x<0 else 17)],ivory,3)
    elif kind=="study":
        for i in (-1,1):
            line([(0,-6),(18*i,-12),(18*i,10),(0,16),(0,-6)],ivory,3)
        poly([(-5,-15),(0,-21),(5,-15),(0,-10)],gold)
    elif kind=="rumors":
        poly([(-18,-13),(18,-13),(18,9),(-1,9),(-11,17),(-11,9),(-18,9)],ivory)
        for x in (-9,0,9):disk(x,-2,2.4,"#17414e")
    elif kind=="sea":
        poly([(-3,-19),(-3,4),(-17,4)],ivory)
        poly([(1,-14),(16,4),(1,4)],jade)
        line([(-21,8),(-13,15),(12,15),(21,8)],ivory,4)
    elif kind=="trails":
        line([(-21,14),(-5,-12),(10,14),(20,14),(10,-4),(6,2)],ivory,4)
        disk(9,-13,5,gold)
    elif kind=="ledger":
        line([(-15,-15),(14,-15),(14,15),(-15,15),(-15,-15)],ivory,3)
        line([(-19,-4),(19,-4)],ivory,3)
        line([(0,-9),(0,2)],gold,5)
    atlas.paste(image.resize((N,N),Image.Resampling.LANCZOS),(index%8*N,index//8*N))
for index,(name,bg,k) in enumerate([
    ("sword","#b95635",1.38),("dash","#164055",1.45),("food","#19434b",1.55),("food","#24775b",1.55),
    ("fire","#b13b28",1.4),("bolt","#5145a4",1.48),("gale","#14796d",1.48),("spike","#2c7599",1.45),
    ("quake","#97582d",1.48),("water","#1f808b",1.4),("ice","#4677a0",1.4)]):
    tile(index,name,bg,k)
    tile(index+11,name,bg,k,True)
for i,name in enumerate(["map","book","pause","study","rumors","sea","trails","ledger"]):
    tile(24+i,name,scale=3)
atlas.save(Path(__file__).resolve().parents[1]/"game/tiles/Controls574.png", optimize=True)
