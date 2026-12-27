"""The eight chambers. Each takes the root, its materials and the level, 1 to 5."""
import random
from parts import *


# MARK: Queen's Chamber: a coiled hall under a crocus

def queensChamber(root, look, level):
    slab_under(root, look, 7, level=level)
    f = FLOOR
    lathe(root, [(0, 0), (2.02, 0), (1.90, 0.20), (0, 0.20)], look.cream, at=(0, 0, f), bevel=0.05)
    ring(root, (0, 0, f + 0.20), 1.86, 0.075, look.gold if level >= 2 else look.propolis)
    f += 0.18
    grand = level >= 5
    coil = look.blackrope if grand else look.rope
    core = look.black if grand else look.deep
    dyes = ('#9A5BFF', '#35127A') if grand else ('#B682FF', '#7436D2')
    # Wings of gold behind the hall.
    if level >= 4:
        for s in (-1, 1):
            great_wing(root, look, (s * 0.85, 1.15, FLOOR + (1.7 if grand else 1.5)), s, 4.0 if grand else 2.7, pane=look.royal if grand else look.violet)
    r = 1.62
    wall = [1.60, 1.62, 1.66, 1.72, 1.78][level - 1]

    # Towers stand behind first, then beside the door.
    towers = []
    if level >= 5:
        towers += [(-1.72, 1.05, 2.45), (1.72, 1.05, 2.45)]
    if level >= 3:
        towers += [(-1.98, -0.42, 1.25 + 0.20 * (level - 3)), (1.98, -0.42, 1.25 + 0.20 * (level - 3))]
    for x, y, tall in towers:
        g = coils(root, (x, y, FLOOR), lambda t, tall=tall: (0.50 - 0.05 * t, tall * t), 0.115, coil, core)
        window(root, look, (x, y - 0.55, FLOOR + tall * 0.62), 0.14)
        petal_roof(root, look, (x, y, FLOOR + tall + 0.80), 0.60, 0.74, 7, *dyes, fringe='#FFC94A', wide=1.55, lean=104, curl=52)
        lathe(root, [(0.16, 0), (0.10, 0.12), (0.05, 0.34), (0, 0.42)], look.gold, at=(x, y, FLOOR + tall + 0.72), sides=24)
        if grand:
            spike(root, (x, y, FLOOR + tall + 0.9), (x, y, FLOOR + tall + 1.75), 0.10, look.gold)
        if level >= 4:
            for z in (0.12, tall - 0.10):
                ring(root, (x, y, FLOOR + z), 0.56, 0.07, look.gold)

    # The hall.
    coils(root, (0, 0, f), lambda t: (r * (1 - 0.10 * t ** 2.2), wall * t), 0.155, coil, core)
    if level >= 4:
        for z in (0.10, wall * 0.98):
            ring(root, (0, 0, f + z), r * 1.075 - 0.12 * (z > 1), 0.10, look.gold)
    if grand:
        # Stingers all around, under the roof.
        for i in range(12):
            a = math.radians(-90 + 15 + 30 * i)
            spike(root, (1.62 * math.cos(a), 1.62 * math.sin(a), f + wall - 0.05), (2.35 * math.cos(a), 2.35 * math.sin(a), f + wall + 0.62), 0.15, look.gold)
    top = f + wall
    door(root, look, (0, -r - 0.10, f - 0.02), 0.86, 1.22, frame=look.gold)
    for s in (-1, 1):
        a = math.radians(-90 + s * 43)
        window(root, look, ((r + 0.10) * math.cos(a), (r + 0.10) * math.sin(a), f + 0.92), 0.21, turn=s * 43, frame=look.gold)
        if level >= 2:
            a = math.radians(-90 + s * 66)
            banner(root, look, ((r + 0.20) * math.cos(a), (r + 0.20) * math.sin(a), f + 1.38), 0.42, 0.88, look.violet, turn=s * 60)
        if level >= 2:
            x = s * 0.86
            rod(root, (x, -1.86, f - 0.1), (x, -1.86, f + 0.62), 0.05, look.gold, sides=16)
            lantern(root, look, (x, -1.86, f + 0.78), 0.17)
    # The crocus roof.
    rise = 1.55
    lathe(root, [(r * 0.98, 0), (r * 0.74, 0.45), (0.45, rise * 0.72), (0, rise * 0.9)], mat('#6B34BE', 0.5), at=(0, 0, top - 0.10))
    petal_roof(root, look, (0, 0, top + rise), 1.75, 1.55, 9, *dyes, fringe='#FFC94A', wide=1.55, lean=100, curl=52)
    peak = top + rise
    if level >= 4:
        # A second, smaller hall on top.
        r2, w2 = 0.86, 0.72 if level == 4 else 0.86
        coils(root, (0, 0, peak - 0.30), lambda t: (r2 * (1 - 0.08 * t), w2 * t + 0.1), 0.125, coil, core)
        ring(root, (0, 0, peak - 0.18), r2 + 0.10, 0.09, look.gold)
        for s in (-38, 0, 38):
            a = math.radians(-90 + s)
            window(root, look, ((r2 + 0.10) * math.cos(a), (r2 + 0.10) * math.sin(a), peak + 0.28), 0.17, turn=s, frame=look.gold)
        petal_roof(root, look, (0, 0, peak - 0.18 + w2 + 0.85), 1.0, 0.92, 8, *dyes, fringe='#FFC94A', wide=1.55, lean=102, curl=52)
        peak = peak - 0.18 + w2 + 0.85
    # The bloom and the crown.
    size = [0.44, 0.48, 0.56, 0.60, 0.80][level - 1]
    lathe(root, [(size * 1.0, 0), (size * 0.8, 0.12), (size * 0.7, 0.18), (0, 0.18)], look.gold, at=(0, 0, peak - 0.10))
    crown(root, look, (0, 0, peak + 0.06), size, size * 1.15)
    if level == 1:
        for x, y in ((-1.35, -1.55), (1.4, -1.5)):
            for k in range(3):
                petal(root, (x + 0.1 * k, y, FLOOR), -160 + 70 * k, 0.36, 0.12, '#A66BF2', tip='#7A3BD0', lean=15, curl=25, material=look.painted)
    if level >= 3:
        for s in (-1, 1):
            statue(root, look, (s * 1.34, -1.98, FLOOR), [0.62, 0.84, 1.08][level - 3], turn=s * 14)


# MARK: Brood Nursery: a cradle of petals full of little ones

def grub(root, look, at, asleep=True):
    """A curled-up baby bee looking up at the viewer."""
    x, y, z = at
    skin = mat('#FFDF9E', 0.45, soft=0.4, coat=0.2)
    ball(root, (x, y + 0.03, z), (0.20, 0.16, 0.12), mat('#FFF0C8', 0.5, soft=0.4))
    ball(root, (x, y - 0.04, z + 0.10), (0.155, 0.135, 0.135), skin)
    # A little bonnet, a sleepy smile and pink cheeks.
    cut_ball(root, (x, y - 0.03, z + 0.115), (0.165, 0.145, 0.145), look.bonnet, (0, 0.55, 0.85), 0.18, thick=0.02)
    ball(root, (x, y + 0.02, z + 0.265), 0.035, look.white)
    f = lambda dx, dz: (x + dx, y - 0.04 - 0.139 * math.sqrt(max(0, 1 - (dx / 0.158) ** 2 - (dz / 0.138) ** 2)), z + 0.10 + dz)
    for s in (-1, 1):
        if asleep:
            tube(root, [f(s * 0.062 - 0.032, 0.026), f(s * 0.062, 0.006), f(s * 0.062 + 0.032, 0.026)], 0.011, look.dark)
        else:
            ball(root, f(s * 0.058, 0.02), (0.020, 0.012, 0.028), look.dark)
        ball(root, f(s * 0.100, -0.028), (0.026, 0.014, 0.018), look.blush)
    tube(root, [f(-0.024, -0.036), f(0, -0.050), f(0.024, -0.036)], 0.009, look.dark)


