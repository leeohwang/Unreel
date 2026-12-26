"""Every character. Each function dresses one bee; `asleep` shuts her eyes."""
import math
from kit import *


def lids(asleep, awake):
    return -82 if asleep else awake


def guard(root, asleep=False):
    """The heavy at the gate: black and white, iron helmet, tall spear and a comb shield."""
    steel, brass = mat('#8C95A3', 0.28, metal=1, bumps=(7, 0.25)), mat('#D9A038', 0.25, metal=1)
    iron = mat('#2B2C33', 0.35, metal=0.8)
    b = Bee(root, coat='#F7F1E3', dark='#17151A', ruff='#FBF6EA', skin='#EFE3C8', limbs='#1B191D', eye='#A33A1E', belly=(0.60, 0.55, 0.74),
            chest=(0.60, 0.50, 0.50), head=(0.60, 0.53, 0.54), bands=4, ruff_length=0.21, hatted=True, feet=iron)
    b.eyes(size=0.20, lids=lids(asleep, 16), slant=0.42, look=(8, -2), lower=48)
    b.brows(z=0.25, tilt=-0.085, width=0.17, thick=0.055, arch=0.0)
    b.smile(width=0.15, curve=-0.05, thick=0.024)
    # Helmet: a dome with a brow band, a nose guard, cheek plates and a crest.
    h = b.head
    cut_ball(h, (0, 0.02, 0.05), (0.70, 0.64, 0.66), steel, (0, 0.10, 1), offset=0.36, thick=0.05)
    g = group(h, (0, 0.02, 0.27), (-6, 0, 0))
    ring(g, (0, 0, 0), 0.665, 0.05, brass, squash=0.91)
    slab(h, [(-0.055, 0.36), (0.055, 0.36), (0.04, -0.04), (0, -0.10), (-0.04, -0.04)], 0.05, brass, at=(0, -0.625, -0.02), turn=(4, 0, 0))
    for s in (-1, 1):
        slab(h, [(-0.17, 0.28), (0.17, 0.28), (0.13, -0.12), (0.0, -0.30), (-0.10, -0.12)], 0.05, steel, at=(s * 0.61, -0.08, -0.02), turn=(0, s * 6, s * 82))
        ball(h, (s * 0.66, -0.06, 0.16), 0.055, brass)
    crest = ball(h, (0, 0.10, 0.66), (0.09, 0.50, 0.20), fur([(0, '#B4231F')]), turn=(-10, 0, 0))
    fuzz(crest, 0.20, 2600, kids=9, droop=0.0, thick=0.014)
    b.feelers(start=0.50, high=0.42, spread=0.42)
    # Shoulder plates and a belt.
    for s in (-1, 1):
        cut_ball(root, (s * 0.50, 0.02, CHEST + 0.16), (0.26, 0.28, 0.24), steel, (s * 0.5, 0, 1), offset=0.0, thick=0.045)
        ball(root, (s * 0.62, -0.10, CHEST + 0.30), 0.045, brass)
    # The spear, planted next to her.
    b.arm(-1, (-0.92, -0.22, 1.42), (-0.86, -0.56, 1.72), thick=0.082, fist=0.13, cuff=iron)
    x, y = -0.86, -0.60
    rod(root, (x, y, 0.02), (x, y, 3.02), 0.040, mat('#7A4A22', 0.6, bumps=(12, 0.4)))
    slab(root, [(0, 0.60), (0.17, 0.10), (0.06, 0.0), (-0.06, 0.0), (-0.17, 0.10)], 0.07, steel, at=(x, y, 3.02), turn=(0, 0, 30), bevel=0.03)
    for z in (2.84, 2.90, 2.96):
        ring(root, (x, y, z), 0.048, 0.022, brass)
    # The shield: a cell of comb.
    b.arm(1, (0.80, -0.36, 1.24), (0.55, -0.74, 1.26), thick=0.082, fist=0.12)
    g = group(root, (0.60, -0.86, 1.14), (4, 0, -22))
    slab(g, hexagon(0.56, 90), 0.09, iron, bevel=0.03)
    slab(g, hexagon(0.45, 90), 0.09, mat('#E8A51F', 0.35, coat=0.6), at=(0, -0.03, 0), bevel=0.03)
    slab(g, hexagon(0.17, 90), 0.09, iron, at=(0, -0.07, 0), bevel=0.03)
    for px, pz in hexagon(0.49, 90):
        ball(g, (px, -0.05, pz), 0.038, brass)
    return b


def forager(root, asleep=False):
    """Off to the flowers: flight suit, crash helmet with a visor, and a pollen pack."""
    suit, trim = mat('#23262E', 0.42, coat=0.25, bumps=(16, 0.25)), mat('#F0B02A', 0.4)
    shell = mat('#3F8F3A', 0.25, coat=1.0)
    brass = mat('#D9A038', 0.25, metal=1)
    b = Bee(root, coat='#F6AE1E', eye='#2F6B2C', ruff='#F9D27C', hatted=True, ruff_length=0.16, ruff_from=0.55, feet=mat('#E0A02A', 0.45))
    b.eyes(size=0.225, lids=lids(asleep, 60), look=(10, 4))
    b.brows(z=0.33, tilt=0.02)
    b.grin()
    b.cheeks()
    b.vest(suit, trim=trim, low=-0.62)
    slab(root, hexagon(0.085, 90), 0.05, trim, at=(-0.24, -0.45, CHEST + 0.10), turn=(0, 0, -28), bevel=0.012)
    rod(root, (0, -0.465, CHEST - 0.28), (0, -0.40, CHEST + 0.28), 0.018, brass)
    b.scarf('#E9E2CF', ends=False, r=0.33, thick=0.085)
    h = b.head
    cut_ball(h, (0, 0.05, 0.06), (0.71, 0.66, 0.68), shell, (0, 0.62, 1), offset=0.10, thick=0.06)
    # Racing stripe and visor.
    for s in (-1, 1):
        tube(h, [(s * 0.10, -0.56 + 0.02, 0.44), (s * 0.12, -0.20, 0.715), (s * 0.12, 0.25, 0.72), (s * 0.10, 0.62, 0.40)], 0.035, mat('#F5E9C8', 0.35, coat=0.8))
    visor = mat('#FF9A1F', 0.05, glass=0.0, alpha=0.62, coat=1.0)
    cut = ball(h, (0, 0.03, 0.10), (0.745, 0.71, 0.72), visor, turn=(-30, 0, 0), keep=lambda v: -0.18 < v.z < 0.24 and v.y < -0.12)
    cut.modifiers.new('thick', 'SOLIDIFY').thickness = 0.02
    for s in (-1, 1):
        rod(h, (s * 0.66, 0.0, 0.14), (s * 0.79, 0.0, 0.14), 0.10, brass, bevel=0.015)
        tube(h, [(s * 0.60, -0.02, -0.08), (s * 0.44, -0.30, -0.46), (0, -0.38, -0.56)], 0.026, suit)
    b.feelers(start=0.62, high=0.42, spread=0.36)
    # The pack: two glass tanks of pollen and a hose to the picker.
    p = group(root, (0, 0.56, CHEST + 0.06))
    glass = mat('#A9CFE0', 0.10, alpha=0.05)
    for s in (-1, 1):
        g = group(p, (s * 0.30, 0.05, 0), (0, s * -8, 0))
        lathe(g, [(0, -0.42), (0.16, -0.40), (0.20, -0.30), (0.20, 0.10), (0, 0.12)], mat('#FFC21A', 0.75, bumps=(26, 1.0)))
        lathe(g, [(0, -0.46), (0.19, -0.44), (0.235, -0.32), (0.235, 0.32), (0.17, 0.44), (0, 0.46)], glass)
        for z in (-0.34, 0.34):
            ring(g, (0, 0, z), 0.235, 0.034, brass)
        rod(g, (0, 0, 0.44), (0, 0, 0.56), 0.09, brass, bevel=0.015)
    b.arm(-1, (-0.78, -0.30, 1.16), (-0.42, -0.80, 1.20), sleeve=suit, glove=trim, cuff=trim)
    b.arm(1, (0.66, -0.52, 1.18), (0.30, -0.98, 1.34), sleeve=suit, glove=trim, cuff=trim)
    g = group(root, (-0.42, -0.86, 1.24), (0, 0, 0))
    way = Vector((0.80, -0.42, 0.26))
    a = Vector((-0.30, 0.16, -0.10))
    rod(g, a, a + way * 0.95, 0.105, suit, bevel=0.03)
    rod(g, a + way * 0.52, a + way * 0.74, 0.125, brass, bevel=0.02)
    rod(g, a + way * 0.95, a + way * 1.30, 0.09, mat('#F5E9C8', 0.35, coat=0.8), tip=0.21, bevel=0.015)
    ball(g, a + way * 1.31, 0.14, mat('#FFC21A', 0.8, bumps=(26, 1.0)))
    tube(root, [(-0.70, -0.70, 1.13), (-1.02, -0.30, 0.95), (-0.86, 0.36, 1.0), (-0.34, 0.60, 1.08)], 0.05, mat('#4A4E59', 0.45, bumps=(60, 0.4)))
    # Pollen on the back of her legs, as real foragers carry it.
    for s in (-1, 1):
        ball(root, (s * 0.40, 0.0, 0.50), (0.14, 0.13, 0.17), mat('#FFC21A', 0.85, bumps=(26, 1.0)))
    return b


