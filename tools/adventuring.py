"""Original equipment meshes for VoxelCraft. +Y up, +Z display face, 32 units/m."""
from frontier_models import Model, ROOT, BRASS, HIDE, IRON, RIM, METAL, np, json
from fittings import OAK, DARK, LIGHT, RED, BLUE, GOLD, CREAM, STEEL, rail, stave
from trades import ring

NAMES = (
    "Ash Spear", "Watch Halberd", "War Hammer", "Battle Axe", "Rondel Dagger", "Flanged Mace",
    "Round Shield", "Stag Shield", "Kite Shield", "Crossbow", "Arrow Quiver", "Trail Pack",
    "Ember Staff", "Frost Staff", "Grove Staff", "Healing Potion", "Mana Potion", "Antidote",
    "Sun Codex", "Moon Grimoire", "Rune Blade", "Ward Shield", "Star Wand", "Sun Pendant",
)
SILVER, EDGE, BLACK = "92aabd", "d9edf6", "242333"
FIRE, ICE, LIFE, STAR = "ff632d", "42dbff", "65df94", "c485ff"
INDIGO, GREEN, PURPLE = "32456e", "27524a", "523569"
METAL.update([SILVER, EDGE, STEEL])
# Socket measured in design units. Scale to the view independently from the world.
GRIPS = {
    0:(23,.59), 1:(23,.59), 2:(8,.42), 3:(10,.46), 4:(4,.32), 5:(7,.38),
    12:(21,.56), 13:(21,.56), 14:(21,.56), 20:(6,.49), 22:(5,.34),
}


def plate(m, tone, outline, z=0, depth=1):
    """Extrude a convex polygon, retaining hard edges."""
    pts = list(outline)
    if sum(a*d-b*c for (a,b),(c,d) in zip(pts,pts[1:]+pts[:1])) < 0:
        pts.reverse()
    front = [(x,y,z+depth/2) for x,y in pts]
    back = [(x,y,z-depth/2) for x,y in pts]
    m.face(front,tone)
    m.face(back[::-1],tone)
    for i in range(len(pts)):
        m.face([back[i-1],back[i],front[i],front[i-1]],tone)


def jewel(p,x,y,z,r,color):
    p(BRASS,(x,y,z),(r*1.55,r*1.55,r*.71),.18,angle=np.pi/4)
    p(color,(x,y,z+r*.37),(r,r,r*.59),.22,angle=np.pi/4)


def shaft(p,height,hand,width,wood=OAK):
    stave(p,0,height/2,0,width,height,wood)
    stave(p,0,hand,0,width*1.12,8,HIDE)
    for i in range(-3,4,2):
        stave(p,0,hand+i,0,width*1.17,.42,DARK)
    for y in (1,hand-4,hand+4,height-2):
        stave(p,0,y,0,width*1.3,1.25,BRASS if y!=1 else IRON)


def blade(m,y,length,width,enchanted=False):
    for side in [-1,1]:
        x = side*width
        plate(m,SILVER if side==-1 else STEEL,[(0,y),(x,y+1),(x*.77,y+length*.72),(0,y+length)],0,1.5)
        rail(m.piece,EDGE,(x,y+1),(x*.77,y+length*.72),0,.46,1.54)
    rail(m.piece,ICE if enchanted else IRON,(0,y+.4),(0,y+length*.77),0,.53,1.71)
    if enchanted:
        for offset in (5,10,15):
            m.piece(ICE,(0,y+offset,.89),(1.55,1.55,.17),angle=np.pi/4)


def melee(m,k):
    p = m.piece
    if k in (0,1):
        shaft(p,52,23,2.1)
        stave(p,0,51,0,3.1,7,IRON)
        blade(m,54,12 if k==0 else 10,2.7 if k==0 else 1.6)
        if k==0:
            for i in range(5):
                p(RED,(-1.8-i*1.4,48-i*.72,0),(1.55,4-i*.6,1))
        else:
            plate(m,STEEL,[(-2,48),(-9,43),(-9,57),(-2,53)],0,2)
            plate(m,EDGE,[(-9,43),(-11,48),(-11,54),(-9,57)],0,1.93)
            plate(m,SILVER,[(1,48),(7,53),(1,52)],0,2)
            jewel(p,0,51,1.7,1.65,RED)
    elif k==2:
        shaft(p,29,8,2.5)
        p(IRON,(0,26,0),(15,6,6),.6)
        for x in (-7,6):
            p(BRASS,(x,26,0),(1.1,7,7))
        p(SILVER,(-9,26,0),(3,8,8),.48)
        p(STEEL,(8,26,0),(2,5,5))
        jewel(p,0,26,3.2,2.3,BLACK)
    elif k==3:
        shaft(p,34,10,2.4)
        p(IRON,(0,30,0),(6,6,4),.48)
        plate(m,STEEL,[(-2,28),(-9,22),(-10,35),(-2,33)],0,2.3)
        plate(m,EDGE,[(-9,22),(-12,26),(-12,32),(-10,35)],0,2.26)
        p(BRASS,(0,30,2.1),(2,2,.55),angle=.785)
        for i in (0,1,2):
            p(RED,(0,23+i,0),(3,.74,3),.63)
    elif k in (4,20):
        h = 8 if k==4 else 12
        shaft(p,h,4 if k==4 else 6,1.7,INDIGO)
        if k==4:
            for y in (1,h):
                stave(p,0,y,0,5,.95,BRASS)
        else:
            for s in (-1,1):
                rail(p,BRASS,(0,h),(s*6,h+2),0,1.65,2.5)
                p(EDGE,(s*6,h+2,0),(1.4,3,1.8),angle=-s*.36)
            jewel(p,0,h,1,2,ICE)
        blade(m,h+.6,12 if k==4 else 27,1.42 if k==4 else 2.4,k==20)
    else:
        shaft(p,25,7,2.4,DARK)
        for s in [-1,1]:
            plate(m,SILVER,[(0,16),(s*5,19),(s*5,24),(0,27)],0,1.4)
            p(STEEL,(s*2,21,0),(1.3,8,6),.35)
        stave(p,0,21,0,3,10,IRON)
        stave(p,0,26,0,3.2,1.4,BRASS)


