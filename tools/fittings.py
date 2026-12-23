"""Original VoxelCraft fittings. Run with the same Python environment as frontier_models."""
from frontier_models import Model, ROOT, IRON, BRASS, np, json

# Save IDs are append-only. Front is +Z. 32 units = 1 metre.
NAMES = (
    "Oak Stairs", "Stone Stairs", "Oak Slab", "Stone Slab", "Oak Fence", "Garden Gate",
    "Oak Ladder", "Trapdoor", "Wool Bed", "Highback Chair", "Trestle Table", "Oak Bench",
    "Bookshelf", "Oak Barrel", "Shipping Crate", "Wall Shelf", "Brass Lantern", "Beeswax Candles",
    "Stag Banner", "Woven Rug", "Flower Pot", "Pewter Tankard", "Iron Brazier", "Alchemy Stand",
)
OAK, DARK, LIGHT, CUT = "93552f", "623721", "b77b43", "cf965c"
RED, GOLD, CREAM, BLUE = "942e35", "e3ab4e", "ece0bd", "224561"
STEEL, WAX, FLAME, EMBER = "8694a0", "f3d896", "fff2ac", "f78427"
STONE = ("887f74", "a59c88", "998f81")
PLANK = (OAK, LIGHT, "a26333", "89512e")


def planks(p, width, depth, y, n, thick=2, z=0):
    for i in range(n):
        p(PLANK[i%4], (0,y,z+(i-(n-1)/2)*depth/n), (width,thick,depth/n-.09), .35)


def stave(p, x, y, z, r, height, tone):
    p(tone,(x,y,z),(r,height,r),.29*r)


def rail(p, tone, a, b, z, width, depth):
    dx, dy = b[0]-a[0], b[1]-a[1]
    p(tone,((a[0]+b[0])/2,(a[1]+b[1])/2,z),
      (width,np.hypot(dx,dy),depth),.13,angle=-np.arctan2(dx,dy))


def arch(p, key):
    if key < 4:
        for level in range(2 if key < 2 else 1):
            z, depth = -8*level, 32-16*level
            y = level*16
            if key%2:
                for layer in range(2):
                    for i in range(2):
                        p(STONE[(level+layer+i)%3],(i*16-8,y+4+8*layer,z),
                          (15.95,7.97,depth),.76)
                p("bfb39c",(0,y+15,z+depth/2-.8),(32,1.9,1.8),.38)
            else:
                for s in [-1,1]:
                    p(DARK,(s*13,y+7,z),(6,14,depth),.3)
                for i in range(2):
                    p(PLANK[i+level],(0,y+3.5+i*7,z),(31.8,6.85,depth-.4),.4)
                planks(p,32,depth,y+15,int(depth/8),2,z)
                for x in [-13,13]:
                    p(IRON,(x,y+16,z+depth/2-3),(1,.25,1),.3)
    elif key == 4:
        p(DARK,(0,15,0),(6,30,6),.4)
        p(LIGHT,(0,31,0),(7,2,7),.3,.52)
        for y in (8,23):
            p(OAK,(0,y,0),(32,4,4),.32)
            p(IRON,(0,y,3.25),(1.4,1.4,.6),.3)
    elif key == 5:
        for i in range(7):
            x = 2.5+4.5*i
            p(PLANK[i%4],(x,14,0),(3.8,25,2.6),.27)
            p(LIGHT,(x,28,0),(3.8,3,2.6),.23,.16)
        rail(p,DARK,(2,5),(30,22),2,3,1.3)
        for y in (5,22):
            p(DARK,(16,y,0),(31,3.3,5.7),.38)
            p(IRON,(4,y,3),(8.2,2,.7))
            p(BRASS,(6,y,3.5),(1,1,.55))
        p(IRON,(29,17,2),(5.7,2.5,2))
    elif key == 6:
        for x in (-11,11):
            p(DARK,(x,16,0),(3,32,3.2),.38)
        for y in range(4,32,8):
            p(LIGHT,(0,y,0),(26,2.3,2.4),.44)
            for x in (-11,11):
                p("cca36c",(x,y,0),(3.6,3.3,3.6),.5)
    else:
        # Horizontal hatch with rear hinge at z=0.
        for i in range(6):
            p(PLANK[i%4],(-13+5.2*i,0,16),(5.15,2,31),.25)
        for s in (-1,1):
            p(DARK,(s*14,0,16),(4,3,32))
            p(IRON,(s*9,1.4,8),(3,.9,16))
            p(STEEL,(s*9,1,1),(5,2,2),.64)
            for z in (5,13):
                p(BRASS,(s*9,2,z),(1,.5,1))
        p(IRON,(0,1.4,25),(6,1,5),.35)
        p(BRASS,(0,2.5,25),(4,1.3,1))