def nurse(root, asleep=False):
    """The youngest: small, pale and fluffy, with a baby grub in her arm and a bottle of royal jelly."""
    white, pink = mat('#EDE9EE', 0.75, bumps=(45, 0.12)), mat('#F27C98', 0.6)
    b = Bee(root, coat='#FFD98A', dark='#7A4A2C', ruff='#FFF0C9', skin='#FFD07A', limbs='#6B4026', eye='#5B3FA0', belly=(0.52, 0.49, 0.62),
            chest=(0.48, 0.43, 0.42), head=(0.67, 0.58, 0.60), bands=2, ruff_length=0.24, coat_length=0.13, fuzzy_head=0.15, hatted=True,
            sting=False, feet=white, head_scale=1.16)
    b.eyes(size=0.245, apart=0.25, z=0.02, lids=lids(asleep, 66), look=(8, -8), pupil=0.42, iris=0.70)
    b.brows(z=0.34, tilt=0.03, width=0.10, thick=0.03)
    b.smile(width=0.12, z=-0.29, curve=0.06)
    b.cheeks('#F2708A', size=0.10)
    # A soft cap with a rolled brim and a heart.
    h = b.head
    lathe(h, [(0.60, 0.30), (0.66, 0.40), (0.68, 0.54), (0.60, 0.70), (0.38, 0.80), (0, 0.83)], white, at=(0, 0.06, 0.02), turn=(-9, 0, 0), thick=0.03, detail=1)
    g = group(h, (0, 0.04, 0.34), (-9, 0, 0))
    ring(g, (0, 0, 0), 0.62, 0.075, white, squash=0.92)
    ring(g, (0, 0, 0.09), 0.655, 0.022, pink, squash=0.94)
    slab(h, heart(0.15), 0.06, mat('#EF5B7E', 0.35, coat=0.7), at=(0, -0.60, 0.60), turn=(-14, 0, 0), bevel=0.02)
    b.feelers(start=0.72, high=0.34, spread=0.34, lean=0.0)
    # Apron.
    o = ball(root, (0, 0.02, CHEST - 0.42), (0.50, 0.52, 0.66), white, keep=lambda v: v.y < -0.30 and -0.80 < v.z < 0.62)
    o.modifiers.new('thick', 'SOLIDIFY').thickness = 0.03
    slab(root, heart(0.10), 0.03, pink, at=(0.20, -0.50, CHEST - 0.62), turn=(0, 0, 18), bevel=0.01)
    # The grub, wrapped up.
    b.arm(1, (0.70, -0.42, 1.18), (0.16, -0.78, 1.16), cuff=white)
    g = group(root, (0.20, -0.66, 1.36), (0, -32, 6))
    wrap = mat('#F9A9BC', 0.85, bumps=(30, 0.3))
    ball(g, (0, 0, -0.10), (0.21, 0.20, 0.34), wrap)
    ring(g, (0, -0.02, 0.12), 0.165, 0.055, wrap, turn=(12, 0, 0))
    grub = mat('#FFF6E4', 0.3, soft=0.4, coat=0.4)
    ball(g, (0, -0.03, 0.22), (0.175, 0.165, 0.165), grub)
    ink = mat('#2A1712', 0.2, coat=1)
    for s in (-1, 1):
        ball(g, (s * 0.07, -0.185, 0.245), 0.026, ink)
        ball(g, (s * 0.115, -0.165, 0.20), (0.03, 0.012, 0.02), mat('#F58FA3', 0.6))
    tube(g, [(-0.03, -0.198, 0.19), (0, -0.203, 0.178), (0.03, -0.198, 0.19)], 0.008, ink)
    # The bottle.
    b.arm(-1, (-0.82, -0.24, 1.20), (-0.80, -0.56, 1.46), cuff=white)
    g = group(root, (-0.80, -0.68, 1.56), (10, -14, 0), scale=1.25)
    lathe(g, [(0, -0.26), (0.13, -0.25), (0.15, -0.20), (0.15, 0.06), (0, 0.07)], mat('#FFCB5E', 0.3, coat=0.3, glow=0.10))
    lathe(g, [(0, -0.29), (0.15, -0.28), (0.18, -0.22), (0.18, 0.16), (0.10, 0.26), (0, 0.27)], mat('#A9CFE0', 0.10, alpha=0.14))
    rod(g, (0, 0, 0.24), (0, 0, 0.34), 0.115, pink, bevel=0.015)
    ball(g, (0, 0, 0.40), (0.06, 0.06, 0.09), mat('#F7C08A', 0.4))
    return b