def shield(m,k):
    p = m.piece
    for s in (-1,1):
        p(HIDE,(0,13+s*4,-2.6),(3,2,4))
    p(DARK,(0,13,-4.5),(2,10,2))
    if k==6:
        for i in range(-4,5):
            p(OAK if i%2 else LIGHT,(i*2.8,13,0),(2.75,2*np.sqrt(169-(i*2.8)**2),2))
        ring(p,0,13,0,12.5,1.8,3.4,IRON)
        ring(p,0,13,2.1,4.1,1.5,2,BRASS,12)
        p(STEEL,(0,13,2.4),(7,7,3),1.7)
        for a in np.arange(8)*np.pi/4:
            p(BRASS,(12.45*np.cos(a),13+12.45*np.sin(a),1.8),(1,1,.7),.2)
        return
    points = [(0,0),(10,8),(12,24),(-12,24),(-10,8)] if k==7 else [(0,-4),(11,17),(9,25),(0,29),(-9,25),(-11,17)]
    plate(m,BRASS if k!=8 else STEEL,points,0,2.5)
    field = {7:RED,8:INDIGO,21:PURPLE}[k]
    plate(m,field,[(x*.88,13+(y-13)*.88) for x,y in points],1.36,.55)
    plate(m,OAK,[(x*.89,13+(y-13)*.89) for x,y in points],-1.38,.54)
    for y in (9,17):
        p(DARK,(0,y,-1.82),(16,1.7,.55))
        for x in (-7,7):
            p(BRASS,(x,y,-2.16),(1,1,.45),.18)
    if k==7:
        p(CREAM,(0,11,2),(4,6,.7),.1,1.5)
        for s in (-1,1):
            rail(p,CREAM,(s,13),(s*7,19),2,1.1,.6)
            for x in (4,7):
                p(CREAM,(s*x,18+x*.32,2),(1,4,.7))
            p(IRON,(s*1.6,12,2.5),(.85,1,.32))
        p(DARK,(0,8,2.5),(2,1,.55))
    elif k==8:
        p(EDGE,(0,13,2),(2,26,.7))
        p(EDGE,(0,18,2),(18,2,.77))
        jewel(p,0,18,2.4,2.6,BLUE)
    else:
        ring(p,0,15,2.1,6,.72,.68,GOLD,12)
        for s in [-1,1]:
            p(BRASS,(0,15,2.3),(1,17,.7),angle=s*.65)
        jewel(p,0,15,2.7,3.5,STAR)


def travel(m,k):
    p = m.piece
    if k==9:
        shaft(p,29,6,3,DARK)
        p(OAK,(0,15,0),(4,28,3),.6)
        p(IRON,(0,23,0),(7,4,4),.5)
        for s in (-1,1):
            rail(p,OAK,(0,23),(10*s,22),0,2,2)
            rail(p,LIGHT,(10*s,22),(16*s,18),0,1.6,2)
            rail(p,CREAM,(16*s,18),(0,11),1,.38,.4)
            p(BRASS,(16*s,18,0),(1.5,2,2))
        p(LIGHT,(0,19,2.3),(1,17,1))
        plate(m,SILVER,[(-1.5,26),(1.5,26),(0,31)],2.3,1)
        p(BRASS,(0,10,2),(5,1,1))
    elif k==10:
        stave(p,0,10,0,9,20,HIDE)
        for y in (1,16,19):
            stave(p,0,y,0,9.6,1.2,BRASS)
        rail(p,DARK,(-5,3),(5,16),4.3,2,1)
        jewel(p,0,10,5,2,RED)
        for i in range(3):
            x,y = (i-1)*3,29-i*2
            p(LIGHT,(x,(19+y)/2,0),(.85,y-19,.85))
            for s in (-1,1):
                rail(p,CREAM if i!=1 else RED,(x,y-4),(x+s*1.25,y),.3,1.1,1)
    else:
        p(HIDE,(0,10,0),(17,20,9),1.4)
        p(DARK,(0,16,4),(18,7,3),.6)
        p(OAK,(0,6,5),(13,8,4),.7)
        for x in (-5,5):
            p(DARK,(x,11,-6),(2,15,4))
            p(LIGHT,(x,13,6),(2,12,1))
            p(BRASS,(x,11,7),(3,2,1))
        p(GREEN,(0,22,0),(22,6,7),1.5)
        for x in (-7,7):
            p(DARK,(x,22,0),(2,6.5,7.5),1.5)


