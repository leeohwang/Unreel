"""Shared pieces of the buildings: materials, comb tiles, coiled wax, petals, doors, jars, flowers.

One unit is 40 points of the app's world. The ground is z = 0 and the viewer looks along +y,
from above, at the same angle as the hive's floor (see HiveLayout.tilt).
"""
import math
import os
import sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../bees'))
from kit import *

TILT = 0.62
UNIT = 40
CELL = 72 / UNIT                      # from one cell to the next in a row
RADIUS = CELL / math.sqrt(3)          # middle to corner
FLOOR = 0.27                          # top of the slab the buildings stand on


def up(points):
    """The height that looks `points` tall on screen."""
    return points / UNIT / math.sqrt(1 - TILT ** 2)


# MARK: Materials

def nodes(m):
    t = m.node_tree
    return t, t.nodes['Principled BSDF']


def two_tone(a, b, low, high, axis='Z', rough=0.45, soft=0.1, coat=0.15):
    """Runs from `a` to `b` along an object's own axis."""
    m = mat(a, rough, soft=soft, coat=coat)
    t, n = nodes(m)
    co = t.nodes.new('ShaderNodeTexCoord')
    sep = t.nodes.new('ShaderNodeSeparateXYZ')
    r = t.nodes.new('ShaderNodeMapRange')
    r.inputs['From Min'].default_value, r.inputs['From Max'].default_value = low, high
    ramp = t.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = lin(a), lin(b)
    t.links.new(co.outputs['Object'], sep.inputs[0])
    t.links.new(sep.outputs[axis], r.inputs['Value'])
    t.links.new(r.outputs[0], ramp.inputs[0])
    t.links.new(ramp.outputs[0], n.inputs['Base Color'])
    return m


def painted(rough=0.45, soft=0.15, coat=0.2):
    """Takes its color from the mesh (see `petal`)."""
    m = mat('#FFFFFF', rough, soft=soft, coat=coat)
    t, n = nodes(m)
    a = t.nodes.new('ShaderNodeVertexColor')
    a.layer_name = 'Col'
    t.links.new(a.outputs['Color'], n.inputs['Base Color'])
    return m


def rope(color='#F3BE4E', dark='#A8641C', twists=46, slant=7.0):
    """Coils bound with thread: slanting grooves all the way around."""
    m = mat(color, 0.55, soft=0.12, coat=0.12)
    t, n = nodes(m)
    co = t.nodes.new('ShaderNodeTexCoord')
    sep = t.nodes.new('ShaderNodeSeparateXYZ')
    t.links.new(co.outputs['Object'], sep.inputs[0])

    def op(kind, a, b=None):
        k = t.nodes.new('ShaderNodeMath')
        k.operation = kind
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                k.inputs[i].default_value = v
            elif v is not None:
                t.links.new(v, k.inputs[i])
        return k.outputs[0]
    turn = op('ADD', op('MULTIPLY', op('ARCTAN2', sep.outputs['Y'], sep.outputs['X']), twists), op('MULTIPLY', sep.outputs['Z'], slant * 3))
    wave = op('POWER', op('MULTIPLY', op('ADD', op('SINE', turn), 1.0), 0.5), 0.45)
    ramp = t.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = lin(dark), lin(color)
    ramp.color_ramp.elements[1].position = 0.75
    bump = t.nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.7
    bump.inputs['Distance'].default_value = 0.05
    t.links.new(wave, ramp.inputs[0])
    t.links.new(wave, bump.inputs['Height'])
    t.links.new(ramp.outputs[0], n.inputs['Base Color'])
    t.links.new(bump.outputs[0], n.inputs['Normal'])
    return m


def wood(color='#A8672F', dark='#6B3A16', axis='Z'):
    """Planks and posts, with grain along `axis`."""
    m = mat(color, 0.6, coat=0.08)
    t, n = nodes(m)
    co = t.nodes.new('ShaderNodeTexCoord')
    place = t.nodes.new('ShaderNodeMapping')
    place.inputs['Scale'].default_value = [0.9 if a == axis else 11 for a in 'XYZ']
    noise = t.nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 1.3
    noise.inputs['Detail'].default_value = 3
    ramp = t.nodes.new('ShaderNodeValToRGB')
    e = ramp.color_ramp.elements
    e[0].position, e[0].color, e[1].position, e[1].color = 0.34, lin(dark), 0.56, lin(color)
    bump = t.nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.35
    bump.inputs['Distance'].default_value = 0.03
    t.links.new(co.outputs['Object'], place.inputs[0])
    t.links.new(place.outputs[0], noise.inputs['Vector'])
    t.links.new(noise.outputs['Fac'], ramp.inputs[0])
    t.links.new(noise.outputs['Fac'], bump.inputs['Height'])
    t.links.new(ramp.outputs[0], n.inputs['Base Color'])
    t.links.new(bump.outputs[0], n.inputs['Normal'])
    return m