def builder(root, asleep=False):
    """Hard hat, dark glasses, tool belt, and a mallet with a head of wax comb."""
    hat, leather = mat('#FF8A1C', 0.28, coat=1), mat('#7A4524', 0.6, bumps=(20, 0.5))
    brass, black = mat('#D9A038', 0.25, metal=1), mat('#101014', 0.08, coat=1)
    b = Bee(root, coat='#F2A51E', ruff='#F3C05A', skin='#EDAA38', belly=(0.55, 0.52, 0.70), chest=(0.55, 0.47, 0.46), hatted=True, ruff_length=0.15,
            feet=mat('#A8692F', 0.6, bumps=(20, 0.4)))
    h = b.head
    # Glasses instead of eyes. Asleep, they stay on.
    for s in (-1, 1):
        p = b.on_face(s * 0.245, 0.06, 0.035)
        slab(h, [(-0.20, 0.13), (0.20, 0.13), (0.205, 0.0), (0.13, -0.14), (-0.09, -0.14), (-0.20, -0.02)][:: 1] if s > 0 else
             [(-0.20, 0.13), (0.20, 0.13), (0.20, -0.02), (0.09, -0.14), (-0.13, -0.14), (-0.205, 0.0)],
             0.05, black, at=p, turn=(-4, 0, s * 24), bevel=0.022)
        tube(h, [p + Vector((s * 0.18, 0.05, 0.09)), (s * 0.60, -0.16, 0.12), (s * 0.62, 0.10, 0.10)], 0.026, black)
        slab(h, [(-0.12, 0.08), (-0.05, 0.08), (-0.09, -0.03), (-0.15, -0.01)], 0.01, mat('#FFFFFF', 0.3, alpha=0.75, glow=0.5), at=p + Vector((s * -0.004, -0.032, 0)), turn=(-4, 0, s * 24), bevel=0)
    tube(h, [b.on_face(-0.07, 0.11, 0.05), b.on_face(0, 0.13, 0.06), b.on_face(0.07, 0.11, 0.05)], 0.026, black)
    b.brows(z=0.29, tilt=0.03, thick=0.05)
    if asleep:
        b.smile(width=0.07, z=-0.28, curve=0.0)
    else:
        b.smile(width=0.19, z=-0.26, curve=0.05, lean=0.055, thick=0.026)
    # The hard hat: dome, ridge and peak.
    cut_ball(h, (0, 0.05, 0.10), (0.69, 0.65, 0.62), hat, (0, 0.12, 1), offset=0.30, thick=0.05)
    lathe(h, [(0.66, 0.0), (0.80, -0.035), (0.80, -0.005), (0.66, 0.05)], hat, at=(0, 0.0, 0.29), turn=(-7, 0, 0), squash=1.04, bevel=0.01)
    for x in (-0.20, 0, 0.20):
        tube(h, [(x, -0.52 + abs(x) * 0.2, 0.44), (x * 0.9, -0.22, 0.70 - abs(x) * 0.18), (x * 0.9, 0.25, 0.71 - abs(x) * 0.18), (x, 0.58, 0.44)], 0.045 if x else 0.06, hat)
    slab(h, hexagon(0.12, 90), 0.06, mat('#FFE9B0', 0.3, coat=0.8), at=(0, -0.62, 0.46), turn=(-22, 0, 0), bevel=0.02)
    b.feelers(start=0.60, high=0.44, spread=0.40)
    # Tool belt.
    g = group(root, (0, 0.10, CHEST - 0.40), (8, 0, 0))
    ring(g, (0, 0, 0), 0.50, 0.06, leather, squash=0.95)
    slab(g, hexagon(0.12, 90), 0.05, brass, at=(0, -0.51, 0), bevel=0.015)
    for x, y, a in ((-0.36, -0.38, -42), (0.36, -0.38, 42)):
        box(g, (x, y, -0.12), (0.12, 0.07, 0.13), leather, turn=(0, 0, a), bevel=0.03)
        box(g, (x * 1.03, y * 1.06, -0.04), (0.13, 0.08, 0.05), leather, turn=(0, 0, a), bevel=0.03)
    rod(g, (-0.40, -0.42, -0.10), (-0.42, -0.46, 0.16), 0.03, mat('#C8453A', 0.4), bevel=0.01)
    # The mallet, over her shoulder and ready.
    b.arm(-1, (-0.98, -0.06, 1.36), (-1.04, -0.30, 1.76), thick=0.078, fist=0.125, glove=mat('#C98B3C', 0.6), cuff=leather)
    g = group(root, (-1.04, -0.38, 1.80), (-4, -14, -28))
    rod(g, (0, 0, -0.42), (0, 0, 0.78), 0.05, mat('#9A6231', 0.55, bumps=(12, 0.4)))
    wax = mat('#FFCB45', 0.35, soft=0.3, coat=0.5)
    rod(g, (-0.30, 0, 0.80), (0.30, 0, 0.80), 0.215, wax, sides=6, bevel=0.03)
    for x in (-0.24, 0.24):
        rod(g, (x - 0.035, 0, 0.80), (x + 0.035, 0, 0.80), 0.235, leather, sides=6, bevel=0.015)
    # A block of comb in the other hand.
    b.arm(1, (0.80, -0.36, 1.18), (0.56, -0.74, 1.20), thick=0.078, fist=0.12, glove=mat('#C98B3C', 0.6), cuff=leather)
    comb = mat('#F6B93A', 0.4, soft=0.3, coat=0.4)
    g = group(root, (0.54, -0.86, 1.38), (0, 8, -14))
    r = 0.135
    for x, z in ((0, 0), (1, 0), (0.5, 0.87), (-0.5, 0.87)):
        c = group(g, (x * r * 1.78 - 0.1, 0, z * r * 1.78))
        slab(c, hexagon(r, 90), 0.26, comb, bevel=0.02)
        slab(c, hexagon(r * 0.66, 90), 0.27, mat('#A85A08', 0.6), at=(0, -0.004, 0), bevel=0.0)
    return b


def receiver(root, asleep=False):
    """The kitchen: round, aproned, a bandana on her head and a brimming pot of nectar in her arms."""
    cloth, denim = mat('#D8402F', 0.8, bumps=(45, 0.2)), mat('#3E6A9E', 0.85, bumps=(60, 0.3))
    clay, honey = mat('#B5562C', 0.45, coat=0.5, bumps=(9, 0.2)), mat('#FFB01F', 0.06, coat=1, soft=0.5, glow=0.10)
    b = Bee(root, coat='#F58E1E', dark='#4A2413', ruff='#FFC774', skin='#F7A83C', limbs='#4A2413', eye='#3E6A9E', belly=(0.68, 0.64, 0.68), chest=(0.55, 0.50, 0.44),
            head=(0.68, 0.57, 0.54), bands=3, ruff_length=0.16, hatted=True, sting=False)
    b.eyes(size=0.20, apart=0.23, z=0.07, lids=lids(asleep, 44), look=(4, -10), lower=62)
    b.brows(z=0.32, tilt=-0.0, arch=0.07, width=0.13)
    b.smile(width=0.22, z=-0.24, curve=0.10, thick=0.024)
    b.cheeks('#F0603A', size=0.12, x=0.43)
    # Bandana, knotted behind.
    h = b.head
    cut_ball(h, (0, 0.03, 0.03), (0.72, 0.62, 0.60), cloth, (0, 0.34, 1), offset=0.42, thick=0.04)
    g = group(h, (0, 0.03, 0.30), (-19, 0, 0))
    ring(g, (0, 0, 0), 0.655, 0.05, cloth, squash=0.87)
    for x, y, z in ((0.10, -0.50, 0.40), (-0.22, -0.42, 0.45), (0.34, -0.32, 0.42), (-0.02, -0.30, 0.58), (-0.42, -0.12, 0.46), (0.24, -0.02, 0.60), (-0.20, 0.0, 0.62), (0.46, 0.05, 0.44)):
        n = Vector((x / 0.52, (y - 0.03) / 0.39, (z - 0.03) / 0.36)).normalized()
        q = Vector((n.x * 0.742, 0.03 + n.y * 0.642, 0.03 + n.z * 0.622))
        ball(h, q, 0.045, mat('#FFF3DC', 0.8))
    ball(h, (0, 0.64, 0.12), 0.10, cloth)
    for s in (-1, 1):
        ribbon(h, [(0, 0.66, 0.10), (-0.16 - 0.1 * (s > 0), 0.84, 0.10 * s), (-0.30 - 0.1 * (s > 0), 0.96, 0.02 + 0.12 * s)], 0.08, cloth)
    b.feelers(start=0.55, high=0.42, spread=0.36)
    # Dungarees.
    o = ball(root, (0, 0.07, CHEST - 0.44), (0.66, 0.64, 0.66), denim, keep=lambda v: v.y < 0.1 and -0.72 < v.z < 0.52)
    o.modifiers.new('thick', 'SOLIDIFY').thickness = 0.03
    for s in (-1, 1):
        tube(root, [(s * 0.26, -0.50, CHEST - 0.12), (s * 0.31, -0.42, CHEST + 0.20), (s * 0.26, 0.0, CHEST + 0.46)], 0.05, denim)
        ball(root, (s * 0.26, -0.55, CHEST - 0.12), 0.05, mat('#D9A038', 0.25, metal=1))
    # The pot, hugged from both sides, spilling over.
    b.arm(-1, (-0.88, -0.36, 1.14), (-0.46, -0.98, 1.06), thick=0.075, fist=0.12)
    b.arm(1, (0.88, -0.36, 1.14), (0.46, -0.98, 1.06), thick=0.075, fist=0.12)
    g = group(root, (0, -0.96, 0.78))
    lathe(g, [(0, 0), (0.24, 0.0), (0.38, 0.14), (0.44, 0.32), (0.38, 0.50), (0.29, 0.58), (0.33, 0.66), (0.29, 0.68), (0.24, 0.60), (0, 0.60)], clay, detail=1)
    slab(g, hexagon(0.14, 90), 0.04, mat('#FFE2A0', 0.5), at=(0, -0.43, 0.32), turn=(6, 0, 0), bevel=0.012)
    ball(g, (0, 0, 0.64), (0.29, 0.29, 0.13), honey)
    for a, l in ((-70, 0.22), (-120, 0.34), (-30, 0.30), (170, 0.16)):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        tube(g, [(x * 0.24, y * 0.24, 0.70), (x * 0.345, y * 0.345, 0.66), (x * 0.36, y * 0.36, 0.56), (x * 0.43, y * 0.43, 0.66 - l)], 0.045, honey, taper=[1, 1, 0.8, 1.25])
    rod(g, (0.05, 0.02, 0.60), (0.22, 0.10, 1.12), 0.026, mat('#9A6231', 0.5))
    return b


