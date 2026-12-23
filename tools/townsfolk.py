"""Modular VoxelCraft residents. +Z forward, Y up, 32 units per metre."""
from animals import Rig, Model, INK, WHITE, CREAM, RED, SUN
from adventuring import SILVER, STEEL, IRON, BRASS, GOLD, HIDE, OAK, ICE, LIFE, STAR, rail
from trades import ring

ROLES = ("villager","farmer","blacksmith","merchant","guard","hunter",
         "innkeeper","knight","healer","witch","sorcerer","bard")
SKIN, HAIR, CLOTH, TRIM, EYE = "c58868","51332b","425e80","f2c975","367586"
DYES = {SKIN:"Skin", HAIR:"Hair", CLOTH:"Dye", TRIM:"Edging", EYE:"Iris"}
BOOT, LINEN, PANTS = "452d28","f6e2b9","353445"


def portrait(r,role):
    origin=(0,41,0)
    p=r.joint("Head","Torso",origin)
    p(SKIN,(0,7,0),(14,14,13),1.7)
    p(SKIN,(0,5,6.9),(2.2,2.4,2),.45)
    p("853f39",(0,2.6,6.6),(3,.6,.4))
    for s in (-1,1):
        p(SKIN,(s*7,5,0),(2,4,3),.4)
        p(WHITE,(s*3.5,6.6,6.6),(3.1,2.7,.5))
        p(EYE,(s*3.2,6.6,6.95),(1.85,2.7,.45))
        p(INK,(s*3.2,7.3,7.23),(1.9,1.3,.24))
        p(HAIR,(s*3.6,9,6.8),(3.6,.85,.65),angle=s*.09)
    p(HAIR,(0,13,0),(15,4,14),1.2)
    p(HAIR,(0,8,-5.6),(14,10,3),.6)
    for style in ("Crop","Braid","Part","Bob","Knot"):
        hair=r.joint(style,"Head",origin)
        for s in (-1,1):
            length={"Crop":4,"Braid":6,"Part":5,"Bob":13,"Knot":5}[style]
            hair(HAIR,(7*s,12-length/2,1),(2.2,length,10),.5)
        if style=="Crop":
            for i in range(4):
                hair(HAIR,(i*3-4.5,11+i%2,6),(3,3,3))
        elif style=="Braid":
            for s in (-1,1):
                for i in range(4):
                    hair(HAIR,(s*(7.4+i%2*.55),6-3*i,5),(3,3.6,3.5),.6)
                hair(TRIM,(s*8,-4,5),(3.2,1.8,3.7))
        elif style=="Part":
            hair(HAIR,(-2,11,6.8),(10,3,2),angle=.25)
            hair(HAIR,(5,11,6.8),(4,3,2),angle=-.25)
        elif style=="Bob":
            hair(HAIR,(0,4,-6),(16,11,4),.8)
            hair(HAIR,(0,11,6),(14,2.6,3),.45)
        else:
            hair(HAIR,(0,10,-9),(8,8,6),1.6)
            hair(TRIM,(0,11,-9),(8.2,1.5,6.2),1)
            hair(TRIM,(0,11,7),(15,1.8,1))
    freckles=r.joint("Freckles","Head",origin)
    for s in (-1,1):
        for j in range(3):
            freckles("94492f",(s*(3+j),4+j%2*.6,6.63),(.5,.5,.4))
    beard=r.joint("Beard","Head",origin)
    beard(HAIR,(0,.6,5.5),(11,4,5),1,1.25)
    for s in (-1,1):
        beard(HAIR,(s*5,3,5.6),(2,5,3))
        beard(HAIR,(s*2,3.4,7.3),(4,1.3,1.6),angle=-s*.18)
    if role in ("guard","knight"):
        p(STEEL,(0,14,0),(18,7,17),2,.8)
        p(SILVER,(0,11,0),(19,2,18),2)
        for s in (-1,1):
            p(STEEL,(s*8.4,6,3),(2,10,9),.45)
        if role=="knight":
            p(TRIM,(0,20,-2),(3,8,12),1)
            p(GOLD,(0,11,9),(3,3,1),angle=.785)
    if role in ("witch","sorcerer","farmer","bard","merchant"):
        straw=role=="farmer"
        tone="d5a349" if straw else CLOTH
        width=28 if straw or role=="witch" else 21
        p(tone,(0,12,0),(width,2,width-1),4)
        p(tone,(0,16,0),(17,7,16),3,.8)
        p(TRIM,(0,14,0),(17,2,16.5),3)
        if role in ("witch","sorcerer"):
            p(CLOTH,(-1,23,0),(14,11,14),2,.38,angle=.19)
            p(CLOTH,(-5,29,0),(6,8,6),1,.26,angle=.86)
            p(BRASS,(0,14,8.4),(4,3,1))
        if role=="bard":
            p(RED,(7,20,0),(3,11,2),angle=-.42)
    if role=="healer":
        p(LINEN,(0,13,0),(17,5,16),2)
        p(TRIM,(0,12,8),(3,3,1),angle=.785)
    if role=="hunter":
        p(CLOTH,(0,14,-1),(19,7,18),2)
        for s in (-1,1):
            p(CLOTH,(s*9,6,-2),(3,14,14),1)


