"""Build original low-poly GLBs from measured profiles. Python + NumPy.
One indexed primitive per finish. +Y up, front +Z. Units are 1/32 of a voxel.
"""
from pathlib import Path
import json
import struct
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/models"
IRON, RIM, HIDE, BRASS = "39414b", "dfe5e2", "512c23", "dba04b"
METAL = {IRON, RIM, BRASS, "94adbe", "e5ae43", "7a8892", "ce7249", "83909f"}
PALETTES = {
    "leather": ("9c522c", "e8af67", "503125"),
    "iron": ("94adbe", RIM, "38465a"),
    "gold": ("e5ae43", "ffe696", "973f24"),
    "diamond": ("2fb6ba", "acfff0", "19486c"),
}


class Model:
    def __init__(self):
        self.groups = {}

    def face(self, points, color):
        p = np.array(points, dtype=float)
        n = np.cross(p[1]-p[0], p[2]-p[0])
        n /= np.linalg.norm(n)
        verts, normals, indices = self.groups.setdefault(color, ([], [], []))
        start = len(verts)
        verts.extend(p / 32)
        normals.extend([n]*len(p))
        for i in range(1, len(p)-1):
            indices.extend([start, start+i, start+i+1])

    def piece(self, color, pos, dims, bevel=0, taper=1, angle=0):
        # Chamfer the vertical corners, taper the upper edge and rotate about Z.
        a, h, b = np.array(dims)/2
        d = min(bevel, a*.85, b*.85)
        contour = [(-a, -b), (a, -b), (a, b), (-a, b)]
        if d:
            contour = [(-a+d,-b), (a-d,-b), (a,-b+d), (a,b-d),
                       (a-d,b), (-a+d,b), (-a,b-d), (-a,-b+d)]
        c, s = np.cos(angle), np.sin(angle)
        def ring(y, k):
            return [pos + np.array([c*x*k-s*y, s*x*k+c*y, z*k]) for x,z in contour]
        lo, hi = ring(-h, 1), ring(h, taper)
        self.face(lo, color)
        self.face(hi[::-1], color)
        for i in range(len(lo)):
            self.face([lo[i-1], hi[i-1], hi[i], lo[i]], color)

    def export(self, name, parts=None, material_names=None):
        data = bytearray()
        doc = dict(asset={"version":"2.0"}, scene=0, scenes=[{"nodes":[0]}],
                   nodes=[{"mesh":0, "name":name}], meshes=[{"primitives":[]}],
                   materials=[], bufferViews=[], accessors=[])

        def write(rows, index=False):
            arr = np.array(rows, dtype="<u2" if index else "<f4")
            i = len(doc["accessors"])
            doc["bufferViews"].append(dict(buffer=0, byteOffset=len(data), byteLength=arr.nbytes))
            data.extend(arr.tobytes())
            data.extend(bytes(-len(data) % 4))
            doc["accessors"].append(dict(bufferView=i, count=len(arr),
                componentType=5123 if index else 5126, type="SCALAR" if index else "VEC3",
                min=np.atleast_1d(arr.min(axis=0)).tolist(), max=np.atleast_1d(arr.max(axis=0)).tolist()))
            return i

        # Optional articulated hierarchy. Each local mesh rotates about its own origin.
        meshes = [self]
        if parts:
            doc["nodes"] = [{"name": name}]
            doc["meshes"] = []
            meshes = []
            for label, parent, offset, mesh in parts:
                doc["nodes"][parent].setdefault("children", []).append(len(meshes)+1)
                doc["nodes"].append(dict(name=label, mesh=len(meshes),
                                         translation=(np.asarray(offset)/32).tolist()))
                doc["meshes"].append({"primitives":[]})
                meshes.append(mesh)
        for index, mesh in enumerate(meshes):
            for color, (vertices, normals, ids) in mesh.groups.items():
                rgba = [(b/255)**2.2 for b in bytes.fromhex(color)] + [1.]
                gleam = color in METAL
                glass = color == "9fdfda"
                if glass:
                    rgba[3] = .26
                mat = dict(baseColorFactor=rgba, metallicFactor=.45 if gleam else 0,
                           roughnessFactor=.16 if glass else .37 if gleam else .78)
                doc["materials"].append(dict(pbrMetallicRoughness=mat, alphaMode="BLEND" if glass else "OPAQUE"))
                if material_names and color in material_names:
                    doc["materials"][-1]["name"] = material_names[color]
                if color in ("fff2ac", "f78427", "ffd778"):
                    doc["materials"][-1]["emissiveFactor"] = [.68, .24, .045]
                if color in ("ff632d", "42dbff", "65df94", "c485ff"):
                    doc["materials"][-1]["emissiveFactor"] = [v*.55 for v in rgba[:3]]
                doc["meshes"][index]["primitives"].append(dict(material=len(doc["materials"])-1,
                    attributes=dict(POSITION=write(vertices), NORMAL=write(normals)), indices=write(ids, True)))
        doc["buffers"] = [{"byteLength":len(data)}]
        header = json.dumps(doc, separators=(",", ":")).encode()
        header += b" " * (-len(header) % 4)
        with (OUT / (name+".glb")).open("wb") as f:
            f.write(struct.pack("<4sIII4s", b"glTF", 2, 28+len(header)+len(data), len(header), b"JSON"))
            f.write(header + struct.pack("<I4s", len(data), b"BIN\0") + data)


