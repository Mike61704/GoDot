"""Rigid-part adversaries. 32 units per metre, +Z forward."""
from animals import Rig, Model, INK, CREAM, WHITE
from adventuring import plate, rail, BRASS, HIDE, STEEL, IRON, SILVER, ring

FLESH, CLOTH, LIGHT = "648448","833547","ff632d"
BLACK, PLATE, BONE = "191827","38344a","efe2ba"
DYES = {FLESH:"Hide", CLOTH:"Mantle", LIGHT:"Glow"}
PEOPLE = ("skeleton","zombie","goblin","orc","bandit","troll","dark_knight","necromancer")


def eyes(p,y,z,x=3):
    for s in (-1,1):
        p(BLACK,(x*s,y,z),(4,3.6,1))
        p(LIGHT,(x*s,y,z+.6),(2.1,1.4,.6),angle=s*.18)
        p(BLACK,(x*s,y+1.65,z+.6),(4.8,1,.8),angle=s*.25)


def humanoid(r,k):
    skeleton=k=="skeleton"
    brute=k in ("orc","troll")
    mage=k=="necromancer"
    knight=k=="dark_knight"
    goblin=k=="goblin"
    w=22 if brute else 16
    p=r.joint("Body",None,(0,21,0))
    if skeleton:
        p(FLESH,(0,10,0),(4,22,4))
        for y in (8,12,16):
            p(FLESH,(0,y,0),(y,2,8),.8)
        p(FLESH,(0,1,0),(13,5,8),1)
    else:
        p(FLESH if brute else PLATE if knight else CLOTH,(0,9,0),(w,20,12),1,1.12)
        if mage:
            p(CLOTH,(0,-4,0),(21,25,16),1,.8)
            p(BRASS,(0,-15,0),(21.5,2,16.5))
            p(BLACK,(0,2,8),(5,30,1))
            for y in (-9,-2,11):
                p(LIGHT,(0,y,9),(2.6,2.6,1),angle=.785)
        elif knight:
            p(CLOTH,(0,3,-8),(23,34,3),.5,.85)
            for i in range(3):
                p(STEEL,(0,9+i*4,6),(16+i,3,2),.4)
            p(LIGHT,(0,13,7.5),(5,5,1),angle=.785)
        elif k=="zombie":
            for i in range(3):
                p(FLESH,(i*4-4,11+i,6),(2,6,1),angle=-.5)
            p(CLOTH,(-5,-3,0),(5,8,12),angle=-.2)
        else:
            rail(p,HIDE,(-w*.42,19),(w*.43,3),7,4,2)
            p(BRASS,(0,11,8),(3,3,1),angle=.785)
    p(HIDE,(0,4,0),(w+1,3,14),.5)
    p(BRASS,(0,4,7.5),(4,3,1))
    p(FLESH,(0,19,0),(7,6,7))
    h=r.joint("Head","Body",(0,40,1))
    size=18 if brute or goblin else 15
    h(BLACK if knight or mage else FLESH,(0,7,0),(size,14,14),1.6)
    eyes(h,7,7)
    if skeleton or mage:
        h(INK,(0,4,7),(2,2,1))
        for x in range(-4,5,2):
            h(BONE,(x,1,7),(1.5,3,1))
    if goblin or brute:
        for s in (-1,1):
            rail(h,FLESH,(s*7,6),(s*(17 if goblin else 12),12),0,5,4)
            h(BONE,(s*5,3,9),(2,6,2),.3,.2,angle=-s*.14)
        h(FLESH,(0,3,7),(6 if goblin else 12,5,4),.7)
        h(BLACK,(0,2,9),(8,.8,1))
        if goblin:
            h(FLESH,(0,5,10),(3,4,5),.45)
        if k=="troll":
            h(FLESH,(0,6,10),(6,5,4),1)
            ring(h,0,3,12,2,.85,1,BRASS,10)
    if knight or mage:
        tone=PLATE if knight else CLOTH
        h(tone,(0,13,0),(20,8,18),2,.8)
        for s in (-1,1):
            h(tone,(s*8,6,0),(4,14,17),.6)
            if knight:
                rail(h,BONE,(s*8,12),(s*13,16),0,3,3)
                h(BONE,(s*13,19,0),(3,8,3),.4,.18)
        if knight:
            h(STEEL,(0,3,8),(13,6,2))
            for x in (-4,-2,0,2,4):
                h(BLACK,(x,3,9),(1,4,1))
        else:
            h(BRASS,(0,10,9),(4,4,1),angle=.785)
    if k=="bandit":
        h(CLOTH,(0,3,0),(16,6,16),1)
        h(HIDE,(0,12,0),(16,6,15),1)
    if k=="zombie":
        h("454333",(0,13,-1),(15.4,3,13),.6)
        h("454333",(-5,11,5),(5,4,4))
        h(BLACK,(0,2,7),(8,2,1),angle=.14)
        h(BONE,(-2,2,8),(2,2,1))
    crest=r.joint("Crest","Head",(0,40,1))
    if knight or mage or brute:
        for i in range(4):
            crest(CLOTH,(0,18-i,-i*3),(4,7,4),.5)
    else:
        crest(CLOTH,(0,11,0),(size+1,3,16),1)
        crest(CLOTH,(size/2,9,-6),(3,12,3),angle=.4)
    for side,s in (("Right",-1),("Left",1)):
        t=3 if skeleton else 9 if brute else 6
        x=s*(w/2+t/2+1)
        a=r.joint(side+"Arm","Body",(x,37,0))
        a(FLESH if not knight else PLATE,(0,-4,0),(t,12,t),.6)
        if not skeleton:
            a(STEEL if knight else CLOTH,(0,0,0),(t+2,7,t+4),1,.87)
        hand=r.joint(side+"Hand",side+"Arm",(x,29,0))
        hand(PLATE if knight else FLESH,(0,-4,0),(t,11,t),.5)
        hand(HIDE,(0,-5,0),(t+1,3,t+1))
        hand(FLESH if not knight else STEEL,(0,-8,1),(t+1,5,t+1),.7)
        leg=r.joint(side+"Leg","Body",(s*w/4,21,0))
        leg(FLESH if skeleton else BLACK,(0,-5,0),(t,12,t+1),.6)
        shin=r.joint(side+"Shin",side+"Leg",(s*w/4,11,0))
        shin(FLESH if skeleton else PLATE if knight else HIDE,(0,-5,0),(t,11,t+1),.5)
        shin(FLESH if skeleton else BLACK,(0,-9,1),(t+1,4,t+4),.7)