class Look:
    """Every material, made once for each picture."""

    def __init__(self):
        self.cream = mat('#FBE3A6', 0.5, soft=0.25, coat=0.15)
        self.tile = mat('#EFC67E', 0.55, soft=0.15, coat=0.12, bumps=(3, 0.25))
        self.marble = mat('#FFF1CF', 0.30, soft=0.2, coat=0.5)
        self.marble = mat('#FFF1CF', 0.30, soft=0.2, coat=0.5)
        self.black = mat('#2A2430', 0.22, coat=1.0)
        self.steel = mat('#4A4552', 0.28, metal=0.5, coat=0.6)
        self.blackrope = rope('#4B4152', '#151017')
        self.royal = mat('#5B21B6', 0.30, coat=0.6)
        self.wax = mat('#F6C44F', 0.42, soft=0.25, coat=0.25)
        self.deep = mat('#D98B1E', 0.45, soft=0.1, coat=0.2)
        self.propolis = mat('#8E431A', 0.4, coat=0.35)
        self.dark = mat('#3B1D0D', 0.6)
        self.hole = mat('#2A130A', 0.9)
        self.honey = mat('#FF9E0B', 0.08, coat=1.0, glow=0.28)
        self.nectar = mat('#FFC928', 0.07, coat=1.0, glow=0.30)
        self.lit = mat('#FFD95A', 0.4, glow=1.5)
        self.gold = mat('#FFC53A', 0.22, metal=0.55, coat=0.8, glow=0.10)
        self.iron = mat('#6E7686', 0.32, metal=0.6, coat=0.3)
        self.violet = mat('#8A4FE0', 0.42, coat=0.35, soft=0.05)
        self.red = mat('#E8412F', 0.45, coat=0.25)
        self.white = mat('#FFF8E6', 0.45, coat=0.2, soft=0.1)
        self.leaf = mat('#6DB33A', 0.45, coat=0.25, soft=0.1)
        self.moss = mat('#8CC24A', 0.7, bumps=(9, 0.6))
        self.stone = mat('#B9B4AC', 0.65, bumps=(6, 0.5))
        self.wood = wood()
        self.plank = wood(axis='X')
        self.deck = wood('#C98A48', '#8A5426', axis='Y')
        self.rope = rope()
        self.painted = painted()
        self.bonnet = mat('#FF86A8', 0.6)
        self.blush = mat('#FF8E7A', 0.6)
        self.shine = mat('#FFFFFF', 0.3, glow=1.2)


# MARK: Comb

def hexa(parent, at, radius, tall, material, top=None, bevel=0.05, point=True, foot=None):
    """A six-sided block; `top`: the radius up there. `point`: a corner towards the viewer."""
    foot = radius if foot is None else foot
    top = radius if top is None else top
    return lathe(parent, [(0, 0), (foot, 0), (top, tall), (0, tall)], material, at=at, turn=(0, 0, 30 if point else 0), sides=6, bevel=bevel, smooth=False)


def footprint(cells):
    """The middles of the covered cells on the ground."""
    at = {7: [(0, 0), (1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)], 4: [(0, 0), (1, 0), (0, 1), (1, -1)],
          3: [(0, 0), (1, 0), (0, 1)], 1: [(0, 0)]}[cells]
    pts = [(CELL * (q + r / 2), -RADIUS * 1.5 * r) for q, r in at]
    mx, my = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
    return [(x - mx, y - my) for x, y in pts]