def broodNursery(root, look, level):
    slab_under(root, look, 4, level=level)
    f = FLOOR
    y0 = 0.05
    grand = level >= 5
    trim = '#FFC93A' if level >= 4 else None
    count = [5, 6, 7, 8, 9][level - 1]
    long = [1.50, 1.68, 1.90, 2.15, 2.45][level - 1]
    # A canopy of petals behind the bed.
    if level >= 3:
        for i in range(count - 1):
            t = (i + 0.5) / (count - 1)
            around = 180 - 180 * t
            petal(root, (0.74 * math.cos(math.radians(around)), y0 + 0.58 + 0.25 * math.sin(math.radians(around)), f + 0.1), around, long * 1.12, 0.44, '#8E0F45' if grand else '#E85A86', tip='#E8306F' if grand else '#FF9FBD', fringe=trim, lean=16, curl=16, cup=0.35, material=look.painted, point=0.1, start=0.4)
    for i in range(count):
        around = 194 - 208 * i / (count - 1)
        a = math.radians(around)
        petal(root, (0.88 * math.cos(a), y0 + 0.44 + 0.22 * math.sin(a), f + 0.1), around, long * (0.86 + 0.14 * math.sin(a)), 0.50, '#D61F63' if grand else '#FF7FA3', tip='#FF8DB4' if grand else '#FFD3DE', fringe=trim, lean=20, curl=34, cup=0.38, material=look.painted, point=0.1, start=0.42)
    # The bed.
    high = [0.42, 0.50, 0.58, 0.72, 0.92][level - 1]
    r = 1.38
    hexa(root, (0, y0 - 0.12, f), r, high, look.black if grand else look.wax, top=r * 0.97, bevel=0.08, point=False)
    hex_ring(root, (0, y0 - 0.12, f + high), r * 0.93, 0.085, look.cream if level < 4 else look.gold, point=False)
    for s in (-1, 1):
        if level >= 2:
            # Milk drops on the front corners.
            x, y = s * r * 0.5, y0 - 0.12 - r * 0.866
            ball(root, (x, y, f + high + 0.06), (0.13, 0.13, 0.15), look.gold if level >= 4 else look.white)
    if level >= 4:
        hex_ring(root, (0, y0 - 0.12, f + 0.08), r * 1.0, 0.075, look.gold, point=False)
    if grand:
        # A canopy fit for a princess, and stingers at the corners of the bed.
        arc = [(-1.52, 0.72, f), (-1.56, 0.80, f + 1.9), (-0.9, 0.86, f + 3.05), (0, 0.88, f + 3.35), (0.9, 0.86, f + 3.05), (1.56, 0.80, f + 1.9), (1.52, 0.72, f)]
        tube(root, arc, 0.10, look.gold)
        crown(root, look, (0, 0.86, f + 3.40), 0.46, 0.50)
        for x, z in ((-1.56, 1.9), (1.56, 1.9), (-0.9, 3.05), (0.9, 3.05)):
            ball(root, (x, 0.80, f + z), 0.16, look.gold)
        for s in (-1, 1):
            spike(root, (s * r * 0.98, y0 - 0.12, f + high * 0.6), (s * (r + 0.52), y0 - 0.2, f + high + 0.55), 0.14, look.gold)
    top = f + high
    cell = 0.298
    spots = []
    for q in range(-2, 3):
        for k in range(-2, 3):
            if abs(q + k) <= 2:
                x, y = cell * 1.5 * q, -cell * 1.732 * (k + q / 2)
                spots.append((x, y0 - 0.12 + y * 0.98, math.hypot(x, y)))
    spots.sort(key=lambda s: (round(s[2], 2), s[0]))
    capped = {5: 19, 4: 16, 3: 13, 2: 9, 1: 5}[level]
    shell = mat('#FFE9B8', 0.5, soft=0.3, coat=0.2)
    rnd = random.Random(level)
    for i, (x, y, _) in enumerate(spots):
        hex_ring(root, (x, y, top + 0.03), cell * 0.90, 0.045, look.wax, point=False)
        lathe(root, [(0, 0.012), (cell * 0.86, 0.012)], look.deep, at=(x, y, top), sides=6)
        if i % 3 == (1 if level < 3 else 2) or i == 0:
            grub(root, look, (x, y - 0.0, top + 0.09), asleep=rnd.random() < 0.65)
        else:
            ball(root, (x, y, top), (cell * 0.80, cell * 0.80, 0.13), shell)
    door(root, look, (0, y0 - 0.12 - r * 0.866 - 0.0, f), 0.42, min(0.46, high * 0.88), frame=look.gold if level >= 4 else look.cream, step=False)
    if level >= 3:
        # A mobile that hangs over the bed.
        x = 1.18
        tube(root, [(x, 0.55, f), (x + 0.10, 0.45, f + 1.6), (x - 0.35, 0.05, f + 2.25), (x - 0.85, -0.1, f + 2.15)], 0.05, look.gold)
        toys = [look.lit, look.red, look.violet, look.leaf][:level - 1]
        for i, m in enumerate(toys):
            px, py = x - 0.85 + 0.34 * math.cos(i * 2 * math.pi / len(toys)), -0.1 + 0.34 * math.sin(i * 2 * math.pi / len(toys))
            rod(root, (x - 0.85, -0.1, f + 2.13), (px, py, f + 2.02), 0.018, look.gold, sides=10)
            rod(root, (px, py, f + 2.02), (px, py, f + 1.72), 0.012, look.dark, sides=8)
            ball(root, (px, py, f + 1.66), 0.10, m)


# MARK: Nectar Cells: open wells, brim-full

def cascade(root, look, level):
    """Levels 4 and 5: cells piled up like organ pipes, nectar falling from the tallest into the
    ones in front, and a golden bee over it all."""
    f = FLOOR
    grand = level >= 5
    wall = look.black if grand else look.marble
    r = 0.60
    k = r * 1.76
    lift = 0.35 if grand else 0.0
    cells = [(0.5, 0.75, 1.55, 0), (-0.5, 0.75, 1.55, 0), (-1.0, -0.05, 0.86, 1), (1.0, -0.05, 0.86, 1), (0.0, -0.05, 1.22, 0), (0.5, -0.85, 0.42, 1), (-0.5, -0.85, 0.42, 1)]
    for i, (x, y, tall, honey) in enumerate(cells):
        tall = tall * (1.28 if grand else 1.0) + 0.05
        well(root, look, (x * k, y * k + 0.05, f), r, tall, look.honey if honey else look.nectar, rim=look.gold, wall=wall, drip=False, level=0.07)
        if grand:
            hex_ring(root, (x * k, y * k + 0.05, f + 0.10), r * 0.99, 0.05, look.gold)
        cells[i] = (x * k, y * k + 0.05, f + tall)
    # Falls: from a rim, over the edge, into the cell in front.
    def fall(a, b, wide=0.15, dx=0.0):
        (ax, ay, az), (bx, by, bz) = cells[a], cells[b]
        way = Vector((bx - ax, by - ay, 0)).normalized()
        p = Vector((ax, ay, az)) + way * r * 0.62
        q = Vector((ax, ay, az)) + way * r * 0.95
        s = Vector((ax, ay, 0)) + way * r * 1.16
        for d in (-1, 0, 1):
            side = Vector((-way.y, way.x, 0)) * d * wide * 0.95
            tube(root, [p + side + Vector((0, 0, -0.05)), q + side + Vector((0, 0, 0.07)), Vector((s.x, s.y, (az + bz) / 2 + 0.06)) + side, Vector((s.x, s.y, bz - 0.06)) + side + way * 0.03],
                 wide * 0.62, look.nectar if d else look.honey, taper=[1, 1.1, 0.9, 1.15])
    fall(0, 4)
    fall(1, 4)
    fall(4, 5)
    fall(4, 6)
    # The bee stands between the two tallest.
    x, y, z = (cells[0][0] + cells[1][0]) / 2, cells[0][1] + 0.10, cells[0][2]
    if grand:
        hexa(root, (x, y + 0.42, f), 0.42, z - f + 0.45, look.black, bevel=0.04)
        hex_ring(root, (x, y + 0.42, z + 0.45), 0.40, 0.06, look.gold)
        for s in (-1, 1):
            great_wing(root, look, (s * 0.42, y + 0.62, f + 1.35), s, 2.25, lean=8, pane=look.honey)
            spike(root, (s * 1.40, -0.05, f + 0.40), (s * 2.0, -0.18, f + 1.25), 0.15, look.gold)
        statue(root, look, (x, y + 0.40, z + 0.45), 1.10)
    else:
        statue(root, look, (x, y + 0.22, z + 0.02), 0.78, spear=False)
        for s in (-1, 1):
            leaf(root, (s * 1.30, 0.95, f), 90 - s * 70, 0.95, 0.24, look, lean=12, curl=60)