def spider(r):
    p=r.joint("Body",None,(0,13,0))
    p(FLESH,(0,4,-10),(26,23,31),5)
    for i in (-1,1):
        p(CLOTH,(i*6,15,-10),(5,2,16))
    h=r.joint("Head","Body",(0,13,10))
    h(FLESH,(0,0,0),(23,16,17),3)
    for s in (-1,1):
        for j in range(3):
            h(LIGHT,(s*(2+j*3),1+j,8.5),(3-j*.5,3-j*.5,2))
        h(BONE,(s*5,-7,8),(1,9,3),.3,3,angle=s*-.18)
        for j in range(4):
            z=9-j*7
            x=s*(31-abs(j-1.5)*4)
            name=("L" if s<0 else "R")+str(j)
            a=r.joint(name,"Body",(8*s,13,z))
            rail(a,FLESH,(0,0),(x-8*s,9),0,4,4)
            b=r.joint(name+"Tip",name,(x,22,z))
            rail(b,BLACK,(0,0),(s*6,-21.5),0,3,3)
            b(CLOTH,(0,0,0),(5,5,5),1)
    crest=r.joint("Crest","Body",(0,13,0))
    for x in (-7,0,7):
        crest(BONE,(x,18,-12),(4,10,4),.5,.1)


def spirit(r,ghost):
    p=r.joint("Body",None,(0,23 if ghost else 0,0))
    if ghost:
        p(FLESH,(0,0,0),(20,24,14),2,.72)
        for x in range(-9,10,6):
            p(FLESH,(x,-12,0),(4,12+x%5,9),1,1.4)
        for s in (-1,1):
            arm=r.joint("LeftArm" if s==1 else "RightArm","Body",(s*8,30,0))
            rail(arm,FLESH,(0,0),(s*7,-10),0,6,7)
        h=r.joint("Head","Body",(0,31,0))
        h(FLESH,(0,6,0),(18,17,16),3)
        h(BLACK,(0,5,8),(13,13,2),.6)
        eyes(h,6,9)
        h(CLOTH,(0,-2,0),(21,3,17),.6)
    else:
        p(FLESH,(0,8,0),(25,16,23),5,.76)
        p(FLESH,(0,18,0),(17,5,16),3,.65)
        eyes(p,9,11)
        p(CLOTH,(0,5,11),(4,1,1))
        p(WHITE,(-5,14,9),(3,2,2))
    crown=r.joint("Crest","Body",(0,49 if ghost else 21,0))
    if ghost:
        ring(crown,0,4,0,6,1.4,2,LIGHT)
    else:
        crown(BRASS,(0,0,0),(12,3,10),1)
        for x in (-5,0,5):
            crown(BRASS,(x,2,4),(3,5,2),.4,.2)

