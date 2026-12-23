"""Original trade goods and crop stages. Units are 1/32 metre, front is +Z."""
from fittings import (Model, ROOT, IRON, BRASS, np, json, OAK, DARK, LIGHT,
                      CUT, RED, GOLD, CREAM, BLUE, STEEL, STONE, PLANK, planks, stave, rail)

# Append only. The last six are food. Keep visual growth stages out of inventory.
NAMES = (
    "Forge Bellows", "Grindstone", "Spinning Wheel", "Floor Loom", "Millstones", "Waterwheel",
    "Handcart", "Hay Bale", "Grain Sack", "Flour", "Wheat Sheaf", "Wheat Seeds",
    "Flax Bundle", "Wool Fleece", "Yarn Spool", "Linen Bolt", "Cauldron", "Bread Oven",
    "Butter Churn", "Stone Mortar", "Rolling Pin", "Chopping Board", "Sickle", "Hay Fork",
    "Carrot", "Cheese Wheel", "Apple Pie", "Butter", "Vegetable Stew", "Honey Jar",
)
LEAF, STEM, MINT = "518549", "38653c", "95b747"
GRAIN, STRAW, HUSK = "e6a33c", "f6ca62", "aa6926"
FLOUR, LINEN, SACK = "fff3ce", "dbba87", "b18a56"
ORANGE, COPPER, INK = "ee7723", "b4512d", "26222b"


def ring(p, x, y, z, radius, thick, depth, color, steps=16):
    # Tangents around the Z axle. A small overlap hides joints on the outer rim.
    length = 2*(radius+thick/2)*np.tan(np.pi/steps)
    for t in np.arange(steps)*2*np.pi/steps:
        p(color,(x+radius*np.cos(t),y+radius*np.sin(t),z),(thick,length,depth),angle=t)