def nectarCells(root, look, level):
    slab_under(root, look, 3, level=level)
    f = FLOOR
    if level >= 4:
        return cascade(root, look, level)
    r = [0.72, 0.68, 0.62, 0.585, 0.585][level - 1]
    lift = 0.10 * (level - 1)
    # x and y in steps of the comb, how tall, from which level.
    wells = [(0.5, 0.75, 1.10, 1), (-0.5, 0.75, 0.86, 4), (-1.0, -0.05, 0.62, 3), (1.0, -0.05, 0.74, 2), (0.0, -0.05, 0.74, 1), (0.5, -0.85, 0.32, 5), (-0.5, -0.85, 0.40, 1)] if level > 1 else [(0.5, 0.42, 0.96, 1), (-0.52, 0.30, 0.66, 1), (0.02, -0.48, 0.42, 1)]
    k = r * 1.76
    shift = [0.10, 0.10, 0.10, 0.05, 0.05][level - 1]
    dip = (0.5, 0.75, 1.10) if level > 1 else (0.5, 0.42, 0.96)
    for i, (x, y, tall, start) in enumerate(wells):
        if level < start:
            continue
        rim = look.gold if level >= 4 else look.cream
        well(root, look, (x * k, y * k + shift, f), r, tall + lift, look.nectar if i % 2 else look.honey, rim=rim, wall=look.wax)
    # A dipper in the tall one.
    z = f + dip[2] + lift
    g = group(root, (dip[0] * k + 0.08, dip[1] * k + shift + 0.05, z - 0.02), (12, 26, 0))
    rod(g, (0, 0, 0.30), (0, 0, 1.15), 0.045, look.wood, sides=16)
    for i in range(4):
        s = [0.13, 0.17, 0.17, 0.12][i]
        ball(g, (0, 0, 0.02 + 0.095 * i), (s, s, 0.052), look.wood)
    if level >= 2:
        # A tap with a bucket under it.
        x, y = -0.5 * k, -0.85 * k + shift
        rod(root, (x, y - r * 0.80, f + 0.36), (x, y - r * 0.80 - 0.26, f + 0.36), 0.06, look.gold, sides=16)
        rod(root, (x, y - r * 0.80 - 0.22, f + 0.38), (x, y - r * 0.80 - 0.22, f + 0.26), 0.055, look.gold, sides=16)
        rod(root, (x - 0.12, y - r * 0.80 - 0.14, f + 0.49), (x + 0.12, y - r * 0.80 - 0.14, f + 0.49), 0.035, look.red, sides=12)
        lathe(root, [(0, 0), (0.15, 0), (0.19, 0.20), (0.15, 0.20), (0.14, 0.15), (0, 0.15)], look.wood, at=(x, y - r * 0.80 - 0.24, f), sides=32)
        lathe(root, [(0, 0.17), (0.15, 0.17)], look.nectar, at=(x, y - r * 0.80 - 0.24, f), sides=32)
    if level >= 3:
        for around, at in ((200, (-1.30, 0.95, f)), (-20, (1.32, 0.98, f)), (150, (-1.30, 1.0, f)), (35, (1.30, 1.0, f))):
            leaf(root, at, around, 0.95, 0.24, look, lean=12, curl=60)


# MARK: Ripening Gallery: frames of comb and a fan

def comb_frame(parent, look, at, width, tall, turn=0, capped=0.3, seed=1, level=1):
    """An upright wooden frame full of honey comb, as a beekeeper hangs them."""
    root = group(parent, at, (0, 0, turn))
    y = z = 0
    w = width / 2
    t = 0.085 if level < 5 else 0.11
    post, beam = (look.wood, look.plank) if level < 5 else (look.black, look.black)
    for s in (-1, 1):
        box(root, (s * w, y, z + tall / 2), (t, 0.13, tall / 2 + 0.02), post, bevel=0.03)
    box(root, (0, y, z + tall), (w + 0.26, 0.15, t), beam, bevel=0.03)
    box(root, (0, y, z + 0.06), (w, 0.13, 0.07), beam, bevel=0.03)
    box(root, (0, y, z + tall / 2), (w - 0.04, 0.05, tall / 2 - 0.04), look.honey, bevel=0.01)
    if level >= 4:
        # Bound in gold.
        rod(root, (-w - 0.24, y - 0.15, z + tall + t), (w + 0.24, y - 0.15, z + tall + t), 0.045, look.gold, sides=14)
        for s in (-1, 1):
            rod(root, (s * (w - t), y - 0.13, z), (s * (w - t), y - 0.13, z + tall - t), 0.030, look.gold, sides=12)
            ball(root, (s * (w + 0.26), y - 0.02, z + tall), 0.13, look.gold)
    rnd = random.Random(seed)
    c = 0.135
    cap = mat('#FFE7AE', 0.5, soft=0.3)
    row = 0
    zz = z + 0.20
    while zz < z + tall - 0.12:
        x = -w + 0.18 + (c * 0.9 if row % 2 else 0)
        while x < w - 0.13:
            share = (zz - z) / tall
            g = group(root, (x, y - 0.075, zz))
            if share > 1 - capped + rnd.uniform(-0.12, 0.12):
                slab(g, hexagon(c * 0.95), 0.07, cap, bevel=0.02)
            else:
                pts = hexagon(c * 0.95)
                for i in range(6):
                    a, b = pts[i], pts[(i + 1) % 6]
                    rod(g, (a[0], 0, a[1]), (b[0], 0, b[1]), 0.024, look.wax, sides=8)
            x += c * 1.80
        zz += c * 1.56
        row += 1
    for x, long in ((-w * 0.35, 0.22), (w * 0.45, 0.30)):
        tube(root, [(x, y - 0.12, z + 0.16), (x, y - 0.16, z + 0.02), (x, y - 0.16, z + 0.16 - long)], 0.05, look.nectar, taper=[1, 0.7, 1.3])