def slab_under(root, look, cells, top=None, side=None, level=1):
    """One thick tile for each cell, with a rim. It gets grander with the level: a line of gold
    at 2, a gold rim at 3, gold sides and pale marble at 4, black stone set in gold at 5."""
    side = side or (look.propolis if level < 4 else look.gold if level == 4 else look.black)
    top = top or (look.tile if level < 4 else look.marble if level == 4 else look.black)
    for x, y in footprint(cells):
        hexa(root, (x, y, 0), RADIUS * 0.985, FLOOR - 0.07, side, bevel=0.03)
        if level >= 2:
            hexa(root, (x, y, FLOOR - 0.115), RADIUS * 1.0, 0.035 if level == 2 else 0.065, look.gold, bevel=0.012)
        hexa(root, (x, y, FLOOR - 0.10), RADIUS * 0.96, 0.10, top, bevel=0.045)
        if level >= 4:
            hexa(root, (x, y, FLOOR - 0.013), RADIUS * 0.80, 0.02, look.gold, bevel=0.008)
        hexa(root, (x, y, FLOOR - 0.005), RADIUS * 0.74, 0.02, top, bevel=0.012)


def well(parent, look, at, radius, tall, fill, rim=None, wall=None, level=0.10, drip=True, point=True):
    """An open cell filled nearly to the brim."""
    x, y, z = at
    inner = radius * 0.76
    lathe(parent, [(0, 0), (radius * 0.96, 0), (radius, tall * 0.5), (radius * 0.98, tall), (inner, tall), (inner, tall - 0.3), (0, tall - 0.3)],
          wall or look.wax, at=at, turn=(0, 0, 30 if point else 0), sides=6, bevel=0.045, smooth=False)
    if rim:
        hex_ring(parent, (x, y, z + tall), radius * 0.89, radius * 0.13, rim, point)
    if fill:
        lathe(parent, [(0, 0.02), (inner * 0.6, 0.015), (inner * 1.02, 0), (inner * 1.02, -0.1)], fill, at=(x, y, z + tall - level), turn=(0, 0, 30 if point else 0), sides=6, smooth=False)
        ball(parent, (x - inner * 0.35, y + inner * 0.35, z + tall - level + 0.02), (inner * 0.24, inner * 0.12, 0.012), look.shine, turn=(0, 0, 25))
    if drip and fill:
        a = math.radians(-112)
        fx, fy = x + math.cos(a) * radius * 0.92, y + math.sin(a) * radius * 0.92
        long = min(tall * 0.55, 0.62)
        tube(parent, [(x + math.cos(a) * inner * 0.8, y + math.sin(a) * inner * 0.8, z + tall - level + 0.02), (fx, fy, z + tall + 0.045),
                      (fx - 0.01, fy - 0.06, z + tall - long * 0.4), (fx - 0.01, fy - 0.05, z + tall - long)], 0.085, fill, taper=[1.2, 1.1, 0.75, 1.25])


def hex_ring(parent, at, radius, thick, material, point=True):
    g = group(parent, at)
    o = 30 if point else 0
    pts = [(radius * math.cos(math.radians(o + 60 * i)), radius * math.sin(math.radians(o + 60 * i)), 0) for i in range(6)]
    for i in range(6):
        rod(g, pts[i], pts[(i + 1) % 6], thick, material, sides=20)
        ball(g, pts[i], thick, material)
    return g


def coils(parent, at, shape, thick, material, core, squash=1.0):
    """Wax wound up like rope. `shape(t)`: (radius, height) for t from 0 to 1."""
    g = group(parent, at)
    pts = [shape(i / 200) for i in range(201)]
    lathe(g, [(0, pts[0][1])] + [(max(0, r - thick * 0.55), z) for r, z in pts] + [(0, pts[-1][1])], core, squash=squash)
    far, last = 0.0, None
    marks = [pts[0]]
    for a, b in zip(pts, pts[1:]):
        far += math.dist(a, b)
        if far >= thick * 1.66:
            far = 0
            marks.append(b)
    for r, z in marks:
        if r < thick * 0.6:
            continue
        n = 16
        tube(g, [(r * math.cos(2 * math.pi * i / n), r * squash * math.sin(2 * math.pi * i / n), z) for i in range(n)], thick, material, closed=True)
    return g


def dome(radius, tall, power=0.62, low=0.0):
    """A beehive's outline for `coils`: straight sides that close at the top."""
    def shape(t):
        a = t * math.pi / 2
        return radius * math.cos(a) ** power, low + tall * math.sin(a)
    return shape


# MARK: Petals and leaves