def costume(r,role):
    p=r.joint("Torso",None,(0,22,0))
    armor=role in ("knight","guard")
    robe=role in ("witch","sorcerer","healer")
    p(CLOTH,(0,9,0),(16,20,10),1,1.12)
    p(TRIM,(0,0,0),(16.5,2,10.5),.7)
    p(SKIN,(0,19,0),(7,4,7),1)
    for s in (-1,1):
        rail(p,TRIM,(s*6,19),(0,15),5.7,1.8,1)
    if robe:
        p(CLOTH,(0,-3,0),(19,16,13),1,.8)
        p(TRIM,(0,-10,0),(19.4,2,13.4),1)
        p(TRIM,(0,2,6),(2,24,1.5))
    if role in ("blacksmith","innkeeper","farmer"):
        apron=HIDE if role=="blacksmith" else LINEN
        p(apron,(0,4,6),(13,21,1.5),.25,.85)
        for s in (-1,1):
            p(apron,(s*4,16,6),(2,6,1.4))
        p(TRIM,(0,-4,7),(13,2,1))
    if armor:
        p(STEEL,(0,12,0),(18,13,12),1)
        p(CLOTH,(0,5,6.3),(9,24,1))
        p(TRIM,(0,12,7),(5,5,1),angle=.785)
    if role in ("merchant","hunter","villager","bard"):
        rail(p,HIDE,(-7,18),(7,4),6,2.7,1.5)
        p(BRASS,(0,11,7),(3,3,1),angle=.785)
        p(OAK,(7,3,6),(6,6,4),.7)
        p(GOLD,(7,4,8),(1.7,1.7,1))
    if role in ("knight","hunter","sorcerer","merchant"):
        p(CLOTH,(0,3,-7),(21,30,2),.4,.83)
    p(BOOT,(0,5,0),(17.6,3,12),.6)
    p(BRASS,(0,5,7.4),(4,3.2,1))
    scarf=r.joint("Scarf","Torso",(0,39,0))
    scarf(TRIM,(0,0,0),(17,3,13),1.2)
    scarf(TRIM,(5,-4,6.7),(3,8,1.5),angle=.17)
    pouch=r.joint("Pouch","Torso",(7,25,0))
    pouch(HIDE,(2,0,4),(5,6,6),.6)
    pouch(OAK,(2,1,7),(5,3,1),.25)
    pouch(BRASS,(2,0,8),(1.6,1.6,1))
    for side,s in (("Left",1),("Right",-1)):
        leg=r.joint(side+"Leg","Torso",(s*4,22,0))
        leg(PANTS,(0,-5,0),(6.8,12,8),.75)
        shin=r.joint(side+"Shin",side+"Leg",(s*4,11,0))
        shin(STEEL if armor else BOOT,(0,-5,0),(7,10,8),.65)
        shin(HIDE,(0,-2,0),(7.4,2,8.4),.55)
        shin(BOOT,(0,-9,1.3),(7.2,4,11),.65)
        arm=r.joint(side+"Arm","Torso",(s*12,38,0))
        arm(CLOTH,(0,-3,0),(6.5,11,9),1)
        arm(TRIM,(0,-7,0),(6.8,2,9.3),.6)
        if armor:
            arm(SILVER,(0,0,0),(8,7,12),1.2,.85)
        fore=r.joint(side+"Hand",side+"Arm",(s*12,30,0))
        fore(STEEL if armor else SKIN,(0,-3,0),(5.4,7,6),.75)
        fore(HIDE if armor else SKIN,(0,-8,1),(5.8,5,7),.8)
        fore(BOOT if armor else CLOTH,(0,-5,0),(6,2,7),.45)