def seating(p, key):
    if key == 8:
        for s in [-1,1]:
            for end in [-1,1]:
                h = 26 if end < 0 else 16
                p(DARK,(s*14,h/2,end*30),(4,h,4),.35)
                p(LIGHT,(s*14,h,end*30),(4.5,2,4.5),.36,.7)
            p(OAK,(s*14,8,0),(3,6,57),.3)
        p(OAK,(0,16,-30),(26,16,3))
        p(OAK,(0,9,30),(26,7,3.25))
        p(CREAM,(0,12,0),(29,6,55.2),2)
        p("fff1d6",(0,16,-20),(22,5,12),2.5,.87)
        p(RED,(0,14,7),(31,5,42),1.2)
        for z in (-11,20,23):
            p(GOLD,(0,14,z),(31.15,5.35,1.5))
        for x in (-9,0,9):
            p("ba4340",(x,16.55,5),(1,.2,26))
        return
    seat = key != 10
    width, depth, h = {9:(18,17,14),10:(61,28,25),11:(56,14,14)}[key]
    for s in (-1,1):
        x = s*(width/2-3 if key == 9 else width*.34)
        for z in (-depth*.34,depth*.34):
            p(DARK,(x,h/2,z),(3,h,3),.3,.78)
        p(OAK,(x,5,0),(3,2,depth*.83))
        if key == 9:
            p(DARK,(x,22,-7),(2.6,33,2.8),.33)
            p(BRASS,(x,39,-7),(3,2.2,3),.4,.7)
    p(OAK,(0,6,0),(width*.77,3,2.5))
    planks(p,width,depth,h,3 if seat else 5,2.5)
    if key == 9:
        p(RED,(0,16,1),(15,2,13),.85)
        for y in (22,28,34):
            p(OAK,(0,y,-7),(15,4,2.2),.23)
        p(GOLD,(0,33,-5.6),(3,3,.6),angle=.785)
    if key == 10:
        for x in (-20,20):
            for z in (-10,10):
                p(IRON,(x,26.25,z),(1,.3,1))
        p(BLUE,(0,26.46,0),(12,.42,28.6))
        for s in (-1,1):
            p(GOLD,(s*5,26.7,0),(.64,.2,28.6))
            p(BLUE,(0,23,s*14.3),(12,7,.5))
            p(GOLD,(0,20,s*14.3),(12,1,.7))