def petal(parent, at, around, long, wide, inside, outside=None, tip=None, lean=20, curl=30, cup=0.25, thick=0.035, material=None, point=0.35, start=0.25, fringe=None):
    """A petal that grows from `at` and leans out towards `around` (degrees, 0 is right, -90 the
    viewer). `lean`: degrees from upright at the root, `curl`: how much further at the tip.
    Colors run from `inside` at the root to `tip`; `outside` is the back."""
    bm = bmesh.new()
    layer = bm.loops.layers.color.new('Col')
    rows, cols = 22, 12
    a, tip = lin(inside), lin(tip or inside)
    edge = lin(fringe) if fringe else None
    grid, tones = [], {}
    y, z = 0.0, 0.0
    for i in range(rows + 1):
        t = i / rows
        w = wide * (start * (1 - t) ** 2 + math.sin(math.pi * min(1, t ** 0.82 * 0.985)) ** (0.55 + point * t))
        if t >= 1:
            w = 0.004
        angle = math.radians(lean + curl * t)
        if i:
            y += math.sin(angle) * long / rows
            z += math.cos(angle) * long / rows
        row = []
        for j in range(cols + 1):
            u = j / cols * 2 - 1
            inward = cup * u * u * w
            p = Vector((y - math.cos(angle) * inward, u * w, z + math.sin(angle) * inward))
            v = bm.verts.new(p)
            s = max(0.0, min(1.0, t * 1.1))
            c = [a[k] * (1 - s) + tip[k] * s for k in range(3)]
            if abs(u) < 0.10:
                c = [k * 0.82 for k in c]
            if edge and (abs(u) > 0.87 or t > 0.95):
                c = edge[:3]
            tones[v] = (*[k ** (1 / 2.2) if False else k for k in c], 1)
            row.append(v)
        grid.append(row)
    for r in range(rows):
        for c in range(cols):
            f = bm.faces.new([grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]])
            for loop in f.loops:
                loop[layer] = tuple(max(0, k) ** (1 / 2.2) if k < 1 else k for k in tones[loop.vert][:3]) + (1,)
    mesh = bpy.data.meshes.new('petal')
    bm.to_mesh(mesh)
    bm.free()
    o = finish(link(bpy.data.objects.new('petal', mesh)), material, parent, at, (0, 0, around), thick=thick)
    s = o.modifiers.new('soft', 'SUBSURF')
    s.levels = s.render_levels = 1
    return o


def leaf(parent, at, around, long, wide, look, lean=35, curl=40, dry=False):
    a, b = ('#8A5A2A', '#C98F48') if dry else ('#3F8A2C', '#93D048')
    return petal(parent, at, around, long, wide, a, tip=b, lean=lean, curl=curl, cup=0.35, material=look.painted, point=0.9, start=0.1)


def petal_roof(parent, look, at, radius, drop, count, inside, tip, fringe=None, lift=0.0, rows=1, wide=1.35, lean=62, curl=62):
    """Overlapping petals that hang down from a middle point, like an upside-down flower."""
    for row in range(rows):
        k = 1 - 0.36 * row
        for i in range(count):
            around = 360 / count * (i + 0.5 * (row % 2)) - 90
            petal(parent, (at[0], at[1], at[2] + row * lift), around, math.hypot(radius, drop) * 1.06 * k, math.pi * radius / count * wide * k,
                  inside, tip=tip, lean=lean, curl=curl, cup=-0.22, thick=0.05, material=look.painted, point=0.1, start=0.45, fringe=fringe)


# MARK: Doors, windows, trim

def arch_points(width, tall, n=12):
    w = width / 2
    return [(-w, 0)] + [(-w * math.cos(math.pi * i / n), tall - w + w * math.sin(math.pi * i / n)) for i in range(n + 1)] + [(w, 0)]


def door(parent, look, at, width=0.62, tall=0.85, frame=None, step=True, turn=0, glow=True):
    """An arched doorway in a wall that faces the viewer; `at` is the middle of its sill."""
    g = group(parent, at, (0, 0, turn))
    pts = arch_points(width, tall)
    # Warm light from inside, dark under the arch.
    inside = two_tone('#E8841C', '#2A130A', 0.0, tall * 0.60, rough=0.9, coat=0, soft=0) if glow else look.hole
    if glow:
        t, n = nodes(inside)
        t.links.new(n.inputs['Base Color'].links[0].from_socket, n.inputs['Emission Color'])
        n.inputs['Emission Strength'].default_value = 0.40
    slab(g, pts, 0.5, inside, at=(0, 0.21, 0), bevel=0)
    wide = [(x * 1.14, z if z == 0 else z + width * 0.05) for x, z in pts]
    tube(g, [(x, -0.05, z) for x, z in (wide[0], wide[1], wide[3], wide[5], wide[7], wide[9], wide[11], wide[13], wide[14])],
         width * 0.125, frame or look.gold)
    if step:
        box(g, (0, -0.16, 0.05), (width * 0.72, 0.17, 0.05), look.cream, bevel=0.03)
    return g