def arcana(m,k):
    p = m.piece
    if k in (12,13,14,22):
        h = 19 if k==22 else 51
        color = {12:FIRE,13:ICE,14:LIFE,22:STAR}[k]
        shaft(p,h,5 if k==22 else 21,1.7 if k==22 else 2.35,DARK if k!=13 else INDIGO)
        if k==12:
            ring(p,0,h+5,0,6,1.7,2.6,BRASS)
            plate(m,FIRE,[(-3,h+3),(2,h+2),(3,h+6),(1,h+13)],0,2)
            jewel(p,0,h+4,1,2,GOLD)
        elif k==13:
            plate(m,ICE,[(-3,h+6),(0,h+14),(3,h+6),(0,h)],0,3)
            for s in (-1,1):
                rail(p,EDGE,(0,h-2),(s*6,h+8),0,2,2)
                rail(p,SILVER,(s*4,h+4),(s*4,h+10),0,1.3,2)
            jewel(p,0,h,1,2,ICE)
        elif k==14:
            for s in (-1,1):
                rail(p,OAK,(0,h-3),(s*5,h+5),0,2,2)
                rail(p,OAK,(s*5,h+5),(s*3,h+11),0,1.7,2)
                p(GREEN,(s*7,h+7,0),(3,6,2),.5,angle=-s*.72)
            jewel(p,0,h+5,0,3.8,LIFE)
        else:
            for a in (0,np.pi/3,-np.pi/3):
                p(GOLD,(0,h+3,0),(1,10,1),angle=a)
            jewel(p,0,h+3,1,2.6,color)
    elif k<18:
        w,h,tone = [(10,8,"c12a43"),(8,11,"2568df"),(7,9,GREEN)][k-15]
        p(tone,(0,h/2,0),(w,h,w),1.6,[.86,.68,1.22][k-15])
        for y,d,t in [(h,w*.79,SILVER),(h+1,4,EDGE),(h+2,5,BRASS),(h+3,3,OAK)]:
            stave(p,0,y,0,d,1.25,t)
        for a in ([0,np.pi/2] if k==15 else [.78] if k==16 else [-.55,.55]):
            p(CREAM,(0,h/2,w*.48),(1.25,4,1.25),angle=a)
    elif k<20:
        p(CREAM,(0,10,0),(14,18,4))
        for z in (-2.5,2.5):
            p(RED if k==18 else INDIGO,(0,10,z),(15,20,1),.3)
        p(HIDE,(-7,10,0),(2,20,6),.5)
        for y in (1,19):
            for x in (-6,6):
                p(BRASS,(x,y,0),(3,2,6.4))
        if k==18:
            for a in np.arange(4)*np.pi/4:
                p(GOLD,(1,10,3.2),(.7,11,.5),angle=a)
            jewel(p,1,10,3.6,2.4,FIRE)
        else:
            ring(p,1,10,3.3,4,1.5,.6,EDGE)
            p(INDIGO,(4,12,3.7),(5,7,.6))
            jewel(p,3,12,4,1.7,STAR)
    else:
        for s in (-1,1):
            rail(p,GOLD,(0,9),(s*7,20),0,.86,1)
            rail(p,BRASS,(s*7,20),(0,22),0,.85,1)
        ring(p,0,5,0,4,1,1,GOLD)
        for a in np.arange(4)*np.pi/4:
            p(BRASS,(0,5,0),(1,11,1),angle=a)
        jewel(p,0,5,1,3,FIRE)


def build():
    for k,name in enumerate(NAMES):
        m = Model()
        props = {"display_mesh":True}
        if k in GRIPS:
            y,height = GRIPS[k]
            props.update(grip_units=[0,y,0],held_height=height,swing_pose=True)
        if k<6 or k==20:
            melee(m,k)
        elif k in (6,7,8,21):
            shield(m,k)
            props.update(grip_units=[0,13,-4.5],held_height=.29,held_yaw=158)
        elif k<12:
            travel(m,k)
            if k==9:
                props.update(grip_units=[0,6,0],held_height=.36,held_pitch=-58,held_yaw=15)
        else:
            arcana(m,k)
        stem = name.lower().replace(" ","_")
        path = ROOT / "items" / (stem+".json")
        row = dict(id=562+k,name=name,category="gear",stack=1,
                   icon="res://assets/icons/"+stem+".png",props=props)
        if path.exists():
            existing = json.loads(path.read_text(encoding="utf-8-sig"))
            if any(existing.get(field)!=row[field] for field in ("id","name","category","icon")):
                raise ValueError(f"Registry conflict at {stem}")
        else:
            path.write_bytes((json.dumps(row,indent=2)+"\n").encode())
        m.export(stem)


if __name__ == "__main__":
    build()