def fanner(root, asleep=False):
    """The hive's air conditioning: slim and cool, ear defenders, a streaming scarf and a petal fan."""
    ice, white = mat('#35B8DE', 0.25, coat=1), mat('#F7FBFF', 0.3, coat=0.8)
    b = Bee(root, coat='#FFD84A', dark='#28404F', ruff='#E4F6FB', skin='#FBCB4C', limbs='#28404F', eye='#1E86A8', belly=(0.42, 0.40, 0.72), chest=(0.45, 0.40, 0.42),
            head=(0.58, 0.53, 0.58), bands=4, ruff_length=0.12, fuzzy_head=0.07, feet=ice)
    b.eyes(size=0.21, lids=lids(asleep, 28), look=(6, 4))
    b.brows(z=0.34, tilt=0.03, arch=0.04)
    b.smile(width=0.14, curve=0.05, lean=0.03)
    # A swept-up tuft, and ear defenders.
    h = b.head
    for k, (x, y, z, r) in enumerate(((0, -0.10, 0.55, 0.15), (-0.03, 0.06, 0.62, 0.15), (-0.05, 0.22, 0.60, 0.14))):
        t = ball(h, (x, y, z), (r, r, r), fur([(0, '#FFD84A')]))
        fuzz(t, 0.18, 700, kids=9, seed=20 + k)
    tube(h, [(-0.62, 0.02, 0.05), (-0.52, 0.05, 0.50), (0, 0.06, 0.74), (0.52, 0.05, 0.50), (0.62, 0.02, 0.05)], 0.05, white)
    for s in (-1, 1):
        rod(h, (s * 0.54, 0.0, 0.0), (s * 0.74, 0.0, 0.0), 0.225, ice, bevel=0.05)
        rod(h, (s * 0.73, 0.0, 0.0), (s * 0.77, 0.0, 0.0), 0.13, white, bevel=0.015)
        rod(h, (s * 0.50, 0.0, 0.0), (s * 0.58, 0.0, 0.0), 0.24, mat('#28404F', 0.7), bevel=0.03)
    b.feelers(start=0.52, high=0.40, spread=0.34, lean=-0.10)
    b.scarf('#2FA7D0', wind=1.15, r=0.34)
    # The fan: petals on a handle.
    b.arm(-1, (-0.72, -0.12, 1.16), (-0.44, -0.46, 0.98))
    b.arm(1, (0.80, -0.36, 1.30), (0.76, -0.76, 1.58))
    g = group(root, (0.76, -0.86, 1.62), (4, 14, -24))
    rod(g, (0, 0, -0.30), (0, 0, 0.26), 0.036, mat('#9A6231', 0.5))
    for i in range(5):
        a = (i - 2) * 31
        q = group(g, (0, -0.012 * (i % 2), 0.24), (0, a, 0))
        petal = [(0.155 * math.sin(t) * (0.45 + 0.55 * (1 - math.cos(t)) / 2), 0.62 * (1 - math.cos(t)) / 2) for t in [2 * math.pi * j / 28 for j in range(28)]]
        slab(q, petal, 0.03, mat('#BFEFFF' if i % 2 else '#7ED6F2', 0.45, soft=0.3), bevel=0.01)
        rod(q, (0, -0.02, 0.02), (0, -0.02, 0.44), 0.012, white)
    ball(g, (0, -0.03, 0.24), (0.09, 0.05, 0.09), mat('#FFC93A', 0.5))
    return b


def undertaker(root, asleep=False):
    """Carries out the dead, and dresses for it: tall, gaunt and grey, top hat, tailcoat and a spade."""
    black, violet = mat('#1C1A22', 0.55, bumps=(50, 0.15)), mat('#7A5BB0', 0.6)
    silk, silver = mat('#17151C', 0.22, coat=0.6), mat('#B9BEC9', 0.25, metal=1)
    b = Bee(root, coat='#A9A6B4', dark='#26232C', ruff='#D6D2DC', skin='#C9C2CC', limbs='#26232C', eye='#6A4FA3', belly=(0.40, 0.38, 0.76), chest=(0.42, 0.38, 0.46),
            head=(0.52, 0.49, 0.62), bands=4, ruff_length=0.13, ruff_from=0.5, fuzzy_head=0.07, hatted=True, head_z=2.40, head_scale=1.02, feet=silk)
    b.eyes(size=0.185, apart=0.20, z=0.04, lids=lids(asleep, -4), look=(4, -14), lower=40, iris=0.66)
    b.brows(z=0.30, tilt=0.075, width=0.13, arch=0.01, thick=0.034)
    b.smile(width=0.11, z=-0.30, curve=-0.02, thick=0.018)
    # Shadows under the eyes.
    for s in (-1, 1):
        tube(b.head, [b.on_face(s * 0.20 + x, -0.175 - 0.02 * (x == 0), 0.0) for x in (-0.09, 0, 0.09)], 0.012, mat('#8F84A0', 0.7), taper=[0.4, 1, 0.4])
    # Top hat.
    h = group(b.head, (-0.02, 0.04, 0.44), (-8, 6, 0))
    lathe(h, [(0, 0.0), (0.70, 0.03), (0.78, 0.09), (0.76, 0.12), (0.46, 0.05), (0.42, 0.16), (0.42, 0.40), (0.49, 0.60), (0.47, 0.63), (0, 0.64)], silk, bevel=0.012)
    lathe(h, [(0.435, 0.07), (0.43, 0.24), (0.42, 0.24)], violet, thick=0.02)
    slab(h, hexagon(0.09, 90), 0.04, silver, at=(0.12, -0.43, 0.16), turn=(0, 0, 14), bevel=0.012)
    b.feelers(start=0.34, high=0.44, spread=0.62, droop=0.12)
    # Tailcoat, collar, and a violet tie.
    b.vest(black, low=-0.75, size=1.09)
    for s in (-1, 1):
        slab(root, [(0.0, 0.0), (0.24, 0.06), (0.30, -0.40), (0.20, -1.02), (0.06, -0.55)], 0.05, black, at=(s * 0.20, 0.42, CHEST - 0.24), turn=(-20, 0, 180 if s < 0 else 180), bevel=0.02)
        slab(root, [(0, 0.02), (0.17, 0.13), (0.13, -0.18)], 0.03, silk, at=(s * 0.035 if s > 0 else -0.035 - 0.17, -0.42, CHEST + 0.16), turn=(-12, 0, 0), bevel=0.01)
        slab(root, [(0, 0), (0.15, 0.07), (0.15, -0.07)] if s > 0 else [(0, 0), (-0.15, -0.07), (-0.15, 0.07)], 0.05, violet, at=(0, -0.47, CHEST + 0.25), bevel=0.02)
    ball(root, (0, -0.48, CHEST + 0.25), 0.045, violet)
    for z in (0.02, -0.14):
        ball(root, (0, -0.435 - 0.01, CHEST + z), 0.028, silver)
    # The spade.
    b.arm(-1, (-0.78, -0.18, 1.34), (-0.80, -0.50, 1.62), sleeve=black, glove=mat('#EFEAF2', 0.6), cuff=mat('#EFEAF2', 0.6))
    g = group(root, (-0.80, -0.58, 0), (0, 0, 0))
    rod(g, (0, 0, 0.42), (0, 0, 2.16), 0.036, mat('#6B4A33', 0.6, bumps=(12, 0.4)))
    tube(g, [(0, 0, 2.12), (-0.12, 0, 2.20), (-0.11, 0, 2.34), (0.11, 0, 2.34), (0.12, 0, 2.20), (0, 0, 2.12)], 0.032, silver)
    slab(g, [(-0.18, 0.50), (0.18, 0.50), (0.19, 0.22), (0.10, 0.06), (0, 0.0), (-0.10, 0.06), (-0.19, 0.22)], 0.04, silver, turn=(0, 0, 26), bevel=0.015)
    b.arm(1, (0.68, -0.26, 1.18), (0.22, -0.60, 1.16), sleeve=black, glove=mat('#EFEAF2', 0.6), cuff=mat('#EFEAF2', 0.6))
    # A single white flower.
    f = group(root, (0.20, -0.72, 1.30), (6, 16, 10))
    rod(f, (0, 0, -0.26), (0, 0, 0.16), 0.018, mat('#4E8A3A', 0.6))
    for i in range(6):
        a = i * math.pi / 3
        ball(f, (0.085 * math.cos(a), 0, 0.22 + 0.085 * math.sin(a)), (0.062, 0.03, 0.062), mat('#FFFFFF', 0.5))
    ball(f, (0, -0.02, 0.22), 0.045, mat('#FFC93A', 0.5))
    return b


