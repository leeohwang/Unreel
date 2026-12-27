"""The wasps, the dancing scout from above and the face icon. The bees themselves are in cast.py."""
import math
from kit import *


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