def window(parent, look, at, radius=0.16, turn=0, lean=0, frame=None):
    g = group(parent, at, (lean, 0, turn))
    slab(g, hexagon(radius), 0.10, look.lit, bevel=0)
    pts = hexagon(radius * 1.08)
    for i in range(6):
        a, b = pts[i], pts[(i + 1) % 6]
        rod(g, (a[0], -0.05, a[1]), (b[0], -0.05, b[1]), radius * 0.20, frame or look.propolis, sides=16)
        ball(g, (a[0], -0.05, a[1]), radius * 0.20, frame or look.propolis)
    return g


def crown(parent, look, at, radius, tall, points=6, gems=True):
    g = group(parent, at)
    bm = bmesh.new()
    n = points * 8
    low, high = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        k = abs(((i / 8) % 1) * 2 - 1)
        r = radius * (1 + 0.14 * k)
        low.append(bm.verts.new((radius * 0.92 * math.cos(a), radius * 0.92 * math.sin(a), 0)))
        high.append(bm.verts.new((r * math.cos(a), r * math.sin(a), tall * (0.42 + 0.58 * k))))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([low[i], low[j], high[j], high[i]])
    finish(from_bmesh(bm), look.gold, g, thick=radius * 0.13)
    ring(g, (0, 0, tall * 0.08), radius * 0.96, radius * 0.12, look.gold)
    ball(g, (0, 0, tall * 0.12), (radius * 0.86, radius * 0.86, tall * 0.42), look.violet)
    for i in range(points):
        a = 2 * math.pi * i / points
        ball(g, (radius * 1.15 * math.cos(a), radius * 1.15 * math.sin(a), tall * 1.02), radius * 0.15, look.gold)
        if gems:
            ball(g, (radius * 1.04 * math.cos(a), radius * 1.04 * math.sin(a), tall * 0.30), radius * 0.12, look.red if i % 2 else look.lit)
    return g


def flag(parent, look, at, tall, material, wide=0.6, high=0.42, pole=None, back=False):
    """A pennant on a pole, blowing to the right."""
    x, y, z = at
    rod(parent, at, (x, y, z + tall), 0.045, pole or look.wood, sides=16)
    ball(parent, (x, y, z + tall + 0.03), 0.085, look.gold)
    bm = bmesh.new()
    n = 14
    rows = []
    for i in range(n + 1):
        t = i / n
        h = high * (1 - 0.25 * t)
        notch = 0.0
        yy = 0.10 * math.sin(t * 5.2) * t ** 0.5
        rows.append([bm.verts.new((t * wide, yy, -h * k + 0.05 * math.sin(t * 4))) for k in (0, 0.25, 0.5, 0.75, 1)])
    for v in (rows[-1][2],):
        v.co.x -= wide * 0.26
    for v in (rows[-1][1], rows[-1][3]):
        v.co.x -= wide * 0.13
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new([a[k], a[k + 1], b[k + 1], b[k]])
    finish(from_bmesh(bm), material, parent, (x + 0.03, y, z + tall - 0.06), thick=0.035)


def banner(parent, look, at, wide, tall, material, turn=0, lean=0):
    """Cloth that hangs on a wall, with a cell of gold on it."""
    g = group(parent, at, (lean, 0, turn))
    w = wide / 2
    slab(g, [(-w, 0), (-w, -tall), (0, -tall * 0.78), (w, -tall), (w, 0)], 0.04, material, bevel=0.012)
    rod(g, (-w * 1.25, -0.03, 0), (w * 1.25, -0.03, 0), 0.04, look.gold, sides=14)
    slab(g, hexagon(wide * 0.26), 0.05, look.gold, at=(0, -0.03, -tall * 0.38), bevel=0.012)


def lantern(parent, look, at, size=0.16):
    """A drop of honey that glows, in a little cage."""
    x, y, z = at
    ball(parent, (x, y, z), (size * 0.8, size * 0.8, size), mat('#FFB42B', 0.2, glow=1.6))
    lathe(parent, [(size * 0.95, 0), (size * 0.75, size * 0.35), (0, size * 0.75)], look.propolis, at=(x, y, z + size * 0.72), sides=24)
    ring(parent, (x, y, z - size * 0.72), size * 0.62, size * 0.17, look.propolis)


