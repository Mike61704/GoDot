"""Rebuild the 5.6 inventory pixel art with Pillow. Coordinates in local tool space."""

from math import cos, radians, sin
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


def ramp(s):
    return ["#" + c for c in s.split()]


wood = ramp("381c1b 6a3321 9b4e29 c97b3e eba755 ffda89 fff3ba")
stone = ramp("252435 39394b 565265 79717a 9d9492 c5bdad ece5ce")
iron = ramp("19223a 2c3b57 506787 829fbb b5d0dd e0f3f9 fffff7")
gold = ramp("4e231e 88421c bd6922 ec9f2e ffc954 ffe88c fffde1")
ice = ramp("112759 124a7b 057f9c 10babb 4decd5 a0fff0 f4ffff")
red = ramp("410f27 731931 a82736 d6413a f96044 ffa574 fff8d4")
leaf = ramp("0e2933 0c5049 088454 24bd65 71ee76 cafa8a f7fff0")
ink = "#160f1b"


def canvas(angle=0, scale=1):
    global image, pen, c, s
    image = Image.new("RGBA", (64, 64))
    pen = ImageDraw.Draw(image)
    c, s = scale * cos(radians(angle)), scale * sin(radians(angle))


def pt(x, y):
    return round(31.5 + x * c - y * s), round(31.5 + x * s + y * c)


def poly(color, *xy):
    pen.polygon([pt(x, y) for x, y in zip(xy[::2], xy[1::2])], color)


def line(color, *xy, w=1):
    pen.line([pt(x, y) for x, y in zip(xy[::2], xy[1::2])], color, w)


def box(color, x, y, r, b):
    poly(color, x, y, r, y, r, b, x, b)


def stud(x, y, r, m):
    for radius, color in [(r + 1, ink), (r, m[2]), (r - 1, m[4])]:
        poly(color, x, y - radius, x + radius, y, x, y + radius, x - radius, y)
    line(m[6], x - r + 1, y, x, y - r + 1)
    line(m[1], x, y + r, x + r, y)