def tool(r,role):
    p=r.joint("Equipment","RightHand",(-12,22,5))
    if role in ("guard","knight","blacksmith","sorcerer","witch","farmer"):
        h={"guard":40,"knight":26,"blacksmith":13,"sorcerer":36,"witch":32,"farmer":28}[role]
        bottom=-6 if role in ("knight","blacksmith") else -21
        p(OAK,(0,(h+bottom)/2,0),(2,h-bottom,2),.45)
        if role=="guard":
            p(SILVER,(0,h,0),(5,12,2),.3,.08)
            p(TRIM,(0,h-6,0),(3,2,3))
        elif role=="knight":
            p(SILVER,(0,16,0),(4,22,2.5),.3,.55)
            p(BRASS,(0,5,0),(11,2,3))
        elif role=="blacksmith":
            p(IRON,(0,h,0),(12,6,6),.6)
            p(SILVER,(-6,h,0),(3,7,7),.45)
        elif role=="farmer":
            p(IRON,(0,h,0),(11,2,2))
            for x in (-5,0,5):
                p(STEEL,(x,h+5,0),(1.5,11,1.5),.25,.5)
        elif role=="witch":
            p("d5a349",(0,-14,0),(10,14,8),1,.33)
            p(HIDE,(0,-10,0),(6,2,6))
            p(STAR,(0,h,0),(3,3,3),.6)
        else:
            rail(p,OAK,(0,h-6),(-5,h),0,2,2)
            ring(p,-6,h,0,5,1.4,2,BRASS,12)
            p(ICE,(-6,h,0),(5,5,4),.4,angle=.785)
    elif role=="hunter":
        for s in (-1,1):
            rail(p,OAK,(0,0),(-3,s*12),0,2,2)
            rail(p,OAK,(-3,s*12),(-9,s*19),0,2,2)
        p(WHITE,(-9,0,0),(.55,38,.55))
    elif role=="bard":
        p(OAK,(-2,1,1),(12,14,5),2,.7)
        p(INK,(-2,2,4),(5,5,1),.35,angle=.785)
        p(HIDE,(-2,15,1),(3,18,4))
        for x in (-3,-2,-1):
            p(CREAM,(x,10,4.5),(.34,25,.5))
        p(GOLD,(-2,24,1),(5,4,4))
    elif role=="innkeeper":
        p(OAK,(0,1,2),(8,10,8),1)
        for y in (-3,5):
            p(STEEL,(0,y,2),(8.5,1.7,8.5),1)
        p(WHITE,(0,6,2),(8,2,8),1)
    elif role=="healer":
        p(LIFE,(0,0,1),(7,8,7),1.7,.77)
        p(BRASS,(0,5,1),(4,3,4))
        p(OAK,(0,7,1),(3,2,3))
    elif role=="merchant":
        p(HIDE,(0,1,1),(10,15,4),.4)
        p(CREAM,(0,1,3),(8,12,1))
        for i in range(4):
            p(INK,(0,5-i*2,4),(6-i,1,.5))
    else:
        ring(p,0,-4,0,5,1,1,HIDE,12)
        p(OAK,(0,-10,0),(13,8,10),1,1.15)
        for i in range(3):
            p(RED if i!=1 else "79a243",(i*4-4,-5,0),(4,4,5),1)


if __name__=="__main__":
    for role in ROLES:
        rig=Rig()
        costume(rig,role)
        portrait(rig,role)
        tool(rig,role)
        Model().export("folk_"+role,rig.parts,DYES)