def scout(root, asleep=False):
    """The explorer: rust-red fuzz, flying cap and goggles, a spyglass and a rolled-up map."""
    leather, fleece = mat('#8A5128', 0.55, bumps=(14, 0.5), coat=0.15), None
    brass = mat('#E0A840', 0.22, metal=1)
    b = Bee(root, coat='#E8892B', dark='#3B1D12', ruff='#F4DDB0', skin='#F0A544', limbs='#3B1D12', eye='#1F8A7A', belly=(0.44, 0.41, 0.68), chest=(0.46, 0.41, 0.42),
            head=(0.60, 0.53, 0.56), bands=3, ruff_length=0.12, ruff_from=0.62, hatted=True, feet=leather)
    b.eyes(size=0.22, lids=lids(asleep, 74), look=(10, 8))
    b.brows(z=0.30, tilt=-0.02, arch=0.06, width=0.12)
    b.smile(width=0.18, z=-0.26, curve=0.09, thick=0.024)
    b.cheeks('#D9542A')
    # Cap with ear flaps, and goggles pushed up.
    h = b.head
    cut_ball(h, (0, 0.05, 0.03), (0.68, 0.62, 0.64), leather, (0, 0.62, 1), offset=0.22, thick=0.05)
    tube(h, [(0, -0.44, 0.44), (0, -0.20, 0.64), (0, 0.15, 0.70), (0, 0.50, 0.46)], 0.026, mat('#6B3A1A', 0.6))
    wool = [(0, '#F7E7C6')]
    for s in (-1, 1):
        flap = ball(h, (s * 0.63, -0.06, -0.16), (0.09, 0.20, 0.34), leather, turn=(8, s * 6, 0))
        rim = ball(h, (s * 0.60, -0.20, -0.20), (0.07, 0.09, 0.32), fur(wool), turn=(8, s * 6, 0))
        fuzz(rim, 0.07, 1400, kids=7, seed=31)
        tube(h, [(s * 0.60, -0.14, -0.44), (s * 0.58, -0.20, -0.62), (s * 0.62, -0.22, -0.78)], 0.022, leather)
        ball(h, (s * 0.62, -0.22, -0.80), 0.045, brass)
        # One side of the goggles.
        g = group(h, (s * 0.225, -0.56, 0.49), (62, 0, s * 16))
        lathe(g, [(0.15, -0.06), (0.20, -0.03), (0.205, 0.05), (0.165, 0.08), (0.15, 0.05)], brass, detail=1)
        ball(g, (0, 0, 0.03), (0.155, 0.155, 0.06), mat('#49D3C4', 0.04, coat=1, glow=0.10))
        slab(g, [(-0.07, 0.03), (-0.02, 0.09), (0.0, 0.08), (-0.05, 0.02)], 0.004, mat('#FFFFFF', 0.3, glow=0.8), at=(-0.02, 0.0, 0.095), turn=(-90, 0, 0), bevel=0)
    rod(h, (-0.06, -0.575, 0.50), (0.06, -0.575, 0.50), 0.035, brass)
    tube(h, [(-0.40, -0.44, 0.46), (-0.62, -0.05, 0.36), (-0.45, 0.45, 0.32), (0, 0.67, 0.30), (0.45, 0.45, 0.32), (0.62, -0.05, 0.36), (0.40, -0.44, 0.46)], 0.05, mat('#3B1D12', 0.6), flat=1)
    b.feelers(start=0.56, high=0.46, spread=0.44)
    # Jacket with a fleece collar, and a teal scarf.
    b.vest(leather, low=-0.70, size=1.08)
    rod(root, (0, -0.45, CHEST - 0.30), (0, -0.40, CHEST + 0.26), 0.018, brass)
    b.scarf('#1FA596', wind=0.95, r=0.33)
    # A map on her back.
    m = group(root, (0.0, 0.52, CHEST + 0.16), (8, 52, 0))
    rod(m, (0, 0, -0.62), (0, 0, 0.62), 0.12, mat('#F3E2B4', 0.8), bevel=0.02)
    for z in (-0.60, 0.60):
        rod(m, (0, 0, z - 0.05), (0, 0, z + 0.05), 0.145, mat('#B8402C', 0.5), bevel=0.02)
    # The spyglass.
    b.arm(-1, (-0.74, -0.26, 1.18), (-0.40, -0.74, 1.22), sleeve=leather, cuff=mat('#F7E7C6', 0.9))
    b.arm(1, (0.76, -0.40, 1.30), (0.56, -0.84, 1.56), sleeve=leather, cuff=mat('#F7E7C6', 0.9))
    a, way = Vector((0.20, -0.78, 1.44)), Vector((0.80, -0.36, 0.42)).normalized()
    dark = mat('#5A2F18', 0.5, bumps=(14, 0.4))
    rod(root, a, a + way * 0.30, 0.075, brass, bevel=0.015)
    rod(root, a + way * 0.26, a + way * 0.62, 0.10, dark, bevel=0.015)
    rod(root, a + way * 0.58, a + way * 0.98, 0.125, brass, tip=0.155, bevel=0.015)
    ball(root, a + way * 0.96, 0.125, mat('#8FE8FF', 0.05, coat=1))
    return b


def drone(root, asleep=False):
    """The only males: big, blunt and lazy, eyes that meet in the middle, headphones, and honey through a straw."""
    violet, white = mat('#7C55D6', 0.28, coat=1), mat('#FBF7FF', 0.4, coat=0.5)
    b = Bee(root, coat='#C98A3A', dark='#3A2430', ruff='#E8C288', skin='#DFA455', limbs='#3A2430', eye='#8A3FB0', belly=(0.70, 0.64, 0.64), chest=(0.62, 0.54, 0.46),
            head=(0.70, 0.58, 0.58), bands=2, ruff_length=0.16, ruff_from=0.52, coat_length=0.10, sting=False, feet=violet, tail_turn=20)
    # Real drones have eyes twice the size of a worker's, touching on top of the head.
    b.eyes(size=0.315, apart=0.285, z=0.12, lids=lids(asleep, 6), look=(4, -6), iris=0.56, pupil=0.34)
    b.smile(width=0.15, z=-0.34, curve=0.03, lean=0.03, thick=0.024)
    h = b.head
    tube(h, [(-0.72, 0.04, 0.0), (-0.60, 0.05, 0.50), (0, 0.06, 0.76), (0.60, 0.05, 0.50), (0.72, 0.04, 0.0)], 0.062, violet)
    for s in (-1, 1):
        rod(h, (s * 0.60, 0.04, -0.04), (s * 0.70, 0.04, -0.04), 0.25, mat('#3A2430', 0.7), bevel=0.04)
        rod(h, (s * 0.68, 0.04, -0.04), (s * 0.86, 0.04, -0.04), 0.225, violet, bevel=0.05)
        rod(h, (s * 0.85, 0.04, -0.04), (s * 0.885, 0.04, -0.04), 0.11, white, bevel=0.012)
    b.feelers(start=0.56, high=0.30, spread=0.30, droop=0.06)
    # An open shirt of petals.
    shirt = mat('#2FB3A0', 0.8, bumps=(45, 0.2))
    o = ball(root, (0, 0.06, CHEST - 0.10), (0.70, 0.62, 0.58), shirt, keep=lambda v: -0.62 < v.z < 0.62 and not (v.y < 0 and abs(v.x) < 0.30 - 0.12 * v.z), fine=4)
    o.modifiers.new('thick', 'SOLIDIFY').thickness = 0.03
    for x, y, z in ((-0.50, -0.42, 0.10), (-0.62, -0.28, -0.24), (-0.36, -0.52, -0.20), (0.44, -0.46, 0.06), (0.58, -0.30, -0.20), (-0.66, -0.08, 0.10), (-0.58, -0.22, 0.32)):
        n = Vector((x / 0.70, y / 0.62, z / 0.58)).normalized()
        q = Vector((n.x * 0.735, 0.06 + n.y * 0.655, CHEST - 0.10 + n.z * 0.615))
        f = group(root, q)
        f.rotation_mode = 'QUATERNION'
        f.rotation_quaternion = n.to_track_quat('-Y', 'Z')
        for i in range(5):
            a = i * 2 * math.pi / 5
            ball(f, (0.055 * math.cos(a), 0, 0.055 * math.sin(a)), (0.045, 0.012, 0.045), mat('#FFE3EE', 0.7))
        ball(f, (0, -0.008, 0), (0.03, 0.014, 0.03), mat('#FFB02A', 0.7))
    # The drink.
    b.arm(1, (0.92, -0.34, 1.16), (0.52, -0.84, 1.26), thick=0.08, sleeve=None, fist=0.13)
    g = group(root, (0.48, -0.98, 1.18), (0, 6, 0))
    lathe(g, [(0, -0.22), (0.15, -0.21), (0.19, 0.16), (0, 0.17)], mat('#FFB01F', 0.1, coat=1, glow=0.12))
    lathe(g, [(0, -0.26), (0.17, -0.25), (0.22, 0.24)], mat('#A9CFE0', 0.10, alpha=0.10))
    ring(g, (0, 0, 0.24), 0.222, 0.018, white)
    tube(g, [(0.03, 0, -0.10), (-0.02, 0.02, 0.34), (-0.10, 0.10, 0.54), (-0.24, 0.24, 0.60)], 0.028, mat('#F0506E', 0.4))
    slab(g, hexagon(0.13, 90), 0.04, mat('#FFD04A', 0.4, coat=0.5), at=(0.20, 0, 0.27), turn=(0, 0, 0), bevel=0.012)
    b.arm(-1, (-0.98, -0.10, 1.18), (-0.66, -0.52, 0.96), thick=0.08, fist=0.13)
    return b