def armor(tier, slot):
    body, edge, under = PALETTES[tier]
    model = Model()
    p = model.piece
    if slot == "helmet":
        p(body, (0,11,0), (17,6,16), 4, .85)
        p(edge, (0,8,0), (17.6,1.2,16.4), 4)
        p(body, (0,5,-4), (17,8,8), 2.4)
        p(under, (0,5,.2), (14,7,11), 2)
        p(edge, (0,6,8), (1.6,5,1))
        for s in [-1,1]:
            p(body, (s*6.6,4,3.8), (3.8,7.6,7), 1.1)
            p(edge, (s*6.2,2.9,7.4), (3,5,.65), angle=s*.18)
            p(BRASS, (s*5.8,8,8.2), (.8,.8,.6))
        if tier == "leather":
            p(under, (0,11.4,0), (2,6,16.3), .3, .87)
        elif tier == "iron":
            p(IRON, (0,3.2,6.7), (10,4,1), .35)
            for x in range(-4,5,2):
                p(body, (x,3.2,7.4), (1.1,4.2,.8))
        else:
            for x in [-6,-3,0,3,6]:
                p(edge,(x,14,5),(1.7,5 if x%6==0 else 3,1.7), .2,.34)
            p(under,(0,10,8),(2,2,.8), angle=.785)
    elif slot == "chestplate":
        p(under,(0,9,0),(16,16,10),2)
        p(body,(0,11,0),(16,10,12),2,1.15)
        p(under,(0,16,0),(10,1.2,8),2)
        p("261e20",(0,16.7,0),(7,.3,6),1.5)
        for i in range(3):
            p(body if i%2==0 else under,(0,2+i*2,0),(17,2.5,12),2,.92)
        p(HIDE,(0,6,0),(17,2.2,12.5),1)
        p(BRASS,(0,6,6.5),(3,2.2,1))
        for s in [-1,1]:
            for i in range(2):
                p(body,(s*(10-i),13+2.4*i,0),(6,3,13),1.7,.83)
                p(edge,(s*(10-i),11.7+2.4*i,0),(6,.55,13.1),1.7)
            p(edge,(s*3.2,11,6.7),(.85,7,.8),angle=-s*.66)
            for x in (3,6):
                p(BRASS,(s*x,6,6.4),(.65,.65,.5))
        p(under,(0,12.6,7),(3,3,1),angle=.785)
        p(edge,(0,12.6,7.6),(1.6,1.6,.5),angle=.785)
    elif slot == "leggings":
        p(HIDE,(0,15,0),(16,3,10),1)
        p(BRASS,(0,15,5),(3,2,1))
        for s in [-1,1]:
            x = s*4.1
            p(under,(x,8,0),(6,14,8),1)
            for y in [8,11,14]:
                p(body,(x,y,0),(7.7,3.5,10),1,.91)
                p(edge,(x,y-1.55,0),(7.8,.55,10.1),1)
            p(body,(x,4,3.7),(6,5,4),1,.85)
            p(BRASS,(x,4,5.7),(1,1,.5),angle=.785)
    else:
        for x in (-4.6,4.6):
            p(HIDE,(x,1,1.8),(8,1.7,14),1)
            p(body,(x,3,1.8),(8,3.2,14),1.1,.89)
            p(body,(x,7,-1),(7,8,8),1,1.1)
            p(under,(x,10,-1),(8,2,9),1)
            p(edge,(x,11,-1),(8.3,.7,9.2),1)
            p("321f1b",(x,11.4,-1),(6,.18,7),.7)
            p(HIDE,(x,5.2,-1),(7.7,1.5,9),1)
            p(BRASS,(x,5.2,3.6),(2,1.5,.6))
            p(edge,(x,3.3,7.3),(7.8,2.6,3.3),.9,.88)
    model.export(tier+"_"+slot)


