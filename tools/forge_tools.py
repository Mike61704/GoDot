"""Build original voxel tools as self-contained GLBs. No dependencies.
Run explicitly to regenerate the set. Never replaces the original iron pickaxe.
Axes are Godot right/up/back. Grip is exported as an empty child node.
"""
from pathlib import Path
from struct import pack
import json

OUT = Path(__file__).resolve().parents[1] / "assets" / "models"
# Socket, shadow, body, bevel, edge, glint
TIERS = {
    "wooden": "47281d 704127 995b31 ba7944 e19e5b f8c885",
    "stone": "36323b 4c4851 6f6c76 8f8c92 b5b3af dedbd0",
    "iron": "354051 566578 8a9bad b6c5d0 e1edf0 f8ffff",
    "golden": "723712 ac5914 e59319 fbbf33 ffe477 fff6be",
    "diamond": "103542 086266 099c9d 23d1c7 82f8e0 dcfff4",
}
WOOD = "40241e 663721 8d4e29 af6a36 cd8b4c ecad65".split()
BRASS = "f3ad4e"
DARK = "42272a"


class Tool:
    def __init__(self, tier):
        self.tier = tier
        self.p = TIERS[tier].split()
        self.cells = {}
        self.grip = 6

    def box(self, x0, x1, y0, y1, depth, color):
        for x in range(x0, x1):
            for y in range(y0, y1):
                for z in range(-depth, depth):
                    self.cells[x, y, z] = color

    def band(self, y, color, width=2):
        self.box(-width, width, y, y+1, width, color)

    def handle(self, top):
        self.box(-1, 1, 0, top, 1, WOOD[3])
        for y in range(top):
            self.box(-1, 0, y, y+1, 1, WOOD[2] if y % 9 else WOOD[1])
        self.band(0, WOOD[0])
        self.band(1, self.p[3])
        for y in range(2, 11):
            self.band(y, WOOD[1 + (y % 3 == 0)], 1)
        self.band(11, WOOD[0], 1)
        self.band(12, WOOD[4], 1)

    def socket(self, y):
        p = self.p
        self.band(y-2, DARK, 1)
        self.band(y-1, WOOD[4] if self.tier == "wooden" else BRASS, 1)
        self.box(-2, 2, y, y+5, 2, p[1])
        self.box(-2, 2, y+5, y+6, 2, p[3])
        self.box(-1, 1, y+2, y+4, 3, p[5] if self.tier == "diamond" else WOOD[4])
        self.box(-1, 1, y+6, y+7, 1, WOOD[4])

    def pickaxe(self):
        self.handle(28)
        for i in range(2,16):
            top = 31 - int((i-2)**2 / 21)
            width = 5 if i < 7 else 4 if i < 11 else 3 if i < 14 else 2
            for x in [i, -i-1]:
                for j in range(width):
                    shade = 4 if j == 0 else 1 if j == width-1 else 2
                    if i >= 12:
                        shade = 5 if j == 0 else 3
                    self.box(x, x+1, top-j, top-j+1, 1, self.p[shade])
        self.socket(26)

    def axe(self):
        self.handle(27)
        p = self.p
        # Flared, bearded blade, a steel poll and a two-voxel cutting bevel.
        for i in range(2,14):
            top = 30 + (i > 5) + (i > 8) - max(0, i-11)
            low = 26 - max(0, i-4) + 2*max(0, i-10)
            for y in range(low, top+1):
                shade = 1 if y == low else 3 if y == top else 2
                if i >= 11 or (i >= 9 and y <= low+1):
                    shade = 5 if i == 13 or y == top else 4
                elif y-i in [16,17] and i > 4:
                    shade = 3
                self.box(-i-1, -i, y, y+1, 1, p[shade])
        self.box(2, 6, 26, 31, 1, p[2])
        self.box(5, 7, 26, 31, 1, p[3])
        self.box(2, 7, 30, 31, 1, p[4])
        self.socket(25)

    def shovel(self):
        self.handle(24)
        p = self.p
        for y, w in enumerate([2,4,6,7,7,7,7,7,7,7,6,6,5,4,3,2], 21):
            for x in range(-w,w):
                edge = min(x+w,w-1-x)
                shade = 4 if edge == 0 else 1 if edge == 1 else 2
                if y >= 32:
                    shade = 5 if edge == 0 else 3
                if x in [-1,0] and y < 31:
                    shade = 3
                self.box(x,x+1,y,y+1,2 if edge == 0 and y < 32 else 1,p[shade])
        self.band(19, DARK, 1)
        self.band(20, BRASS, 1)
        self.box(-2,2,21,25,2,p[1])
        self.box(-1,1,22,24,3,p[4])

    def sword(self):
        self.handle(14)
        p = self.p
        for y in range(14,39):
            w = min(4, 39-y)
            for x in range(-w,w):
                edge = min(x+w,w-1-x)
                shade = (5 if x < 0 else 4) if edge == 0 else (3 if x < 0 else 2)
                if x in [-1,0] and y < 33:
                    shade = 1 if y < 32 else 2
                if y-x in [20,21,29] and edge > 0:
                    shade += 1
                self.box(x,x+1,y,y+1,1,p[shade])
        self.box(-7,7,12,14,2,p[1])
        self.box(-7,7,14,15,2,p[3])
        for x in [-8,6]:
            self.box(x,x+2,13,16,2,p[4])
        self.box(-2,2,11,16,3,p[0])
        self.box(-1,1,12,15,4,p[4])
        self.band(0,p[2])
        self.band(1,p[4])

    def bow(self):
        self.grip = 20
        self.box(-1,1,14,26,1,WOOD[1])
        for y in [14,15,24,25]:
            self.band(y,BRASS if y in [15,24] else DARK)
        for sign in [-1,1]:
            for i in range(6,20):
                y = 20+i if sign > 0 else 19-i
                x = round(10*((i-6)/13)**1.8)
                self.box(x-1,x+2,y,y+1,1,WOOD[2])
                self.box(x-1,x,y,y+1,1,WOOD[4])
                if i in [12,17,19]:
                    self.box(x-1,x+2,y,y+1,1,BRASS)
        for y in range(40):
            self.cells[10,y,0] = "d9c7ae"

    def save(self, name):
        # Cull internal faces. Duplicate vertices at hard edges for flat normals.
        groups = {}
        for pos, color in self.cells.items():
            verts, normals, indices = groups.setdefault(color, ([],[],[]))
            for axis in range(3):
                for sign in (-1,1):
                    n = [0,0,0]
                    n[axis] = sign
                    if tuple(v+d for v,d in zip(pos,n)) in self.cells:
                        continue
                    start = len(verts)
                    for u,v in [(0,0),(1,0),(1,1),(0,1)]:
                        q = list(pos)
                        q[axis] += int(sign > 0)
                        q[(axis+1)%3] += u
                        q[(axis+2)%3] += v
                        verts.append(q)
                        normals.append(n)
                    order = (0,1,2,0,2,3) if sign > 0 else (0,2,1,0,3,2)
                    indices.extend(start+i for i in order)
        data, views, access = bytearray(), [], []
        primitives, materials = [], []
        for color, (verts,normals,indices) in groups.items():
            if not verts:
                continue
            offset = len(access)
            for rows in [verts,normals,indices]:
                idx = rows is indices
                buf = b"".join(pack("<H",v) if idx else pack("<3f",*v) for v in rows)
                views.append(dict(buffer=0,byteOffset=len(data),byteLength=len(buf),target=34963 if idx else 34962))
                data.extend(buf)
                access.append(dict(bufferView=len(views)-1,componentType=5123 if idx else 5126,
                                   count=len(rows),type="SCALAR" if idx else "VEC3"))
            access[offset].update(min=list(map(min,zip(*verts))),max=list(map(max,zip(*verts))))
            rgb = [int(color[i:i+2],16)/255 for i in (0,2,4)]
            linear = [v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in rgb]
            primitives.append(dict(attributes=dict(POSITION=offset,NORMAL=offset+1),
                                   indices=offset+2,material=len(materials)))
            materials.append(dict(name="tint_"+color,pbrMetallicRoughness=dict(
                baseColorFactor=linear+[1],metallicFactor=0,roughnessFactor=.76)))
        gltf = dict(asset=dict(version="2.0", generator="VoxelCraft tool forge"),
                    scene=0,scenes=[dict(nodes=[0])],
                    nodes=[dict(name=name,mesh=0,children=[1]),dict(name="Grip",translation=[0,self.grip,0])],
                    meshes=[dict(primitives=primitives)],
                    materials=materials,
                    buffers=[dict(byteLength=len(data))],bufferViews=views,accessors=access)
        header = json.dumps(gltf,separators=(",",":")).encode()
        header += b" " * (-len(header)%4)
        data.extend(bytes(-len(data)%4))
        (OUT / (name+".glb")).write_bytes(pack("<4sIIII",b"glTF",2,28+len(header)+len(data),len(header),0x4e4f534a)
                                          +header+pack("<II",len(data),0x004e4942)+data)


if __name__ == "__main__":
    for tier in TIERS:
        for kind in ["pickaxe","axe","shovel","sword"]:
            if tier == "iron" and kind == "pickaxe":
                continue
            tool = Tool(tier)
            getattr(tool,kind)()
            tool.save(tier+"_"+kind)
    bow = Tool("wooden")
    bow.bow()
    bow.save("bow")