def turbine(root, look, at, size, blades, level, spin=0):
    """A great fan of bee wings in a ring of gold, facing the viewer."""
    x, y, z = at
    grand = level >= 5
    g = group(root, at, (14, 0, 0))
    ring(g, (0, 0.06, 0), size, size * 0.075, look.black if grand else look.wood, turn=(90, 0, 0))
    ring(g, (0, -0.02, 0), size * 0.98, size * 0.035, look.gold, turn=(90, 0, 0))
    pane = mat('#8FD0FF' if grand else '#BFE4FF', 0.12, coat=1.0)
    for i in range(blades):
        h = group(g, (0, 0, 0), (0, 360 / blades * i + spin, 0))
        long = size * 0.88
        edge = []
        for k in range(36):
            a = 2 * math.pi * k / 36
            rise = (1 - math.cos(a)) / 2
            edge.append((math.sin(a) * (0.30 + 0.70 * rise ** 0.9) * long * 0.30 + long * 0.10 * math.sin(math.pi * rise), 0.06 + rise * long))
        slab(h, edge, 0.045, pane, bevel=0.012)
        tube(h, [(px, -0.02, pz) for px, pz in edge[::4]], size * 0.030, look.gold, closed=True)
    ball(g, (0, -0.06, 0), size * 0.20, look.gold)
    spike(g, (0, -0.10, 0), (0, -0.10 - size * 0.45, 0), size * 0.12, look.black if grand else look.gold)
    if grand:
        for i in range(8):
            a = math.radians(45 * i + 22)
            spike(g, (size * math.cos(a), 0.04, size * math.sin(a)), (size * 1.24 * math.cos(a), 0.04, size * 1.24 * math.sin(a)), size * 0.085, look.gold)


def turbines(root, look, level, tall):
    f = FLOOR
    post = look.black if level >= 5 else look.wood
    if level == 4:
        rod(root, (0, 0.95, f), (0, 0.95, f + tall + 0.95), 0.13, post, sides=20)
        turbine(root, look, (0, 0.82, f + tall + 1.02), 0.90, 5, level, 14)
        return
    for s in (-1, 1):
        rod(root, (s * 1.30, 0.70, f), (s * 1.30, 0.70, f + tall + 0.35), 0.13, post, sides=20)
        turbine(root, look, (s * 1.34, 0.60, f + tall + 0.42), 0.62, 5, level, 20 * s)
    rod(root, (0, 1.0, f), (0, 1.0, f + tall + 1.5), 0.17, post, sides=20)
    turbine(root, look, (0, 0.86, f + tall + 1.62), 1.16, 7, level, 8)


def ripeningGallery(root, look, level):
    slab_under(root, look, 4, level=level)
    f = FLOOR
    tall = [1.40, 1.44, 1.52, 1.62, 1.74][level - 1]
    if level >= 4:
        turbines(root, look, level, tall)
    # A windmill with wings for blades blows over the frames.
    if 2 <= level <= 3:
        hub = (0.0, 0.80, f + tall + [0, 0.62, 0.66, 0.76, 0.90][level - 1])
        for s in (-1, 1):
            rod(root, (s * 0.42, 1.0, f), (s * 0.05, 0.95, hub[2]), 0.07, look.wood, sides=16)
        blades = [0, 3, 4, 5, 6][level - 1]
        long = [0, 0.72, 0.78, 0.86, 0.96][level - 1]
        pane = mat('#BFE4FF', 0.15, coat=1.0, glow=0.12)
        g = group(root, hub, (12, 0, 0))
        for i in range(blades):
            h = group(g, (0, 0, 0), (0, 360 / blades * i + 14, 0))
            edge = []
            for k in range(40):
                a = 2 * math.pi * k / 40
                rise = (1 - math.cos(a)) / 2
                edge.append((math.sin(a) * (0.30 + 0.70 * rise ** 0.9) * long * 0.36, 0.06 + rise * long))
            slab(h, edge, 0.035, pane, bevel=0.01)
            tube(h, [(x, -0.02, z) for x, z in edge[::4]], 0.030, look.gold if level >= 4 else look.wood, closed=True)
            tube(h, [(0, -0.02, 0.05), (0.03, -0.02, long * 0.5), (0, -0.02, long * 0.92)], 0.018, look.white)
        ball(root, (hub[0], hub[1] - 0.10, hub[2]), 0.17, look.gold)
        ball(root, (hub[0], hub[1] - 0.25, hub[2]), 0.075, look.red)
    # The frames: one, two like an open book, or three.
    share = 0.18 + 0.12 * level
    if level == 1:
        comb_frame(root, look, (0, -0.04, f + 0.12), 2.1, tall, 0, share, 1)
    elif level == 2:
        for s in (-1, 1):
            comb_frame(root, look, (s * 0.68, 0.06, f + 0.10), 1.26, tall, s * -18, share, 3 + s)
        hexa(root, (0, 0.34, f + tall - 0.12), 0.30, 0.34, look.wood, bevel=0.03)
        ball(root, (0, 0.30, f + tall + 0.26), 0.13, look.gold)
    else:
        for s in (-1, 1):
            comb_frame(root, look, (s * 1.06, -0.02, f + 0.08), 0.92, tall * 0.80, s * 26, share, 5 + s, level)
        comb_frame(root, look, (0, 0.12, f + 0.12), 1.36, tall, 0, share, 7, level)
    # The ledge the fanning bees stand on.
    box(root, (0, -0.76, f + 0.12), (1.12, 0.42, 0.10), look.deck if level < 5 else look.black, bevel=0.04)
    if level >= 4:
        rod(root, (-1.12, -1.18, f + 0.14), (1.12, -1.18, f + 0.14), 0.07, look.gold, sides=16)
    for s in (-1, 1):
        box(root, (s * 1.0, -0.76, f + 0.03), (0.08, 0.36, 0.05), look.wood, bevel=0.02)
        # Drip pans.
        x = s * 1.42
        if level >= 3:
            leaf(root, (x * 0.93, 0.30, f), 90 - s * 85, 0.8, 0.22, look, lean=15, curl=55)
            leaf(root, (x * 0.93, 0.36, f), 90 - s * 50, 0.9, 0.22, look, lean=10, curl=40)
    if level >= 4:
        for s in (-1, 1):
            rod(root, (s * 0.98, -0.62, f + 0.2), (s * 0.98, -0.62, f + 0.55), 0.04, look.gold, sides=12)
            lantern(root, look, (s * 0.98, -0.62, f + 0.68), 0.15)


# MARK: Honey Stores: pots, barrels and at last a great glass tank

def cask(root, look, at, radius, long, turn=0):
    """A barrel on its side with a tap, its end towards the viewer."""
    g = group(root, at, (90, 0, turn))
    prof = [(0, 0), (radius * 0.86, 0), (radius * 0.97, long * 0.25), (radius, long * 0.5), (radius * 0.97, long * 0.75), (radius * 0.86, long), (0, long)]
    lathe(g, prof, look.wood, bevel=0.02)
    for t, k in ((0.10, 0.93), (0.34, 1.0), (0.68, 1.0), (0.92, 0.91)):
        ring(g, (0, 0, long * t), radius * k, 0.045, look.gold)
    lathe(g, [(0, 0.03), (radius * 0.74, 0.03)], look.deck, at=(0, 0, long))
    rod(g, (0, -radius * 0.35, long), (0, -radius * 0.35, long + 0.16), 0.05, look.gold, sides=14)
    return g


