"""Original rigid-part animals, +X forward, 32 units per metre, feet at Y=0."""
from frontier_models import Model
from fittings import rail, BLUE

INK, WHITE, CREAM = "241d26", "fff6dd", "e7cea3"
ROSE, RED, SUN = "da7470", "b82e31", "e9a333"
BROWN, DARK, GREY = "98512c", "492c2a", "676b79"

# body length, height, breadth, shoulder pivot, leg thickness, head scale, coat
HERD = {
    "horse": (49,23,20,33,5,1.16,BROWN),
    "cow": (47,25,23,26,5,1.13,WHITE),
    "sheep": (31,21,18,14,4,.84,WHITE),
    "pig": (31,17,17,11,4,.89,"ef9991"),
    "deer": (35,16,13,26,3,.78,"b56a38"),
    "wolf": (29,14,12,17,3.6,.77,GREY),
    "dog": (25,13,11,13,3.3,.74,"bd7238"),
    "rabbit": (13,9,8,4,2,.46,"ae8465"),
}


class Rig:
    def __init__(self):
        self.parts = []
        self.joints = {None: (0,(0,0,0))}

    def joint(self, name, parent, pos, scale=1):
        index, anchor = self.joints[parent]
        mesh = Model()
        self.parts.append((name,index,[v-a for v,a in zip(pos,anchor)],mesh))
        self.joints[name] = (len(self.parts),pos)

        def piece(color, xyz, size, bevel=0, taper=1, angle=0):
            mesh.piece(color,[v*scale for v in xyz],[v*scale for v in size],
                       bevel*scale,taper,angle)
        return piece


def face(rig, kind, pos, scale, coat):
    p=rig.joint("Head","Neck",pos,scale)
    wool=kind=="sheep"
    canine=kind in ("dog","wolf")
    long=kind in ("horse","deer")
    main=DARK if wool else coat
    p(main,(4,0,0),(12,12,11),1.6)
    muzzle=7 if long or canine else 4
    tone=ROSE if kind=="pig" else DARK if kind=="horse" else CREAM
    p(tone,(9+muzzle*.37,-3,0),(muzzle,6,9),1)
    if kind=="pig":
        for z in (-2,2):
            p(DARK,(12.4,-3,z),(1,2,1.2))
    elif kind!="horse":
        p(ROSE if kind=="rabbit" else INK,(9+muzzle*.86,-1,0),(2,2.6,4),.5)
    if kind in ("dog","horse","cow"):
        p(WHITE,(10.1,2.6,0),(.6,6.5,2.8))
    if wool:
        p(WHITE,(3,5,0),(12,5,13),1.4)
    for s in (-1,1):
        z=5.5*s
        p(INK,(7,1,z),(2.6,3.1,1))
        p(WHITE,(7.6,1.8,z*1.1),(.85,.85,.28))
        if kind=="rabbit":
            p(coat,(0,12,z*.62),(4,16,3),.6,angle=.15)
            p(ROSE,(1.6,12,z*.62),(1,11,1.6),angle=.15)
        elif kind in ("cow","sheep","dog"):
            p(DARK if not wool else "826052",(1,3,s*6),(5,8,3),.6,angle=-.38)
            if kind=="cow":
                p(CREAM,(1,6,s*6),(3,3,6))
                p(WHITE,(1,8,s*8),(2.8,5,2.8),.4,.36)
        else:
            p(DARK if kind=="horse" else coat,(1,8,z*.72),(5,7,4),.4,.4)
            p(ROSE if not canine else CREAM,(3,7.8,z*.72),(1,4,2),.2,.45)
        if kind=="deer":
            rail(p,CREAM,(3,5),(-4,17),z,2,2)
            rail(p,CREAM,(-4,17),(-10,22),z,1.6,1.7)
            for x,y in [(0,10),(-5,17)]:
                rail(p,CREAM,(x,y),(x+1,y+6),z,1.4,1.6)
    if kind=="horse":
        p(DARK,(2,6,0),(10,3,6),.7,angle=-.2)
        for z in (-2.8,2.8):
            p(INK,(15.2,-3,z),(1,2,1.4))


