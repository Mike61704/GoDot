"""Castle kit. Floor pivots, +Z front, 32 design units per metre."""
from frontier_models import Model, ROOT, IRON, BRASS, np, json
from adventuring import plate
from fittings import DARK, OAK, LIGHT, PLANK, rail, STEEL, RED, GOLD
from trades import ring

NAMES = (
    "Curtain Wall", "Arrow Slit", "Battlement", "Wall Coping", "Stone Corbel", "Buttress",
    "Gate Arch", "Portcullis", "Drawbridge", "Keep Doors", "Arched Window", "Rose Window",
    "Slate Roof", "Tile Roof", "Slate Ridge", "Timber Gable", "Tower Spire", "Chimney",
    "Castle Steps", "Vault Stair", "Round Pillar", "Square Pier", "Carved Frieze", "Lion Crest",
)
ASH = ("918d88","a6a29a","888583","999590","aba698")
TRIM, SHADE = "c8bfab","605d61"
SLATE = ("344559","4b6075","405469","536c82")


def course(p,x,y,w,h,d,i,z=0):
    p(ASH[i%5],(x,y,z),(w,h,d),.42)


def wall(m,k):
    p=m.piece
    if k<2:
        for j in range(4):
            edges = [-16,-8,8,16] if j%2 else [-16,0,16]
            if k and j in (1,2):
                edges=[-16,-2,2,16]
            for i,(a,b) in enumerate(zip(edges,edges[1:])):
                if k and j in (1,2) and i==1:
                    continue
                course(p,(a+b)/2,4+j*8,b-a,8,32-(i+j)%3*.45,i+2*j)
        if k:
            for y in (7,25):
                p(TRIM,(0,y,16),(14,2,2),.4)
    elif k==2:
        for j in range(2):
            course(p,0,4+j*8,32,8,15+j,2*j)
        course(p,0,22,18,12,16,1)
        p(TRIM,(0,30,0),(20,4,18),.6)
    elif k==3:
        for y,h,d,tone in [(2,4,28,SHADE),(5,2,32,TRIM),(9,6,30,ASH[1])]:
            p(tone,(0,y,0),(32,h,d))
    elif k==4:
        for i in range(4):
            p(ASH[i],(0,4+i*8,i*3-9),(12+i*3,8,8+i*6),.6)
        p(TRIM,(0,30,0),(24,4,32),.8)
    else:
        for i in range(8):
            d=32-6*(i//2)
            course(p,0,4+i*8,24-i,8,d,i,d/2-16)
            if i%2:
                p(TRIM,(0,i*8+7,-16+d/2),(27-i,2,d+2),.5)


def arch(m,large):
    p=m.piece
    r,R,y,d,n=(36,48,48,32,15) if large else (11,16,48,12,9)
    for s in (-1,1):
        for j in range(4):
            course(p,s*(r+R)/2,6+12*j,R-r,12,d,j)
        p(TRIM,(s*(r+R)/2,y-2,0),(R-r+2,4,d+2),.4)
    for i in range(n):
        a,b=np.pi*i/n,np.pi*(i+1)/n
        key=i==n//2
        pts=[(v*np.cos(t),y+v*np.sin(t)) for t,v in [(a,r),(a,R),(b,R),(b,r)]]
        plate(m,TRIM if key else ASH[i%5],pts,0,d+(3 if key else i%2))
    if not large:
        p(TRIM,(0,2,0),(32,4,16),.5)
        for i in range(-2,3):
            h=47+np.sqrt(121-(4*i)**2)
            p(IRON,(4*i,h/2,0),(1,h,2))
        for j in range(1,5):
            p(IRON,(0,11*j,0),(23,1,2.2))
        plate(m,"9fdfda",[(-11,2),(11,2),(11,48),(7,56),(0,59),(-7,56),(-11,48)],-2,1)


def entry(m,k):
    p=m.piece
    if k in (6,10):
        arch(m,k==6)
    elif k==7:
        for i in range(-4,5):
            x=8*i
            h=47+np.sqrt(36**2-(abs(x)+2)**2)
            p(IRON,(x,(h+6)/2,0),(3.6,h-6,4),.6)
            plate(m,STEEL,[(x-3,7),(x,0),(x+3,7)],0,4)
        for j in range(6):
            n=4 if j<4 else 3 if j==4 else 2
            p(STEEL,(0,14+j*12,2),(n*16+6,3,3))
            for i in range(-n,n+1):
                p(BRASS,(8*i,14+j*12,4),(1.7,1.7,1))
    elif k==8:
        for i in range(12):
            p(PLANK[i%4],(0,6,8*i-44),(72,4,7.95),.48)
        for s in (-1,1):
            p(DARK,(30*s,2,0),(8,4,96))
            p(IRON,(31*s,9,0),(4,2,96))
            for j in range(6):
                p(BRASS,(31*s,10,16*j-40),(2,1,2))
            for z in (-42,42):
                p(IRON,(32*s,12,z),(6,6,5),1)
    elif k==9:
        for s in (-1,1):
            for j in range(6):
                x=3+6*j
                h=48+np.sqrt(36**2-x*x)
                p(PLANK[j%4],(s*x,h/2,0),(5.96,h,6),.42)
            for y in (12,43,61):
                p(IRON,(s*19,y,4),(29,4,2))
                for x in (8,19,30):
                    p(BRASS,(s*x,y,5.5),(2,2,1),.4)
            ring(p,7*s,32,6,4,1.6,2,BRASS)
            p(IRON,(s*7,36,4),(4,4,4))
    else:
        ring(p,0,16,0,14,4,7,TRIM,16)
        for i in range(12):
            a,b=i*np.pi/6,(i+1)*np.pi/6
            plate(m,[RED,"336492","328c84"][i%3],[(0,16),(13*np.cos(a),16+13*np.sin(a)),(13*np.cos(b),16+13*np.sin(b))],0,1)
            rail(p,IRON,(0,16),(13*np.cos(a),16+13*np.sin(a)),0,1,2)
        ring(p,0,16,1,5,1.5,3,GOLD,8)
        p(GOLD,(0,16,2),(4,4,2),angle=.785)


def roof(m,k):
    p=m.piece
    if k in (12,13):
        palette=SLATE if k==12 else ("963c32","b75037","c06543","ad4938")
        plate(m,DARK,[(-16,0),(16,32),(16,35),(-16,3)],0,32)
        for j in range(4):
            for i in range(4):
                x=-12+j*8
                plate(m,palette[(3*i+j)%4],[(x-4,x+15),(x+4,x+23),(x+4,x+26),(x-4,x+20)],8*i-12,7.99)
    elif k==14:
        for j in range(4):
            for s in (-1,1):
                plate(m,SLATE[j],[(12*s,0),(0,12),(0,16),(12*s,4)],8*j-12,8)
    elif k==15:
        plate(m,"e5cfa6",[(-32,0),(32,0),(0,32)],0,6)
        for s in (-1,1):
            rail(p,DARK,(0,31),(s*31,1),3,3,4)
            rail(p,OAK,(0,1),(s*15,15),3,2,3)
        p(DARK,(0,16,3),(3,32,5))
        p(OAK,(0,2,3),(64,4,4))
    elif k==16:
        for j in range(8):
            w=96-11*j
            p(SLATE[j%4],(0,j*12+6,0),(w,12,w),.6,(w-14)/w)
        p(BRASS,(0,98,0),(4,14,4))
        p(GOLD,(0,105,0),(6,6,6),1.2)
    else:
        for j in range(6):
            for s in (-1,1):
                p(["963c32","c06543","ad4938"][(j+s)%3],(s*5,4+j*8,0),(10,8,18),.45)
        p(SHADE,(0,48,0),(24,4,22))
        for s in (-1,1):
            p(TRIM,(0,52,s*9),(24,4,4))
            p(TRIM,(s*10,52,0),(4,4,14))


def trim(m,k):
    p=m.piece
    if k in (18,19):
        for j in range(8):
            x=28-j*8
            h=4+j*4
            course(p,x,h/2,8,h,32,j)
            p(TRIM,(x,h-.5,0),(8,1,32.3))
        if k==19:
            for s in (-1,1):
                rail(p,DARK,(-28,55),(28,27),s*15,3,3)
                for j in range(0,8,2):
                    p(OAK,(28-j*8,16+j*4,s*15),(3,24,3))
    elif k in (20,21):
        for j in range(6):
            p(ASH[j%5],(0,12+8*j,0),(18,8,18),5.2 if k==20 else .7)
        for y in (2,62,6,58):
            w=28 if y in (2,62) else 23
            p(TRIM if w==28 else SHADE,(0,y,0),(w,4,w),.8)
        if k==21:
            for s in (-1,1):
                p(TRIM,(s*6,32,9),(2,48,2))
    elif k==22:
        p(SHADE,(0,8,0),(32,16,8))
        for y in (2,14):
            p(TRIM,(0,y,0),(32,4,12))
        for i in range(4):
            p(ASH[i],(8*i-12,8,4),(5,5,3),angle=.785)
            p(GOLD,(8*i-12,8,6),(2,2,1),angle=.785)
    else:
        plate(m,RED,[(-14,31),(14,31),(14,11),(0,0),(-14,11)],0,4)
        ring(p,0,17,3,9,4,4,GOLD,10)
        p(LIGHT,(0,17,5),(14,14,5),2,.78)
        for s in (-1,1):
            p(GOLD,(s*6,24,5),(4,4,3),angle=.785)
            p(IRON,(s*3,18,8),(3,1.6,2),angle=.28*s)
            p(TRIM,(s*2,13,8),(4,4,3),1)
        p(DARK,(0,15,10),(4,3,2),.4,1.4)


def build():
    for k,name in enumerate(NAMES):
        m=Model()
        fn=wall if k<6 else entry if k<12 else roof if k<18 else trim
        fn(m,k)
        stem=name.lower().replace(" ","_")
        path=ROOT/"items"/(stem+".json")
        row=dict(id=586+k,name=name,category="castle",stack=64,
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