def band(y, r, m, h=3):
    box(ink, -r, y - 1, r, y + h)
    box(m[2], -r, y, r, y + h - 1)
    box(m[4], -r, y, r // 3, y + h - 1)
    line(m[6], -r, y, 0, y)
    line(m[5], -r + 1, y, -r + 1, y + h - 1)


def grip(start, end, m):
    box(wood[0], -4, start, 4, end)
    for y in range(start, end - 2, 4):
        poly(wood[2], -4, y + 2, 3, y, 4, y + 2, -4, y + 5)
        line(wood[4], -4, y + 2, 1, y + 1, w=2)
    band(start - 2, 5, m)
    band(end - 1, 5, m)


def save(name):
    # Single ink contour and a deep lower bevel, no blurred halo.
    alpha = image.getchannel("A")
    edge = alpha.filter(ImageFilter.MaxFilter(3))
    out = Image.new("RGBA", image.size)
    out.paste(ink, (0, 1, 64, 65), edge)
    out.paste(ink, (0, 0, 64, 64), edge)
    out.alpha_composite(image)
    assert all(0 < n < 64 for n in out.getbbox()), (name, out.getbbox())
    out.save(Path("assets/icons") / (name + ".png"))


def sword(name, m, tier):
    canvas(45)
    trim = [wood, iron, gold, iron, gold][tier]
    grip(17, 32, trim)
    stud(0, 34, 5, trim)
    stud(0, 34, 2, m)
    # Point, broad bevels, shadowed fuller and inlaid maker's mark.
    r = [6, 7, 6, 7, 8][tier]
    poly(m[2], 0, -39, r, -26, r, 12, -r, 12, -r, -26)
    poly(m[5], 0, -39, 0, 11, -r, 11, -r, -26)
    poly(m[4], 0, -35, 0, 10, -r + 2, 10, -r + 2, -24)
    poly(m[3], 0, -34, r - 2, -23, r - 2, 9, 0, 9)
    poly(m[1], 0, -25, 1, -18, 1, 6, 0, 9, -1, 6, -1, -18)
    line(m[6], 0, -39, -r, -26, -r, -9)
    line(m[5], r, -25, r, 9)
    for y in (-16, -12, 3):
        line(m[6], -r, y, -2, y - 4)
    if tier == 0:
        line(m[2], 3, -19, 2, -10, 3, 3)
    if tier == 1:
        for y in (-23, -8, 1):
            poly(m[1], -7, y, -4, y + 2, -7, y + 5)
    if tier >= 2:
        stud(0, 3, 2, trim)
    for side in (-1, 1):
        x = side * (14 + tier)
        y = 12 - tier * 2
        poly(trim[0], 0, 10, x, y - 2, x, y + 5, side * 8, 16, 0, 18)
        poly(trim[3], 0, 10, x, y - 2, x, y + 2, side * 8, 14, 0, 15)
        line(trim[6], 0, 10, x, y - 2, w=2)
        stud(x, y, 3, trim)
    stud(0, 13, 7, trim)
    stud(0, 13, 4, [wood, stone, red, red, ice][tier])
    save(name + "_sword")


def haft(m, top, bottom=35):
    box(wood[0], -4, top, 4, bottom)
    box(wood[2], -4, top, 2, bottom)
    box(wood[3], -4, top, -1, bottom)
    line(wood[5], -4, top, -4, bottom)
    line(wood[1], 0, top + 5, 1, 2, 0, 10)
    grip(12, bottom - 1, m)
    band(top, 5, m)


def tools(name, m, tier):
    trim = [wood, iron, gold, iron, gold][tier]
    for kind in ("axe", "pickaxe", "shovel"):
        canvas(45, 0.89)
        haft(trim, -29 if kind != "shovel" else -12, 22 if kind == "shovel" else 35)
        if kind == "axe":
            # A swept beard, a short poll and a contrasting steel cutting edge.
            b = 3 + tier * 2
            poly(
                m[1],
                -11,
                -27,
                8,
                -27,
                14,
                -25,
                20,
                -20,
                26,
                -19,
                28,
                -8,
                26,
                1,
                20,
                b,
                16,
                0,
                10,
                -8,
                4,
                -10,
                -11,
                -13,
            )
            poly(m[3], -11, -27, 8, -27, 18, -20, 23, -18, 22, -7, 19, 0, 12, -11, -11, -16)
            poly(m[4], -11, -27, 8, -27, 17, -20, 11, -18, -11, -23)
            poly(m[5], 20, -20, 26, -19, 28, -8, 26, 1, 20, b, 23, -8)
            line(m[6], 26, -19, 28, -8, 26, 1, 20, b, w=2)
            line(m[6], -11, -27, 8, -27, 14, -23, w=2)
            line(m[1], 9, -20, 16, -17, 19, -10, 14, -13, w=2)
            line(m[5], 10, -21, 17, -18, 19, -12)
            box(m[2], -11, -26, -8, -14)
            line(m[5], -11, -26, -11, -14, w=2)
        elif kind == "pickaxe":
            for d in (-1, 1):
                k = (3 + tier) * d
                poly(
                    m[1],
                    0,
                    -29,
                    15 * d,
                    -25,
                    26 * d,
                    -16,
                    32 * d,
                    -5,
                    34 * d,
                    4,
                    23 * d,
                    -6,
                    13 * d,
                    -11,
                    k,
                    -12,
                    0,
                    -10,
                )
                poly(
                    m[3],
                    0,
                    -29,
                    15 * d,
                    -25,
                    26 * d,
                    -16,
                    32 * d,
                    -5,
                    34 * d,
                    4,
                    25 * d,
                    -8,
                    14 * d,
                    -16,
                    0,
                    -18,
                )
                poly(
                    m[5], 0, -29, 15 * d, -25, 26 * d, -16, 32 * d, -5, 24 * d, -13, 14 * d, -20, 0, -23
                )
                line(m[6], 0, -29, 15 * d, -25, 26 * d, -16, 32 * d, -5, 34 * d, 4, w=2)
                line(m[4], 10 * d, -16, 19 * d, -12, 24 * d, -7)
                if tier >= 2:
                    line(trim[1], 11 * d, -25, 8 * d, -13, w=3)
                    line(trim[5], 12 * d, -25, 9 * d, -13, w=2)
        else:
            # D-shaped ash grip, central rib, two tread plates.
            for d in (-1, 1):
                line(wood[1], d * 3, 22, d * 10, 31, d * 10, 34, w=5)
                line(wood[4], d * 3, 22, d * 10, 31, d * 10, 34, w=2)
            band(32, 10, wood, 4)
            band(20, 5, trim)
            r = 13 + tier // 2
            poly(m[2], 0, -39, r, -27, r, -10, -r, -10, -r, -27)
            poly(m[4], 0, -39, 0, -11, -r, -11, -r, -27)
            for d in (-1, 1):
                poly(m[5], 0, -39, d * r, -27, d * r, -13, d * (r - 3), -25, 0, -34)
                line(m[6], 0, -39, d * r, -27, d * r, -18, w=2)
                line(m[0], d * 4, -13, d * r, -13, w=3)
                line(m[5], d * 4, -13, d * r, -13)
            poly(m[1], 0, -32, 5, -12, 4, -6, -4, -6, -5, -12)
            poly(m[5], 0, -32, 0, -8, -4, -8)
            band(-8, 5, trim)
            stud(0, -11, 3, trim)
        if kind != "shovel":
            box(m[0], -6, -28, 6, -11)
            box(m[2], -5, -27, 5, -12)
            line(m[5], -5, -27, -5, -12, w=2)
            band(-29, 6, trim)
            band(-12, 6, trim)
            stud(0, -20, 4, trim)
            if tier >= 2:
                stud(0, -20, 2, ice if tier == 4 else red)
        save(("wooden" if name == "wood" and kind == "pickaxe" else name) + "_" + kind)


def ranged():
    for name in ("arrow", "bow", "crossbow"):
        cross = name == "crossbow"
        canvas(21 if cross else 45, 0.82 if cross else 0.94)
        if name != "arrow":
            y = -14 if cross else -12
            reach = 30 if cross else 36
            for d in (-1, 1):
                x = d * reach
                line(iron[4], x, 1, 0, 12 if cross else 23, w=2)
                poly(
                    wood[0],
                    0,
                    y - 5,
                    d * 15,
                    y - 4,
                    d * 24,
                    y + 2,
                    x,
                    1,
                    x,
                    5,
                    d * 24,
                    y + 12,
                    d * 14,
                    y + 6,
                    0,
                    y + 5,
                )
                poly(
                    wood[3],
                    0,
                    y - 5,
                    d * 15,
                    y - 4,
                    d * 24,
                    y + 2,
                    x,
                    1,
                    d * 24,
                    y + 7,
                    d * 14,
                    y + 1,
                    0,
                    y + 2,
                )
                line(wood[5], 0, y - 5, d * 15, y - 4, d * 24, y + 2, x, 1, w=2)
                line(wood[4], 0, y + 4, d * 14, y + 5, d * 24, y + 10, x, 4)
                for k in (12, 16):
                    line(gold[1], d * k, y - 4, d * (k - 3), y + 5, w=4)
                    line(gold[5], d * k, y - 4, d * (k - 3), y + 5, w=2)
                stud(x, 2, 3, gold)
            band(y - 6, 8, iron, 12)
            if cross:
                line(iron[3], -27, -5, -16, -13, 0, -16, 16, -13, 27, -5, w=5)
                line(iron[6], -27, -6, -16, -14, 0, -17, 16, -14, 27, -6, w=2)
        if cross:
            poly(wood[1], -6, -24, 6, -24, 7, 30, 4, 34, -5, 34, -9, 30, -6, 18)
            box(wood[3], -6, -24, 2, 32)
            line(wood[5], -6, -23, -6, 18, -9, 30, w=2)
            box(iron[0], -3, -24, 3, 10)
            band(29, 7, gold, 4)
            band(10, 7, iron)
            stud(0, 20, 5, gold)
            stud(0, 20, 2, red)
            line(iron[4], 6, 11, 12, 12, 12, 17, 7, 20, w=2)
        end = 10 if cross else (23 if name == "bow" else 33)
        box(wood[1], -2, -24, 2, end)
        line(wood[5], -1, -24, -1, end, w=2)
        for d in (-1, 1):
            poly(red[2], 0, end - 14, d * 7, end - 9, d * 7, end + 1, 0, end - 3)
            line(red[5], 0, end - 14, d * 7, end - 9, d * 7, end - 5, w=2)
            line(red[4], 0, end - 9, d * 7, end - 4, w=2)
        line(gold[5], 0, end - 12, 0, end, w=2)
        band(-23, 3, gold)
        poly(iron[2], 0, -35, 8, -22, 0, -26, -8, -22)
        poly(iron[5], 0, -35, 0, -26, -8, -22)
        line(iron[6], 0, -35, -8, -22, w=2)
        line(iron[4], 0, -35, 8, -22)
        save(name)


def sparkle(x, y):
    poly(
        "#ffffff",
        x,
        y - 7,
        x + 1,
        y - 1,
        x + 6,
        y,
        x + 1,
        y + 1,
        x,
        y + 7,
        x - 1,
        y + 1,
        x - 6,
        y,
        x - 1,
        y - 1,
    )


def gem(name, m):
    canvas()
    if name == "emerald":
        for i, (r, h) in enumerate([(19, 26), (13, 20), (9, 15)]):
            poly(
                m[1],
                -r,
                -h + 8,
                -r + 8,
                -h,
                r - 8,
                -h,
                r,
                -h + 8,
                r,
                h - 8,
                r - 8,
                h,
                -r + 8,
                h,
                -r,
                h - 8,
            )
            poly(m[4 - i], -r, -h + 8, -r + 8, -h, r - 8, -h, r, -h + 8, -r, h - 8)
            line(m[6], -r, h - 8, -r, -h + 8, -r + 8, -h, r - 8, -h, w=2)
            line(m[3], r, -h + 8, r, h - 8, r - 8, h, -r + 8, h, w=2)
        poly(m[3], -8, 12, 8, -10, 8, 9, 4, 14, -5, 14)
        line(m[5], -6, 4, 6, -9, w=2)
        sparkle(-12, -18)
        sparkle(13, 18)
    else:
        # A broad brilliant cut versus a garnet's pointed lozenge.
        h = 18 if name == "diamond" else 26
        r = 27 if name == "diamond" else 21
        for d in (-1, 1):
            poly(m[2], 0, -h, d * 14, -h + 2, d * r, -5, 0, 26)
            poly(m[4 if d < 0 else 3], 0, -h, d * 14, -h + 2, d * 10, -4, 0, 26)
            poly(m[5], d * 14, -h + 2, d * r, -5, d * 10, -4)
            poly(m[1], d * 10, -4, d * 19, 1, 0, 26)
            poly(m[4], d * 19, 1, d * 13, 3, 0, 26)
            poly(m[6 if d < 0 else 4], 0, -h, d * 10, -4, 0, -7)
            line(m[6], 0, -h, d * 14, -h + 2, d * r, -5, w=2)
            line(m[5], 0, 26, d * r, -5)
        poly(m[2], -10, -4, 0, -7, 10, -4, 0, 26)
        poly(m[5], -10, -4, 0, -7, 0, 26)
        line(m[6], -r, -5, -10, -4, 0, -7, 10, -4, r, -5, w=2)
        sparkle(-11, -7)
        sparkle(19, 4)
    save(name)


def oval(x, y, w, h, color):
    pen.ellipse((*pt(x - w, y - h), *pt(x + w, y + h)), color)


def roundel(x, y, r, h, m):
    oval(x, y, r, h, m[0])
    oval(x, y - 1, r - 1, h - 1, m[2])
    oval(x - 1, y - 2, r - 2, h - 2, m[3])
    oval(x - r * 0.3, y - h * 0.4, r * 0.48, h * 0.36, m[4])
    oval(x - r * 0.43, y - h * 0.48, r * 0.2, h * 0.13, m[6])


def rock(x, y, r, m):
    def face(i, *coords):
        poly(m[i], *[v * r / 10 + (x if k % 2 == 0 else y) for k, v in enumerate(coords)])

    face(0, -10, 1, -6, -7, 2, -9, 9, -4, 10, 4, 5, 8, -6, 8)
    face(2, -9, 1, -6, -6, 2, -8, 8, -4, 3, 0, -5, 6)
    face(3, -6, -6, 2, -8, 7, -4, -2, -2)
    face(1, 3, 0, 8, -4, 8, 4, 4, 7, -4, 6)
    face(4, -6, -6, 2, -8, -2, -5, -8, 0)
    face(5, 1, -2, 7, -4, 4, -2)


def minerals():
    coal = ramp("110f1b 242336 343748 474e65 687592 8a9cbb dae9ff")
    for name, m in [("diamond", ice), ("emerald", leaf), ("redstone", red)]:
        gem(name, m)
    for name, m in [
        ("coal", coal),
        ("iron_ore", iron),
        ("gold_ore", gold),
        ("bone_meal", iron),
        ("dye", red),
    ]:
        canvas()
        if name in ("bone_meal", "dye"):
            if name == "dye":
                m = ramp("391335 61154a 9e236e ca4291 ec62bc ff92da ffe5fa")
            for x, y, r in [
                (0, -5, 16),
                (-10, 3, 13),
                (10, 5, 14),
                (0, 10, 13),
                (-19, 12, 8),
                (21, 13, 6),
            ]:
                rock(x, y, r, m[3:] + m[5:] if name == "bone_meal" else m)
            for x, y in [(-20, -4), (-7, -21), (19, -9), (9, 20), (-14, 18)]:
                stud(x, y, 2, m)
        else:
            for x, y, r in [(1, -6, 19), (14, 8, 13), (-13, 9, 15), (1, 16, 9)]:
                rock(x, y, r, coal if name == "coal" else stone)
            if name != "coal":
                for x, y, r in [
                    (-6, -10, 7),
                    (4, -15, 6),
                    (4, -5, 5),
                    (14, 4, 7),
                    (0, 12, 6),
                    (-15, 5, 7),
                ]:
                    rock(x, y, r, m)
                sparkle(-8, -12)
        save(name)
    canvas(45)
    for x in (-10, 6):
        box(coal[0], x - 5, -18, x + 6, 20)
        box(coal[2], x - 5, -18, x + 1, 19)
        for k in range(-4, 6, 3):
            line(coal[3], x + k, -12, x + k - 1, 3, x + k, 14)
        line(coal[4], x - 5, -14, x - 5, 19, w=2)
        box(coal[5], x - 5, -20, x + 6, -14)
        line(coal[1], x - 2, -19, x + 3, -18, x, -16, w=2)
        for k in (-10, 6, 13):
            line(coal[0], x - 5, k, x, k - 2, x + 1, k + 2)
    save("charcoal")


def food():
    canvas()
    roundel(-6, 4, 16, 19, red)
    roundel(7, 4, 15, 19, red)
    oval(0, 4, 13, 13, red[3])
    line(wood[2], 0, -11, 1, -21, 6, -25, w=5)
    poly(leaf[2], 1, -17, -9, -15, -18, -23, -6, -24)
    line(leaf[5], 0, -17, -8, -22, -16, -22, w=2)
    save("apple")
    canvas()
    for x, y in [(-14, -16), (5, -21), (18, -14)]:
        poly(leaf[2], 0, 0, x - 7, y + 9, x, y, x + 6, y + 10)
        line(leaf[4], x, y, 0, 0, w=2)
    for x, y in [(-13, -1), (1, -6), (14, -1), (-9, 10), (9, 10), (0, 17)]:
        roundel(x, y, 10, 10, red)
        line(red[0], x + 3, y + 4, x + 6, y + 2, w=2)
    save("berries")
    canvas()
    oval(0, -5, 15, 19, wood[2])
    oval(0, 5, 18, 19, wood[2])
    oval(-1, -5, 14, 18, wood[5])
    oval(-1, 4, 16, 17, wood[5])
    oval(-3, -3, 13, 17, wood[6])
    oval(-8, -10, 4, 6, "#ffffff")
    for x, y in [(7, 10), (10, 5), (5, 13), (-10, 11), (-6, 14), (13, 1)]:
        box(wood[3], x, y, x + 1, y + 1)
    save("egg")
    canvas()
    roundel(0, 3, 27, 17, wood)
    oval(-1, 0, 24, 13, gold[3])
    for x in (-15, -3, 9):
        line(wood[2], x, -11, x + 6, -5, x + 7, 5, w=6)
        line(gold[5], x, -11, x + 4, -5, x + 7, 5, w=4)
    for x, y in [(-18, 4), (-12, 8), (4, 10), (10, 6), (19, 0)]:
        line(wood[6], x, y, x + 2, y - 1, w=2)
    save("bread")
    for cooked in (True, False):
        for pork in (True, False):
            canvas()
            m = (
                wood
                if cooked
                else (ramp("5f2033 9a3241 bd494c e76c72 ff9b91 ffcbb0 ffe5d8") if pork else red)
            )
            if pork:
                line(wood[5], 8, -5, 21, -16, w=8)
                for x, y in [(20, -19), (24, -13)]:
                    oval(x, y, 5, 5, wood[6])
            roundel(-7, 3, 19, 16, m)
            roundel(8, -2, 13 if pork else 18, 13, m)
            oval(0, 0, 12, 11, m[3])
            line(m[5], -23, 2, -20, -6, -13, -10, -4, -10, 5, -14, 13, -13, w=3)
            if cooked:
                for x in (-16, -6, 4):
                    line(m[1], x, -4, x + 7, 7, w=4)
                    line(m[4], x, -5, x + 7, 6)
            else:
                line(m[5], -7, 11, -4, 4, -6, -1, 2, -6, 2, -11, w=2)
                oval(-14, 1, 4, 3, wood[6])
                oval(-14, 1, 2, 1, wood[3])
            save(("cooked_" if cooked else "raw_") + ("pork" if pork else "beef"))
    canvas()
    box(wood[1], -13, 16, 13, 22)
    roundel(0, 3, 24, 16, wood)
    oval(0, 0, 26, 11, wood[0])
    oval(0, -2, 26, 10, wood[5])
    oval(0, -2, 23, 8, wood[2])
    for x, y in [(-10, -6), (7, -3)]:
        box(wood[6], x - 3, y - 1, x + 3, y + 6)
        roundel(x, y - 3, 9, 6, red)
    for x, y in [(-15, 0), (0, 3), (16, -2)]:
        box(leaf[4], x, y, x + 3, y + 2)
    for x in (-6, 6):
        line(iron[5], x, -15, x + 3, -20, x, -25, w=2)
    save("mushroom_stew")


def camp():
    for torch in (False, True):
        canvas(22 if torch else 45)
        length = 27 if torch else 35
        box(wood[1], -4, -length, 4, length)
        box(wood[3], -4, -length, 1, length)
        line(wood[5], -4, -length, -4, length, w=2)
        line(wood[2], -1, 2, 0, 13, -1, 21)
        if torch:
            band(-5, 8, iron, 6)
            band(2, 6, gold)
            poly(red[3], -8, -6, -12, -14, -10, -22, -7, -17, -1, -29, 6, -20, 9, -22, 11, -14, 7, -6)
            poly(gold[3], -7, -6, -8, -16, -5, -14, 0, -25, 6, -14, 8, -16, 6, -6)
            poly(gold[6], -4, -6, 0, -17, 4, -6)
            box(gold[4], -16, -19, -14, -17)
            box(gold[5], 10, -28, 12, -25)
        else:
            poly(wood[2], 0, -12, 11, -21, 14, -19, 3, -3)
            line(wood[4], 0, -13, 11, -21, w=2)
            box(wood[5], -4, -35, 4, -32)
            for y in (-23, -16, 9, 23):
                line(wood[1], -4, y, -1, y + 2, 1, y + 1)
        save("torch" if torch else "stick")
    for water in (True, False):
        canvas()
        line(iron[2], -20, 0, -20, -16, -12, -24, 12, -24, 20, -16, 20, 0, w=5)
        line(iron[5], -21, 0, -21, -16, -12, -25, 12, -25, 20, -17, w=2)
        box(wood[2], -10, -27, 10, -21)
        line(wood[5], -9, -26, 9, -26, w=2)
        poly(iron[1], -22, -7, 22, -7, 17, 21, 8, 25, -8, 25, -17, 21)
        for i, k in enumerate([3, 5, 3, 2, 1]):
            x = -20 + i * 8
            poly(iron[k], x, -7, x + 7, -7, (x + 7) * 0.8, 20, x * 0.8, 20)
        line(iron[4], -17, 19, -8, 22, 8, 22, 17, 19, w=2)
        oval(0, -7, 23, 9, iron[1])
        oval(0, -9, 23, 8, iron[5])
        oval(0, -9, 20, 6, iron[0])
        oval(0, -7, 19, 4, "#2886e6" if water else iron[1])
        if water:
            line(ice[5], -15, -8, -9, -10, 1, -10, w=2)
            line(ice[4], 3, -6, 12, -7, w=2)
        for d in (-1, 1):
            stud(d * 18, 1, 3, gold)
        save("water_bucket" if water else "bucket")
    canvas()
    rock(-10, 8, 17, stone)
    oval(8, -7, 17, 16, iron[2])
    oval(7, -9, 17, 16, iron[4])
    oval(8, -9, 10, 9, (0, 0, 0, 0))
    line(iron[6], -8, -13, -3, -21, 6, -24, 14, -23, w=2)
    poly(iron[2], -10, -10, 0, -8, 16, 17, 8, 21)
    line(iron[5], -8, -10, 8, 20, w=3)
    for x, y in [(-19, -11), (-24, -4), (-15, -20)]:
        line(gold[5], x, y, x + 3, y + 4, w=3)
    save("flint_and_steel")
    canvas()
    oval(0, -22, 7, 6, gold[3])
    oval(0, -22, 4, 3, (0, 0, 0, 0))
    roundel(0, 3, 23, 23, gold)
    oval(0, 3, 19, 19, iron[0])
    oval(0, 3, 17, 17, wood[6])
    for i in range(16):
        a = radians(i * 22.5)
        line(
            wood[1],
            16 * cos(a),
            3 + 16 * sin(a),
            (8 if i % 4 == 0 else 13) * cos(a),
            3 + (8 if i % 4 == 0 else 13) * sin(a),
            w=2,
        )
    poly(iron[1], -11, 17, -5, 0, 5, 6)
    poly(iron[3], -11, 17, -5, 0, 0, 3)
    poly(red[2], 11, -12, -5, 0, 5, 6)
    poly(red[4], 11, -12, -5, 0, 0, 3)
    stud(0, 3, 4, gold)
    save("compass")
    canvas()
    poly(wood[4], -25, -16, -9, -21, 8, -16, 25, -22, 25, 16, 8, 21, -9, 17, -25, 22)
    for x, y, k in [(-25, -16, 5), (-9, -21, 4), (8, -16, 6)]:
        delta = 5 if k == 4 else -5
        poly(wood[k], x, y, x + 16, y + delta, x + 16, y + 36 + delta, x, y + 36)
    line(iron[3], -21, -15, -20, -7, -14, -1, -16, 9, -13, 17, w=4)
    for x, y in [(-7, -9), (-2, -11), (10, 13), (17, 9)]:
        poly(leaf[1], x, y, x + 3, y - 6, x + 6, y)
    for x, y in [(-10, 11), (-6, 8), (-1, 8), (3, 5), (4, 0), (8, -3)]:
        box(red[2], x, y, x + 2, y + 2)
    line(red[2], 11, -12, 20, -4, w=4)
    line(red[2], 11, -4, 20, -12, w=4)
    save("map")
    canvas()
    box(wood[0], -20, -24, 19, 25)
    box(wood[5], -17, 16, 17, 23)
    line(wood[2], -9, 20, 17, 20)
    box(red[1], -20, -25, 19, 16)
    box(red[2], -14, -24, 18, 14)
    for y in (-21, 9):
        box(gold[3], -20, y, -14, y + 3)
    for x in (-10, 15):
        line(gold[4], x, -21, x, 11, w=2)
    for y in (-21, 11):
        line(gold[4], -10, y, 15, y, w=2)
    stud(2, -5, 9, gold)
    stud(2, -5, 5, ice)
    box(gold[3], 13, -8, 21, -2)
    poly(red[3], 5, 18, 12, 18, 12, 28, 8, 25, 5, 28)
    save("book")


def treasures():
    for name, m in [("ember_ring", red), ("tide_ring", ice)]:
        canvas()
        for r, y, color in [
            (21, 5, gold[1]),
            (20, 4, gold[4]),
            (18, 4, gold[3]),
            (15, 4, gold[6]),
            (13, 5, gold[1]),
            (12, 6, (0, 0, 0, 0)),
        ]:
            oval(0, y, r, r, color)
        for d in (-1, 1):
            stud(d * 16, -6, 5, gold)
            stud(d * 16, -6, 2, m)
            line(gold[5], d * 19, 2, d * 19, 7, d * 17, 11, w=2)
        stud(0, -14, 13, gold)
        stud(0, -14, 10, m)
        poly(m[2], -8, -14, 0, -9, 8, -14, 0, -5)
        poly(m[5], 0, -23, 0, -15, -8, -14)
        sparkle(-5, -18)
        save(name)
    canvas()
    poly(leaf[0], -14, -16, 14, -16, 24, 21, 12, 26, -11, 24, -24, 19)
    for d in (-1, 1):
        poly(leaf[1], d * 12, -12, d * 22, 20, d * 12, 24, d * 3, 20)
        poly("#297267", d * 11, -12, d * 16, 21, d * 8, 18)
        line(gold[4], d * 22, 18, d * 12, 22, 0, 19, w=2)
    oval(0, -13, 16, 14, "#297267")
    oval(0, -10, 11, 9, leaf[0])
    line("#55aa8c", -13, -15, -9, -21, 1, -25, 10, -21, w=2)
    stud(0, -2, 5, gold)
    stud(0, -2, 2, leaf)
    save("ranger_cloak")
    canvas()
    for d in (-1, 1):
        poly(
            wood[2],
            0,
            -17,
            d * 15,
            -24,
            d * 23,
            -16,
            d * 15,
            -6,
            d * 17,
            8,
            d * 25,
            16,
            d * 18,
            23,
            0,
            17,
        )
        line(
            wood[4],
            0,
            -14,
            d * 15,
            -20,
            d * 19,
            -16,
            d * 12,
            -6,
            d * 14,
            9,
            d * 20,
            16,
            d * 17,
            19,
            0,
            14,
            w=2,
        )
        for y in range(-5, 10, 5):
            line(wood[0], d * 9, y, d * 11, y + 1, w=2)
    line(wood[3], -4, -8, 3, -10, 6, -8, w=2)
    save("leather")
    canvas()
    line(wood[4], -17, 17, 17, -17, w=13)
    line(wood[6], -17, 15, 17, -19, w=9)
    for x, y in [(-20, 12), (-12, 20), (20, -12), (12, -20)]:
        oval(x, y, 7, 7, wood[5])
        oval(x, y - 2, 6, 5, wood[6])
    save("bone")
    canvas()
    for x, y, r in [(0, -5, 21), (-11, 9, 15), (11, 11, 13)]:
        rock(x, y, r, wood)
    save("clay")


def masonry(x, y, w, h):
    box(stone[0], x, y, x + w, y + h)
    box(stone[3], x + 1, y + 1, x + w - 1, y + h - 2)
    box(stone[4], x + 1, y + 1, x + w - 3, y + h - 3)
    line(stone[6], x + 1, y + 1, x + w - 3, y + 1)


def decor():
    canvas()
    for y in range(-17, 23, 8):
        for x in [-20, -7, 6]:
            masonry(x, y, 13, 8)
    for x in (-22, -5, 12):
        masonry(x, -27, 10, 11)
    masonry(-23, -17, 46, 6)
    masonry(-23, 21, 46, 6)
    for x in (-14, 12):
        box(ink, x, -8, x + 3, 2)
    oval(0, 10, 7, 7, ink)
    box(ink, -7, 10, 7, 21)
    for x in (-5, -1, 3):
        box(wood[2], x, 10, x + 2, 20)
    save("round_watchtower")
    canvas()
    box(stone[2], -5, -26, 5, 26)
    box(stone[4], -4, -25, 0, 25)
    for i, x in enumerate([0, 8, 12, 6, -5, -12, -6, 5, 11]):
        y = i * 5 - 23
        masonry(x - 13, y, 26, 7)
        line(stone[5], x - 12, y + 2, x + 11, y + 2, w=2)
    save("spiral_stair")
    canvas()
    for x, y, m in [(-19, -4, red), (-11, -14, gold), (0, -6, iron), (9, -16, red), (19, -6, gold)]:
        line(leaf[3], x, y, x - 3, 7, w=4)
        for dx, dy in [(-5, 0), (5, 0), (0, -5), (0, 5)]:
            oval(x + dx, y + dy, 4, 4, m[3])
        oval(x, y, 3, 3, gold[5])
        poly(leaf[4], x, 7, x + 8, y + 5, x + 7, 4)
    box(wood[1], -23, 6, 23, 22)
    for y in (6, 15):
        box(wood[3], -23, y, 23, y + 5)
    band(4, 26, wood, 4)
    for x in (-18, 18):
        box(iron[1], x - 2, 8, x + 2, 22)
        stud(x, 13, 2, gold)
    save("flower_box")
    canvas()
    band(-24, 27, gold)
    for d in (-1, 1):
        poly(red[1], 0, -21, d * 22, -21, d * 22, 24, d * 9, 24, d * 15, 3)
        for x in (4, 10, 16):
            line(red[3], d * x, -20, d * 17, 2, d * (12 + x // 2), 21, w=3)
        line(gold[4], 0, -20, d * 14, 1, d * 22, 3, w=2)
        line(gold[4], d * 10, 22, d * 21, 22, w=2)
        stud(16 * d, 3, 4, gold)
    save("crimson_curtains")
    canvas()
    box(ink, -21, -14, 21, 21)
    for y in (-11, -3, 5, 13):
        for x in (-22, 12):
            masonry(x, y, 10, 8)
    masonry(-22, -16, 44, 9)
    band(-20, 26, wood, 6)
    masonry(-25, 21, 50, 6)
    poly(red[3], -8, 19, -11, 3, -6, 8, 1, -5, 6, 8, 10, 4, 8, 19)
    poly(gold[4], -6, 18, 0, 1, 3, 10, 7, 8, 5, 18)
    poly(gold[6], -3, 18, 0, 9, 3, 18)
    line(wood[2], -9, 20, 10, 16, w=3)
    save("stone_fireplace")
    canvas()
    oval(0, -21, 7, 7, gold[3])
    oval(0, -21, 4, 4, (0, 0, 0, 0))
    box(gold[3], -15, -9, 15, 19)
    box(gold[5], -11, -8, 9, 17)
    poly(gold[6], -5, 17, -7, 6, 0, -6, 6, 9, 4, 17)
    for x in (-15, -9, 9, 15):
        box(iron[1], x - 1, -9, x + 1, 20)
    poly(iron[2], -19, -9, -5, -19, 5, -19, 19, -9)
    poly(iron[4], -19, -9, -5, -19, 0, -19, -6, -9)
    band(-11, 19, gold)
    band(18, 17, gold, 5)
    band(23, 12, iron)
    save("hanging_lantern")


def polearms():
    for name in ("ash_spear", "watch_halberd", "ember_staff", "frost_staff", "grove_staff"):
        canvas(39, 0.85 if name == "grove_staff" else 0.92)
        band(-16, 4, gold)
        box(wood[1], -3, -15, 3, 36)
        box(wood[3], -3, -15, 0, 35)
        line(wood[5], -3, -15, -3, 35)
        grip(6, 19, iron)
        band(33, 4, gold)
        if name.endswith("staff"):
            m = {"ember_staff": red, "frost_staff": ice, "grove_staff": leaf}[name]
            for d in (-1, 1):
                line(wood[1], 0, -10, 10 * d, -19, 12 * d, -28, w=5)
                line(gold[4], 0, -10, 10 * d, -19, 12 * d, -28, w=2)
            if m == red:
                poly(red[3], 0, -14, -9, -23, -7, -31, -4, -28, 0, -39, 7, -29, 8, -21)
                poly(gold[4], 0, -15, -6, -23, 1, -33, 5, -22)
                poly(gold[6], 0, -17, -3, -24, 2, -28, 3, -22)
            elif m == ice:
                stud(0, -25, 10, ice)
                poly(ice[5], 0, -37, 4, -26, 0, -14, -4, -26)
                sparkle(0, -25)
            else:
                oval_center = pt(0, -24)
                for radius, col in [(10, wood[1]), (8, wood[4]), (6, leaf[1])]:
                    pen.circle(oval_center, radius, col)
                line(leaf[4], -2, -20, 3, -22, 3, -26, -1, -27, w=2)
                for d in (-1, 1):
                    poly(leaf[3], 0, -30, d * 4, -38, d * 11, -35, d * 8, -30)
                    line(leaf[5], 0, -30, d * 5, -36, d * 10, -35, w=2)
            stud(0, -13, 4, gold)
            stud(0, -13, 2, m)
        else:
            if name == "watch_halberd":
                poly(
                    iron[2],
                    -15,
                    -18,
                    -4,
                    -25,
                    8,
                    -22,
                    15,
                    -24,
                    19,
                    -16,
                    17,
                    -7,
                    13,
                    -1,
                    9,
                    -11,
                    4,
                    -13,
                    -4,
                    -14,
                )
                poly(iron[5], 15, -24, 19, -16, 17, -7, 13, -1, 15, -14)
                line(iron[5], -15, -18, -4, -25, 8, -22, 15, -24, w=2)
                stud(0, -17, 5, gold)
            else:
                poly(red[2], -2, -14, -11, -14, -19, -7, -24, -9, -20, -2, -13, -3, -6, -8, -1, -7)
                line(red[4], -3, -13, -11, -13, -18, -6, w=2)
            poly(iron[2], 0, -39, 6, -23, 0, -15, -6, -23)
            poly(iron[5], 0, -39, 0, -15, -6, -23)
            line(iron[6], 0, -39, -6, -23, w=2)
            line(iron[0], 0, -30, 0, -18)
            band(-15, 5, gold)
        band(-9, 4, gold)
        save(name)


if __name__ == "__main__":
    for name, m, tier in [
        ("wood", wood, 0),
        ("stone", stone, 1),
        ("iron", iron, 2),
        ("gold", gold, 3),
        ("diamond", ice, 4),
    ]:
        sword(name, m, tier)
        tools(name, m, tier)
    ranged()
    minerals()
    food()
    camp()
    treasures()
    decor()
    polearms()