def shelves(p, key):
    if key == 12:
        p(DARK,(0,31,-5),(31,61.6,1.92))
        for x in (-15,15):
            p(OAK,(x,31,0),(2,61.8,12))
        for y in range(1,63,15):
            p(LIGHT,(0,y,0),(32,2,13),.36)
        for row in range(4):
            for i in range(8):
                x, h = i*3.42-12, 8+(row*3+i*7)%5
                tone = (BLUE, RED, "43695b", "68455c", DARK)[(i*3+row)%5]
                y = 2+row*15
                p(tone,(x,y+h/2,1),(3.26,h,9),.34)
                p(CREAM,(x,y+h,1),(2.65,.2,8))
                for offset in [1,h-1.7]:
                    p(GOLD,(x,y+offset,5.54),(2.8,.56,.2))
    elif key == 13:
        for y,r,k in [(4,20,1.16),(15,23.2,1),(26,23.2,1/1.16)]:
            p(OAK,(0,y,0),(r,8 if y!=15 else 14,r),r*.292,k)
        for y,r in [(3,22.5),(10,24),(20,24),(27,22.5)]:
            stave(p,0,y,0,r,2,IRON)
            p(STEEL,(0,y,r*.5),(2,1.3,.6))
        stave(p,0,30,0,19,.4,LIGHT)
        stave(p,3,30.4,2,3,.8,DARK)
        for x in (-3,3):
            p(DARK,(x,15,11.65),(.34,14,.2))
    elif key == 14:
        for i in range(5):
            p(PLANK[i%4],(0,2.6+i*5.2,0),(25,5.1,25))
        for s in (-1,1):
            for t in (-1,1):
                p(DARK,(s*12,13,t*12),(4,25.94,4),.3)
            for y in (2,24):
                p(LIGHT,(0,y,s*12),(27,4,4.25))
                p(IRON,(s*12,y,14.18),(1.4,1.4,.45))
            rail(p,LIGHT,(-10,4),(10,22),s*13,3,1.5)
        p(CREAM,(4,10,12.6),(6,4,.3))
    else:
        p(OAK,(0,11,0),(32,2.5,12),.32)
        for x in (-11,11):
            p(DARK,(x,5,-5),(2.5,10,2))
            for i in range(5):
                p(LIGHT,(x,4+i,-3+i*1.7),(1.98,2.5,2.5))


def flame(p, x, y, z, scale):
    p(EMBER,(x,y+scale,z),(2*scale,2*scale,2*scale),.3,.8)
    p(FLAME,(x,y+2.8*scale,z),(1.6*scale,2.3*scale,1.6*scale),.3,.15,.21)


def light(p, key):
    if key == 16:
        stave(p,0,6,0,8,10,"ffd778")
        for y in (1,11):
            stave(p,0,y,0,10,2,BRASS)
        for x in (-3.7,3.7):
            for z in (-3.7,3.7):
                p(IRON,(x,6,z),(1,10,1))
        for s in (-1,1):
            rail(p,BRASS,(-3,6-4*s),(3,6+4*s),4,.55,.5)
        p(IRON,(0,13,0),(10,3,10),2.5,.39)
        for s in (-1,1):
            p(BRASS,(s*2,16,0),(.8,4,.8))
        p(BRASS,(0,18,0),(4.5,.8,.9))
    elif key == 17:
        stave(p,0,.6,0,13,1.2,BRASS)
        for x,z,h in [(-3,1,7),(0,-2,12),(3,2,5)]:
            stave(p,x,h/2+1,z,3.5,h,WAX)
            stave(p,x,h+1,z,3.8,.7,CREAM)
            p(CREAM,(x+.4,h,z+1.8),(.8,3,.45))
            p(IRON,(x,h+1.6,z),(.35,1,.35))
            flame(p,x,h+2,z,.6)
    else:
        for x in (-6,6):
            for z in (-6,6):
                p(IRON,(x,6,z),(2,12,2),.4)
        p(IRON,(0,12,0),(15,8,15),4,1.45)
        stave(p,0,16,0,23,1.7,STEEL)
        stave(p,0,17,0,20,1,EMBER)
        for x,z,h in [(-5,1,2),(0,-2,3.6),(4,4,2.5),(0,5,1.7)]:
            flame(p,x,17,z,h)