def ingot(kind, color):
    m = Model()
    m.piece(IRON,(0,.32,0),(17,.64,8),1)
    m.piece(color,(0,2.2,0),(17,3.7,8),1,.83)
    for s in [-1,1]:
        m.piece(IRON,(s*1.1,4.07,0),(.6,.12,3.4),.1)
    m.piece(IRON,(0,4.08,0),(2.2,.12,.58))
    m.export(kind+"_ingot")


def joinery(name):
    m = Model()
    p = m.piece
    door = name.endswith("door")
    shutter = name == "oak_shutter"
    height = 64 if door else 32
    # Fill the opening from the left jamb, origin on the hinge axis.
    for x in (1.45,30.55):
        p("61371e",(x,height/2,0),(2.9,height,4))
    for y in (1.5,height-1.5):
        p("754726",(16,y,0),(26.2,3,4))
    if door or shutter:
        for i in range(7):
            x = 4.75 + 3.75*i
            finish = ["924f27","a15e33","894925"] if name != "iron_door" else ["566472", "7a8892", "616f7d"]
            p(finish[i%3],(x,height/2,0),(3.75,height-6,2.8),.31)
            for side in (1,-1):
                p(IRON if name == "iron_door" else "733f24",(x+.7, height*(.42+i%3*.08),side*1.41),
                  (.16,height*(.35+i%4*.065),.08),angle=.009)
        if name == "oak_door" or shutter:
            p("69381d",(16,height/2,1.9),(2.6,np.hypot(24,height-17),1),angle=-np.arctan2(24,height-17))
        if name == "iron_door":
            for x in (5,27):
                p(IRON,(x,32,0),(2,58,4))
        for y in (7,height-7, height/2) if name=="iron_door" else (7,height-7):
            p(IRON,(13.8,y,0),(27.6,2.6,4.9))
            p("7a8892",(1,y,0),(2,4,5.5),.55)
            for x in [4,12,22,26]:
                p("7a8892",(x,y,2.6),(.9,.9,.6),.15)
        p(IRON,(26,height/2,1.9),(4,5,1.9),.5)
        for a in np.arange(8)*np.pi/4:
            p(BRASS,(26+1.7*np.cos(a),height/2-1+1.7*np.sin(a),3.3),(.7,1.6,.9),angle=a)
    else:
        p("9fdfda",(16,16,0),(26.3,26.3,.3))
        for s in (-1,1):
            for offset in (-18,-9,0,9,18):
                span = 26-abs(offset)
                p(IRON,(16+offset/2,16+s*offset/2,0),(.55,span*2**.5,.86),angle=s*np.pi/4)
        p("633618",(16,16,0),(1.8,26,3))
        p("ac7041",(16,1,0),(32,2,6),.5)
    m.export(name)