def vault(root, look):
    """Level 5: a black tank bound in gold, a vault door in front, and what is inside it."""
    f, y, r, tall = FLOOR, 0.46, 1.12, 2.35
    lathe(root, [(0, 0), (r * 1.22, 0), (r * 1.14, 0.26), (0, 0.26)], look.black, at=(0, y, f), bevel=0.03)
    ring(root, (0, y, f + 0.26), r * 1.13, 0.07, look.gold)
    honey = two_tone('#E67C04', '#FFBE2E', 0, tall, rough=0.08, coat=1.0, soft=0.1)
    lathe(root, [(0, 0), (r, 0), (r, tall)], honey, at=(0, y, f + 0.2))
    for k in (0.04, 0.50, 1.0):
        ring(root, (0, y, f + 0.22 + tall * k), r * 1.02, 0.10, look.gold)
    for i in range(10):
        a = math.radians(36 * i - 90 + 18)
        c, s = math.cos(a), math.sin(a)
        rod(root, (c * r * 1.03, y + s * r * 1.03, f + 0.2), (c * r * 1.03, y + s * r * 1.03, f + tall + 0.2), 0.075, look.black, sides=16)
    # The roof: a black dome with ribs of gold, stingers around it and a crown.
    z = f + tall + 0.22
    lathe(root, [(r * 1.20, 0), (r * 1.18, 0.14), (r * 1.02, 0.52), (r * 0.62, 0.92), (r * 0.30, 1.06), (0, 1.08)], look.black, at=(0, y, z), detail=1)
    ring(root, (0, y, z + 0.04), r * 1.20, 0.10, look.gold)
    for i in range(10):
        a = math.radians(36 * i - 90)
        c, s = math.cos(a), math.sin(a)
        tube(root, [(c * r * k, y + s * r * k, z + h) for k, h in ((1.20, 0.10), (1.05, 0.53), (0.64, 0.95), (0.28, 1.09))], 0.055, look.gold)
        spike(root, (c * r * 1.18, y + s * r * 1.18, z + 0.05), (c * r * 1.62, y + s * r * 1.62, z + 0.50), 0.12, look.gold)
    crown(root, look, (0, y, z + 1.04), 0.42, 0.48)
    # The door.
    g = group(root, (0, y - r - 0.28, f + 0.92), (90, 0, 0))
    lathe(g, [(0, -0.3), (0.80, -0.3), (0.80, 0), (0.70, 0.10), (0, 0.10)], look.black, bevel=0.03)
    ring(g, (0, 0, 0.04), 0.76, 0.085, look.gold)
    ring(g, (0, 0, 0.12), 0.50, 0.04, look.gold)
    for i in range(8):
        a = math.radians(45 * i + 22)
        ball(g, (0.63 * math.cos(a), 0.63 * math.sin(a), 0.11), 0.055, look.gold)
    for i in range(3):
        a = math.radians(60 * i + 15)
        c, s = 0.40 * math.cos(a), 0.40 * math.sin(a)
        rod(g, (-c, -s, 0.24), (c, s, 0.24), 0.040, look.gold, sides=14)
        for k in (-1, 1):
            ball(g, (k * c, k * s, 0.24), 0.075, look.gold)
    slab(group(g, (0, 0, 0.22), (-90, 0, 0)), hexagon(0.17), 0.18, look.honey, bevel=0.02)
    # Gold, stacked, and two casks.
    for s in (-1, 1):
        gold_bars(root, look, (s * 1.20, -0.36, f), rows=3, size=0.145, turn=s * 16)
    gold_bars(root, look, (-0.10, -1.62, f), rows=2, size=0.125, turn=-8)
    jar(root, look, (0.62, -1.36, f), 0.27, 0.46, lid=look.gold, face=False)


def honeyStores(root, look, level):
    slab_under(root, look, 4, level=level)
    f = FLOOR
    if level >= 5:
        return vault(root, look)
    if level >= 3:
        # The tank: glass, honey and a wax roof.
        r = [0, 0, 0.72, 0.84, 0.96][level - 1]
        tall = [0, 0, 1.55, 1.95, 2.25][level - 1]
        y = 0.52
        lathe(root, [(0, 0), (r * 1.12, 0), (r * 1.06, 0.20), (0, 0.20)], look.propolis, at=(0, y, f), bevel=0.03)
        honey = two_tone('#E67C04', '#FFBE2E', 0, tall, rough=0.08, coat=1.0, soft=0.1)
        nodes(honey)[1].inputs['Emission Color'].default_value = lin('#FF9A10')
        nodes(honey)[1].inputs['Emission Strength'].default_value = 0.32
        lathe(root, [(0, 0), (r, 0), (r, tall)], honey, at=(0, y, f + 0.15))
        for k in ((0.0, 0.50, 1.0) if level < 5 else (0.0, 0.34, 0.68, 1.0)):
            ring(root, (0, y, f + 0.20 + (tall - 0.06) * k), r * 1.02, 0.065, look.gold)
        for a in range(-150, 0, 40):
            c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
            rod(root, (c * r * 1.02, y + s * r * 1.02, f + 0.15), (c * r * 1.02, y + s * r * 1.02, f + tall + 0.15), 0.04, look.gold, sides=12)
        rnd = random.Random(4)
        for i in range(9):
            a = math.radians(rnd.uniform(-150, -30))
            ball(root, (r * math.cos(a), y + r * math.sin(a), f + rnd.uniform(0.4, tall)), rnd.uniform(0.03, 0.06), look.nectar)
        z = f + tall + 0.15
        coils(root, (0, y, z), dome(r * 1.08, 0.55, 0.7), 0.11, look.rope, look.deep)
        ball(root, (0, y, z + 0.72), 0.13, look.gold)
        if level >= 5:
            crownlet = [(0.20, 0), (0.12, 0.10), (0.05, 0.36), (0, 0.42)]
            lathe(root, crownlet, look.gold, at=(0, y, z + 0.76), sides=24)
    if level == 4:
        for i in range(8):
            a = math.radians(45 * i - 90 + 22)
            spike(root, (0.90 * math.cos(a), 0.52 + 0.90 * math.sin(a), f + 2.16), (1.24 * math.cos(a), 0.52 + 1.24 * math.sin(a), f + 2.52), 0.09, look.gold)
        crown(root, look, (0, 0.52, f + 2.72), 0.30, 0.34)
        gold_bars(root, look, (0.60, -1.08, f), rows=2, size=0.115, turn=12)
    if level <= 2:
        jar(root, look, (0.06, 0.55, f), 0.62, 1.12, face=False)
    if level >= 2:
        cask(root, look, (1.02, 0.42, f + 0.46), 0.44, 1.05, turn=14)
    if level >= 4:
        cask(root, look, (-1.04, 0.42, f + 0.36), 0.44, 1.05, turn=-14)
    jar(root, look, (-0.86, -0.06 if level < 4 else -0.16, f), 0.50, 0.86, lid=look.red if level >= 2 else None)
    if level < 2:
        jar(root, look, (0.88, -0.02, f), 0.50, 0.86)
    if level >= 3:
        jar(root, look, (0.90, -0.62 if level < 4 else -0.36, f), 0.36, 0.60, lid=look.leaf)
    jar(root, look, (0.0, -0.86, f), 0.54, 0.94, band=look.gold if level >= 3 else None)
    if level >= 5:
        jar(root, look, (-0.66, -0.98, f), 0.27, 0.46, lid=look.violet, face=False)
        jar(root, look, (0.68, -1.0, f), 0.27, 0.46, lid=look.red, face=False)


# MARK: Wax Works: the builders' yard

def stripes(parent, look, size, at, turn=(0, 0, 0), count=8, colors=('#FFC22E', '#2F2A2A'), sag=0.0, scallop=True):
    """An awning: striped cloth, `size` (width, depth), with a scalloped edge in front."""
    g = group(parent, at, turn)
    w, d = size
    mats = [mat(c, 0.55, coat=0.15) for c in colors]
    for i in range(count):
        x0, x1 = -w / 2 + w * i / count, -w / 2 + w * (i + 1) / count
        bm = bmesh.new()
        rows = []
        for k in range(9):
            t = k / 8
            y = d / 2 - d * t
            z = -sag * math.sin(math.pi * t)
            rows.append([bm.verts.new((x0, y, z)), bm.verts.new((x1, y, z))])
        if scallop:
            for k in range(1, 6):
                a = k / 6
                hw = (x1 - x0) / 2 * math.cos(math.pi / 2 * a ** 2.2)
                m = (x0 + x1) / 2
                rows.append([bm.verts.new((m - hw, -d / 2 - 0.02, -0.26 * a)), bm.verts.new((m + hw, -d / 2 - 0.02, -0.26 * a))])
        for a, b in zip(rows, rows[1:]):
            bm.faces.new([a[0], a[1], b[1], b[0]])
        finish(from_bmesh(bm), mats[i % len(mats)], g, thick=0.05)
    return g