def queen(root, asleep=False):
    """Her majesty: long, deep amber, a comb crown, a fur-trimmed mantle and a honey scepter."""
    gold, violet = mat('#F2B63A', 0.18, metal=1), mat('#6B2FA0', 0.65, bumps=(50, 0.2))
    gem = mat('#B06BFF', 0.05, coat=1, glow=0.25)
    b = Bee(root, coat='#E8921A', dark='#3A160C', ruff='#FFE2A6', skin='#F6B24C', limbs='#3A160C', eye='#7A3FC0', belly=(0.46, 0.43, 0.96), chest=(0.46, 0.41, 0.44),
            head=(0.59, 0.53, 0.58), bands=5, ruff_length=0.10, fuzzy_head=0.07, tail_turn=38, hatted=True, feet=violet, head_z=2.44)
    b.eyes(size=0.225, lids=lids(asleep, 34), look=(6, -4), lid='#B884E0')
    b.brows(z=0.35, tilt=-0.0, arch=0.06, width=0.12, thick=0.026)
    b.smile(width=0.11, z=-0.28, curve=0.05, thick=0.034, color='#B02A48')
    b.cheeks('#EE6A62')
    # Lashes.
    for s in (-1, 1):
        for k in range(3):
            p = b.on_face(s * (0.36 + 0.05 * k), 0.16 - 0.05 * k, 0.10)
            tube(b.head, [p, p + Vector((s * 0.09, -0.05, 0.05 - 0.015 * k))], 0.018, b.dark, taper=[1, 0.3])
    # Crown: six cells standing in a ring.
    c = group(b.head, (0, 0.02, 0.50), (-8, 0, 0))
    ring(c, (0, 0, 0), 0.43, 0.05, gold)
    ring(c, (0, 0, 0.11), 0.445, 0.03, gold)
    for i in range(8):
        a = math.radians(i * 45 - 90)
        q = group(c, (0.445 * math.cos(a), 0.445 * math.sin(a), 0.20), (0, 0, math.degrees(a) + 90))
        slab(q, [(-0.15, -0.16), (0.15, -0.16), (0.15, 0.07), (0, 0.27 if i % 2 == 0 else 0.17), (-0.15, 0.07)], 0.05, gold, bevel=0.015)
        ball(q, (0, 0, 0.31 if i % 2 == 0 else 0.21), 0.05, gold)
        if i % 2 == 0:
            slab(q, hexagon(0.085, 90), 0.05, gem, at=(0, -0.025, 0.0), bevel=0.02)
    lathe(c, [(0.41, 0.04), (0.38, 0.22), (0.24, 0.32), (0, 0.34)], violet)
    b.feelers(start=0.42, high=0.48, spread=0.66, droop=0.02)
    # Mantle with spotted fur.
    cape = [(0.36, 0.40), (0.54, 0.24), (0.66, -0.10), (0.78, -0.60), (0.86, -1.02)]
    o = lathe(root, cape, violet, at=(0, 0.12, CHEST), squash=0.86)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < -0.05 and abs(v.co.x) < 0.30 + 0.34 * (0.4 - v.co.z)], context='VERTS')
    bm.to_mesh(o.data)
    bm.free()
    o.modifiers.new('thick', 'SOLIDIFY').thickness = 0.04
    white = [(0, '#FFFBF2')]
    n = 13
    for i in range(n):
        a = math.radians(360 * i / n)
        q = ball(root, (0.37 * math.cos(a), -0.02 + 0.34 * math.sin(a), CHEST + 0.36), (0.12, 0.12, 0.10), fur(white))
        fuzz(q, 0.07, 500, kids=6, seed=40 + i)
    for i in range(20):
        a = math.radians(-32 + 244 * i / 19)
        q = ball(root, (0.86 * math.cos(a), 0.12 + 0.75 * math.sin(a), CHEST - 1.02), (0.115, 0.115, 0.10), fur(white))
        fuzz(q, 0.07, 420, kids=6, seed=60 + i)
    slab(root, hexagon(0.12, 90), 0.06, gem, at=(0, -0.45, CHEST + 0.20), turn=(-14, 0, 0), bevel=0.03)
    ring(root, (0, -0.44, CHEST + 0.20), 0.125, 0.028, gold, turn=(76, 0, 0))
    # Scepter with a drop of honey.
    b.arm(1, (0.78, -0.34, 1.28), (0.72, -0.72, 1.50))
    b.arm(-1, (-0.68, -0.26, 1.12), (-0.26, -0.62, 1.12))
    g = group(root, (0.72, -0.82, 1.52), (4, 8, 0))
    rod(g, (0, 0, -0.80), (0, 0, 0.66), 0.036, gold)
    for z in (-0.80, 0.30, 0.62):
        ball(g, (0, 0, z), 0.066, gold)
    lathe(g, [(0, 0.66), (0.15, 0.72), (0.18, 0.84), (0.13, 0.98), (0.04, 1.13), (0, 1.19)], mat('#FFB01F', 0.05, coat=1, soft=0.4, glow=0.25), detail=1)
    for i in range(4):
        a = i * math.pi / 2 + 0.4
        tube(g, [(0.05 * math.cos(a), 0.05 * math.sin(a), 0.62), (0.20 * math.cos(a), 0.20 * math.sin(a), 0.78), (0.17 * math.cos(a), 0.17 * math.sin(a), 0.96)], 0.022, gold)
    return b