def cloth(p, key):
    if key == 18:
        p(DARK,(0,46,0),(32,2,2),.45)
        for s in (-1,1):
            p(BRASS,(s*15,46,0),(2,3,3),.7)
            p(GOLD,(s*10,23,0),(1,40,1.2))
            p(RED,(s*9,44,0),(4,6,2.3))
        p(RED,(0,23,0),(23,40,1))
        for i in range(5):
            p(RED,(0,3-i,0),(21-i*4,1,.95))
        p(CREAM,(0,20,.65),(5,11,.5),.12,1.48)
        for s in (-1,1):
            p(IRON,(s*2,22,1),(.8,1,.25))
            rail(p,GOLD,(s*2,25),(s*7,30),1,1,.6)
            for x in (4,7):
                p(GOLD,(s*x,29+(x-4)*.65,1),(1,5,.6))
            rail(p,CREAM,(s*3,24),(s*7,25),1,1.8,.42)
        p(DARK,(0,15,1),(3,2,.6))
    else:
        p(RED,(0,.27,0),(31,.54,60))
        for s in [-1,1]:
            p(BLUE,(s*13,.57,0),(3,.14,60))
            p(GOLD,(s*11,.57,0),(.8,.14,60))
            p(BLUE,(0,.58,s*27),(29,.15,3))
            for i in range(15):
                p(CREAM,(-14+i*2,.21,s*31),(.92,.4,2))
        for z in (-16,0,16):
            for i in range(-6,7):
                p(GOLD,(0,.59,z+i),(14-abs(i)*2,.2,1))
                if abs(i) < 5:
                    p(BLUE,(0,.73,z+i),(10-abs(i)*2,.15,1))


def still_life(p, key):
    if key == 20:
        p("ad5135",(0,5,0),(11,10,11),3,1.38)
        stave(p,0,10,0,17,2.6,"d2734a")
        stave(p,0,11.4,0,14,.5,"40291d")
        for i,(x,z) in enumerate([(-4,0),(0,-2),(3,3)]):
            h = [8,13,10][i]
            p("50753c",(x,11+h/2,z),(1,h,1))
            for s in (-1,1):
                p("87a94a",(x+2*s,13+i,z),(1.8,5,2),angle=-s*.9)
                p(RED,(x+1.6*s,11+h,z),(2.4,3,2))
                p("d64138",(x,11+h+1.6*s,z),(3,2.4,2))
            p(GOLD,(x,11+h,z+1),(2,2,2))
    elif key == 21:
        stave(p,0,5,0,8,10,STEEL)
        for y in (.75,9.5):
            stave(p,0,y,0,9,1.3,IRON)
        stave(p,0,10.19,0,7,.12,DARK)
        for y in (3,8):
            p(STEEL,(5.4,y,0),(4,1,1.6))
        p(STEEL,(7,5.5,0),(1,5,1.6))
        p(BRASS,(0,5,4),(2.4,2.4,.4),angle=.785)
    else:
        p(DARK,(0,1,0),(29,2,17),.7)
        p(BRASS,(-7,10,0),(1.6,19,1.6))
        p(BRASS,(-3,19,0),(10,1.4,1.5))
        for x,h,color in [(-10,5,"397378"),(0,10,"915493"),(9,7,"5a9275")]:
            stave(p,x,2+h/2,2,6,h,color)
            p(color,(x,h+3,2),(6,2,6),1.65,.48)
            stave(p,x,h+5,2,3,3,color)
            stave(p,x,h+6,2,3.4,1,GOLD)
            stave(p,x,h+7,2,2.5,1.4,LIGHT)
            p(CREAM,(x-1,2+h*.68,5),(.7,h*.3,.26))


def build():
    for key, name in enumerate(NAMES):
        m = Model()
        if key < 8:
            arch(m.piece, key)
        elif key < 12:
            seating(m.piece, key)
        elif key < 16:
            shelves(m.piece, key)
        elif key in (16,17,22):
            light(m.piece, key)
        elif key in (18,19):
            cloth(m.piece, key)
        else:
            still_life(m.piece, key)
        stem = name.lower().replace(" ", "_")
        m.export(stem)
        row = dict(id=508+key, name=name, category="fitting",
                   icon="res://assets/icons/"+stem+".png", stack=64, props={})
        path = ROOT / "items" / (stem+".json")
        if path.exists():
            existing = json.loads(path.read_text(encoding="utf-8-sig"))
            if any(existing.get(field) != row[field] for field in ("id","name","category","icon")):
                raise ValueError(f"Registry mismatch for {stem}")
        else:
            path.write_bytes((json.dumps(row,indent=2)+"\n").encode())


if __name__ == "__main__":
    build()