def wheel(p,x,y,z,r,wood,spokes=8):
    for t in np.arange(spokes//2)*2*np.pi/spokes:
        p(LIGHT,(x,y,z),(r*.10,r*2,r*.13),angle=t)
    ring(p,x,y,z,r,r*.17,r*.23,wood)
    p(DARK,(x,y,z),(r*.44,r*.44,r*.41),r*.08)
    p(BRASS,(x,y,z),(r*.19,r*.19,r*.47),r*.05)


def machinery(p,k):
    if k == 0:
        for s in [-1,1]:
            p(DARK,(14,8+s*5,0),(15,2,3),.5,angle=s*.12)
            p(LIGHT,(0,8+s*4,0),(25,1.6,16),5,angle=s*.10)
        for i in range(5):
            p(RED if i%2 else "622c25",(0,5+i*1.5,0),(22,1.8,15+(i%2)*2),5)
        p(IRON,(-13,8,0),(7,6,7),1.7)
        p(BRASS,(-20,8,0),(10,3,4),1)
        stave(p,3,13.3,0,6,1,BRASS)
        stave(p,3,14,0,4,.6,INK)
    elif k == 1:
        for z in (-6,6):
            for s in (-1,1):
                rail(p,DARK,(s*10,.7),(0,20),z,3,3)
            p(LIGHT,(0,7,z),(18,2,2))
        for i in range(2,12,2):
            ring(p,0,19,0,i,2.12,8,STONE[1],20)
        ring(p,0,19,0,11.3,.85,8.3,STONE[0],20)
        p(IRON,(0,19,0),(4,4,19))
        p(IRON,(0,15,10),(2,10,2))
        p(CUT,(0,11,13),(2.3,2.3,6),.6)
    elif k == 2:
        for x in (-14,10):
            p(DARK,(x,4,0),(3,8,6))
        p(OAK,(-2,8,0),(36,3,8))
        p(DARK,(4,19,-2),(3,22,2))
        wheel(p,4,23,1,12,OAK,12)
        p(OAK,(-16,15,0),(2,16,2))
        p(LIGHT,(-15,21,0),(9,1.6,1.6))
        p(CREAM,(-15,21,0),(5,4,4),1)
        for h in (17,25):
            rail(p,LINEN,(-15,21),(3,h),3,.35,.3)
        p(OAK,(-4,2,4),(20,1,4),angle=.1)
    elif k == 3:
        for s in (-1,1):
            p(DARK,(s*18,24,0),(4,48,4),.4)
            p(OAK,(s*18,2,1),(5,4,22))
        for y in (11,28,45):
            p(LIGHT,(0,y,0),(44,3,4),.55)
        for x in range(-15,16,2):
            p(CREAM,(x,36,1),(1,16,.8))
        p(BLUE,(0,16,2.5),(31,21,1.25))
        for y in (8,11,20,23):
            p(GOLD,(0,y,3.2),(31,.8,.5))
        for x in (-10,0,10):
            p(CREAM,(x,15.5,3.3),(4,4,.55),angle=.785)
        for x in range(-14,15,2):
            p(LINEN,(x,5,2.6),(1,3,.6))
        p(RED,(5,30,3),(12,1.5,2))
    elif k == 4:
        for y in (4,12.7):
            stave(p,0,y,0,32,8,STONE[0 if y==4 else 1])
        stave(p,0,8.35,0,31,.7,INK)
        stave(p,0,16.8,0,8,.5,IRON)
        p(DARK,(0,21,0),(3,8,3))
        p(LIGHT,(8,24,0),(22,3,3))
        p(OAK,(17,28,0),(2,7,2),.4)
        for x in (-9,9):
            p(STONE[2],(x,12.8,15.2),(2,5,1))
    else:
        # Four metre overshot wheel. Keep the mesh origin at the axle.
        for z in (-12,12):
            wheel(p,0,0,z,54,DARK,12)
            ring(p,0,0,z,50,2.6,14,IRON,24)
        for t in np.arange(24)*np.pi/12:
            p(OAK if round(t*12/np.pi)%2 else LIGHT,
              (56*np.cos(t),56*np.sin(t),0),(14,2.5,35),angle=t)
        p(DARK,(0,0,0),(11,11,48),2)
        p(IRON,(0,0,0),(8,8,53),2)


def straw(p,x,y,z,h,tilt=0,green=False):
    stalk = LEAF if green else HUSK
    tip = MINT if green else STRAW
    rail(p,stalk,(x,y),(x+tilt,y+h),z,.68,.65)
    for i in range(5):
        s = (-1)**i
        p(tip if i%2 else GRAIN if not green else LEAF,
          (x+tilt+s*.72,y+h-4+i*1.2,z),(1.35,2.4,1.5),.27,.6,-s*.51)


def yard(p,k):
    if k == 6:
        planks(p,40,25,16,5)
        for s in (-1,1):
            wheel(p,0,12,s*15,11.5,DARK)
            for y in (20,26):
                p(OAK,(0,y,s*12),(39,5,2))
                p(LIGHT,(s*19,y,0),(2,5,24))
            for x in (-16,16):
                p(DARK,(x,22,s*13),(2,17,2))
            p(DARK,(30,15,s*8),(37,2,2),angle=.08)
        p(IRON,(0,12,0),(4,4,37))
        p(DARK,(-16,8,0),(3,16,4))
    elif k == 7:
        for i in range(9):
            p((STRAW,GRAIN,"c58d31")[i%3],(0,1.5+3*i,0),(31-i%2,3,26+i%3),1.3)
        for s in (-1,1):
            p(DARK,(s*9,13.5,0),(1.8,27.3,28.4),.25)
        for i in range(12):
            p(HUSK,(0,27.1,i*2-11),(25+i%6,.4,.6))
    elif k in (8,9):
        tone = SACK if k==8 else LINEN
        p(tone,(0,6,0),(17,12,16),4,1.18)
        p(tone,(0,16,0),(20,8,19),5,.62)
        stave(p,0,20,0,13,2,DARK)
        p(tone,(0,23,0),(12,4,12),3,1.34)
        stave(p,0,25,0,13,1,GRAIN if k==8 else FLOUR)
        if k==8:
            for i in range(11):
                stave(p,4*np.sin(i*3),25.7,4*np.cos(i*3),1.8,1.4,STRAW)
        p(BLUE if k==9 else RED,(0,10,9.5),(8,8,1),angle=np.pi/4)
        straw(p,0,6,10.3,7)
    elif k == 10:
        for i in range(-3,4):
            straw(p,i,1,(i*3)%5,24+i%3,i*1.6)
        stave(p,0,10,2,12,3,RED)
    elif k == 11:
        for i in range(13):
            t = i*2.4
            r = np.sqrt(i)*1.9
            p((STRAW,HUSK,GRAIN)[i%3],(r*np.cos(t),1+(12-i)*.17,r*np.sin(t)),
              (2.1,3.8,2),.58,.61,t)
    elif k == 12:
        for i in range(-4,5):
            rail(p,LEAF,(i*.6,0),(i*1.7,21+i%4),i%3,1,1)
            p("6788bf",(i*1.7,21+i%4,i%3),(3,3,2),.55,angle=i)
            p(CREAM,(i*1.7,21+i%4,i%3+1.1),(1,1,.4))
        stave(p,0,9,1,10,2,LINEN)
    elif k == 13:
        for i in range(9):
            stave(p,4*(i%3-1),4+(i%2),4*(i//3-1),8,7,(CREAM,FLOUR,LINEN)[i%3])
        stave(p,0,9,0,10,5,FLOUR)
    elif k == 14:
        stave(p,0,9,0,5,18,DARK)
        for y in (1,17):
            stave(p,0,y,0,14,2,LIGHT)
        for y in range(3,17,2):
            stave(p,0,y,0,11+y%3,2,RED if y%4==1 else "ac4342")
    else:
        for i in range(3):
            p((LINEN,FLOUR,CREAM)[i],(0,2+4*i,0),(24,4,14),1)
        for x in (-7,7):
            p(BLUE,(x,6,0),(2,12.5,14.4))


def kitchen(p,k):
    if k == 16:
        for x in (-7,7):
            for z in (-6,6):
                p(IRON,(x,3,z),(2,6,2))
        p(IRON,(0,9,0),(18,12,18),5,1.3)
        stave(p,0,15,0,25,2,STEEL)
        stave(p,0,16.1,0,21,.5,INK)
        for i in range(10):
            t = (i+.5)*np.pi/10
            p(IRON,(12*np.cos(t),15+12*np.sin(t),0),(1.2,4.1,1.4),angle=t)
    elif k == 17:
        for i in range(3):
            p(STONE[i],(0,3+i*6,0),(32,6,32),1)
        for i in range(4):
            stave(p,0,21+i*5,0,32-i*i,5,COPPER if i%2 else "b35832")
        stave(p,0,41,0,11,7,STONE[2])
        stave(p,0,45,0,14,2,IRON)
        stave(p,0,46.1,0,9,.5,INK)
        p(INK,(0,23,16),(16,10,1.1))
        for i in range(9):
            t=(i+.5)*np.pi/9
            p(STONE[i%3],(9*np.cos(t),24+6*np.sin(t),16),(4,3.6,4),angle=t)
        p(DARK,(0,18,17),(24,2,7))
        for x in (-4,4):
            p(GRAIN,(x,21,17),(6,4,7),1.8,.74)
    elif k == 18:
        p(LIGHT,(0,12,0),(18,24,18),5,.8)
        for y in (3,17,22):
            stave(p,0,y,0,19-y*.15,1.8,IRON)
        stave(p,0,24,0,16,2,OAK)
        stave(p,0,32,0,2,16,DARK)
        p(CUT,(0,40,0),(8,2,2))
    elif k == 19:
        p(STONE[0],(0,5,0),(10,10,10),2.8,1.5)
        stave(p,0,10,0,16,2,STONE[1])
        stave(p,0,11,0,12,.5,INK)
        rail(p,STONE[2],(0,11),(8,22),0,3.4,3.4)
    elif k == 20:
        p(DARK,(0,3,0),(26,2,2),.6)
        p(CUT,(0,3,0),(16,6,6),1.2)
        for x in (-9,9):
            p(OAK,(x,3,0),(2,3,3),.5)
    elif k == 21:
        p(CUT,(0,1,0),(22,2,14),1.3)
        p(OAK,(13,1,0),(7,2,4),.7)
        p(STEEL,(-2,2.5,0),(9,1,3),.4)
        p(DARK,(-8,2.5,0),(5,1.5,1.8))
        for x in (4,6,8):
            stave(p,x,2.5,x-6,4,1,ORANGE)
    elif k == 22:
        p(OAK,(0,7,0),(3,14,3),.6)
        p(BRASS,(0,13,0),(3.4,3,3.4),.45)
        for i in range(10):
            t = -1.08 + i*.34
            p(STEEL,(8*np.cos(t)-4,22+8*np.sin(t),0),(3.5-i*.29,3.45,1.2),angle=t)
    else:
        p(LIGHT,(0,21,0),(2.2,42,2.2),.6)
        p(IRON,(0,41,0),(3,7,3))
        p(IRON,(0,44,0),(15,2,2))
        for x in [-7,0,7]:
            p(STEEL,(x,51,0),(2,14,2),.3,.35)


def food(p,k):
    if k == 24:
        p(ORANGE,(0,6,0),(1.4,12,1.4),.3,4.3)
        for s in [-1,0,1]:
            rail(p,LEAF,(0,11),(s*4,18-abs(s)),0,1.8,2)
        for i in range(3):
            p(COPPER,(0,5+i*2.6,1.84+i*.47),(1.9,.52,.27))
    elif k == 25:
        stave(p,0,4,0,20,8,GRAIN)
        stave(p,0,4,0,20.5,5,STRAW)
        for x,y,r in [(-4,1,3),(3,4,2.2),(3,-4,4)]:
            stave(p,x,8.1,y,r,.28,HUSK)
    elif k == 26:
        p(HUSK,(0,2,0),(16,4,16),4,1.25)
        stave(p,0,4,0,18,1,RED)
        for i in range(-2,3):
            p(STRAW,(0,4.6,i*3),(18-abs(i)*2,1,1.5))
            p(GRAIN,(i*3,4.85,0),(1.5,1,18-abs(i)*2))
    elif k == 27:
        p(LIGHT,(0,1,0),(16,2,10),1.5)
        p("f5d570",(0,4,0),(12,5,7),1,.93)
        p(CREAM,(4,3,0),(2.4,2.6,8),.45)
    elif k == 28:
        p(OAK,(0,3,0),(11,6,11),3,1.63)
        stave(p,0,6,0,19,1,LIGHT)
        stave(p,0,6.5,0,16,.4,COPPER)
        for i in range(10):
            p([ORANGE,LEAF,CREAM][i%3],(5*np.cos(i*2.4),7,5*np.sin(i*2.4)),(2,1.2,2))
        rail(p,CUT,(3,7),(10,13),1,1,1)
    else:
        stave(p,0,6,0,13,12,"ab5719")
        stave(p,0,12,0,14,3,LINEN)
        stave(p,0,12,0,14.5,1,DARK)
        p(CREAM,(0,6,6.5),(7,6,.5))
        p(GRAIN,(0,6,7),(4,4,.6),angle=.785)


def crop(kind,stage):
    m = Model()
    p = m.piece
    h = (4,10,17,24)[stage]
    for i,(x,z) in enumerate([(-8,-7),(6,-8),(-1,1),(-7,8),(8,7)]):
        height = h*(.84+.08*(i%3))
        for s in (-1,1):
            for j in range(1+int(stage>0)):
                leaf = LEAF if (j+i)%2 else MINT
                if kind=="wheat" and stage==3:
                    leaf = STRAW if j else HUSK
                reach = (2+stage+j)*(.63 if kind == "flax" else 1)
                rail(p,leaf,(x,0),(x+s*reach,height*(.6-.19*j)),z+j,1.2,1.6)
        if kind=="carrot":
            if stage >= 2:
                stave(p,x,.7,z,stage*1.55,stage*.8,ORANGE)
            rail(p,STEM,(x,0),(x,2+stage*3),z,1.3,1.3)
            for tier in range(stage+1):
                for s in (-1,1):
                    p(MINT,(x+s*1.5,2+tier*3,z+.5),(3.1,1.1,1.3),angle=s*.45)
        elif kind=="wheat" and stage>=2:
            straw(p,x,0,z,height,(-1)**i*1.8,stage==2)
        else:
            rail(p,STEM,(x,0),(x,height),z,.8,1)
            if kind=="flax" and stage==2:
                stave(p,x,height,z,2,3,"6497b4")
            if kind=="flax" and stage==3:
                for s in (-1,1):
                    p("6b8de7",(x+s,height,z),(2,2,2),.5)
                    p("87a7f5",(x,height+s,z),(2,2,2),.5)
                p(CREAM,(x,height,z+1),(.9,.9,.45))
    m.export(f"crop_{kind}_{stage}")


def build():
    for key,name in enumerate(NAMES):
        m = Model()
        fn = machinery if key<6 else yard if key<16 else kitchen if key<24 else food
        fn(m.piece,key)
        stem = name.lower().replace(" ","_")
        path = ROOT / "items" / (stem+".json")
        row = dict(id=532+key,name=name,category="trade" if key<24 else "food",
                   icon="res://assets/icons/"+stem+".png",stack=64,props={"display_mesh":True})
        if path.exists():
            existing = json.loads(path.read_text(encoding="utf-8-sig"))
            if any(existing.get(field)!=row[field] for field in ("id","name","category","icon")):
                raise ValueError(f"Registry conflict at {stem}")
        else:
            path.write_bytes((json.dumps(row,indent=2)+"\n").encode())
        m.export(stem)
    for kind in ("wheat","flax","carrot"):
        for stage in range(4):
            crop(kind,stage)


if __name__ == "__main__":
    build()
