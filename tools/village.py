"""Village assets. +Z storefront, Y up, 32 units per metre."""
from trades import (Model, ROOT, IRON, BRASS, np, json, OAK, DARK, LIGHT, CUT, RED,
                    GOLD, CREAM, BLUE, STEEL, STONE, PLANK, planks, stave, rail,
                    ring, wheel, LEAF, STRAW, FLOUR, LINEN, ORANGE, INK)
from adventuring import plate
from fittings import FLAME, EMBER

NAMES = (
    "Market Stall", "Dyers Stall", "Fruit Display", "Cloth Display", "Merchant Scales", "Coin Chest",
    "Village Well", "Street Lamp", "Road Sign", "Notice Board", "Stone Fountain", "Footbridge",
    "Covered Wagon", "Stable Bay", "Hitching Post", "Horse Trough", "Hay Rack", "Saddle Stand",
    "Smithy Hearth", "Quench Tub", "Hammer Rack", "Windmill", "Millhouse", "Mill Sluice",
)
TEAL, WATER, SLATE = "227578","4795aa","40536a"


def post(p,x,y,z,h,w=4):
    p(DARK,(x,y+h/2,z),(w,h,w),.35)
    for dy in (2,h-2):
        p(IRON,(x,y+dy,z),(w+.6,2,w+.6),.35)


def roof(p,y,w,d,tone):
    for s in (-1,1):
        for i in range(4):
            rail(p,tone if i%2 else SLATE,(s*i*w/8,y+(4-i)*w/16),
                 (s*(i+1)*w/8,y+(3-i)*w/16),0,3.5,d)
    p(DARK,(0,y+w/4,0),(5,5,d+1),.6)