def hunee(root, asleep=False, alarmed=False):
    """The old forager who shows the player around: round, grey-browed, spectacles, a satchel of pollen."""
    leather, frame = mat('#8A4F28', 0.55, bumps=(16, 0.5)), mat('#7B4AA8', 0.22, coat=1)
    brass, grey = mat('#D9A038', 0.25, metal=1), fur([(0, '#EDE7DF')])
    b = Bee(root, coat='#F7BC3C', dark='#3A2415', ruff='#FFF1D2', skin='#F9C04E', limbs='#3A2415', eye='#7A4A22', belly=(0.66, 0.62, 0.68), chest=(0.52, 0.47, 0.42),
            head=(0.66, 0.57, 0.58), bands=3, ruff_length=0.26, coat_length=0.08, fuzzy_head=0.08, sting=False, feet=leather)
    h = b.head
    if alarmed:
        b.eyes(size=0.225, apart=0.25, z=0.06, lids=88, look=(4, 0), iris=0.40, pupil=0.20)
        b.grin(width=0.13, z=-0.24, depth=0.20, teeth=False)
    else:
        b.eyes(size=0.225, apart=0.25, z=0.06, lids=46, look=(8, -4), lower=66)
        b.smile(width=0.21, z=-0.25, curve=0.09, thick=0.026)
    b.cheeks('#F0703E', size=0.10, x=0.43)
    # Spectacles.
    for s in (-1, 1):
        p = b.on_face(s * 0.255, 0.05, 0.155)
        ring(h, p, 0.245, 0.030, frame, turn=(84, 0, s * 20))
        tube(h, [p + Vector((s * 0.23, 0.05, 0.02)), (s * 0.66, -0.18, 0.12), (s * 0.68, 0.10, 0.08)], 0.026, frame)
    tube(h, [b.on_face(-0.05, 0.07, 0.17), b.on_face(0, 0.10, 0.18), b.on_face(0.05, 0.07, 0.17)], 0.028, frame)
    # Big old brows.
    for s in (-1, 1):
        for k in range(5):
            t = k / 4 * 2 - 1
            up = (0.46 if alarmed else 0.37) + 0.05 * (1 - t * t) - (s * t * 0.06 if alarmed else 0)
            o = ball(h, b.on_face(s * 0.25 + t * 0.15, up, 0.05), (0.062, 0.05, 0.05), grey)
            fuzz(o, 0.11, 420, kids=8, droop=0.4, seed=80 + k)
    b.feelers(start=0.50, high=0.52 if alarmed else 0.40, spread=0.36, droop=-0.04 if alarmed else 0.10, tip=0.075)
    # The satchel, on a strap across the chest.
    tube(root, [(-0.36, -0.10, CHEST + 0.42), (-0.30, -0.52, CHEST + 0.12), (0.10, -0.66, CHEST - 0.26), (0.50, -0.52, CHEST - 0.56), (0.62, -0.20, CHEST - 0.62)], 0.055, leather)
    g = group(root, (0.56, -0.58, 0.80), (0, 0, 28), scale=1.12)
    box(g, (0, 0, 0), (0.25, 0.12, 0.19), leather, bevel=0.06)
    slab(g, [(-0.26, 0.20), (0.26, 0.20), (0.24, 0.02), (0.0, -0.09), (-0.24, 0.02)], 0.04, mat('#A8683A', 0.55, bumps=(16, 0.5)), at=(0, -0.14, 0), bevel=0.018)
    slab(g, hexagon(0.06, 90), 0.04, brass, at=(0, -0.17, -0.03), bevel=0.012)
    for x, y, z, r in ((-0.15, 0, 0.23, 0.10), (0.02, -0.02, 0.27, 0.12), (0.17, 0.01, 0.23, 0.10)):
        ball(g, (x, y, z), r, mat('#FFC21A', 0.85, bumps=(26, 1.0)))
    if alarmed:
        b.arm(-1, (-0.98, -0.20, 1.52), (-1.02, -0.40, 2.12), thick=0.075, fist=0.13)
        b.arm(1, (0.98, -0.30, 1.52), (1.04, -0.50, 2.12), thick=0.075, fist=0.13)
    else:
        b.arm(-1, (-0.92, -0.16, 1.20), (-0.60, -0.56, 0.98), thick=0.075, fist=0.125)
        b.arm(1, (0.98, -0.42, 1.38), (1.08, -0.72, 1.84), thick=0.075, fist=0.13)
    return b


def hunee_alarmed(root, asleep=False):
    return hunee(root, alarmed=True)


def _wasp_body(root, yellow, dark, eye, size=1.0):
    """Hard, shiny and thin-waisted: nothing about a wasp is soft."""
    shell, black = mat(yellow, 0.20, coat=0.9), mat(dark, 0.16, coat=1)
    b = Bee(root, coat=yellow, dark=dark, ruff=dark, skin=yellow, limbs=dark, eye=eye, belly=(0.36, 0.34, 0.92), chest=(0.42, 0.37, 0.44), head=(0.62, 0.50, 0.50),
            bands=5, shiny=True, tail_turn=40, sting=False, head_z=2.42)
    b.tail.location = (0, 0.22, CHEST - 0.44)
    rod(root, (0, 0.08, CHEST - 0.30), (0, 0.24, CHEST - 0.50), 0.085, black)
    lathe(b.tail, [(0.10, 0.12), (0.05, -0.06), (0, -0.42)], mat('#D8D2C8', 0.15, metal=1), at=(0, 0, b.belly_end))
    # A sharp chin and jaws.
    lathe(b.head, [(0.40, 0.0), (0.33, -0.20), (0.18, -0.36), (0, -0.42)], shell, at=(0, -0.10, -0.24), turn=(6, 0, 0), detail=1)
    cut_ball(b.head, (0, 0.02, 0.02), (0.645, 0.525, 0.525), black, (0, 0.55, 1), offset=0.42, thick=0.03)
    slab(b.head, [(-0.14, 0.30), (0.14, 0.30), (0, 0.02)], 0.03, black, at=(0, -0.475, 0.0), turn=(-14, 0, 0), bevel=0.01)
    # Bands on the chest.
    for z in (0.22, -0.06):
        r = math.sqrt(1 - (z / 0.44) ** 2)
        ring(root, (0, 0.05, CHEST + z), 0.42 * r, 0.036, shell, squash=0.88)
    return b, shell, black


def wasp(root, asleep=False):
    """A raider: striped red mask, horned iron cap, and a stolen sack."""
    iron, red = mat('#4A4D57', 0.3, metal=1, bumps=(8, 0.4)), mat('#B3261E', 0.75, bumps=(40, 0.2))
    b, shell, black = _wasp_body(root, '#F07A12', '#1A1214', '#C71F14')
    b.eyes(size=0.20, apart=0.24, z=0.06, lids=14, slant=0.60, look=(8, -4), white='#FFF3B8', lid='#1A1214', iris=0.50, lower=52)
    h = b.head
    # Bandit's scarf over the jaw.
    lathe(h, [(0.60, 0.10), (0.56, -0.12), (0.40, -0.40), (0.10, -0.66), (0, -0.68)], red, at=(0, -0.06, -0.18), squash=0.86, thick=0.02)
    for s in (0, 1):
        ribbon(h, [(0, 0.50, -0.14), (-0.14, 0.72, -0.16 - 0.1 * s), (-0.34, 0.92, -0.06 - 0.2 * s)], 0.08, red)
    # The cap, with horns.
    cut_ball(h, (0, 0.02, 0.06), (0.68, 0.57, 0.58), iron, (0, 0.18, 1), offset=0.42, thick=0.05)
    ring(h, (0, 0.03, 0.34), 0.625, 0.045, mat('#2A2B31', 0.4, metal=1), turn=(-10, 0, 0), squash=0.84)
    for s in (-1, 1):
        tube(h, [(s * 0.46, 0.0, 0.42), (s * 0.78, -0.02, 0.56), (s * 0.86, -0.08, 0.92)], 0.12, mat('#F0E3C4', 0.35, coat=0.4), taper=[1, 0.75, 0.1])
    b.feelers(start=0.52, high=0.34, spread=0.22)
    # A jagged blade.
    b.arm(1, (0.80, -0.36, 1.36), (0.70, -0.78, 1.62), thick=0.06)
    g = group(root, (0.70, -0.86, 1.64), (10, 24, -24))
    rod(g, (0, 0, -0.18), (0, 0, 0.14), 0.045, mat('#5A2F18', 0.6))
    rod(g, (-0.17, 0, 0.15), (0.17, 0, 0.15), 0.045, iron)
    slab(g, [(-0.09, 0.16), (0.10, 0.16), (0.14, 0.40), (0.10, 0.44), (0.16, 0.66), (0.11, 0.70), (0.10, 1.02), (-0.06, 0.70)], 0.045, mat('#C9CED8', 0.18, metal=1), bevel=0.015)
    b.arm(-1, (-0.78, -0.14, 1.26), (-0.56, -0.52, 1.02), thick=0.06)
    return b