def barrel_ring(parent, at, radius, material, thick=0.05):
    ring(parent, at, radius, thick, material)


def jar(parent, look, at, radius=0.55, tall=0.95, lid=None, drip=True, face=True, band=None):
    """A fat pot of honey with a wax lid."""
    x, y, z = at
    g = group(parent, at)
    prof = [(0, 0), (radius * 0.72, 0), (radius * 0.93, tall * 0.14), (radius, tall * 0.42), (radius * 0.94, tall * 0.70), (radius * 0.74, tall * 0.90), (radius * 0.70, tall * 0.97), (0, tall * 0.97)]
    body = lathe(g, prof, two_tone('#E07A06', '#FFB21E', tall * 0.1, tall * 0.8, rough=0.10, coat=1.0, soft=0.15), detail=1)
    nodes(body.data.materials[0])[1].inputs['Emission Color'].default_value = lin('#FF9A10')
    nodes(body.data.materials[0])[1].inputs['Emission Strength'].default_value = 0.22
    ring(g, (0, 0, tall * 0.90), radius * 0.77, radius * 0.09, look.propolis)
    lathe(g, [(0, 0), (radius * 0.80, 0), (radius * 0.84, 0.07), (radius * 0.70, 0.17), (0, 0.21)], lid or look.cream, at=(0, 0, tall * 0.93), detail=1)
    ball(g, (0, 0, tall * 0.93 + 0.24), (radius * 0.19, radius * 0.19, radius * 0.15), look.propolis)
    if band:
        ring(g, (0, 0, tall * 0.42), radius * 1.0, 0.055, band)
    if face:
        a = math.radians(-90)
        h = group(g, (0, -radius * 0.985, tall * 0.44))
        slab(h, hexagon(radius * 0.40), 0.06, look.cream, bevel=0.018)
        slab(h, hexagon(radius * 0.26), 0.05, look.honey, at=(0, -0.025, 0), bevel=0.012)
    if drip:
        for a, long in ((-62, 0.42), (-138, 0.30)):
            c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
            tube(g, [(c * radius * k, s * radius * k, tall * h) for k, h in ((0.80, 0.93), (0.93, 0.78), (1.0, 0.78 - long * 0.6), (1.02, 0.78 - long))], 0.06, look.nectar, taper=[1.2, 1, 0.8, 1.3])
    ball(g, (-radius * 0.60, -radius * 0.66, tall * 0.62), (radius * 0.07, radius * 0.05, tall * 0.13), look.shine, turn=(0, -14, -40))
    return g


def heap(parent, at, radius, color, light, seed=1, tall=0.55, grain=0.13):
    """A mound of pollen balls."""
    import random
    rnd = random.Random(seed)
    g = group(parent, at)
    a, b = mat(color, 0.6, soft=0.2), mat(light, 0.6, soft=0.2)
    ball(g, (0, 0, 0), (radius * 0.95, radius * 0.95, tall * 0.92), a)
    n = int(70 * (radius / 0.6) ** 2 * (0.13 / grain) ** 2)
    for i in range(n):
        k = (i + 0.5) / n
        s = math.acos(1 - k) / (math.pi / 2)
        t = i * 2.39996
        r = radius * math.sin(s * math.pi / 2)
        ball_low(g, (r * math.cos(t), r * math.sin(t), tall * math.cos(s * math.pi / 2)), grain * rnd.uniform(0.8, 1.2), b if rnd.random() < 0.35 else a)
    return g


def ball_low(parent, at, size, material):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=size)
    return finish(from_bmesh(bm), material, parent, at)


# MARK: Grandeur, for the high levels

def spike(parent, a, b, radius, material):
    """A stinger: a curved horn from a to b."""
    a, b = Vector(a), Vector(b)
    m = (a + b) / 2 + Vector((0, 0, -(b - a).length * 0.10)) + Vector(((b.x - a.x) * 0.12, 0, 0))
    return tube(parent, [a, m, b], radius, material, taper=[1.0, 0.72, 0.02])