def wax_block(root, look, x, y, z, turn=0, m=None):
    hexa(root, (x, y, z), 0.37, 0.36, m or look.wax, top=0.34, bevel=0.05, point=False).rotation_euler.z = math.radians(turn)
    hexa(root, (x, y, z + 0.35), 0.20, 0.025, look.cream, bevel=0.01, point=False).rotation_euler.z = math.radians(turn)


def gear(parent, at, radius, material, turn=(0, 0, 0), teeth=10):
    g = group(parent, at, turn)
    pts = []
    for i in range(teeth):
        for k, r in ((0.0, 0.78), (0.25, 0.80), (0.32, 1.0), (0.68, 1.0), (0.75, 0.80)):
            a = 2 * math.pi * (i + k) / teeth
            pts.append((radius * r * math.cos(a), radius * r * math.sin(a)))
    slab(g, pts, radius * 0.30, material, bevel=0.015)
    return g


def waxWorks(root, look, level):
    slab_under(root, look, 4, level=level)
    f = FLOOR
    grand = level >= 5
    post = look.black if grand else look.wood
    dyes = ('#FFC22E', '#1D1821')
    high = [1.75, 1.90, 2.05, 2.30, 2.70][level - 1]
    # The melting pot with its chimney, from level 3.
    if level >= 3:
        x, y = -1.12, 0.42
        coils(root, (x, y, f), lambda t: (0.52 - 0.10 * t, (1.0 if not grand else 1.35) * t), 0.115, look.blackrope if grand else look.rope, look.black if grand else look.deep)
        door(root, look, (x, y - 0.60, f), 0.36, 0.44, frame=look.propolis, step=False)
        tall = [0, 0, 1.0, 1.45, 1.95][level - 1]
        lift = 0.35 if grand else 0
        lathe(root, [(0, 0), (0.26, 0), (0.20, tall), (0.27, tall), (0.27, tall + 0.14), (0.15, tall + 0.14), (0.15, tall), (0, tall)], look.black if grand else look.propolis, at=(x, y, f + 1.02 + lift), bevel=0.02)
        if level >= 4:
            for z in (0.12, tall * 0.5, tall + 0.07):
                ring(root, (x, y, f + 1.02 + lift + z), 0.27 if z > tall else 0.25, 0.055, look.gold)
        for i, (dx, dz, s) in enumerate(((0.04, 0.36, 0.17), (0.18, 0.62, 0.22), (0.10, 0.92, 0.17))):
            if level >= 4 or i < 2:
                ball(root, (x + dx, y, f + 1.02 + lift + tall + dz - 0.06), (s, s, s * 0.9), mat('#FFF7E8', 0.9, soft=0.3))
    # Posts and striped roof.
    cx = 0.10 if level < 3 else 0.30
    w = 1.05 if level < 3 else 0.95
    for sx in (-1, 1):
        rod(root, (cx + sx * w, 0.84, f), (cx + sx * w, 0.84, f + high), 0.085, post, sides=20)
        rod(root, (cx + sx * w, 0.02, f), (cx + sx * w, 0.02, f + high - 0.22), 0.095, post, sides=20)
        ring(root, (cx + sx * w, 0.02, f + 0.14), 0.10, 0.045, look.gold if level >= 2 else look.propolis)
    rod(root, (cx - w, 0.72, f + high * 0.55), (cx + w, 0.72, f + high * 0.55), 0.06, post, sides=16)
    stripes(root, look, (2 * w + 0.46, 1.16), (cx, 0.46, f + high + 0.02), (24, 0, 0), count=8, sag=0.05, colors=dyes)
    rod(root, (cx - w - 0.23, 0.98, f + high + 0.27), (cx + w + 0.23, 0.98, f + high + 0.27), 0.07, post, sides=16)
    if level >= 4:
        # Ridge and edge of gold, with stingers at the ends.
        rod(root, (cx - w - 0.25, 0.94, f + high + 0.36), (cx + w + 0.25, 0.94, f + high + 0.36), 0.075, look.gold, sides=18)
        for s in (-1, 1):
            spike(root, (cx + s * (w + 0.20), 0.94, f + high + 0.34), (cx + s * (w + 0.62), 0.94, f + high + 0.86), 0.12, look.gold)
    # Blocks of wax.
    blocks = [(-0.38, -0.16, 0), (0.40, -0.16, 0), (0.01, -0.16, 1), (0.78, -0.62, 0), (0.01, 0.40, 0), (0.40, 0.45, 1), (-0.38, 0.45, 1), (0.01, 0.40, 2)]
    for i, (x, y, layer) in enumerate(blocks[:3 + level]):
        wax_block(root, look, cx + x, y - 0.05, f + 0.37 * layer, turn=i * 7 % 13 - 6, m=look.gold if grand and i in (2, 5, 7, 3) else None)
    # The anvil block in front, with a hammer on it.
    x, y = (-0.10, -1.02)
    lathe(root, [(0, 0), (0.30, 0), (0.27, 0.34), (0, 0.34)], post, at=(x, y, f), bevel=0.03, sides=40)
    hexa(root, (x, y, f + 0.34), 0.21, 0.13, look.cream, bevel=0.03, point=False)
    g = group(root, (x + 0.06, y - 0.05, f + 0.55), (0, 74, 24))
    rod(g, (0, 0, -0.36), (0, 0, 0.30), 0.038, post, sides=14)
    box(g, (0, 0, 0.30), (0.17, 0.085, 0.085), look.iron, bevel=0.025)
    # A crane, from level 2.
    if level >= 2:
        x, y = cx + w + 0.34, 0.15
        big = [0, 1.0, 1.1, 1.35, 1.75][level - 1]
        t = f + high + [0, 0.10, 0.30, 0.55, 0.75][level - 1]
        box(root, (x, y, f + 0.08), (0.24, 0.24, 0.08), look.iron if level < 5 else look.gold, bevel=0.03)
        rod(root, (x, y, f), (x, y, t), 0.085 * big, post, sides=20)
        ex, ey, ez = x - 0.93 * (1 + (big - 1) * 0.35), y - 0.70 * (1 + (big - 1) * 0.6), t + 0.20 * big
        rod(root, (x + 0.16, y, t - 0.12), (ex, ey, ez), 0.075 * big, post, sides=20)
        rod(root, (x, y, t - 0.55), (x - 0.48, y - 0.36, t + 0.02), 0.05 * big, look.gold if level >= 4 else post, sides=16)
        if level >= 4:
            for k in (0.25, 0.5, 0.75):
                p = Vector((x, y, t - 0.06)).lerp(Vector((ex, ey, ez)), k)
                ball(root, p, 0.10 * big, look.gold)
            ball(root, (ex, ey, ez), 0.12 * big, look.gold)
        gear(root, (x, y - 0.13 * big, t - 0.10), (0.20 + 0.02 * level) * big, look.gold)
        long = 0.62 * (1 if level < 5 else 0.9)
        rod(root, (ex, ey, ez), (ex, ey, ez - long), 0.02 * big, look.dark, sides=8)
        ring(root, (ex, ey, ez - long), 0.055 * big, 0.018 * big, look.iron, turn=(90, 0, 0))
        h = group(root, (ex, ey, ez - long - 0.24 * big), (0, 0, 12), scale=big)
        slab(h, hexagon(0.24), 0.14, look.gold if grand else look.wax, bevel=0.03)
        slab(h, hexagon(0.13), 0.17, look.cream, bevel=0.02)
    if level >= 4:
        s = 1.0 if level == 4 else 1.55
        gear(root, (cx - 0.22, 1.02, f + high + 0.42 + 0.16 * s), 0.40 * s, look.gold, teeth=12)
        gear(root, (cx + 0.26 * s, 1.04, f + high + 0.44), 0.26 * s, look.steel, turn=(0, 14, 0))