def buzzkill(root, asleep=False, beaten=False):
    """The wasps' boss, with a high opinion of himself. Biker jacket, gold chain, scar."""
    hide, steel = mat('#5A1420', 0.32, coat=0.5, bumps=(14, 0.4)), mat('#C9CED8', 0.18, metal=1)
    gold = mat('#F0B429', 0.18, metal=1)
    b, shell, black = _wasp_body(root, '#F6D316', '#17141B', '#C71F14')
    h = b.head
    if beaten:
        b.eyes(size=0.22, apart=0.25, z=0.06, lids=60, look=(0, 0), white='#FFFBEA', lid='#17141B', iris=0.02, pupil=0.01)
        # Dizzy spirals.
        for s in (-1, 1):
            q = b.on_face(s * 0.25, 0.06, 0.135)
            pts = []
            for i in range(15):
                a, r = i * 0.85 * s, 0.012 + 0.0098 * i
                pts.append((q.x + r * math.cos(a), q.y - 0.02 + (r * 0.30) ** 2 * 4, q.z + r * math.sin(a)))
            tube(h, pts, 0.018, mat('#2A1712', 0.4))
        b.on_face(0, 0)
        tube(h, [(-0.16, -0.50, -0.36), (-0.08, -0.525, -0.32), (0, -0.53, -0.37), (0.08, -0.525, -0.32), (0.16, -0.50, -0.36)], 0.022, black)
        lump = ball(h, (0.20, -0.24, 0.52), (0.15, 0.15, 0.17), mat('#F0705E', 0.35, soft=0.4, coat=0.4))
        for a in (-35, 55):
            box(h, (0.20, -0.36, 0.60), (0.14, 0.012, 0.042), mat('#F7DDB6', 0.8), turn=(-38, a, 0), bevel=0.012)
        # Stars going round.
        for i in range(5):
            a = i * 2 * math.pi / 5 + 0.3
            star = [((0.12 if k % 2 == 0 else 0.052) * math.sin(k * math.pi / 5), (0.12 if k % 2 == 0 else 0.052) * math.cos(k * math.pi / 5)) for k in range(10)]
            slab(h, star, 0.05, mat('#FFD93B', 0.3, coat=1, glow=0.3), at=(0.72 * math.cos(a), 0.50 * math.sin(a), 0.74 + 0.10 * math.sin(a)), turn=(0, 0, 20), bevel=0.012)
    else:
        b.eyes(size=0.215, apart=0.25, z=0.06, lids=-4, slant=0.42, look=(6, -6), white='#FFFBEA', lid='#17141B', iris=0.56, lower=44)
        tube(h, [(-0.24, -0.44, -0.30), (-0.08, -0.525, -0.38), (0.10, -0.52, -0.36), (0.27, -0.42, -0.22)], 0.026, black, taper=[0.5, 1, 1, 0.6])
        lathe(h, [(0.045, 0), (0.0, -0.13)], mat('#FFFDF2', 0.2, coat=1), at=(0.12, -0.52, -0.35))
        # The scar.
        tube(h, [b.on_face(-0.40, 0.33, 0.06), b.on_face(-0.44, 0.02, 0.03), b.on_face(-0.42, -0.20, 0.01)], 0.014, mat('#A8542A', 0.5))
    # Swept-back crest of spikes.
    if not beaten:
        for i in range(4):
            rod(h, (0, -0.22 + 0.20 * i, 0.46 - 0.02 * i * i), (0, -0.02 + 0.26 * i, 0.88 - 0.09 * i), 0.10, mat('#C7201C', 0.35, coat=0.6), tip=0.01)
    m = b.limb
    for s in (-1, 1):
        pts = [(s * 0.26, -0.20, 0.44), (s * 0.50, -0.26, 0.66), (s * 0.86, -0.20, 0.36)] if beaten else [(s * 0.24, -0.22, 0.44), (s * 0.44, -0.18, 0.86), (s * 0.80, 0.16, 1.00)]
        tube(h, pts, 0.03, m, taper=[1.2, 1, 0.6])
    # Jacket.
    b.vest(hide, low=-0.70, size=1.13)
    for s in (-1, 1):
        slab(root, [(0.02, -0.02), (0.20, 0.16), (0.26, -0.02), (0.12, -0.30)] if s > 0 else [(-0.02, -0.02), (-0.12, -0.30), (-0.26, -0.02), (-0.20, 0.16)], 0.035, hide,
             at=(s * 0.02, -0.42, CHEST + 0.18), turn=(-14, 0, 0), bevel=0.012)
        cut_ball(root, (s * 0.44, 0.02, CHEST + 0.20), (0.20, 0.22, 0.17), black, (s * 0.5, 0, 1), thick=0.04)
        for k in range(3):
            a = math.radians(20 + 38 * k)
            n = Vector((s * math.cos(a), -0.15, math.sin(a))).normalized()
            q = Vector((s * 0.44 + n.x * 0.19, 0.02 + n.y * 0.2, CHEST + 0.20 + n.z * 0.16))
            rod(root, q, q + n * 0.17, 0.045, steel, tip=0.004)
    for i in range(11):
        a = math.pi * i / 10
        ball(root, (0.26 * math.cos(a), -0.36 - 0.12 * math.sin(a), CHEST + 0.30 - 0.24 * math.sin(a)), 0.034, gold)
    slab(root, hexagon(0.10, 90), 0.05, gold, at=(0, -0.55, CHEST - 0.02), turn=(-6, 0, 0), bevel=0.02)
    if beaten:
        b.arm(-1, (-0.70, -0.10, 1.20), (-0.60, -0.26, 0.74), thick=0.062, sleeve=hide)
        b.arm(1, (0.68, -0.20, 1.20), (0.52, -0.36, 0.74), thick=0.062, sleeve=hide)
    else:
        # One hand on his hip, the other pointing at the player's hive.
        b.arm(-1, (-0.84, -0.02, 1.26), (-0.42, -0.36, 1.06), thick=0.062, sleeve=hide, cuff=steel)
        b.arm(1, (0.84, -0.46, 1.32), (1.12, -0.84, 1.58), thick=0.062, sleeve=hide, cuff=steel)
        rod(root, (1.14, -0.88, 1.61), (1.27, -1.08, 1.70), 0.038, b.limb)
    return b


def buzzkill_beaten(root, asleep=False):
    return buzzkill(root, beaten=True)


def dancer(root, asleep=False):
    """The scout seen from above, for the waggle dance: head to the top of the picture."""
    leather = mat('#8A5128', 0.55, bumps=(14, 0.5), coat=0.15)
    dark, brass = mat('#3B1D12', 0.35, coat=0.3), mat('#E0A840', 0.22, metal=1)
    g = group(root, (0, 0, 0), (-90, 0, 0))
    belly = ball(g, (0, 0, -0.95), (0.58, 0.50, 0.92), fur(flip([(0, '#3B1D12'), (0.16, '#E8892B'), (0.34, '#3B1D12'), (0.48, '#E8892B'), (0.66, '#3B1D12'), (0.78, '#E8892B')]),
                                                           low=-0.92, high=0.92, wobble=0.03))
    fuzz(belly, 0.08, 7000, kids=8, droop=0)
    chest = ball(g, (0, 0, 0.12), (0.52, 0.48, 0.46), fur([(0, '#F4DDB0')]))
    fuzz(chest, 0.17, 6000, kids=9, droop=0)
    ball(g, (0, 0.10, 0.80), (0.50, 0.48, 0.42), leather)
    ring(g, (0, 0.02, 0.44), 0.40, 0.10, mat('#1FA596', 0.8, bumps=(38, 0.35)))
    tube(g, [(-0.48, 0.24, 0.92), (0, 0.60, 0.92), (0.48, 0.24, 0.92)], 0.045, dark)
    for s in (-1, 1):
        q = group(g, (s * 0.20, 0.42, 1.08), (-52, 0, 0))
        lathe(q, [(0.13, -0.06), (0.18, -0.03), (0.185, 0.05), (0.145, 0.08), (0.13, 0.05)], brass, detail=1)
        ball(q, (0, 0, 0.03), (0.135, 0.135, 0.06), mat('#49D3C4', 0.04, coat=1, glow=0.10))
        tube(g, [(s * 0.14, 0.10, 1.16), (s * 0.24, 0.12, 1.45), (s * 0.44, 0.10, 1.62)], 0.030, dark)
        ball(g, (s * 0.44, 0.10, 1.62), 0.07, dark)
        for z, out, end in ((0.36, 0.78, 0.72), (0.10, 0.92, 0.0), (-0.16, 0.86, -0.62)):
            tube(g, [(s * 0.40, 0, z), (s * out, 0.05, (z + end) / 2 + 0.06), (s * (out + 0.10), -0.05, end)], 0.055, dark, taper=[1.2, 1, 0.7])
    return None


def face(root, asleep=False):
    """Only the head of a plain bee, for the small icon that means "bees"."""
    b = Bee(root, coat='#FFB51E', skin='#FFC23C', fuzzy_head=0.10, eye='#5A3414')
    b.eyes(size=0.25, apart=0.25, z=0.03, lids=78, look=(4, 0), iris=0.74, pupil=0.48)
    b.smile(width=0.18, z=-0.28, curve=0.09, thick=0.034)
    b.cheeks('#F0683A', size=0.11)
    b.feelers(high=0.36, spread=0.40, tip=0.10)
    # Stripes over the crown say "bee" where there is no body to do it.
    for o in b.head.children:
        if o.particle_systems:
            o.data.materials.clear()
            o.data.materials.append(fur([(0, '#FFB51E'), (0.70, '#2A1A12'), (0.80, '#FFB51E'), (0.90, '#2A1A12')], low=-0.56, high=0.56, wobble=0.02))
    keep = {b.head, root, *b.head.children_recursive}
    for o in list(bpy.context.scene.objects):
        if o not in keep:
            bpy.data.objects.remove(o)
    return b