def great_wing(parent, look, at, side, size, lean=0, frame=None, pane=None, lobes=3):
    """A huge metal wing that rises behind a building: blades in a fan, each with a rib."""
    g = group(parent, at, (-8, 0, side * 10))
    frame, pane = frame or look.gold, pane or look.royal
    for i in range(lobes):
        long = size * (1.0 - 0.20 * i)
        h = group(g, (0, 0.05 * i, 0), (0, side * (24 + 30 * i + lean), 0))
        pts = []
        for k in range(44):
            a = 2 * math.pi * k / 44
            rise = (1 - math.cos(a)) / 2
            pts.append((math.sin(a) * (0.22 + 0.78 * rise ** 1.2) * long * 0.23 + side * long * 0.10 * math.sin(rise * math.pi), rise * long))
        slab(h, pts, 0.05, pane, bevel=0.012)
        tube(h, [(x, -0.02, z) for x, z in pts[::4]], size * 0.026, frame, closed=True)
        tube(h, [(0, -0.05, 0.05), (side * long * 0.10, -0.05, long * 0.5), (0, -0.05, long * 0.94)], size * 0.018, frame, taper=[1.4, 1, 0.5])
        for t in (0.42, 0.62, 0.80):
            for s in (-1, 1):
                x0 = side * long * 0.10 * math.sin(t * math.pi)
                tube(h, [(x0, -0.05, t * long), (x0 + s * long * 0.09, -0.05, (t + 0.05) * long), (x0 + s * long * 0.16, -0.05, (t + 0.13) * long)], size * 0.010, frame)
    ball(g, (0, -0.08, 0.04), size * 0.085, frame)
    return g


def statue(parent, look, at, size, turn=0, spear=True):
    """A golden bee on guard."""
    g = group(parent, at, (0, 0, turn), scale=size)
    hexa(g, (0, 0, 0), 0.34, 0.16, look.black, top=0.30, bevel=0.03, point=False)
    z = 0.16
    lathe(g, [(0, 0), (0.13, 0.06), (0.23, 0.26), (0.24, 0.40), (0.15, 0.56), (0, 0.60)], look.gold, at=(0, 0.02, z), sides=40, detail=1)
    for t, r in ((0.20, 0.215), (0.36, 0.245)):
        ring(g, (0, 0.02, z + t), r, 0.038, look.black)
    ball(g, (0, 0, z + 0.62), (0.19, 0.17, 0.16), look.gold)
    ball(g, (0, -0.03, z + 0.90), (0.19, 0.17, 0.18), look.gold)
    for s in (-1, 1):
        ball(g, (s * 0.10, -0.15, z + 0.92), (0.065, 0.05, 0.085), look.black)
        tube(g, [(s * 0.07, -0.05, z + 1.05), (s * 0.11, -0.08, z + 1.20), (s * 0.20, -0.14, z + 1.24)], 0.024, look.gold)
        h = group(g, (s * 0.08, 0.14, z + 0.66), (-16, s * 44, 0))
        ball(h, (0, 0, 0.36), (0.15, 0.022, 0.36), look.gold)
        h = group(g, (s * 0.08, 0.15, z + 0.58), (-16, s * 84, 0))
        ball(h, (0, 0, 0.25), (0.11, 0.022, 0.25), look.gold)
    if spear:
        rod(g, (0.27, -0.12, 0.10), (0.27, -0.12, z + 1.25), 0.028, look.black, sides=12)
        lathe(g, [(0.0, 0), (0.075, 0.07), (0, 0.32)], look.gold, at=(0.27, -0.12, z + 1.22), sides=4, smooth=False)
        ball(g, (0.20, -0.14, z + 0.52), 0.07, look.gold)
        tube(g, [(0.14, -0.05, z + 0.66), (0.22, -0.13, z + 0.60), (0.20, -0.14, z + 0.52)], 0.045, look.gold)
    return g


def wasp_skull(parent, look, at, size, turn=0):
    """A trophy: the mask of a beaten wasp."""
    g = group(parent, at, (0, 0, turn), scale=size)
    bone = mat('#F4E6C2', 0.45, coat=0.3)
    slab(g, [(-0.42, 0.30), (0, 0.46), (0.42, 0.30), (0.34, -0.12), (0.12, -0.46), (-0.12, -0.46), (-0.34, -0.12)], 0.22, bone, bevel=0.07)
    for s in (-1, 1):
        slab(g, [(s * 0.07, 0.02), (s * 0.30, 0.22), (s * 0.27, -0.06), (s * 0.12, -0.13)], 0.06, look.black, at=(0, -0.12, 0), bevel=0.01)
        spike(g, (s * 0.10, -0.08, -0.40), (s * 0.02, -0.16, -0.76), 0.07, look.gold)
        spike(g, (s * 0.24, 0, 0.36), (s * 0.56, 0, 0.82), 0.065, look.black)
    return g