def market(m,k):
    p=m.piece
    if k<2:
        for s in (-1,1):
            for z in (-14,14):
                post(p,s*29,0,z,68)
            rail(p,LIGHT,(s*29,49),(s*17,64),14,3,3)
        for j in range(5):
            p(PLANK[j%4],(0,3+j*5,0),(55,4.9,29),.25)
        p(CUT,(0,27,0),(64,4,36),.5)
        p(DARK,(0,65,14),(64,4,4))
        p(DARK,(0,69,-14),(64,4,4))
        for j in range(9):
            x=8*j-32
            tone=CREAM if j%2 else (RED if k==0 else TEAL)
            for t in range(4):
                p(tone,(x,71-t*2,t*11-16),(8,2.5,11.2))
            plate(m,tone,[(x-4,65),(x+4,65),(x+4,59),(x,56),(x-4,59)],22,2)
            p(tone,(x*.8,23,15),(6.4,7,1))
    elif k<4:
        p(DARK,(0,2,0),(40,4,22))
        for s in (-1,1):
            p(LIGHT,(0,5,s*10),(40,6,2))
            p(OAK,(s*19,5,0),(2,6,20))
        if k==2:
            for i in range(6):
                for j in range(3):
                    x,z=i*6-15,j*6-6
                    p(["bd3940",LEAF,ORANGE][i//2],(x,8,z),(5.8,6,5.8),2)
                    p(DARK,(x,11,z),(1,2,1))
        else:
            for i,c in enumerate((RED,GOLD,BLUE,TEAL,LINEN)):
                p(c,(i*7-14,10,0),(7,8,19),1)
                p(CREAM,(i*7-14,10,0),(7.2,8.3,3))
    elif k==4:
        p(DARK,(0,2,0),(16,4,10),1)
        stave(p,0,13,0,3,24,BRASS)
        p(GOLD,(0,22,0),(32,2,2))
        for x in (-13,13):
            for s in (-1,1):
                rail(p,IRON,(x,22),(x+5*s,9),0,.6,.8)
            p(BRASS,(x,8,0),(9,3,9),2,1.35)
    else:
        p(OAK,(0,8,0),(25,16,16),1)
        for x in (-9,9):
            p(IRON,(x,8,0),(3,16.2,16.4))
        p(DARK,(0,13,0),(26,2,17))
        p(BRASS,(0,11,9),(5,6,2))
        p(INK,(0,11,10),(1,3,1))


def basin(p,r,h):
    for i in range(3):
        p(STONE[i],(0,(i+.5)*h/3,0),(r*2,h/3,r*2),r*.56)
    p(WATER,(0,h,0),(r*1.75,1,r*1.75),r*.49)


def street(m,k):
    p=m.piece
    if k==6:
        basin(p,24,24)
        for x in (-20,20):
            post(p,x,23,0,50,5)
        p(OAK,(0,51,0),(52,5,5),1)
        p(LINEN,(0,43,0),(1,16,1))
        stave(p,0,32,0,11,10,LIGHT)
        stave(p,0,36,0,12,2,IRON)
        roof(p,66,60,40,TEAL)
    elif k==7:
        post(p,-7,0,0,86,6)
        p(OAK,(2,80,0),(32,5,5))
        rail(p,LIGHT,(-7,62),(8,80),0,3,3)
        p(IRON,(13,74,0),(2,12,2))
        p(FLAME,(13,59,0),(12,16,12),1)
        for y in (51,68):
            p(IRON,(13,y,0),(16,3,16),1)
        for s in (-1,1):
            for z in (-6,6):
                p(BRASS,(13+s*6,59,z),(2,16,2))
    elif k==8:
        post(p,0,0,0,68)
        for s,y in [(-1,56),(1,42)]:
            plate(m,OAK,[(-15*s,y-5),(15*s,y-5),(21*s,y),(15*s,y+5),(-15*s,y+5)],4,3)
            for t in (-1,1):
                rail(p,CREAM,(10*s,y+t*3),(14*s,y),6,1.5,1)
            p(BRASS,(0,y,6),(2,2,1))
    elif k==9:
        for x in (-23,23):
            post(p,x,0,0,62)
        p(OAK,(0,42,0),(46,34,4))
        p(DARK,(0,61,0),(56,5,10))
        for i,x in enumerate((-13,0,13)):
            p(LINEN if i==1 else CREAM,(x,43-i,3),(11,19,1),angle=(i-1)*.1)
            for j in range(3):
                p(DARK,(x,47-j*3-i,4),(7-j,1,1))
            p(RED,(x+2,35-i,4),(3,3,1))
    elif k==10:
        for r,y in [(35,0),(19,25),(10,45)]:
            stave(p,0,y/2,0,10,y+2,STONE[0])
            p(STONE[1],(0,y+5,0),(r*1.6,10,r*1.6),r*.42,1.25)
            p(WATER,(0,y+10,0),(r*1.8,1,r*1.8),r*.5)
            if y:
                for s in (-1,1):
                    p(WATER,(s*(r-1),y,0),(2,21,3))
        stave(p,0,58,0,6,7,BRASS)
    else:
        for i in range(12):
            x=i*8-44
            p(PLANK[i%4],(x,10-abs(x)/6,0),(8.2,5,40),.3,angle=-np.sign(x)*.164)
        for z in (-18,18):
            for x in (-44,0,44):
                post(p,x,0,z,37-abs(x)/6)
            for s in (-1,1):
                rail(p,LIGHT,(0,34),(s*44,27),z,3,4)


def yard(m,k):
    p=m.piece
    if k==12:
        for x in (-25,25):
            for z in (-21,21):
                wheel(p,x,13,z,12,DARK)
        planks(p,76,36,18,6,4)
        for z in (-17,17):
            for j in range(3):
                p(PLANK[j],(0,22+j*5,z),(76,5,3))
        for i in range(9):
            y=34+22*np.sin(np.pi*i/8)
            z=18*np.cos(np.pi*i/8)
            p(LINEN if i%2 else CREAM,(0,y,z),(72,9,8),1)
        for x in (-30,30):
            p(DARK,(x,26,0),(4,20,40))
    elif k==13:
        for s in (-1,1):
            for z in (-36,36):
                post(p,40*s,0,z,80,6)
            for y in (12,26,40):
                p(PLANK[y%3],(40*s,y,0),(5,7,72))
                if s == 1:
                    p(OAK,(0,y,-36),(80,7,4))
            rail(p,LIGHT,(s*40,58),(s*20,80),36,5,5)
        for z in (-36,36):
            p(DARK,(0,83,z),(86,8,6))
        roof(p,82,96,88,"6a4540")
    elif k==14:
        for x in (-28,28):
            post(p,x,0,0,38,6)
            ring(p,x,27,5,4,1,2,BRASS,12)
        p(OAK,(0,32,0),(68,6,7),1)
    elif k==15:
        for x in (-20,20):
            p(DARK,(x,4,0),(5,8,22))
        p(OAK,(0,11,0),(56,13,19),1)
        p(WATER,(0,18,0),(52,1,15))
        for z in (-9,9):
            p(LIGHT,(0,18,z),(56,3,2))
    elif k==16:
        p(STRAW,(0,20,0),(42,21,17),2,1.2)
        for x in range(-20,21,8):
            for z in (-10,10):
                p(OAK,(x,15,z),(3,30,3))
            p(GOLD,(x,31,0),(5,10,12),angle=x*.017)
        for z in (-10,10):
            p(DARK,(0,25,z),(48,4,4))
    else:
        for x in (-12,12):
            post(p,x,0,0,29)
        p(RED,(0,26,0),(32,6,23),1)
        p(DARK,(0,30,0),(26,8,18),2)
        for x in (-12,12):
            p(OAK,(x,34,0),(5,10,20),1)
        for z in (-12,12):
            p(LIGHT,(0,21,z),(4,16,2))
            ring(p,0,11,z,4,1.5,2,STEEL,10)

def industry(m,k):
    p=m.piece
    if k==18:
        for j in range(4):
            p(STONE[j%3],(0,4+j*8,0),(54,8,40),1)
        p(INK,(0,33,0),(44,3,31))
        for i in range(7):
            p(EMBER if i%2 else FLAME,(i*5-15,37,0),(6,10+i%3*5,12),1,.35)
        for x in (-24,24):
            post(p,x,32,-8,26)
        p(IRON,(0,67,-5),(56,22,38),1,.45)
        p(STONE[2],(0,87,-5),(23,21,17))
    elif k==19:
        stave(p,0,12,0,27,24,OAK)
        for y in (4,20):
            stave(p,0,y,0,29,3,IRON)
        stave(p,0,24,0,24,1,WATER)
        rail(p,STEEL,(0,22),(11,42),0,4,4)
    elif k==20:
        for x in (-19,19):
            post(p,x,0,0,42)
        for y in (12,32):
            p(OAK,(0,y,0),(40,6,4))
        for i in range(3):
            x=i*12-12
            p(LIGHT,(x,21,4),(3,26,3))
            p([STEEL,IRON,BRASS][i],(x,35,4),(10,5+i,7),.6)
            p(IRON,(x,14,4),(5,2,5))
    elif k==21:
        p(CREAM,(0,76,0),(96,152,96),10,.65)
        for y in (6,64,146):
            w=100-y*.22
            p(DARK,(0,y,0),(w,8,w),10)
        p(SLATE,(0,174,0),(85,48,85),7,.12)
        p(OAK,(0,23,46),(26,46,5))
        for y in (8,38):
            p(IRON,(0,y,49),(27,4,2))
        for i in range(4):
            a=.57+i*np.pi/2
            def at(x,y):
                return (x*np.cos(a)-y*np.sin(a),128+x*np.sin(a)+y*np.cos(a))
            rail(p,DARK,at(0,0),at(0,100),55,5,5)
            for j in range(6):
                p(LINEN if j%2 else FLOUR,(*at(11,33+j*11),55),(19,11,3),angle=a)
            rail(p,LIGHT,at(21,27),at(21,99),55,2,4)
        p(DARK,(0,128,46),(14,14,34),2)
        p(BRASS,(0,128,64),(12,12,4),2)
    elif k==22:
        p(CREAM,(0,52,0),(126,104,94))
        for y in (5,53,101):
            p(DARK,(0,y,0),(130,7,98))
        for x in (-61,0,61):
            for z in (-46,46):
                post(p,x,0,z,106,7)
        for x in (-31,31):
            p(BLUE,(x,77,48),(24,25,3))
            p(LIGHT,(x,77,50),(3,27,3))
            p(LIGHT,(x,77,50),(27,3,3))
            rail(p,OAK,(x-25,8),(x+25,49),48,5,4)
        plate(m,LINEN,[(-64,104),(64,104),(0,136)],0,94)
        roof(p,102,146,111,"924433")
    else:
        for s in (-1,1):
            p(OAK,(s*13,32,0),(4,13,64))
            for z in (-24,24):
                post(p,s*13,0,z,40)
        p(DARK,(0,27,0),(24,4,64))
        p(WATER,(0,32,0),(22,6,64))


def build():
    for k,name in enumerate(NAMES):
        m=Model()
        fn=market if k<6 else street if k<12 else yard if k<18 else industry
        fn(m,k)
        stem=name.lower().replace(" ","_")
        path=ROOT/"items"/(stem+".json")
        row=dict(id=610+k,name=name,category="village",stack=64,
                 icon="res://assets/icons/"+stem+".png",props={"display_mesh":True})
        if path.exists():
            old=json.loads(path.read_text(encoding="utf-8-sig"))
            if any(old.get(f)!=row[f] for f in ("id","name","category","icon")):
                raise ValueError(stem)
        else:
            path.write_bytes((json.dumps(row,indent=2)+"\n").encode())
        m.export(stem)


if __name__=="__main__":
    build()