def station(name):
    m = Model()
    p = m.piece
    oak, dark, honey = "90522a", "593321", "b87942"
    if name == "smithing_anvil":
        for z in [-5,5]:
            p(dark,(0,2,z),(28,4,7),1)
        p(IRON,(0,6,0),(23,5,16),1.5,.7)
        p("566472",(0,12,0),(12,10,10),1,.85)
        p(IRON,(0,17,0),(12,5,10),1,1.75)
        p("7a8892",(-3,21,0),(23,4,13),1)
        for i in range(4):
            p("7a8892",(9+i*2,21+i*.25,0),(2.4,4-i*.6,10-i*2),.5)
        p(IRON,(-11,23.04,2),(2.4,.12,2.4))
    elif name == "charcoal_furnace":
        rock = ["655f5a","78736d","827b6d","544f4b"]
        p("241c1a",(0,13,-4),(29,26,19))
        for i in range(5):
            for s in [-1,1]:
                p(rock[(i+s)%4],(s*11,3+i*5.8,0),(9,5.8,30),.7)
            if i in (0,3,4):
                p(rock[i%4],(0,3+i*5.8,0),(13,5.8,30),.55)
        p(IRON,(0,28,0),(31,2,31),1)
        p(IRON,(0,30,0),(20,3,20),1,.85)
        p("201f23",(0,31.6,0),(13,.25,13))
        for i in range(-2,3):
            p("c95125",(i*2.3,6.6,10),(2,1.4,6),.3)
            p(IRON,(i*2.7,9,14.7),(.8,7,1))
        p(IRON,(0,12.5,14.7),(14,1.2,1.4))
    elif name == "oak_chest":
        for i in range(4):
            p(oak if i%2 else honey,(0,2.5+i*4.8,0),(30,4.8,18),.62)
        p(dark,(0,15,0),(30.6,1.2,18.5))
        p(oak,(0,21,0),(30,4,18),.9,.86)
        for x in (-11,11):
            p(IRON,(x,10,0),(2.8,20,19))
            p(IRON,(x,21,0),(2.8,4.3,19),.4,.87)
            for y in (3,13,18):
                p(BRASS,(x,y,9.6),(1,1,.6))
        p(BRASS,(0,14,9.8),(5.2,6,1.3),.4)
        p(IRON,(0,14,10.6),(1.3,2.6,.6))
    else:
        for s in [-1,1]:
            for t in [-1,1]:
                p(dark,(s*11,12,t*10),(4,24,4),.38)
            p(oak,(0,8,s*10),(25,3,3))
            p(IRON,(s*11,22,12.2),(2,2,1),.45)
        for i in range(5):
            p(honey if i%2 else oak,(0,25,i*6-12),(32,4,6),.48)
        p(dark,(-6,27.3,0),(15,.6,18))
        for i in (-6,0,6):
            p(honey,(-6,27.7,i),(14,.25,.5))
        for i in (-2,4):
            p(honey,(-7+i,27.7,0),(.5,.25,17))
        p(dark,(7,28,0),(1.4,1.5,17))
        p(IRON,(7,29,6),(8,3,3),.54)
        p(BRASS,(7,29,6),(1.7,3.2,3.2))
    m.export(name)



if __name__ == "__main__":
    for name in ('crafting_table', 'charcoal_furnace', 'smithing_anvil', 'oak_chest'):
        station(name)
    for tier in PALETTES:
        for slot in ("helmet","chestplate","leggings","boots"):
            armor(tier,slot)
    for key, color in zip(("iron","gold","copper","steel"),("94adbe","e5ae43","ce7249","83909f")):
        ingot(key,color)
    for name in ("oak_door","iron_door","leaded_window","oak_shutter"):
        joinery(name)