def gold_bars(parent, look, at, rows=3, size=0.16, turn=0):
    """A pyramid of six-sided bars, as gold is stacked in a vault."""
    g = group(parent, at, (0, 0, turn))
    for r in range(rows):
        for i in range(rows - r):
            x = (i - (rows - r - 1) / 2) * size * 1.80
            o = lathe(g, [(0, 0), (size, 0), (size, size * 3.2), (0, size * 3.2)], look.gold, at=(x, size * 1.6, size * 0.87 + r * size * 1.56), turn=(90, 0, 0), sides=6, bevel=0.02, smooth=False)
            o.rotation_euler = (math.radians(90), math.radians(0), 0)
    return g


# MARK: Flowers

def bloom(parent, look, at, size, petals, inside, tip, eye='#F6B21E', lean=78, curl=-18, face=(35, 0), wide=None, rows=1, eye_size=0.30, point=0.3, fluffy=False, cup=0.2):
    """A flower head turned towards the viewer by `face` (degrees forward, degrees aside)."""
    g = group(parent, at, (face[0], face[1], 0))
    wide = wide or min(size * 0.46, math.pi * size / petals * 0.72)
    for row in range(rows):
        k = 1 - 0.24 * row
        for i in range(petals):
            petal(g, (0, 0, 0.02 * row), 360 / petals * (i + 0.5 * (row % 2)) - 90, size * k, wide * k, inside, tip=tip, lean=lean - 16 * row, curl=curl, cup=cup, material=look.painted, thick=0.03, point=point)
    if eye_size:
        m = mat(eye, 0.7, soft=0.1, bumps=(14, 0.9))
        ball(g, (0, 0, size * 0.06), (size * eye_size, size * eye_size, size * eye_size * 0.62), m)
        if fluffy:
            for i in range(26):
                r, a = size * eye_size * math.sqrt((i + .5) / 26) * 0.95, i * 2.39996
                ball_low(g, (r * math.cos(a), r * math.sin(a), size * 0.06 + math.sqrt(max(0, 1 - (r / size / eye_size) ** 2)) * size * eye_size * 0.62), size * 0.05, m)
    return g


def stalk(parent, look, a, b, thick=0.05, bend=0.08):
    a, b = Vector(a), Vector(b)
    m = (a + b) / 2 + Vector((bend, 0, 0))
    tube(parent, [a, m, b], thick, look.leaf, taper=[1.3, 1, 0.9])


# MARK: Rendering

def stage(width, height, foot, scale=3):
    """A canvas of `width` x `height` points with the middle of the base `foot` above its bottom edge."""
    studio(64)
    s = bpy.context.scene
    s.render.resolution_x, s.render.resolution_y = int(width * scale), int(height * scale)
    for o in list(s.collection.objects):
        if o.type in ('LIGHT', 'CAMERA'):
            bpy.data.objects.remove(o)

    def lamp(at, power, size, color, aim=(0, 0, 1.2)):
        light = bpy.data.lights.new('lamp', 'AREA')
        light.energy, light.size, light.color = power, size, lin(color)[:3]
        o = link(bpy.data.objects.new('lamp', light))
        o.location = at
        o.rotation_euler = (Vector(aim) - Vector(at)).to_track_quat('-Z', 'Y').to_euler()
    lamp((-7.5, -6.0, 11.0), 1750, 2.4, '#FFF0D2')   # sun, upper left
    lamp((8.0, -7.5, 4.0), 260, 7.0, '#CFE0FF')      # soft fill
    lamp((5.5, 7.5, 8.0), 800, 3.0, '#FFDFA8')      # bright edge from behind
    world = s.world.node_tree.nodes['Background']
    world.inputs[0].default_value, world.inputs[1].default_value = lin('#FFEBD0'), 0.42

    cam = bpy.data.cameras.new('cam')
    cam.type = 'ORTHO'
    cam.ortho_scale = max(width, height) / UNIT
    o = link(bpy.data.objects.new('cam', cam))
    lift = math.asin(TILT)
    back = Vector((0, -math.cos(lift), math.sin(lift)))
    upward = Vector((0, math.sin(lift), math.cos(lift)))
    o.location = back * 30 + upward * ((height / 2 - foot) / UNIT)
    o.rotation_euler = (math.pi / 2 - lift, 0, 0)
    s.camera = o