# MARK: Pollen Pantry: a market stall of baskets

POLLEN = [('#F9A800', '#FFD84A'), ('#F26A1B', '#FFA04A'), ('#E8435E', '#FF8C9B'), ('#8C5BE0', '#BE9BFF'), ('#7DB52A', '#BFE05A'), ('#F2DB7A', '#FFF6C4')]


def basket(root, look, at, radius, color, tall=0.42, seed=1, heaped=0.42):
    g = group(root, at)
    weave = rope('#D79A4E', '#7A4518', twists=26, slant=0)
    for i in range(4):
        t = i / 3
        r = radius * (0.80 + 0.20 * t)
        n = 14
        tube(g, [(r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n), 0.06 + (tall - 0.08) * t) for k in range(n)], tall * 0.17, weave, closed=True)
    lathe(g, [(0, 0), (radius * 0.80, 0), (radius * 0.96, tall), (0, tall)], look.wood)
    heap(g, (0, 0, tall - 0.02), radius * 0.92, *POLLEN[color], seed=seed, tall=radius * heaped * 1.55, grain=0.095)
    return g


def pollenPantry(root, look, level):
    slab_under(root, look, 3, level=level)
    f = FLOOR
    high = [1.45, 1.55, 1.85, 2.0, 2.30][level - 1]
    # A shelf at the back from level 3.
    if level >= 3:
        box(root, (0, 0.72, f + 0.62), (1.18, 0.36, 0.055), look.plank, bevel=0.02)
        for s in (-1, 1):
            box(root, (s * 1.12, 0.72, f + 0.32), (0.06, 0.32, 0.32), look.wood, bevel=0.02)
        for i, x in enumerate((-0.70, 0.0, 0.70)):
            if i < level - 1:
                basket(root, look, (x, 0.66, f + 0.67), 0.33, (i + 3) % 6, tall=0.32, seed=i + 9)
    # The parasol: one big upside-down flower. Later a pagoda of them.
    y = 0.52
    if level <= 3:
        rod(root, (0, 0.86, f), (0, 0.62, f + high + 0.55), 0.075, look.wood, sides=20)
        petal_roof(root, look, (0, y, f + high + 0.62), [1.12, 1.2, 1.30][level - 1], 0.52, 8, '#FFC93A', '#FF8F1F', fringe='#FFF0B8', wide=1.4, lean=72, curl=50)
        ball(root, (0, 0.50, f + high + 0.68), (0.20, 0.20, 0.15), look.propolis)
    else:
        grand = level >= 5
        post = look.black if grand else look.wood
        dyes = ('#F2541B', '#8A1408') if grand else ('#FFB52E', '#F0701A')
        for s in (-1, 1):
            for py in (0.02, 1.0):
                rod(root, (s * 0.98, py, f), (s * 0.90, py, f + high + 0.35), 0.085, post, sides=20)
                ring(root, (s * 0.98, py, f + 0.10), 0.12, 0.05, look.gold)
        z = f + high + 0.72
        for r2, lift in ((1.42, 0), (1.02, 0.74), (0.66, 1.36)) if grand else ((1.34, 0), (0.86, 0.66)):
            if lift:
                lathe(root, [(r2 * 0.62, 0), (r2 * 0.58, 0.55), (0, 0.55)], look.black if grand else look.wax, at=(0, y, z + lift - 0.52), sides=8, smooth=False)
                for k in range(8):
                    a = math.radians(45 * k - 90)
                    slab(group(root, (r2 * 0.60 * math.cos(a), y + r2 * 0.60 * math.sin(a), z + lift - 0.40), (0, 0, 45 * k)), hexagon(0.09), 0.06, look.lit, bevel=0)
            petal_roof(root, look, (0, y, z + lift), r2, 0.42, 8, *dyes, fringe='#FFC93A', wide=1.4, lean=78, curl=40)
            # Tips that turn up in gold.
            for k in range(8):
                a = math.radians(45 * k - 90)
                c, s = math.cos(a), math.sin(a)
                spike(root, (c * r2 * 0.94, y + s * r2 * 0.94, z + lift - r2 * 0.34), (c * r2 * 1.22, y + s * r2 * 1.22, z + lift - r2 * 0.10), 0.075, look.gold)
            top = z + lift
        lathe(root, [(0.22, 0), (0.15, 0.14), (0.17, 0.22), (0.07, 0.36), (0.04, 0.72), (0, 0.80)], look.gold, at=(0, y, top - 0.05), sides=24)
    # Baskets in front.
    spots = [(-0.78, 0.10, 0.46, 0, 1), (0.78, 0.10, 0.46, 2, 1), (0.0, -0.42, 0.50, 1, 1), (-0.62, -0.62, 0.30, 4, 4), (0.62, -0.62, 0.30, 3, 2), (0.0, -1.02, 0.28, 5, 3)]
    for i, (x, y, r, color, start) in enumerate(spots):
        if level >= start and not (level >= 4 and i in (3, 4)):
            basket(root, look, (x, y, f), r, color, tall=r * 0.88, seed=i + 1)
    # A scoop stuck in the middle heap.
    g = group(root, (0.16, -0.40, f + 0.80), (30, 38, 0))
    rod(g, (0, 0, 0), (0, 0, 0.50), 0.038, look.wood, sides=14)
    ball(g, (0, 0, 0.52), 0.06, look.gold)
    if level >= 4:
        for s in (-1, 1):
            chest(root, look, (s * 0.94, -0.52, f), 0.30 if level == 4 else 0.38, s * 18, 1 if s < 0 else 3)


def chest(root, look, at, size, turn, color):
    """A treasure chest that no longer shuts, it is so full of pollen."""
    g = group(root, at, (0, 0, turn), scale=size)
    box(g, (0, 0, 0.42), (1.0, 0.68, 0.42), look.black, bevel=0.06)
    for x in (-0.72, 0, 0.72):
        box(g, (x, -0.02, 0.42), (0.10, 0.70, 0.44), look.gold, bevel=0.03)
    h = group(g, (0, 0.66, 0.84), (-62, 0, 0))
    lathe(h, [(0, -1.0), (0.66, -1.0), (0.66, 1.0), (0, 1.0)], look.black, at=(0, -0.62, 0), turn=(0, 90, 0), sides=32)
    for x in (-0.72, 0.72):
        ring(h, (x, -0.62, 0), 0.67, 0.09, look.gold, turn=(0, 90, 0))
    heap(g, (0, -0.05, 0.80), 0.72, *POLLEN[color], seed=color, tall=0.62, grain=0.20)


# MARK: Guard Post: a lookout with teeth

def lookout(level):
    """The height of the platform on screen, in points. The app puts a guard there."""
    return (62 + 15 * level) * 0.64