def mammal(r,kind):
    l,h,w,y,t,q,c=HERD[kind]
    mid=y+h*.29
    p=r.joint("Body",None,(0,mid,0))
    p(c,(0,0,0),(l,h,w),w*.19)
    if kind=="cow":
        for s in (-1,1):
            for x,b,a in [(-14,4,11),(1,-5,9),(15,6,8)]:
                p(INK,(x,b,s*w/2),(a,12,1.1),.2)
        p(INK,(-12,h/2,0),(14,1,18))
        p(ROSE,(-10,-13,0),(11,6,9),1.5)
    elif kind=="sheep":
        for x in (-10,0,10):
            for z in (-6,6):
                p(WHITE if x else "f4e6ce",(x,2,z),(12,20,10),2)
    elif kind=="deer":
        for s in (-1,1):
            for i in range(5):
                p(CREAM,(-12+4*i,3-i%2*3,s*w/2),(1.8,1.8,.6))
    elif kind in ("wolf","dog","rabbit"):
        p(CREAM,(l*.23,-h*.32,0),(l*.53,h*.44,w*1.02),1)
        if kind=="wolf":
            p("404557",(-3,h*.32,0),(l*.65,h*.42,w*1.03),1)
        if kind=="rabbit":
            p(c,(-4,0,0),(8,10,9),2)
    x0=l*.36
    y0=mid+h*.22
    rise={"horse":18,"deer":16,"rabbit":4,"cow":5}.get(kind,2)
    reach=9*q
    n=r.joint("Neck","Body",(x0,y0,0))
    rail(n,c,(-2,-h*.2),(reach,rise),0,10*q,w*.78)
    if kind=="horse":
        rail(n,DARK,(-6,1),(reach-4,rise+3),0,4,6)
    if kind=="dog":
        n(RED,(3,0,0),(3,12,12),1,angle=.25)
        n(SUN,(4,-6,0),(2,3,3))
    face(r,kind,(x0+reach,y0+rise,0),q,c)
    tail=r.joint("Tail","Body",(-l*.47,mid+h*.26,0))
    if kind=="pig":
        for a,b in [((0,0),(-5,3)),((-5,3),(-7,0)),((-7,0),(-4,-1))]:
            rail(tail,ROSE,a,b,0,1.6,1.6)
    elif kind in ("rabbit","sheep","deer"):
        tail(WHITE,(-2,0,0),(5,5,5),1,angle=.4)
    elif kind in ("horse","cow"):
        width=5 if kind=="horse" else 2
        rail(tail,DARK,(0,0),(-6,-y),0,width,width)
        tail(INK,(-6,-y,0),(width+2,9,width+1),1,angle=-.18)
    else:
        dy=9 if kind=="dog" else -9
        rail(tail,c,(0,0),(-12,dy),0,4.5,5)
        tail(WHITE,(-12,dy,0),(4,5,5),1,angle=.5)
    for side,s in [("Left",-1),("Right",1)]:
        for end,e in [("Front",1),("Rear",-1)]:
            name=end+side
            x,z=e*l*.33,s*w*.31
            d=y*.48
            bend=0 if e>0 else t*.65
            upper=r.joint(name,"Body",(x,y,z))
            leg=DARK if kind=="sheep" else c
            rail(upper,leg,(0,t*.45),(bend,-d),0,t*1.25,t*1.14)
            lower=r.joint(name+"Lower",name,(x+bend,y-d,z))
            foot=CREAM if kind in ("dog","wolf","rabbit") else DARK if kind!="pig" else ROSE
            rail(lower,leg,(0,0),(-bend,-y+d+t*.43),0,t*.85,t*.9)
            lower(foot,(t*.16-bend,-y+d+t*.3,0),(t*1.45,t*.6,t),t*.12)


def bird(r,hen):
    q=1 if hen else .54
    y=11*q
    c=WHITE if hen else "385778"
    p=r.joint("Body",None,(0,y,0),q)
    p(c,(0,0,0),(14,11,10),2)
    p(CREAM if hen else "d76232",(4,-1,0),(8,9,10.3),1)
    t=r.joint("Tail","Body",(-5*q,y+q,0),q)
    t(DARK if hen else BLUE,(-4,2,0),(10,3,8),.5,angle=-.5)
    n=r.joint("Neck","Body",(4*q,y+2*q,0),q)
    n(c,(1,2,0),(6,7,6))
    h=r.joint("Head","Neck",(6*q,y+(7 if hen else 5)*q,0),q)
    h(c,(1,0,0),(8,8,8),1)
    h(SUN,(6,-1,0),(5,2.5,4),.3)
    if hen:
        for i in range(3):
            h(RED,(i*2-1,4,0),(2,4-i*.65,2))
        h(RED,(4,-4,0),(2,4,2))
    for side,s in [("Left",-1),("Right",1)]:
        h(INK,(3,1,4*s),(1.6,2,.6))
        wing=r.joint("Wing"+side,"Body",(0,y+3*q,5*s*q),q)
        wing("efe1c6" if hen else "233958",(-2,-3,s),(11,7,3),1,angle=.18)
        for j in range(3):
            wing(CREAM if hen else "6586ac",(-5+j*3,-5,2.4*s),(2,4,1),angle=-.35)
        leg=r.joint("Leg"+side,"Body",(0,y-4*q,2.5*s*q),q)
        leg(SUN,(0,-3,0),(1.5,7,1.5))
        leg(SUN,(1,-6.5,0),(5,1,2))


if __name__=="__main__":
    for species in [*HERD,"chicken","robin"]:
        rig=Rig()
        if species in HERD:
            mammal(rig,species)
        else:
            bird(rig,species=="chicken")
        Model().export("fauna_"+species,rig.parts)