def dragon(r):
    p=r.joint("Body",None,(0,34,0))
    p(FLESH,(0,0,0),(42,37,75),8)
    p(CLOTH,(0,-12,4),(32,17,68),5)
    for z in range(-32,30,12):
        p(BONE,(0,23,z),(6,14,7),1,.1)
    n=r.joint("Neck","Body",(0,39,28))
    n(FLESH,(0,15,10),(26,42,26),5,.78)
    n(CLOTH,(0,14,22),(18,38,6),1)
    h=r.joint("Head","Neck",(0,68,44))
    h(FLESH,(0,4,8),(34,27,33),5)
    h(FLESH,(0,-3,30),(27,14,24),4)
    h(CLOTH,(0,-12,28),(25,5,25),3)
    for s in (-1,1):
        h(BLACK,(s*10,10,24),(11,7,3),angle=s*.22)
        h(LIGHT,(s*10,10,26),(7,3,2),angle=s*.22)
        h(BLACK,(s*10,10,27),(1.6,4,1))
    for s in (-1,1):
        h(BONE,(s*13,22,2),(8,24,8),1,.12,angle=-s*.35)
        h(BLACK,(s*7,3,37),(4,3,5))
        for z in (25,35):
            h(BONE,(s*13,-9,z),(1,9,3),.25,3)
        for end,z in (("Front",25),("Rear",-25)):
            leg=r.joint(end+("L" if s<0 else "R"),"Body",(s*16,30,z))
            leg(FLESH,(0,-13,0),(15,32,16),3)
            leg(CLOTH,(0,-27,4),(17,6,23),2)
            for x in (-5,0,5):
                leg(BONE,(x,-28,16),(3,4,7),.5)
        wing=r.joint("WingL" if s<0 else "WingR","Body",(s*16,46,0))
        mesh=r.parts[-1][3]
        for a,b in [((0,0),(37*s,47)),((37*s,47),(81*s,22)),((81*s,22),(99*s,-10))]:
            rail(wing,FLESH,a,b,0,6,5)
        for x,y,u,v in [(0,0,30,-14),(30,-14,63,-8),(63,-8,81,22),(81,22,99,-10)]:
            plate(mesh,CLOTH,[(37*s,47),(s*x,y),(s*u,v)],0,2)
            rail(wing,FLESH,(37*s,47),(s*x,y),0,3,4)
    t=r.joint("Tail","Body",(0,34,-33))
    for j in range(6):
        t(FLESH,(j*j*.96,-j*3,-j*11),(24-j*3,23-j*3,18),2)
    crest=r.joint("Crest","Head",(0,68,44))
    for x in (-7,0,7):
        crest(CLOTH,(x,20,7),(6,17,6),1,.16)


if __name__=="__main__":
    for kind in (*PEOPLE,"giant_spider","ghost","slime","dragon"):
        rig=Rig()
        if kind in PEOPLE:
            humanoid(rig,kind)
        elif kind=="dragon":
            dragon(rig)
        elif kind=="giant_spider":
            spider(rig)
        else:
            spirit(rig,kind=="ghost")
        Model().export("foe_"+kind,rig.parts,DYES)