def guardPost(root, look, level):
    slab_under(root, look, 3, level=level)
    f = FLOOR
    deck = up(lookout(level))
    grand = level >= 5
    coil, core = (look.blackrope, look.black) if grand else (look.rope, look.deep)
    post = look.black if grand else look.wood
    # Sharpened stakes around the foot.
    stake = wood('#B9783A', '#7A4519')
    count = [0, 5, 7, 9, 11][level - 1]
    for i in range(count):
        for s in (-1, 1):
            a = math.radians(-90 + s * (34 + i * 104 / max(count, 1)))
            x, y = 1.12 * math.cos(a), 0.05 + 1.02 * math.sin(a)
            g = group(root, (x, y, f), (0, 0, math.degrees(a)))
            h = group(g, (0, 0, 0), (0, 14, 0))
            lathe(h, [(0, 0), (0.105, 0), (0.105, 0.52), (0, 0.76)], look.black if grand else stake, sides=10)
            if level >= 4:
                lathe(h, [(0.115, 0.50), (0.115, 0.56), (0, 0.92)], look.gold, sides=10)
    if level >= 2:
        ring(root, (0, 0.05, f + 0.30), 1.13, 0.035, look.rope, squash=0.92)
    # The tower.
    hexa(root, (0, 0.06, f), 0.94, 0.26, look.propolis, top=0.84, bevel=0.05, point=False)
    wall = deck - f - 0.36
    coils(root, (0, 0.06, f + 0.22), lambda t: (0.70 - 0.16 * t, wall * t), 0.12, coil, core)
    if level >= 4:
        for t in (0.03, 0.55, 1.0):
            ring(root, (0, 0.06, f + 0.22 + wall * t), 0.80 - 0.16 * t, 0.075, look.gold)
    door(root, look, (0, -0.74, f + 0.20), 0.42, 0.60, frame=look.propolis, step=False)
    if level >= 3:
        for s in (-1, 1):
            a = math.radians(-90 + s * 46)
            shield(root, look, (0.74 * math.cos(a), 0.06 + 0.74 * math.sin(a), f + 0.80), 0.24, turn=s * 46)
    if level >= 4:
        wasp_skull(root, look, (0, -0.80 if not grand else -0.78, f + wall * 0.66 + 0.1), 0.50 if level == 4 else 0.66)
    if 2 <= level <= 3:
        window(root, look, (0, -0.60, f + wall * 0.80), 0.12, frame=look.propolis)
    # Braces and the platform.
    for s in (-1, 1):
        for y in (-0.42, 0.52):
            rod(root, (s * 0.50, y * 0.7 + 0.06, deck - 0.78), (s * 0.80, y, deck - 0.10), 0.055, post, sides=14)
    hexa(root, (0, 0.06, deck - 0.16), 1.02, 0.16, post, top=1.08, bevel=0.04, point=False)
    hexa(root, (0, 0.06, deck - 0.01), 0.88, 0.02, look.steel if grand else look.deck, bevel=0.005, point=False)
    # Teeth, with the front left open for the guard.
    rim = look.gold if level >= 4 else look.cream
    if level >= 4:
        hex_ring(root, (0, 0.06, deck - 0.06), 1.06, 0.065, look.gold, point=False)
        # Horns that curl up from the corners of the platform.
        size = 1.0 if level == 4 else 1.45
        for a in ((0, 180) if level == 4 else (0, 180, 60, 120)):
            x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
            spike(root, (x * 0.98, 0.06 + y * 0.98, deck - 0.12), (x * (1.0 + 0.42 * size), 0.06 + y * 1.25, deck + 0.62 * size), 0.13 * size, look.gold if a in (0, 180) or not grand else look.black)
    for i in range(6):
        a0, a1 = math.radians(60 * i), math.radians(60 * i + 60)
        if i == 4:
            continue
        for t in (0.0, 0.33, 0.67, 1.0) if i in (5, 3) else (0.12, 0.5, 0.88):
            x = 0.97 * (math.cos(a0) * (1 - t) + math.cos(a1) * t)
            y = 0.06 + 0.97 * (math.sin(a0) * (1 - t) + math.sin(a1) * t)
            if y < -0.62:
                continue
            hexa(root, (x, y, deck), 0.135, 0.27, rim, top=0.12, bevel=0.025)
    flag(root, look, (-0.62, 0.62, deck), [1.15, 1.2, 1.28, 1.36, 1.44][level - 1], look.red, wide=0.78, high=0.46)
    if level >= 4:
        # A horn on a stand, to call the hive.
        x, y, z = 0.66, 0.52, deck
        rod(root, (x, y, z), (x, y, z + 0.52), 0.045, look.wood, sides=14)
        tube(root, [(x + 0.28, y, z + 0.62), (x + 0.05, y - 0.03, z + 0.55), (x - 0.18, y - 0.12, z + 0.66), (x - 0.32, y - 0.22, z + 0.90)], 0.13, look.gold, taper=[0.35, 0.55, 0.8, 1.25])
        ball(root, (x - 0.335, y - 0.235, z + 0.93), (0.12, 0.12, 0.06), look.hole, turn=(35, -25, 0))
    if grand:
        flag(root, look, (0.40, 0.72, deck), 1.75, look.red, wide=0.86, high=0.50)
        # Stinger cannons halfway up.
        for s in (-1, 1):
            z = f + wall * 0.60
            g = group(root, (s * 0.62, -0.34, z), (14, 0, s * 34))
            rod(g, (0, 0.2, 0), (0, -0.62, 0), 0.17, look.black, sides=24)
            for y in (-0.10, -0.36, -0.60):
                ring(g, (0, y, 0), 0.175, 0.045, look.gold, turn=(90, 0, 0))
            lathe(g, [(0.12, 0), (0.09, 0.14), (0, 0.46)], look.gold, at=(0, -0.60, 0), turn=(90, 0, 0), sides=20)
        for s in (-1, 1):
            rod(root, (s * 0.52, -1.18, f), (s * 0.52, -1.18, f + 0.62), 0.055, look.black, sides=14)
            lathe(root, [(0, 0), (0.10, 0), (0.19, 0.18), (0.15, 0.18), (0, 0.10)], look.gold, at=(s * 0.52, -1.18, f + 0.60), sides=24)
            flame(root, (s * 0.52, -1.18, f + 0.74), 0.17)


def flame(root, at, size):
    x, y, z = at
    for k, color, g in ((1.0, '#FF6A1A', 1.3), (0.62, '#FFC93A', 1.8)):
        lathe(root, [(0, -size * 0.6 * k), (size * 0.85 * k, 0), (size * 0.72 * k, size * 0.6 * k), (size * 0.25 * k, size * 1.5 * k), (0, size * 2.0 * k)], mat(color, 0.6, glow=g), at=(x, y - (0.10 if k < 1 else 0), z), sides=24, detail=1)


def shield(root, look, at, size, turn=0):
    g = group(root, at, (0, 0, turn))
    pts = [(-1, 0.8), (0, 1.05), (1, 0.8), (0.95, -0.1), (0.55, -0.75), (0, -1.15), (-0.55, -0.75), (-0.95, -0.1)]
    slab(g, [(x * size * 1.16, z * size * 1.14) for x, z in pts], 0.07, look.gold, bevel=0.02)
    slab(g, [(x * size * 0.94, z * size * 0.94) for x, z in pts], 0.10, look.red, bevel=0.02)
    slab(g, hexagon(size * 0.42), 0.13, look.gold, bevel=0.02)


CHAMBERS = {'queensChamber': (queensChamber, 7), 'broodNursery': (broodNursery, 4), 'nectarCells': (nectarCells, 3), 'ripeningGallery': (ripeningGallery, 4),
            'honeyStores': (honeyStores, 4), 'waxWorks': (waxWorks, 4), 'pollenPantry': (pollenPantry, 3), 'guardPost': (guardPost, 3)}
CANVAS = {7: (320, 350, 80), 4: (220, 290, 76), 3: (200, 270, 62), 1: (100, 120, 36)}
