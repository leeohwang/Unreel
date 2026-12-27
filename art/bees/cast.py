"""The bees: every job, the Queen and Hunee, each with a body of her own.

What they share is a style, not a body: chunky three-fingered hands, heavy brows, simple solid
forms, fuzz only where it counts. Each is built around one idea and caught in the middle of
something. They are modelled as seen: x is right on the screen, z is up, -y is towards you.

Every function takes `asleep`, `air` (how she looks in flight) and `bare` (no hat, no props: for
the silhouette test), and returns where the wings are rooted and how they are held.
"""
import math
import random
from kit import *


# MARK: Clay

_balls = {}


def _ball(points, faces, place, u, v):
    """Adds a unit ball, moved by the matrix `place`, to a mesh in the making."""
    if (u, v) not in _balls:
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1)
        bm.verts.index_update()
        _balls[u, v] = ([p.co.copy() for p in bm.verts], [tuple(p.index for p in f.verts) for f in bm.faces])
        bm.free()
    first = len(points)
    points += [place @ p for p in _balls[u, v][0]]
    faces += [tuple(first + k for k in f) for f in _balls[u, v][1]]


def clay(parent, lumps, material, at=(0, 0, 0), turn=(0, 0, 0), voxel=0.028, soft=5):
    """Lumps pressed together into one smooth form. A lump is (middle, size) or (middle, size, turn),
    or a list of (point, radius) for a limb."""
    points, faces = [], []
    for lump in lumps:
        if isinstance(lump, list):
            for (a, ra), (b, rb) in zip(lump, lump[1:]):
                a, b = Vector(a), Vector(b)
                for i in range(9):
                    t = i / 8
                    _ball(points, faces, Matrix.Translation(a.lerp(b, t)) @ Matrix.Scale(ra + (rb - ra) * t, 4), 20, 14)
            continue
        p, s = lump[0], lump[1]
        s = (s,) * 3 if isinstance(s, (int, float)) else s
        m = Matrix.Translation(p)
        if len(lump) > 2:
            for axis, a in zip('ZYX', reversed(lump[2])):
                m = m @ Matrix.Rotation(math.radians(a), 4, axis)
        _ball(points, faces, m @ Matrix.Diagonal((*s, 1)), 32, 20)
    mesh = bpy.data.meshes.new('clay')
    mesh.from_pydata(points, [], faces)
    o = link(bpy.data.objects.new('clay', mesh))
    r = o.modifiers.new('r', 'REMESH')
    r.mode, r.voxel_size = 'VOXEL', voxel
    k = o.modifiers.new('s', 'SMOOTH')
    k.factor, k.iterations = 0.6, soft
    seen = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = bpy.data.meshes.new_from_object(seen)
    o.modifiers.clear()
    o.data = mesh
    return finish(o, material, parent, at, turn)


def block(parent, at, size, material, corner=4.0, top=1.0, turn=(0, 0, 0)):
    """A ball on its way to being a box. `top`: how wide the upper end is next to the lower."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=72, v_segments=44, radius=1)
    for v in bm.verts:
        n = v.co
        k = (abs(n.x) ** corner + abs(n.y) ** corner + abs(n.z) ** corner) ** (-1 / corner)
        n *= k
        w = 1 + (top - 1) * (n.z + 1) / 2
        v.co = (n.x * w * size[0], n.y * w * size[1], n.z * size[2])
    return finish(from_bmesh(bm), material, parent, at, turn)


def fist(parent, at, axis, front, size, glove):
    """A hand closed around a bar that runs along `axis`. The knuckles look towards `front`."""
    z = Vector(axis).normalized()
    x = Vector(front)
    x = (x - z * x.dot(z)).normalized()
    y = z.cross(x)
    place = Matrix((x, y, z)).transposed()

    def w(p):
        return Vector(at) + place @ (Vector(p) * size)
    lumps = [(w((-0.30, 0, 0)), size * 0.62)]
    for i in (-1, 0, 1):
        h = i * 0.52
        lumps.append([(w((-0.35, 0.50, h)), size * 0.30), (w((0.30, 0.52, h)), size * 0.33), (w((0.62, 0.05, h)), size * 0.31), (w((0.36, -0.40, h)), size * 0.27)])
    lumps.append([(w((-0.40, -0.35, 0.45)), size * 0.34), (w((0.25, -0.62, 0.40)), size * 0.29)])
    return clay(parent, lumps, glove, voxel=size * 0.075, soft=2)


def hand(parent, at, way, back, size, glove, curl=0.35, spread=0.42):
    """An open hand pointing along `way`; `back` is the side of its back."""
    y = Vector(way).normalized()
    z = Vector(back)
    z = (z - y * z.dot(y)).normalized()
    x = y.cross(z)
    place = Matrix((x, y, z)).transposed()

    def w(p):
        return Vector(at) + place @ (Vector(p) * size)
    lumps = [(w((0, 0.15, 0)), size * 0.58)]
    for i in (-1, 0, 1):
        a = i * spread
        lumps.append([(w((i * 0.36, 0.45, 0)), size * 0.29), (w((i * 0.40 + math.sin(a) * 0.5, 0.95, -curl * 0.35)), size * 0.27),
                      (w((i * 0.40 + math.sin(a) * 0.75, 1.30, -curl * 1.1)), size * 0.24)])
    lumps.append([(w((-0.45, 0.0, -0.1)), size * 0.30), (w((-0.95, 0.42, -0.3)), size * 0.25)])
    return clay(parent, lumps, glove, voxel=size * 0.075, soft=2)


def eye(parent, at, size, color, skin, brow, look=(0, 0), lid=60, slant=0.0, lower=None, iris=0.62, pupil=0.34, tall=1.12):
    """One eye. `lid`: 90 wide open, 0 half closed, -90 shut. `slant` above 0: the lid falls to the right."""
    p = Vector(at)
    ball(parent, p, (size, size, size * tall), eye_material(color, iris, pupil, '#FFFDF6', size), turn=(look[1], 0, look[0]))
    b = math.radians(lid)
    cut_ball(parent, p, (size * 1.08, size * 1.08, size * tall * 1.07), skin, (slant, math.sin(b), math.cos(b)), thick=0.035)
    if lower is not None:
        b = math.radians(lower)
        cut_ball(parent, p, (size * 1.07, size * 1.07, size * tall * 1.06), skin, (0, math.sin(b), -math.cos(b)), thick=0.03)
    if lid <= -40:
        pts = []
        for t in (-1, -0.5, 0, 0.5, 1):
            n = Vector((0.80 * t, 0, -0.42 + 0.30 * t * t))
            n.y = -math.sqrt(max(0.05, 1 - n.x ** 2 - n.z ** 2))
            pts.append(p + Vector((n.x, n.y, n.z * tall)) * size * 1.12)
        tube(parent, pts, size * 0.085, brow, taper=[0.5, 1, 1.1, 1, 0.5])
    else:
        q = p + Vector((-0.30 + look[0] / 90, -0.93, 0.36)).normalized() * size * 1.02
        ball(parent, q, size * 0.17, mat('#FFFFFF', 0.3, glow=1.4))


def feeler(parent, points, material, thick=0.034, tip=0.075):
    tube(parent, points, thick, material, taper=[1.2] + [0.9] * (len(points) - 1))
    ball(parent, points[-1], tip, material)


# MARK: Sculpted fur and wings

def putty(color, deep=None, light=None, rough=0.62):
    """What everything soft is made of: matt, a little see-through, darker in the folds, lighter on the ridges."""
    m = mat(color, rough, soft=0.22, coat=0.05)
    t, n = m.node_tree, m.node_tree.nodes['Principled BSDF']
    edge = t.nodes.new('ShaderNodeNewGeometry')
    ramp = t.nodes.new('ShaderNodeValToRGB')
    base = lin(color)
    e = ramp.color_ramp.elements
    e.new(0.5)
    e[0].position, e[1].position, e[2].position = 0.42, 0.50, 0.58
    e[0].color = lin(deep) if deep else tuple(c * 0.55 for c in base[:3]) + (1,)
    e[1].color = base
    e[2].color = lin(light) if light else tuple(min(1, c * 1.25 + 0.02) for c in base[:3]) + (1,)
    t.links.new(edge.outputs['Pointiness'], ramp.inputs[0])
    t.links.new(ramp.outputs[0], n.inputs['Base Color'])
    return m


def pelt(parent, lumps, material, long=0.24, thick=0.085, gap=0.13, flow=(0, 0, -1), where=None, lift=0.35, voxel=0.018, seed=1, at=(0, 0, 0), turn=(0, 0, 0)):
    """A body of clay (or a solid that is there already) with fat locks of fur pressed into it, all one piece. The locks lie along `flow`
    (a direction, or a function of the place); `where(p, n)` says if one grows there."""
    base = clay(parent, lumps, material) if isinstance(lumps, list) else lumps
    material = material or base.data.materials[0]
    dice = random.Random(seed)
    mesh = base.data
    faces = [(f.center.copy(), f.normal.copy()) for f in mesh.polygons]
    dice.shuffle(faces)
    faces = faces[:3000]
    roots = []
    for p, n in faces:
        if where and not where(p, n):
            continue
        if all((p - q).length_squared > gap * gap for q, _ in roots):
            roots.append((p, n))
    points, quads = [v.co.copy() for v in mesh.vertices], [tuple(f.vertices) for f in mesh.polygons]
    sides, rings = 10, 7
    for p, n in roots:
        way = Vector(flow(p) if callable(flow) else flow)
        way = way - n * way.dot(n)
        if way.length < 0.05:
            way = n.orthogonal()
        way.normalize()
        across = n.cross(way)
        way = (way + across * dice.uniform(-0.35, 0.35)).normalized()
        across = n.cross(way)
        size = dice.uniform(0.8, 1.2)
        length, r = long * size, thick * size
        first = len(points)
        for k in range(rings):
            t = k / (rings - 1)
            middle = p - n * r * 0.45 + way * length * t + n * length * lift * math.sin(t * 2.2)
            girth = r * max(0.10, math.sin(math.pi * (0.24 + 0.76 * t) ** 0.8) ** 0.75)
            for i in range(sides):
                a = 2 * math.pi * i / sides
                points.append(middle + (across * math.cos(a) * 1.15 + n * math.sin(a) * 0.8) * girth)
        for k in range(rings - 1):
            for i in range(sides):
                a, b = first + k * sides + i, first + k * sides + (i + 1) % sides
                quads.append((a, b, b + sides, a + sides))
        quads.append(tuple(range(first, first + sides))[::-1])
        quads.append(tuple(range(first + (rings - 1) * sides, first + rings * sides)))
    whole = bpy.data.meshes.new('pelt')
    whole.from_pydata(points, [], quads)
    whole.materials.append(material)
    base.data = whole
    base.modifiers.clear()
    r = base.modifiers.new('r', 'REMESH')
    r.mode, r.voxel_size, r.use_smooth_shade = 'VOXEL', voxel, True
    k = base.modifiers.new('s', 'SMOOTH')
    k.factor, k.iterations = 0.5, 2
    base.location, base.rotation_euler = at, [math.radians(a) for a in turn]
    return base


def film_material(tint, deep, solid=0.20):
    """Tinted jelly: you can see through it, less so at the edges and where it is seen from the side."""
    m = bpy.data.materials.new('film')
    m.use_nodes = True
    t = m.node_tree
    n = t.nodes['Principled BSDF']
    n.inputs['Roughness'].default_value = 0.16
    n.inputs['Coat Weight'].default_value = 1
    n.inputs['Coat Roughness'].default_value = 0.05
    n.inputs['Emission Strength'].default_value = 0.16
    dense = t.nodes.new('ShaderNodeAttribute')
    dense.attribute_name = 'dense'
    color = t.nodes.new('ShaderNodeMix')
    color.data_type = 'RGBA'
    color.inputs[6].default_value, color.inputs[7].default_value = lin(tint), lin(deep)
    t.links.new(dense.outputs['Fac'], color.inputs[0])
    t.links.new(color.outputs[2], n.inputs['Base Color'])
    t.links.new(color.outputs[2], n.inputs['Emission Color'])
    side = t.nodes.new('ShaderNodeLayerWeight')
    side.inputs[0].default_value = 0.35
    more = t.nodes.new('ShaderNodeMath')
    more.operation = 'MAXIMUM'
    t.links.new(dense.outputs['Fac'], more.inputs[0])
    less = t.nodes.new('ShaderNodeMath')
    less.operation, less.inputs[1].default_value = 'MULTIPLY', 0.35
    t.links.new(side.outputs['Facing'], less.inputs[0])
    t.links.new(less.outputs[0], more.inputs[1])
    alpha = t.nodes.new('ShaderNodeMapRange')
    alpha.inputs[3].default_value, alpha.inputs[4].default_value = solid, 0.95
    t.links.new(more.outputs[0], alpha.inputs[0])
    # What shows through is tinted, like through coloured glass, instead of milky.
    clear = t.nodes.new('ShaderNodeBsdfTransparent')
    clear.inputs[0].default_value = lin(tint)
    mix = t.nodes.new('ShaderNodeMixShader')
    t.links.new(alpha.outputs[0], mix.inputs[0])
    t.links.new(clear.outputs[0], mix.inputs[1])
    t.links.new(n.outputs[0], mix.inputs[2])
    t.links.new(mix.outputs[0], t.nodes['Material Output'].inputs['Surface'])
    return m


def sail(parent, at, turn, spot, film, rim, veins=4, thick=0.05, vein=None, holes=()):
    """One wing as a solid thing. `spot(u, t)` is where it is: u from -1 to 1 across, t from the root (0)
    to the edge (1). Between the veins the film bulges like a sail in the wind. `holes`: [(u, t, radius)]."""
    g = group(parent, at, turn)
    across, along = (veins * 14, 26) if not holes else (veins * 30, 60)
    points, dense, quads = [], [], []
    for j in range(along + 1):
        t = 0.06 + 0.94 * j / along
        for i in range(across + 1):
            u = i / across * 2 - 1
            points.append(spot(u, t))
            dense.append(max(max(0, 1 - t * 2.6), max(0, (t - 0.84) / 0.16) * 0.7, max(0, (abs(u) - 0.86) / 0.14) * 0.5))
    for j in range(along):
        for i in range(across):
            a = j * (across + 1) + i
            middle = (points[a] + points[a + across + 2]) / 2
            if not any((middle - spot(u, t)).length < r for u, t, r in holes):
                quads.append((a, a + 1, a + across + 2, a + across + 1))
    mesh = bpy.data.meshes.new('sail')
    mesh.from_pydata(points, [], quads)
    mesh.attributes.new('dense', 'FLOAT', 'POINT').data.foreach_set('value', dense)
    o = link(bpy.data.objects.new('sail', mesh), g)
    o.data.materials.append(film)
    for f in mesh.polygons:
        f.use_smooth = True
    w = o.modifiers.new('w', 'SOLIDIFY')
    w.thickness, w.offset = thick * 0.4, 0
    outline = [spot(-1, 0.05 + 0.95 * k / 8) for k in range(9)]
    outline += [spot(-1 + 2 * k / (veins * 8), 1) for k in range(1, veins * 8)]
    outline += [spot(1, 1 - 0.95 * k / 8) for k in range(9)]
    tube(g, outline, thick, rim)
    for k in range(1, veins):
        u = -1 + 2 * k / veins
        tube(g, [spot(u, 0.04 + 0.95 * j / 6) for j in range(7)], thick * 0.80, vein or rim, taper=[1.5, 1.2, 1.0, 0.9, 0.8, 0.7, 0.6])
    # A hole is worn through, with an edge as thick as the rest.
    for u, t, r in holes:
        c, e = spot(u, t), (spot(u + 0.02, t) - spot(u - 0.02, t)).normalized()
        f = (spot(u, t + 0.02) - spot(u, t - 0.02)).normalized()
        tube(g, [c + (e * math.cos(b) + f * math.sin(b)) * r * (1.08 + 0.12 * math.sin(3 * b)) for b in [k * math.pi / 5 for k in range(10)]], thick * 0.6, rim, closed=True)
    return g


def bands(stops, low, high):
    """Putty in stripes along an object's height. `stops`: [(share from low to high, color)]."""
    m = putty('#808080')
    t, n = m.node_tree, m.node_tree.nodes['Principled BSDF']
    co, sep = t.nodes.new('ShaderNodeTexCoord'), t.nodes.new('ShaderNodeSeparateXYZ')
    share, ramp = t.nodes.new('ShaderNodeMapRange'), t.nodes.new('ShaderNodeValToRGB')
    t.links.new(co.outputs['Object'], sep.inputs[0])
    t.links.new(sep.outputs['Z'], share.inputs[0])
    share.inputs[1].default_value, share.inputs[2].default_value = low, high
    ramp.color_ramp.interpolation = 'CONSTANT'
    t.links.new(share.outputs[0], ramp.inputs[0])
    e = ramp.color_ramp.elements
    while len(e) < len(stops):
        e.new(0.5)
    for k, (at, color) in enumerate(stops):
        e[k].position, e[k].color = at, lin(color)
    if len(stops) < len(e):
        e.remove(e[-1])
    # The same light on the ridges and dark in the folds as everywhere else.
    edge, tone, mix = t.nodes.new('ShaderNodeNewGeometry'), t.nodes.new('ShaderNodeMapRange'), t.nodes.new('ShaderNodeHueSaturation')
    tone.inputs[1].default_value, tone.inputs[2].default_value = 0.42, 0.58
    tone.inputs[3].default_value, tone.inputs[4].default_value = 0.62, 1.28
    t.links.new(edge.outputs['Pointiness'], tone.inputs[0])
    t.links.new(tone.outputs[0], mix.inputs['Value'])
    t.links.new(ramp.outputs[0], mix.inputs['Color'])
    t.links.new(mix.outputs[0], n.inputs['Base Color'])
    return m


def stripes(parent, spots, light, dark, long=0.32, seed=3):
    """An abdomen of fat rings along `spots`, [(point, radius)], light and dark in turn, the locks lying towards its end."""
    ends = [Vector(p) for p, _ in spots]
    for i, (p, r) in enumerate(spots):
        way = (ends[min(i + 1, len(ends) - 1)] - ends[max(i - 1, 0)]).normalized()
        size = min(1.25, max(0.82, r / 0.32))
        pelt(parent, [(p, r)], light if i % 2 == 0 else dark, long=long * size, thick=0.080 * size, gap=0.145 * size, flow=way, lift=0.10,
             where=lambda q, n: n.dot(way) > -0.35, seed=seed + i)


def mane(parent, lumps, material, size=1.0, seed=7, reach=-0.42):
    """The fur of a head. In front it grows out over the edge of the face, so the face sits in it and not on it."""
    pelt(parent, lumps, material, long=0.34 * size, thick=0.090 * size, gap=0.15 * size, lift=0.10, seed=seed,
         flow=lambda p: (-p.x * 0.4, -1, 0.2) if p.y < 0 else (p.x * 0.4, 1, -0.5), where=lambda p, n: n.y > reach)


def leaf(long, wide, sharp=0.0, cup=0.16, bend=0.0, puff=0.035, ribs=6, notches=(), wave=0.0):
    """The form of a wing for `sail`: an oval on a stalk, pointed if `sharp`. `bend` lets the end hang to one side,
    `notches` are bites out of the edge, [(where, how deep, how wide)]."""
    def spot(u, t):
        a = math.pi * 0.93 * u
        high = (1 + math.cos(a)) / 2
        x = math.sin(a) * (0.35 + 0.65 * high ** (0.9 + sharp)) * wide
        bite = 1 - sum(deep * max(0, 1 - abs(u - at) / size) for at, deep, size in notches)
        bite *= 1 - wave * abs(math.sin(u * ribs * math.pi / 2)) ** 0.5
        x, z = x * t * bite, high * long * t * bite
        between = abs(math.sin((u + 1) / 2 * ribs * math.pi))
        y = -cup * long * (z / long) ** 2 - cup * 0.9 * (x / wide) ** 2 * wide + puff * between * math.sin(math.pi * min(1, t))
        return Vector((x + bend * long * (z / long) ** 2, y, z))
    return spot


def winged(top, joints, turns, draw, joint, tuft=None, size=1.0, fold=25, front=False):
    """Two wings on joints sunk into the back, with the fur (`tuft`) pushed apart around them. `draw(r, at, turn, i)`
    makes one and returns it. `front`: the near one grows out on our side of her. Returns what a character returns."""
    for i, p in enumerate(joints):
        aim = Matrix.Rotation(math.radians(turns[i][1]), 3, 'Y') @ Vector((0, 0, 1))
        side = aim.orthogonal().normalized()
        other = aim.cross(side)
        if tuft:
            locks = []
            for k in range(8):
                out = side * math.cos(k * math.pi / 4) + other * math.sin(k * math.pi / 4)
                q = Vector(p) + (-aim * 0.10 + out * 0.19) * size
                locks.append([(q - aim * 0.10 * size, 0.085 * size), (q + (aim * 0.03 + out * 0.05) * size, 0.075 * size), (q + (aim * 0.10 + out * 0.13) * size, 0.022 * size)])
            clay(top, locks, tuft, voxel=0.018, soft=2)

    def wings(r, i, fold=0):
        tilt, angle, yaw = turns[i]
        g = draw(r, joints[i], (tilt, angle - fold, yaw), i)
        o = clay(g, [[((0, 0, -0.08 * size), 0.17 * size), ((0, 0, 0.06 * size), 0.15 * size), ((0, 0, 0.17 * size), 0.11 * size)]], joint, voxel=0.018)
        o['stays'] = True  # On her back in every picture, so there is no hole under a beating wing.
        return g
    return dict(wings=[(*p, 0, 0, 0) for p in joints], sail=wings, fold=fold, front=front)


def placed(parent, p):
    """A point given inside `parent` (a group that is only moved and scaled), seen from outside it."""
    return Vector(parent.location) + Vector(p) * parent.scale.x


# MARK: Builder

def builder(root, asleep=False, air=False, bare=False, struck=False):
    """All forearm. The mallet is on its way down, the tongue is out, and the hat is two sizes too small.
    `struck`: in the air, with the mallet down on what is in front of her."""
    skin, coat, dark = putty('#F0A62E', rough=0.52), '#F2951C', '#3A2418'
    fur_, stripe = putty(coat), putty(dark, light='#6B4630')
    black, boot = mat(dark, 0.38, coat=0.3), mat('#8A4F26', 0.55, bumps=(18, 0.4), coat=0.2)
    glove = putty('#3F6E93', deep='#28495F', light='#6FA3C8')  # Work gloves, so a fist stands out from comb and fur.
    leather = mat('#6E3C1E', 0.6, bumps=(20, 0.5))
    root = group(root, (0.02, 0, 0), scale=0.90)
    # Her whole weight goes into the swing. Off duty she stands straight.
    lean = group(root, (0, 0, 0.0 if not air else 0.12), (0, 0 if asleep else 6, 0))

    # A small round tail end, for balance.
    stripes(lean, [((-0.36, 0.30, 0.98), 0.40), ((-0.55, 0.36, 0.80), 0.385), ((-0.72, 0.42, 0.63), 0.33), ((-0.86, 0.46, 0.50), 0.25)], fur_, stripe)
    lathe(lean, [(0.075, 0), (0.05, 0.10), (0, 0.26)], black, at=(-0.97, 0.48, 0.40), turn=(0, -132, 0))
    # A wedge: shoulders like a wardrobe, no hips at all.
    pelt(lean, [((0.04, 0, 1.62), (0.80, 0.54, 0.50), (0, 10, 0)), ((-0.42, -0.02, 1.80), 0.42), ((0.52, 0.04, 1.66), 0.40), ((-0.08, 0.02, 1.02), (0.42, 0.38, 0.40))],
         bands([(0, dark), (0.13, coat), (0.24, dark), (0.36, '#F9B94A')], 0.62, 2.25), long=0.36, thick=0.095, gap=0.165, lift=0.12, flow=(-0.35, 0, -1), seed=5)
    ring(lean, (-0.10, 0.02, 0.86), 0.43, 0.075, leather, turn=(0, 6, 0), squash=0.92)
    slab(lean, hexagon(0.13, 90), 0.06, mat('#E0A840', 0.25, metal=1), at=(0.06, -0.42, 0.87), turn=(0, 0, 10), bevel=0.02)

    # Legs hardly worth the name.
    feet = ((-0.52, 0.02, 0.10), (0.26, -0.10, 0.10)) if not air else ((-0.42, 0.02, 0.20), (0.12, -0.10, 0.12))
    for (x, y, z), hip in zip(feet, (-0.26, 0.10)):
        tube(lean if air else root, [(hip, 0, 0.78), ((hip + x) / 2 + 0.03, y - 0.08, 0.46), (x, y + 0.03, z + 0.05)], 0.125, black, taper=[1.2, 1, 0.9])
        ball(lean if air else root, (x + 0.06, y - 0.06, z), (0.27, 0.21, 0.145), boot, turn=(0, 0 if not air else 28, 0))

    # The arms. Everything else is there to carry them.
    def arm(shoulder, elbow, wrist, seed):
        s, e, w = Vector(shoulder), Vector(elbow), Vector(wrist)
        pelt(lean, [[(s, 0.27), (e, 0.20)]], fur_, long=0.30, thick=0.085, gap=0.15, lift=0.10, flow=(e - s).normalized(), seed=seed + 10)
        way = (w - e).normalized()
        pelt(lean, [[(e, 0.23), (e.lerp(w, 0.38), 0.405), (e.lerp(w, 0.62), 0.375), (w, 0.21)]], fur_, long=0.32, thick=0.090, gap=0.155, lift=0.10, flow=way, seed=seed)
        g = group(lean, w + way * 0.03)
        g.rotation_mode = 'QUATERNION'
        g.rotation_quaternion = way.to_track_quat('Z', 'Y')
        ring(g, (0, 0, 0), 0.245, 0.10, leather)

    if asleep:
        # The mallet stands on its head and holds her up.
        grip, haft = Vector((-0.98, -0.46, 0.98)), Vector((0.05, 0, -1))
        arm((-0.62, -0.12, 1.88), (-1.24, -0.16, 1.62), (-1.06, -0.40, 1.16), 11)
        arm((0.66, 0.0, 1.72), (1.22, -0.10, 1.36), (1.06, -0.30, 0.72), 12)
        fist(lean, (1.03, -0.34, 0.58), (0.2, -1, 0.1), (0.2, -0.2, -1), 0.39, glove)
    elif struck:
        grip, haft = Vector((0.80, -0.98, 1.36)), Vector((0.96, -0.10, -0.20)).normalized()
        arm((-0.62, -0.12, 1.92), (-0.42, -0.74, 1.52), (0.50, -0.94, 1.38), 11)
        arm((0.66, 0.0, 1.72), (1.14, 0.10, 1.40), (1.02, -0.24, 0.92), 12)
        fist(lean, (1.00, -0.32, 0.80), (0.2, -1, 0.1), (0.3, -0.3, -1), 0.39, glove)
    else:
        grip, haft = Vector((-1.00, -0.36, 3.10)), Vector((-0.80, -0.06, 0.34)).normalized()
        arm((-0.62, -0.12, 1.92), (-1.40, -0.16, 1.94), (-1.12, -0.32, 2.82), 11)
        if air:
            arm((0.66, 0.0, 1.72), (1.10, -0.10, 1.20), (0.62, -0.62, 1.02), 12)
            fist(lean, (0.44, -0.72, 1.00), (0.25, 0, 1), (0.5, -1, 0), 0.403, glove)
        else:
            arm((0.66, 0.0, 1.76), (1.42, -0.06, 1.72), (1.08, -0.46, 1.12), 12)
            fist(lean, (1.00, -0.54, 0.90), (0.12, 0, 1), (0.4, -1, 0), 0.39, glove)
    fist(lean, grip, haft, (0.45, -1, 0.1), 0.403, glove)

    # The head: jaw first, pushed out in front of the shoulders.
    h = group(lean, (0.50, -0.46, 2.22), (0, 9, 24))
    clay(h, [((0, 0, 0.10), (0.44, 0.40, 0.38)), ((0, -0.13, -0.20), (0.45, 0.36, 0.25)), ((0, -0.36, -0.29), (0.26, 0.15, 0.14)), ((0, -0.42, -0.02), (0.13, 0.11, 0.10))], skin)
    mane(h, [((0, 0.06, 0.05), (0.455, 0.36, 0.38)), ((-0.36, -0.02, -0.16), (0.13, 0.22, 0.24)), ((0.36, -0.02, -0.16), (0.13, 0.22, 0.24))], fur_, seed=7)
    # One eye takes aim, the other is squeezed shut.
    if asleep:
        for s in (-1, 1):
            eye(h, (s * 0.19, -0.29, 0.10), 0.145, '#5B3414', skin, black, lid=-82)
    else:
        eye(h, (0.18, -0.29, 0.11), 0.170, '#5B3414', skin, black, look=(16, 12), lid=52, slant=-0.25, lower=70)
        ball(h, (-0.20, -0.31, 0.08), (0.145, 0.13, 0.115), skin)
        tube(h, [(-0.35, -0.40, 0.045), (-0.20, -0.462, 0.10), (-0.07, -0.44, 0.03)], 0.026, black, taper=[0.7, 1.2, 0.8])
        tube(h, [(-0.34, -0.40, 0.00), (-0.22, -0.455, 0.005)], 0.013, black, taper=[0.6, 1])
    clay(h, [[((0.04, -0.44, 0.27), 0.05), ((0.20, -0.44, 0.335), 0.078), ((0.38, -0.32, 0.30), 0.05)]], black, voxel=0.012, soft=2)
    clay(h, [[((-0.05, -0.46, 0.17), 0.055), ((-0.20, -0.45, 0.22), 0.078), ((-0.37, -0.34, 0.20), 0.05)]], black, voxel=0.012, soft=2)
    # Mouth clamped shut on the tongue.
    tube(h, [(-0.30, -0.36, -0.17), (-0.12, -0.475, -0.205), (0.08, -0.485, -0.19), (0.29, -0.375, -0.11)], 0.024, mat('#3A1710', 0.5), taper=[0.6, 1.1, 1.1, 0.7])
    if not asleep:
        clay(h, [((0.16, -0.50, -0.24), (0.105, 0.055, 0.12), (24, 0, 12)), ((0.17, -0.55, -0.32), (0.09, 0.05, 0.08), (30, 0, 12))], mat('#EE6A6A', 0.3, soft=0.3, coat=0.5), voxel=0.014, soft=3)
    # Short, stubborn feelers, blown back by the swing.
    feeler(h, [(-0.16, -0.06, 0.44), (-0.32, 0.02, 0.62), (-0.55, 0.02, 0.66)], black)
    feeler(h, [(0.16, -0.06, 0.45), (0.10, 0.02, 0.68), (-0.12, 0.02, 0.80)], black)

    if not bare:
        hat = mat('#FF7A14', 0.25, coat=1)
        c = group(h, (-0.03, -0.02, 0.33), (-10, -8, 0), scale=0.60)
        cut_ball(c, (0, 0, 0), (0.66, 0.64, 0.60), hat, (0, 0, 1), offset=0.02, thick=0.05)
        lathe(c, [(0.62, 0.0), (0.84, -0.045), (0.84, 0.0), (0.62, 0.07)], hat, at=(0, -0.04, 0.02), bevel=0.012)
        for x in (-0.22, 0, 0.22):
            tube(c, [(x, -0.60 + abs(x) * 0.3, 0.12), (x * 0.9, -0.34, 0.50 - abs(x) * 0.2), (x * 0.9, 0.25, 0.54 - abs(x) * 0.2), (x, 0.58, 0.12)], 0.065, hat)
        wood_, wax = mat('#9A6231', 0.55, bumps=(12, 0.4)), mat('#F2AC22', 0.34, soft=0.3, coat=0.6)
        rod(lean, grip - haft * 0.55, grip + haft * 0.84, 0.085, wood_)
        m = grip + haft * 0.80
        across = Vector((1, 0, 0.05) if asleep else (0.20, 0.0, 0.96) if struck else (0.34, 0.0, 0.80)).normalized()
        rod(lean, m - across * 0.38, m + across * 0.38, 0.30, wax, sides=6, bevel=0.035)
        for k in (-0.30, 0.30):
            rod(lean, m + across * (k - 0.05), m + across * (k + 0.05), 0.33, leather, sides=6, bevel=0.02)
        if not air and not asleep:
            # The work: a peg to drive into a block of comb.
            g = group(root, (1.10, -0.48, 0), (0, 0, 12))
            r = 0.235
            for i, (x, z) in enumerate(((-1, 0), (0, 0), (1, 0), (-0.5, 0.87), (0.5, 0.87))):
                k = group(g, (x * r * 1.76, 0, r + z * r * 1.76))
                slab(k, hexagon(r, 90), 0.42, wax, bevel=0.03)
                slab(k, hexagon(r * 0.62, 90), 0.43, mat('#B8650C', 0.5), at=(0, -0.004, 0), bevel=0)
            rod(root, (1.04, -0.54, 0.45), (1.10, -0.54, 1.10), 0.075, wood_, bevel=0.015)
    # Wings far too small for all that.
    amber, rim = film_material('#FFE0A6', '#F08A2A'), mat('#E8741A', 0.30, coat=0.8)
    up = 0.12 if air else 0

    def stub(r, at, turn, i):
        spot = leaf(0.98, 0.38, cup=0.14, ribs=4)
        g = sail(r, at, turn, spot, amber, rim, veins=4, thick=0.056)
        if i == 0:
            # Mended with tape, like everything she owns.
            for a in (38, -38):
                box(g, spot(0.12, 0.70) + Vector((0, -0.045, 0)), (0.19, 0.016, 0.050), mat('#F6EBD2', 0.7), turn=(0, a, 0), bevel=0.012)
        return g
    return winged(root.parent, [Vector((-0.20, 0.16, 1.92 + up)), Vector((0.10, 0.34, 1.90 + up))], [(-6, -26, 14), (-4, 8, 8)], stub, rim, fur_, size=0.9, fold=20)


# MARK: Guard

def guard(root, asleep=False, air=False, bare=False):
    """A gatepost with a temper: as wide as she is tall, dug in behind the shield, stinger over her shoulder."""
    cream, dark = '#F4ECD8', '#1B181E'
    wool = putty(cream, deep='#B79F78', light='#FFFFFF')
    skin, black = putty('#E9DBBB', rough=0.52), mat(dark, 0.36, coat=0.35)
    steel, brass, iron = mat('#8C95A3', 0.28, metal=1, bumps=(7, 0.25)), mat('#D9A038', 0.25, metal=1), mat('#2B2C33', 0.35, metal=0.8)

    # The abdomen, raised like a scorpion's: what a guard bee does when she means it.
    spots = [((-0.66, 0.42, 0.98), 0.50), ((-1.08, 0.50, 1.10), 0.485), ((-1.34, 0.54, 1.42), 0.46), ((-1.44, 0.54, 1.84), 0.415), ((-1.42, 0.50, 2.24), 0.355),
             ((-1.32, 0.44, 2.58), 0.29), ((-1.08, 0.38, 2.80), 0.215)]
    stripes(root, spots, wool, putty('#2C2832', light='#5A5464'))
    lathe(root, [(0.17, -0.02), (0.20, 0.06), (0.13, 0.16), (0, 0.17)], brass, at=(-0.95, 0.35, 2.86), turn=(0, 70, 0))
    tube(root, [(-0.86, 0.33, 2.90), (-0.56, 0.28, 2.98), (-0.16, 0.22, 2.84)], 0.125, black, taper=[1.15, 0.8, 0.05])

    # A block for a body, broadest at the top.
    pelt(root, block(root, (0.0, 0.02, 1.36), (0.80, 0.52, 0.70), bands([(0, dark), (0.20, cream)], -0.70, 0.70), corner=3.6, top=1.24), None,
         long=0.38, thick=0.105, gap=0.18, lift=0.12, seed=5, at=(0.0, 0.02, 1.36), turn=(0, 7, 8))

    # Legs like posts: one dug in behind, one bent in front.
    if air:
        legs = [((-0.44, 0.0, 0.82), (-0.70, -0.10, 0.48), (-0.62, 0.0, 0.20)), ((0.36, 0.0, 0.80), (0.62, -0.26, 0.54), (0.46, -0.16, 0.18))]
    else:
        legs = [((-0.46, 0.0, 0.86), (-0.78, -0.06, 0.50), (-1.10, -0.02, 0.17)), ((0.36, 0.0, 0.82), (0.74, -0.24, 0.56), (0.62, -0.20, 0.17))]
    for hip, knee, foot in legs:
        clay(root, [[(hip, 0.25), (knee, 0.205), (foot, 0.165)]], black)
        x, y, z = foot
        block(root, (x + 0.05, y - 0.08, z - 0.03), (0.26, 0.23, 0.145), iron, corner=3.2)

    # The arms: shoulders level with the ears, both fists behind the shield.
    for s, shoulder, elbow, wrist in ((-1, (-0.86, -0.10, 1.76), (-0.90, -0.56, 1.14), (-0.30, -0.92, 1.02)), (1, (0.92, -0.02, 1.62), (1.22, -0.36, 1.10), (0.86, -0.78, 1.10))):
        clay(root, [[(shoulder, 0.30), (elbow, 0.225), (wrist, 0.20)]], black)
        fist(root, Vector(wrist) + Vector((-s * 0.18, -0.10, 0.0)), (0.1, 0, 1), (-s * 0.6, -1, 0), 0.32, iron)
        cut_ball(root, Vector(shoulder) + Vector((s * 0.05, -0.02, 0.06)), (0.43, 0.42, 0.38), steel, (s * 0.45, -0.1, 1), offset=-0.05, thick=0.055)
        g = group(root, Vector(shoulder) + Vector((s * 0.26, -0.10, 0.38)))
        lathe(g, [(0.10, 0), (0.075, 0.06), (0, 0.24)], brass, turn=(0, s * 24, 0))

    # The head is another block, pushed straight into the shoulders.
    h = group(root, (0.20, -0.42, 2.16), (6, 5, 20))
    block(h, (0, 0, 0), (0.58, 0.46, 0.42), skin, corner=3.4, top=0.86)
    clay(h, [((0, -0.20, -0.32), (0.50, 0.32, 0.17)), ((-0.40, -0.10, -0.24), (0.17, 0.26, 0.20)), ((0.40, -0.10, -0.24), (0.17, 0.26, 0.20))], skin)
    pelt(h, [((0, 0.16, -0.34), (0.66, 0.40, 0.16)), ((-0.52, 0.06, -0.16), (0.14, 0.26, 0.26)), ((0.52, 0.06, -0.16), (0.14, 0.26, 0.26))], wool, long=0.32, thick=0.095, gap=0.15, lift=0.16, seed=9)
    # Small eyes, close together, under one long brow.
    for s in (-1, 1):
        eye(h, (s * 0.175, -0.39, 0.02), 0.150, '#D8380F', skin, black, look=(7, -3), lid=-82 if asleep else 24, slant=-s * 0.62, lower=58, iris=0.60, pupil=0.30, tall=0.95)
    clay(h, [[((-0.45, -0.42, 0.24), 0.06), ((-0.20, -0.53, 0.175), 0.085), ((0.0, -0.54, 0.115), 0.065), ((0.20, -0.53, 0.175), 0.085), ((0.45, -0.42, 0.24), 0.06)]], black, voxel=0.014, soft=2)
    # Teeth clenched.
    if asleep:
        tube(h, [(-0.16, -0.505, -0.27), (0, -0.53, -0.255), (0.16, -0.505, -0.27)], 0.024, mat('#2A1310', 0.5))
    else:
        block(h, (0, -0.475, -0.285), (0.27, 0.05, 0.085), mat('#2A1310', 0.5), corner=3)
        for i in range(5):
            for z in (0.034, -0.040):
                block(h, ((i - 2) * 0.096, -0.515, -0.285 + z), (0.044, 0.022, 0.033), mat('#FFF7E2', 0.3, coat=0.4), corner=3.4)
    # Thick, bent feelers, like a bull's horns.
    for s in (-1, 1):
        feeler(h, [(s * 0.34, 0.0, 0.34), (s * 0.60, 0.0, 0.46), (s * 0.70, -0.04, 0.72)], black, thick=0.055, tip=0.085)

    if not bare:
        # A flat iron pot of a helmet, its rim one more brow.
        cut_ball(h, (0, 0.02, 0.18), (0.64, 0.54, 0.42), steel, (0, 0.05, 1), offset=0.16, thick=0.06)
        g = group(h, (0, 0.03, 0.31), (-8, 0, 0))
        lathe(g, [(0.58, 0.0), (0.72, -0.05), (0.72, 0.01), (0.58, 0.09)], iron, squash=0.86, bevel=0.015)
        for i in range(9):
            a = math.radians(180 + 22.5 * i)
            ball(g, (0.665 * math.cos(a), 0.572 * math.sin(a), 0.03), 0.036, brass)
        lathe(h, [(0.10, 0), (0.07, 0.07), (0, 0.26)], brass, at=(0, 0.02, 0.58))
        # The shield: one great cell of comb, dented and still standing.
        g = group(root, (0.54, -1.14, 0.98), (7, 5, -8))
        slab(g, hexagon(0.90, 90), 0.13, iron, bevel=0.045)
        slab(g, hexagon(0.75, 90), 0.13, mat('#EDA41A', 0.32, coat=0.7), at=(0, -0.05, 0), bevel=0.045)
        slab(g, hexagon(0.33, 90), 0.13, iron, at=(0, -0.10, 0), bevel=0.04)
        slab(g, hexagon(0.20, 90), 0.13, brass, at=(0, -0.14, 0), bevel=0.04)
        for px, pz in hexagon(0.80, 90):
            ball(g, (px, -0.07, pz), 0.062, brass)
        for pts in ([(-0.50, 0.40), (-0.34, 0.26), (-0.36, 0.14)], [(0.36, -0.16), (0.52, -0.30)]):
            tube(g, [(x, -0.116, z) for x, z in pts], 0.014, mat('#8A5A0C', 0.6), taper=[0.4] + [1] * (len(pts) - 2) + [0.4] if len(pts) > 2 else [1, 0.4])
    # Short, stiff wings, laid back out of the way.
    ember = film_material('#FFC27A', '#D8380F', solid=0.45)

    plate = mat('#6F7C90', 0.32, metal=0.6, coat=0.4)

    def plated(r, at, turn, i):
        # Under the plates a strip of wing still shows.
        g = sail(r, at, turn, leaf(0.92, 0.30, cup=0.0, ribs=4), ember, iron, veins=4, thick=0.060)
        # Three plates like roof tiles, each with an edge of brass: more a pair of shields than wings.
        for k, (z, long, wide) in enumerate(((0.46, 0.66, 0.38), (0.23, 0.60, 0.42), (0.02, 0.52, 0.36))):
            def tile(more):
                w, h = wide + more, long + more
                return [(-w * 0.55, 0), (w * 0.55, 0), (w, h * 0.50), (w * 0.80, h * 0.74), (0, h), (-w * 0.80, h * 0.74), (-w, h * 0.50)]
            y = -0.09 - 0.075 * k
            slab(g, tile(0.045), 0.060, brass, at=(0, y, z), turn=(-6, 0, 0), bevel=0.022)
            slab(g, tile(-0.02), 0.075, plate, at=(0, y - 0.030, z), turn=(-6, 0, 0), bevel=0.028)
            ball(g, (0, y - 0.10, z + long * 0.66), 0.050, brass)
        return g
    return winged(root, [Vector((0.92, 0.16, 1.86)), Vector((0.76, 0.36, 2.06))], [(0, 80, -10), (0, 42, -6)], plated, iron, wool, size=0.95, fold=-16)


# MARK: Drone

def drone(root, asleep=False, air=False, bare=False):
    """A pear that sat down. Enormous eyes, hardly open; nothing he owns is being held up by him."""
    coat, dark = '#CE8E3C', '#4A2E3E'
    fur_ = putty(coat)
    skin, black = putty('#E3A857', rough=0.52), mat(dark, 0.4, coat=0.25)
    violet = mat('#7C55D6', 0.28, coat=1)
    root = group(root, (0.02, 0, 0.34 if air else 0), scale=0.95)
    body = group(root, (-0.24, 0.05, 0.0), (0, -7, 0))
    # The pear.
    pear = [((0, 0, z), (r, r * 0.86, h)) for z, r, h in ((0.56, 1.00, 0.56), (0.98, 0.84, 0.56), (1.40, 0.62, 0.50), (1.72, 0.47, 0.36))]
    pelt(body, pear, bands([(0, coat), (0.14, dark), (0.27, coat), (0.41, dark), (0.53, '#EBC68C')], 0, 2.06), long=0.38, thick=0.105, gap=0.185, lift=0.10, seed=5)

    limp = air
    # Legs that lie where they fell, or hang where they hang.
    if limp:
        legs = [[(-0.62, -0.42, 0.34), (-0.74, -0.62, 0.02), (-0.66, -0.60, -0.24)], [(0.24, -0.50, 0.30), (0.34, -0.66, 0.00), (0.46, -0.62, -0.22)]]
    else:
        legs = [[(-0.70, -0.62, 0.30), (-0.98, -1.06, 0.40), (-1.18, -1.36, 0.17)], [(0.30, -0.70, 0.30), (0.86, -0.94, 0.42), (1.30, -1.02, 0.17)]]
    for k, pts in enumerate(legs):
        tube(root, pts, 0.115, black, taper=[1.2, 1.0, 0.9])
        x, y, z = pts[-1]
        if limp:
            ball(root, (x + 0.02, y - 0.06, z - 0.04), (0.19, 0.27, 0.15), violet, turn=(38, 0, 10))
        else:
            # Toes up.
            ball(root, (x + (0.07 if k else -0.06), y - 0.03, z + 0.09), (0.18, 0.20, 0.31), violet, turn=(0, 24 if k else -22, 0))

    # One arm lies on the ground, the other has nearly let go.
    if limp:
        tube(root, [(-0.80, -0.14, 1.62), (-1.10, -0.26, 1.16), (-1.10, -0.36, 0.66)], 0.108, black, taper=[1.25, 1, 0.85])
        hand(root, (-1.10, -0.37, 0.60), (0.04, -0.1, -1), (-0.6, -0.6, 0), 0.256, black, curl=0.5, spread=0.25)
    else:
        tube(root, [(-0.80, -0.14, 1.62), (-1.22, -0.30, 1.02), (-1.42, -0.52, 0.24)], 0.108, black, taper=[1.25, 1, 0.85])
        hand(root, (-1.46, -0.58, 0.15), (-0.75, -0.55, -0.12), (0, -0.2, -1), 0.269, black, curl=0.8, spread=0.45)
    tube(root, [(0.12, -0.22, 1.60), (0.70, -0.46, 1.22), (1.16, -0.56, 1.40), (1.34, -0.58, 1.36)], 0.108, black, taper=[1.25, 1, 0.85, 0.8])
    hand(root, (1.36, -0.58, 1.33), (0.62, -0.10, -0.80), (0.75, -0.15, 0.6), 0.256, black, curl=0.9, spread=0.2)

    # The head has slid off to one side, chin on chest.
    h = group(root, (-0.02, -0.40, 2.16), (12, 15, 16))
    clay(h, [((0, 0, 0.02), (0.62, 0.48, 0.44)), ((0, -0.16, -0.27), (0.50, 0.34, 0.22)), ((0, -0.14, -0.42), (0.42, 0.30, 0.15))], skin)
    mane(h, [((0, 0.10, 0.10), (0.64, 0.44, 0.44)), ((0, -0.08, 0.40), (0.30, 0.24, 0.13))], fur_, size=1.15, seed=7)
    # A drone's eyes meet in the middle. The lids are not trying.
    eye(h, (-0.265, -0.30, 0.13), 0.330, '#8A3FB0', skin, black, look=(8, 10), lid=-82 if asleep else -2, slant=0.10, lower=66, iris=0.50, pupil=0.28)
    eye(h, (0.275, -0.29, 0.13), 0.305, '#8A3FB0', skin, black, look=(8, 10), lid=-82 if asleep else -12, slant=-0.12, lower=60, iris=0.50, pupil=0.28)
    # A slack mouth and a drop at the corner.
    clay(h, [((0.05, -0.475, -0.31), (0.145, 0.045, 0.060), (0, 14, 0)), ((0.15, -0.455, -0.345), (0.06, 0.045, 0.045))], mat('#4A1B1A', 0.4), voxel=0.012, soft=2)
    lathe(h, [(0, -0.13), (0.036, -0.10), (0.040, -0.07), (0.022, -0.02), (0.008, 0.04)], mat('#CFEBFF', 0.05, coat=1, alpha=0.85), at=(0.215, -0.475, -0.36), turn=(0, -15, 0), sides=24)
    # Feelers that gave up.
    feeler(h, [(-0.20, -0.04, 0.50), (-0.40, -0.08, 0.72), (-0.70, -0.14, 0.62), (-0.80, -0.16, 0.36)], black)
    feeler(h, [(0.20, -0.04, 0.50), (0.42, -0.08, 0.68), (0.72, -0.14, 0.52), (0.78, -0.16, 0.22)], black)

    if not bare:
        # Headphones, slipped.
        g = group(h, (0, 0.03, 0.02), (-14, -7, 0))
        tube(g, [(-0.69, 0, 0.0), (-0.58, 0, 0.42), (0, 0, 0.66), (0.58, 0, 0.42), (0.69, 0, 0.0)], 0.065, violet)
        for s in (-1, 1):
            rod(g, (s * 0.58, 0, -0.05), (s * 0.70, 0, -0.05), 0.235, black, bevel=0.04)
            rod(g, (s * 0.68, 0, -0.05), (s * 0.85, 0, -0.05), 0.215, violet, bevel=0.05)
        # The cup, on its way.
        honey = mat('#FFB01F', 0.08, coat=1, soft=0.4, glow=0.12)
        g = group(root, (1.50, -0.66, 1.10), (0, 74, 0))
        lathe(g, [(0, -0.26), (0.17, -0.25), (0.235, 0.26), (0.205, 0.26), (0.15, -0.20), (0, -0.20)], mat('#F4EFFF', 0.3, coat=0.8), bevel=0.01)
        for z in (-0.10, 0.10):
            ring(g, (0, 0, z), 0.20 + z * 0.13, 0.028, violet)
        ball(g, (0.05, 0, 0.18), (0.16, 0.18, 0.07), honey)
        tube(g, [(-0.05, 0, 0.0), (-0.10, 0, 0.42), (-0.28, 0, 0.52)], 0.032, mat('#F0506E', 0.4))
        fall = 0.05 if not air else 0.55
        tube(root, [(1.70, -0.68, 0.97), (1.80, -0.68, 0.86), (1.82, -0.68, 0.60), (1.82, -0.68, fall)], 0.062, honey, taper=[1.5, 1.2, 0.75, 1.0 if not air else 1.5])
        if not air:
            clay(root, [((1.68, -0.72, 0.03), (0.30, 0.26, 0.045)), ((1.45, -0.80, 0.02), (0.18, 0.15, 0.035))], honey, voxel=0.018, soft=3)
    # In the air they have to work. On the ground they lie down too.
    k = 0.34 if air else 0
    lilac, rim = film_material('#DCCBFA', '#8A63DA'), mat('#7C55D6', 0.30, coat=0.8)

    def limp_(r, at, turn, i):
        # Out of breath: the end has folded over.
        return sail(r, at, turn, leaf(1.02, 0.33, cup=0.22, bend=-0.72, ribs=4, notches=[(0.55, 0.10, 0.12)]), lilac, rim, veins=4, thick=0.050)
    return winged(root.parent, [Vector((-0.86, 0.06, 1.72 + k)), Vector((-0.66, 0.36, 1.90 + k))], [(-8, -84, 16), (-6, -52, 10)], limp_, rim, fur_, size=0.85, fold=34)


# MARK: Helpers for the slighter ones

def limb(parent, points, material, thick=0.075, taper=None):
    taper = taper or [1.25] + [1.0] * (len(points) - 2) + [0.85]
    # Round where it grows out of the body.
    ball(parent, points[0], thick * taper[0], material)
    return tube(parent, points, thick, material, taper=taper)


def shoe(parent, at, size, material, turn=(0, 0, 0)):
    """A foot seen from the side, toe to the right."""
    return clay(parent, [((-0.10 * size, 0, 0), (0.15 * size, 0.14 * size, 0.12 * size)), ((0.12 * size, -0.02, -0.02 * size), (0.19 * size, 0.155 * size, 0.10 * size))],
                material, at=at, turn=turn, voxel=0.02, soft=2)


def brow_line(parent, points, material, voxel=0.012):
    """A heavy brow through [(point, radius)]."""
    return clay(parent, [points], material, voxel=voxel, soft=2)


def mouth(parent, at, size, turn=(0, 0, 0), tongue=True, teeth=False, dark='#4A1512'):
    """An open mouth, pushed into the face."""
    g = group(parent, at, turn)
    w, h = size
    ball(g, (0, 0, 0), (w, 0.05, h), mat(dark, 0.45))
    if tongue:
        cut_ball(g, (0, -0.012, -h * 0.30), (w * 0.72, 0.05, h * 0.62), mat('#E8686A', 0.35, coat=0.4), (0, 0, 1), offset=-0.95)
    if teeth:
        cut_ball(g, (0, -0.016, 0), (w * 0.90, 0.05, h * 0.92), mat('#FFFBEF', 0.25, coat=0.3), (0, 0, 1), offset=0.45)


# MARK: Nurse

def nurse(root, asleep=False, air=False, bare=False):
    """The youngest: nearly all head, with a baby in her arms that is as big as she is."""
    coat, dark = '#FFD98A', '#8A5834'
    fur_, stripe = putty(coat), putty(dark, light='#B07A50')
    skin, black = putty('#FFD388', rough=0.52), mat('#6B4026', 0.38, coat=0.3)
    white, pink = mat('#F3EEF2', 0.7, bumps=(45, 0.12)), mat('#F27C98', 0.55)
    up = 0.25 if air else 0
    body = group(root, (-0.12, 0, up), (0, -9, 0))
    stripes(body, [((-0.12, 0.22, 0.72), 0.44), ((-0.30, 0.34, 0.56), 0.36), ((-0.45, 0.42, 0.44), 0.24)], fur_, stripe)
    pelt(body, [((0, 0.02, 0.90), (0.40, 0.36, 0.42))], putty('#FFF0CC', light='#FFFFFF'), long=0.30, thick=0.085, gap=0.145, lift=0.14, seed=6)
    # Rocking back on her heels to carry the weight.
    feet = ((-0.26, 0.06), (0.16, -0.10))
    for x, y in feet:
        limb(body if air else root, [(x * 0.8 - (0 if air else 0.10), y, 0.56 + (0 if air else 0)), (x + 0.06, y - 0.08, 0.32), (x + 0.02, y, 0.12)], black, 0.103)
        shoe(body if air else root, (x + 0.08, y - 0.05, 0.10), 1.105, white, turn=(0, -16 if not air else 24, 0))

    # The head, twice the size it should be.
    h = group(body, (0.10, -0.12, 2.02), (10, 13, 26))
    clay(h, [((0, 0, 0.06), (0.86, 0.74, 0.74)), ((0, -0.22, -0.28), (0.70, 0.52, 0.42)), ((-0.42, -0.34, -0.28), 0.26), ((0.42, -0.34, -0.28), 0.26)], skin)
    mane(h, [((0, 0.10, 0.08), (0.89, 0.72, 0.77)), ((-0.62, 0.0, -0.30), (0.26, 0.36, 0.36)), ((0.62, 0.0, -0.30), (0.26, 0.36, 0.36))], fur_, size=1.35, seed=7)
    for s in (-1, 1):
        if asleep:
            eye(h, (s * 0.33, -0.56, 0.02), 0.22, '#5B3FA0', skin, black, lid=-82)
        else:
            eye(h, (s * 0.33, -0.54, 0.02), 0.255, '#5B3FA0', skin, black, look=(6, 14), lid=48, slant=s * 0.10, iris=0.74, pupil=0.46, tall=1.2)
            for k in (0, 1):
                p = Vector((s * (0.52 + 0.05 * k), -0.68 + 0.05 * k, 0.21 - 0.09 * k))
                tube(h, [p, p + Vector((s * 0.10, -0.03, 0.05 - 0.02 * k))], 0.022, black, taper=[1, 0.4])
        brow_line(h, [((s * 0.22, -0.64, 0.46), 0.03), ((s * 0.36, -0.60, 0.50), 0.042), ((s * 0.50, -0.52, 0.44), 0.03)], black)
        o = ball(h, (s * 0.53, -0.60, -0.22), (0.15, 0.03, 0.10), mat('#F2708A', 0.6, alpha=0.6))
        o.rotation_euler = (0, 0, s * math.radians(34))
    # A coo.
    if asleep:
        tube(h, [(-0.10, -0.755, -0.27), (0, -0.77, -0.295), (0.10, -0.755, -0.27)], 0.022, mat('#7A3020', 0.5))
    else:
        mouth(h, (0.02, -0.735, -0.27), (0.075, 0.09))
    # Feelers curled up like ferns.
    for s in (-1, 1):
        pts = [(s * 0.26, -0.05, 0.74), (s * 0.36, -0.12, 1.02)]
        for k in range(7):
            a = math.radians(100 - k * 58)
            r = 0.17 - k * 0.018
            pts.append((s * (0.36 + 0.15 + math.cos(a + math.pi / 2 + 0.4) * r), -0.14, 1.04 + math.sin(a + math.pi / 2 + 0.4) * r))
        tube(h, pts, 0.032, black, taper=[1.2] + [1] * (len(pts) - 1))

    # Arms round the baby: under the back and at the bottle.
    limb(body, [(-0.36, -0.14, 1.12), (-0.46, -0.56, 0.84), (0.10, -0.74, 0.72)], black, 0.11)
    hand(body, (0.10, -0.75, 0.72), (1, -0.05, 0.1), (0, -1, -0.4), 0.218, black, curl=0.3, spread=0.3)
    limb(body, [(0.36, -0.10, 1.12), (0.86, -0.40, 1.02), (0.98, -0.68, 1.22)], black, 0.11)
    if not bare:
        g = group(body, (0.42, -0.60, 0.98), (0, 38, 0))
        wrap, grub = mat('#F9A9BC', 0.85, bumps=(30, 0.3)), mat('#FFF6E4', 0.3, soft=0.4, coat=0.4)
        clay(g, [((0, 0, -0.30), (0.30, 0.28, 0.42)), ((0, 0, 0.02), (0.33, 0.29, 0.24))], wrap, voxel=0.03, soft=3)
        ring(g, (0, -0.02, 0.16), 0.27, 0.075, wrap, turn=(10, 0, 0))
        for z in (-0.10, -0.32, -0.52):
            ring(g, (0, 0, z), 0.325 + 0.2 * min(0, z + 0.25), 0.022, pink, squash=0.90)
        ball(g, (0, -0.02, 0.34), (0.28, 0.27, 0.27), grub)
        ink = mat('#2A1712', 0.2, coat=1)
        for s in (-1, 1):
            tube(g, [(s * 0.115 + x, -0.275 + abs(s * 0.115 + x) * 0.15, 0.38 + 0.03 * (1 - (x / 0.05) ** 2)) for x in (-0.05, 0, 0.05)], 0.012, ink)
            ball(g, (s * 0.18, -0.225, 0.29), (0.05, 0.02, 0.035), mat('#F58FA3', 0.6))
        # The bottle, in use.
        b = group(body, (0.90, -0.80, 1.30), (0, 62, 0))
        jelly = mat('#FFCB5E', 0.3, coat=0.4, glow=0.10)
        lathe(b, [(0, -0.02), (0.10, 0.0), (0.155, 0.10), (0.155, 0.42), (0.12, 0.48), (0, 0.49)], jelly)
        rod(b, (0, 0, -0.07), (0, 0, 0.04), 0.125, pink, bevel=0.02)
        ball(b, (0, 0, -0.12), (0.055, 0.055, 0.09), mat('#F7C08A', 0.4))
        # A soft cap, much too small.
        c = group(h, (-0.10, 0.02, 0.74), (-6, -12, 0))
        lathe(c, [(0.40, 0.0), (0.45, 0.10), (0.44, 0.22), (0.34, 0.32), (0, 0.36)], white, thick=0.03, detail=1)
        ring(c, (0, 0, 0.02), 0.41, 0.07, white)
        slab(c, heart(0.13), 0.06, mat('#EF5B7E', 0.35, coat=0.7), at=(0.04, -0.46, 0.16), turn=(-6, 0, 0), bevel=0.02)
    fist(body, (1.00, -0.76, 1.26), (0.85, 0, 0.5), (0.1, -1, 0.3), 0.224, black)
    # Stubs of wings, not used yet.
    lilac, petal = film_material('#FFD3DE', '#F28BA6'), mat('#EE7F9C', 0.32, coat=0.7)

    def bud(r, at, turn, i):
        return sail(r, at, turn, leaf(0.92, 0.44, cup=0.22, wave=0.05, ribs=4), lilac, petal, veins=4, thick=0.048)
    return winged(root, [Vector((-0.54, -0.06, 1.00 + up)), Vector((-0.42, 0.34, 1.12 + up))], [(-8, -98, 20), (-6, -70, 12)], bud, petal, fur_, size=0.72, fold=12, front=True)


# MARK: Receiver

def receiver(root, asleep=False, air=False, bare=False):
    """A ball on two short legs, losing a wrestling match with a pot of nectar."""
    coat, dark = '#F58E1E', '#4A2413'
    fur_ = putty(coat)
    skin, black = putty('#F7AB42', rough=0.52), mat(dark, 0.38, coat=0.3)
    cloth, clay_ = mat('#D8402F', 0.8, bumps=(45, 0.2)), mat('#23788C', 0.30, coat=0.8, bumps=(9, 0.15))
    honey = mat('#FFB01F', 0.06, coat=1, soft=0.5, glow=0.10)
    root = group(root, (-0.10, 0, 0.22 if air else 0))
    lean = group(root, (0, 0, 0.30), (0, -17, 0))
    # One ball: belly, chest and seat in one.
    pelt(lean, [((0, 0.02, 0.82), (0.98, 0.84, 0.86)), ((-0.05, 0.02, 1.42), (0.62, 0.56, 0.40))],
         bands([(0, coat), (0.12, dark), (0.25, coat), (0.38, dark), (0.52, '#FFC774')], -0.04, 1.80), long=0.34, thick=0.10, gap=0.175, lift=0.10, seed=5)
    lathe(lean, [(0.08, 0), (0.05, 0.08), (0, 0.22)], black, at=(-0.86, 0.36, 0.42), turn=(0, -110, 0))
    # Legs too short to see her own feet, planted wide.
    for (x, y), hip in zip(((-0.42, -0.10), (0.52, -0.22)), (-0.34, 0.36)):
        clay(root, [[((hip, y, 0.42), 0.17), ((x, y - 0.04, 0.14), 0.13)]], black)
        shoe(root, (x + 0.05, y - 0.08, 0.10), 1.495, black, turn=(0, 0 if not air else 20, 0))

    # No neck: the face sits on the ball, thrown back to look at what is coming.
    h = group(lean, (0.14, -0.28, 1.92), (-12, -6, 24))
    clay(h, [((0, 0, 0.0), (0.62, 0.50, 0.46)), ((-0.42, -0.26, -0.16), 0.27), ((0.42, -0.26, -0.16), 0.27), ((0, -0.30, -0.26), (0.34, 0.24, 0.17))], skin)
    mane(h, [((0, 0.10, 0.02), (0.65, 0.48, 0.49))], fur_, seed=7)
    # Cheeks full of air, eyes popping.
    for s in (-1, 1):
        if asleep:
            eye(h, (s * 0.20, -0.38, 0.13), 0.155, '#3E6A9E', skin, black, lid=-82)
        else:
            eye(h, (s * 0.205, -0.41, 0.15), 0.200 if s > 0 else 0.175, '#3E6A9E', skin, black, look=(16, -26), lid=86, iris=0.50, pupil=0.24, tall=1.25)
        o = ball(h, (s * 0.50, -0.46, -0.14), (0.13, 0.03, 0.11), mat('#EE4F30', 0.6, alpha=0.6))
        o.rotation_euler = (0, 0, s * math.radians(40))
        brow_line(h, [((s * 0.08, -0.50, 0.50), 0.035), ((s * 0.24, -0.46, 0.49), 0.055), ((s * 0.42, -0.34, 0.37), 0.035)], black)
    if asleep:
        tube(h, [(-0.12, -0.545, -0.22), (0, -0.56, -0.25), (0.12, -0.545, -0.22)], 0.022, mat('#3A1710', 0.5))
    else:
        # Lips pressed together.
        clay(h, [((0, -0.555, -0.205), (0.075, 0.05, 0.035)), ((0, -0.55, -0.265), (0.065, 0.05, 0.032))], mat('#D8703A', 0.4, coat=0.3), voxel=0.012, soft=1)
        for x, z in ((-0.64, 0.42), (-0.78, 0.22)):
            lathe(h, [(0, -0.10), (0.055, -0.085), (0.080, -0.04), (0.070, 0.02), (0.035, 0.09), (0, 0.17)], mat('#7CC4F4', 0.08, coat=1), at=(x, -0.20, z), turn=(0, -40, 0), sides=24)
    # Feelers pressed flat.
    feeler(h, [(-0.24, -0.02, 0.44), (-0.44, 0.0, 0.60), (-0.74, 0.02, 0.58)], black, 0.052)
    feeler(h, [(0.12, 0.10, 0.46), (-0.06, 0.14, 0.68), (-0.36, 0.14, 0.78)], black, 0.052)

    # Both arms round the pot, or round where it was.
    top = 0
    limb(lean, [(-0.52, -0.40, 1.34), (-0.10, -0.98, 1.16), (0.52, -1.12, 1.20)], black, 0.145)
    hand(lean, (0.52, -1.12, 1.20), (1, 0.05, 0.25), (0, -1, 0), 0.275, black, curl=0.4, spread=0.35)
    limb(lean, [(0.60, -0.05, 1.42), (1.16, 0.0, 1.24), (1.46, -0.40, 1.50)], black, 0.145)
    hand(lean, (1.46, -0.42, 1.52), (-0.1, -0.5, 1), (1, 0, 0), 0.275, black, curl=0.4, spread=0.35)
    if not bare:
        g = group(lean, (0.92, -0.62, 1.12), (0, 17 + 9, 0), scale=1.42)
        lathe(g, [(0, 0), (0.24, 0.0), (0.40, 0.14), (0.47, 0.34), (0.41, 0.54), (0.30, 0.64), (0.35, 0.73), (0.30, 0.75), (0.25, 0.66), (0, 0.66)], clay_, detail=1)
        slab(g, hexagon(0.15, 90), 0.04, mat('#FFF0CC', 0.5), at=(0, -0.46, 0.34), turn=(6, 0, 0), bevel=0.012)
        ball(g, (0, 0, 0.72), (0.31, 0.31, 0.17), honey)
        for a, l in ((-70, 0.30), (-125, 0.50), (-20, 0.42), (175, 0.62), (-155, 0.24)):
            x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
            tube(g, [(x * 0.24, y * 0.24, 0.80), (x * 0.37, y * 0.37, 0.75), (x * 0.38, y * 0.38, 0.62), (x * 0.47, y * 0.47, 0.72 - l)], 0.055, honey, taper=[1, 1.1, 0.8, 1.3])
            ball(g, (x * 0.47, y * 0.47, 0.72 - l), 0.0715, honey)
        for x, z, r in ((-0.34, 1.02, 0.06), (0.20, 1.10, 0.075), (0.46, 0.96, 0.05)):
            ball(g, (x, -0.05, z), (r, r, r * 1.25), honey)
        # A kerchief with the knot on top.
        cut_ball(h, (0, 0.04, 0.02), (0.68, 0.53, 0.52), cloth, (-0.1, 0.42, 1), offset=0.44, thick=0.045)
        for s in (-1, 1):
            ribbon(h, [(-0.50, 0.26, 0.22), (-0.72, 0.32, 0.26 + 0.12 * s), (-0.92, 0.34, 0.24 + 0.22 * s)], 0.08, cloth)
    peach, rim = film_material('#FFD9C2', '#EE6A48'), mat('#D8452F', 0.30, coat=0.8)
    up = 0.22 if air else 0

    def flap(r, at, turn, i):
        spot = leaf(1.00, 0.45, cup=0.18, ribs=4)
        g = sail(r, at, turn, spot, peach, rim, veins=4, thick=0.054)
        if i == 0 and not bare:
            # Honey gets everywhere.
            p = spot(-0.42, 0.98)
            clay(g, [((p.x, p.y - 0.03, p.z), (0.10, 0.07, 0.10)), [((p.x, p.y - 0.03, p.z), 0.05), ((p.x - 0.13, p.y - 0.03, p.z - 0.04), 0.035), ((p.x - 0.20, p.y - 0.03, p.z - 0.05), 0.05)]], honey, voxel=0.016, soft=2)
        return g
    return winged(root.parent, [Vector((-1.02, -0.06, 1.50 + up)), Vector((-0.86, 0.36, 1.72 + up))], [(-8, -80, 20), (-6, -50, 12)], flap, rim, fur_, size=0.85, fold=18, front=True)


# MARK: Undertaker

# The Undertaker's bare hands at a rock that won't move: elbow and wrist of the near arm, then the far one.
AT_ROCK = {'windup': (((-1.02, -0.52, 2.72), (-0.62, -0.62, 3.36)), ((-0.30, 0.10, 3.05), (0.02, -0.10, 3.62))),
           'swing': (((0.22, -0.78, 1.92), (1.02, -0.84, 1.42)), ((0.52, -0.20, 1.98), (1.24, -0.44, 1.66)))}


def undertaker(root, asleep=False, air=False, bare=False, at_rock=None):
    """A question mark in a tailcoat. He has seen it all, and it was all sad.
    `at_rock`: 'windup' or 'swing', without the spade."""
    coat, dark = '#A9A6B4', '#2E2A36'
    fur_, stripe = putty(coat), putty(dark, light='#5C5668')
    skin, black = putty('#CBC4CF', rough=0.52), mat(dark, 0.4, coat=0.25)
    cloth, silk = putty('#232029', deep='#121016', light='#4A4456'), mat('#17151C', 0.22, coat=0.6)
    # Sleeves and trousers a shade lighter than the coat, or his limbs drown in it.
    sleeve, trousers = putty('#6A5E86', deep='#3F3654', light='#9486B4'), putty('#7C7890', deep='#4C495C', light='#A9A5BC')
    violet, silver, glove = mat('#7A5BB0', 0.6), mat('#B9BEC9', 0.25, metal=1), mat('#EFEAF2', 0.6)
    up = 0.10 if air else 0
    root = group(root, (-0.02, 0, up), scale=0.87)
    # A long back, bent by the job.
    clay(root, [[((-0.34, 0.06, 1.18), 0.27), ((-0.62, 0.08, 1.70), 0.31), ((-0.66, 0.06, 2.22), 0.35), ((-0.38, 0.0, 2.62), 0.30), ((-0.10, -0.06, 2.72), 0.20)]], cloth, voxel=0.03, soft=6)
    pelt(root, [((-0.04, -0.10, 2.74), (0.24, 0.25, 0.20))], putty('#D6D2DC', light='#FFFFFF'), long=0.30, thick=0.085, gap=0.13, lift=0.20, seed=5)
    # Thin and drooping behind, between the tails of the coat.
    stripes(root, [((-0.40, 0.22, 1.06), 0.30), ((-0.58, 0.30, 0.86), 0.29), ((-0.74, 0.34, 0.66), 0.25), ((-0.86, 0.36, 0.48), 0.19), ((-0.94, 0.36, 0.33), 0.12)], fur_, stripe)
    for y, x in ((-0.20, 0.0), (0.50, 0.08)):
        slab(root, [(x - 0.62, 1.50), (x - 0.20, 1.42), (x - 0.34, 1.02), (x - 0.98, 0.30), (x - 0.98, 0.62), (x - 0.74, 1.06)], 0.05, cloth, at=(0, y, 0), bevel=0.02)
    # Legs like broomsticks.
    legs = [((-0.36, 0.0, 1.06), (-0.52, -0.06, 0.56), (-0.40, 0.0, 0.12)), ((-0.14, -0.04, 1.06), (0.10, -0.16, 0.60), (0.02, -0.10, 0.12))]
    for pts in legs:
        limb(root, pts, trousers, 0.098)
        shoe(root, (pts[2][0] + 0.10, pts[2][1] - 0.04, 0.09), 1.365, silk, turn=(0, 0 if not air else 34, 0))

    # The head hangs in front like a lamp.
    h = group(root, (0.36, -0.22, 2.66), (12, 20, 30))
    clay(h, [((0, 0, 0.14), (0.38, 0.38, 0.40)), ((0, -0.10, -0.24), (0.29, 0.29, 0.34)), ((0, -0.36, -0.10), (0.10, 0.16, 0.20)), ((0, -0.42, -0.24), (0.105, 0.12, 0.10)), ((0, -0.24, -0.50), (0.18, 0.16, 0.12))], skin)
    pelt(h, [((-0.36, 0.02, -0.12), (0.10, 0.18, 0.34)), ((0.36, 0.02, -0.12), (0.10, 0.18, 0.34)), ((0, 0.18, 0.0), (0.37, 0.26, 0.44))], fur_, long=0.30, thick=0.080, gap=0.13, lift=0.12, seed=7)
    for s in (-1, 1):
        eye(h, (s * 0.165, -0.31, 0.10), 0.135, '#6A4FA3', skin, black, look=(4, 18), lid=-82 if asleep else -4, slant=s * 0.36, lower=34, iris=0.62, pupil=0.32)
        brow_line(h, [((s * 0.06, -0.42, 0.33), 0.035), ((s * 0.18, -0.40, 0.27), 0.042), ((s * 0.33, -0.28, 0.12), 0.026)], mat('#4A4553', 0.6))
        for k in (0, 1):
            tube(h, [(s * (0.165 + x), -0.405 + abs(x) * 0.5, -0.085 - 0.045 * k - 0.02 * (x == 0)) for x in (-0.08, 0, 0.08)], 0.012, mat('#8F84A0', 0.7), taper=[0.4, 1, 0.4])
    # A mouth that turns down all the way.
    tube(h, [(-0.17, -0.31, -0.44), (-0.09, -0.40, -0.375), (0, -0.425, -0.36), (0.09, -0.40, -0.375), (0.17, -0.31, -0.44)], 0.020, mat('#3A3040', 0.5), taper=[0.6, 1, 1.1, 1, 0.6])
    feeler(h, [(-0.18, -0.02, 0.44), (-0.34, -0.10, 0.60), (-0.60, -0.16, 0.30), (-0.62, -0.16, 0.0)], black, 0.039, 0.083)
    feeler(h, [(0.18, -0.02, 0.44), (0.40, -0.10, 0.56), (0.62, -0.16, 0.22), (0.62, -0.16, -0.12)], black, 0.039, 0.083)

    # Long arms, and both hands on the spade to stay upright.
    near, far = (-0.52, -0.26, 2.36), (-0.20, 0.06, 2.46)
    if at_rock:
        arms = [[shoulder, *rest] for shoulder, rest in zip((near, far), AT_ROCK[at_rock])]
    else:
        arms = [[near, (-0.30, -0.50, 1.62), (0.52, -0.66, 1.64)], [far, (0.34, -0.10, 1.72), (0.70, -0.52, 1.92)]]
    for pts in arms:
        limb(root, pts, sleeve, 0.127)
        a, b = Vector(pts[1]), Vector(pts[2])
        way = (b - a).normalized()
        rod(root, b - way * 0.10, b + way * 0.02, 0.150, mat('#F7F4FA', 0.5), bevel=0.03)
        if at_rock:
            fist(root, b + way * 0.14, (0, 1, 0), way, 0.28, glove)
    if not at_rock:
        grip = Vector((0.76, -0.72, 1.70))
        fist(root, grip, (0, 0, 1), (0.6, -1, 0), 0.256, glove)
        fist(root, grip + Vector((0.02, 0.06, 0.34)), (0, 0, 1), (1, -0.4, 0), 0.256, glove)
    if not bare and not at_rock:
        g = group(root, (0.78, -0.70, 0 if not air else 0.1))
        rod(g, (0, 0, 0.50), (0, 0, 2.12), 0.062, mat('#8A5F3E', 0.6, bumps=(12, 0.4)))
        rod(g, (-0.18, 0, 2.14), (0.18, 0, 2.14), 0.075, silver, bevel=0.02)
        slab(g, [(-0.33, 0.78), (0.33, 0.78), (0.35, 0.34), (0.20, 0.08), (0, 0.0), (-0.20, 0.08), (-0.35, 0.34)], 0.07, silver, turn=(0, 0, 18), bevel=0.02)
    if not bare:
        # A hat as tall as his face is long, with the flower in its band.
        t = group(h, (-0.02, 0.04, 0.42), (-8, -8, 0), scale=0.80)
        lathe(t, [(0, 0.0), (0.66, 0.03), (0.76, 0.10), (0.74, 0.13), (0.45, 0.05), (0.41, 0.16), (0.42, 0.62), (0.52, 0.98), (0.50, 1.02), (0, 1.03)], silk, bevel=0.012)
        lathe(t, [(0.435, 0.07), (0.425, 0.28), (0.41, 0.28)], violet, thick=0.02)
        f = group(t, (0.30, -0.40, 0.34), (0, 24, 20), scale=1.5)
        rod(f, (0, 0, -0.18), (0, 0, 0.12), 0.016, mat('#4E8A3A', 0.6))
        for i in range(6):
            a = i * math.pi / 3
            ball(f, (0.085 * math.cos(a), 0, 0.20 + 0.085 * math.sin(a)), (0.062, 0.03, 0.062), mat('#FFFFFF', 0.5))
        ball(f, (0, -0.02, 0.20), 0.045, mat('#FFC93A', 0.5))
        for s in (-1, 1):
            slab(root, [(0, 0), (0.16, 0.08), (0.16, -0.08)] if s > 0 else [(0, 0), (-0.16, -0.08), (-0.16, 0.08)], 0.05, violet, at=(0.02, -0.36, 2.54), turn=(0, 20, 10), bevel=0.02)
        ball(root, (0.02, -0.38, 2.54), 0.05, violet)
    # Long, tattered wings that hang like a cloak.
    smoke, rim = film_material('#B8B2C6', '#4B4558', solid=0.34), mat('#4A4456', 0.38, coat=0.5)

    def ragged(r, at, turn, i):
        spot = leaf(1.26, 0.42, sharp=0.15, cup=0.14, bend=-0.08, ribs=6, notches=[(-0.30, 0.30, 0.07), (0.16, 0.22, 0.06), (-0.62, 0.20, 0.06), (0.52, 0.26, 0.07)])
        return sail(r, at, turn, spot, smoke, rim, veins=6, thick=0.044, holes=[(-0.10, 0.62, 0.085), (0.32, 0.55, 0.055)] if i == 0 else [(0.02, 0.68, 0.075)])
    return winged(root.parent, [Vector((-0.82, -0.10, 1.90 + up)), Vector((-0.74, 0.26, 2.08 + up))], [(-8, -112, 18), (-6, -80, 12)], ragged, rim, None, size=0.85, fold=22, front=True)


# MARK: Forager

def forager(root, asleep=False, air=False, bare=False):
    """Never on the ground: a flying leap behind a pollen vacuum, her legs stuffed with the day's haul."""
    coat, dark = '#F59A1A', '#33201A'
    fur_, stripe = putty(coat), putty(dark, light='#644638')
    skin, black = putty('#F6B53C', rough=0.52), mat(dark, 0.38, coat=0.3)
    suit, brass = mat('#23262E', 0.42, coat=0.25), mat('#D9A038', 0.25, metal=1)
    pollen = mat('#FFC21A', 0.85, bumps=(26, 1.0))
    root = group(root, (0, 0, 0.0 if asleep else 0.12))
    # A dart: tail end low on the left, chest first.
    stripes(root, [((-0.42, 0.14, 1.32), 0.34), ((-0.68, 0.18, 1.14), 0.33), ((-0.92, 0.20, 0.95), 0.285), ((-1.12, 0.20, 0.77), 0.215), ((-1.25, 0.20, 0.64), 0.13)], fur_, stripe)
    lathe(root, [(0.06, 0), (0.04, 0.08), (0, 0.20)], black, at=(-1.33, 0.20, 0.56), turn=(0, -130, 0))
    pelt(root, [((0.02, 0.02, 1.66), (0.50, 0.42, 0.42), (0, -38, 0)), ((-0.24, 0.08, 1.42), 0.30)], putty('#FFD98A', light='#FFF0C0'), long=0.36, thick=0.095, gap=0.16, lift=0.14, flow=(-0.9, 0, -0.6), seed=5)
    # Legs in a leap, each with a ball of pollen on it.
    if asleep:
        legs = [((-0.36, -0.20, 1.10), (-0.10, -0.46, 0.66), (-0.16, -0.30, 0.14)), ((-0.10, -0.10, 1.12), (0.42, -0.36, 0.70), (0.36, -0.24, 0.14))]
    else:
        legs = [((-0.36, -0.24, 1.12), (-0.62, -0.42, 0.66), (-1.10, -0.40, 0.30)), ((-0.06, -0.06, 1.18), (0.52, -0.30, 0.84), (0.50, -0.30, 0.22))]
    for k, pts in enumerate(legs):
        limb(root, pts, black, 0.11)
        x, y, z = pts[2]
        shoe(root, (x + (0.06 if k or asleep else -0.05), y - 0.03, z - 0.02), 1.3, mat('#C98A28', 0.45), turn=(0, 0 if asleep else (76 if k == 0 else -12), 0))
        a, b = Vector(pts[1]), Vector(pts[2])
        m = a.lerp(b, 0.42)
        clay(root, [(m, (0.29, 0.26, 0.31)), (m + Vector((-0.12, -0.04, 0.14)), 0.20), (m + Vector((0.12, -0.02, -0.10)), 0.21)], pollen, voxel=0.03, soft=3)

    h = group(root, (0.40, -0.18, 2.26), (4, 14, 34))
    clay(h, [((0, 0, 0.06), (0.52, 0.48, 0.46)), ((0, -0.18, -0.20), (0.44, 0.36, 0.28)), ((0, -0.44, -0.06), (0.10, 0.09, 0.08))], skin)
    mane(h, [((0, 0.10, 0.06), (0.55, 0.46, 0.49))], fur_, seed=7)
    # A grin from ear to ear and a daredevil's eyes.
    for s in (-1, 1):
        if asleep:
            eye(h, (s * 0.19, -0.35, 0.12), 0.155, '#2F6B2C', skin, black, lid=-82)
        else:
            eye(h, (s * 0.195, -0.36, 0.13), 0.180, '#2F8B2C', skin, black, look=(12, 2), lid=58, slant=-s * 0.40, lower=66, iris=0.62, pupil=0.32, tall=1.2)
        brow_line(h, [((s * 0.06, -0.475, 0.30), 0.045), ((s * 0.22, -0.45, 0.37), 0.058), ((s * 0.42, -0.30, 0.43), 0.03)], black)
    if asleep:
        tube(h, [(-0.14, -0.49, -0.22), (0, -0.53, -0.26), (0.14, -0.49, -0.22)], 0.022, mat('#3A1710', 0.5))
    else:
        cut_ball(h, (0.02, -0.235, -0.13), (0.335, 0.315, 0.27), mat('#4A1512', 0.45), (0, -0.18, -1), offset=0.05, thick=0.03)
        clay(h, [[((-0.20, -0.475, -0.150), 0.028), ((-0.08, -0.535, -0.185), 0.040), ((0.10, -0.535, -0.185), 0.040), ((0.23, -0.465, -0.150), 0.028)]], mat('#FFFBEF', 0.25, coat=0.3), voxel=0.01, soft=1)
        ball(h, (0.02, -0.40, -0.335), (0.17, 0.12, 0.06), mat('#E8686A', 0.35, coat=0.4))
    # Feelers flat back in the wind.
    if asleep:
        ends = [[(-0.18, 0.0, 0.48), (-0.30, -0.06, 0.70), (-0.52, -0.10, 0.70)], [(0.18, 0.0, 0.48), (0.34, -0.06, 0.70), (0.56, -0.10, 0.66)]]
    else:
        ends = [[(-0.16, 0.05, 0.48), (-0.46, 0.16, 0.66), (-0.92, 0.26, 0.62)], [(0.14, 0.05, 0.50), (-0.12, 0.16, 0.80), (-0.60, 0.26, 0.92)]]
    for pts in ends:
        feeler(h, pts, black)

    if asleep:
        limb(root, [(-0.28, -0.26, 1.74), (-0.62, -0.44, 1.34), (-0.52, -0.56, 0.94)], black, 0.117)
        limb(root, [(0.34, -0.10, 1.74), (0.62, -0.34, 1.32), (0.52, -0.52, 0.94)], black, 0.117)
        hand(root, (-0.52, -0.57, 0.90), (0.05, 0, -1), (-1, 0, 0), 0.218, black)
        hand(root, (0.52, -0.53, 0.90), (0.05, 0, -1), (1, 0, 0), 0.218, black)
    else:
        limb(root, [(-0.22, -0.28, 1.80), (-0.10, -0.66, 1.42), (0.42, -0.78, 1.44)], black, 0.121)
        fist(root, (0.50, -0.80, 1.44), (0.1, 0, 1), (0.5, -1, 0), 0.243, black)
        limb(root, [(0.38, 0.0, 1.80), (0.84, -0.30, 1.56), (1.14, -0.66, 1.62)], black, 0.121)
        fist(root, (1.18, -0.70, 1.62), (1, 0, 0.18), (0, -1, 0.3), 0.243, black)
    if not bare:
        # Crash helmet, a size too big and tipped back.
        shell = mat('#3F9A3A', 0.22, coat=1.0)
        t = group(h, (-0.03, 0.06, 0.12), (-14, 0, 0))
        cut_ball(t, (0, 0, 0), (0.62, 0.58, 0.56), shell, (0, 0.42, 1), offset=0.22, thick=0.06)
        for s in (-1, 1):
            tube(t, [(s * 0.10, -0.44, 0.40), (s * 0.11, -0.10, 0.565), (s * 0.11, 0.25, 0.51), (s * 0.10, 0.50, 0.26)], 0.035, mat('#F5E9C8', 0.35, coat=0.8))
        # The vacuum: a drum on her back, a hose, and a mouth like a trumpet.
        if not asleep:
            w = group(root, (0.40, -0.80, 1.58), (0, -8, 0), scale=1.0)
            rod(w, (-0.24, 0, 0), (0.86, 0, 0), 0.155, suit, bevel=0.03)
            for x in (0.0, 0.62):
                rod(w, (x, 0, 0), (x + 0.12, 0, 0), 0.185, brass, bevel=0.02)
            lathe(w, [(0.10, 0.80), (0.14, 0.90), (0.24, 1.02), (0.45, 1.16), (0.48, 1.17), (0.48, 1.21), (0.42, 1.21), (0.15, 1.02), (0, 0.98)], mat('#F5E9C8', 0.3, coat=0.8), turn=(0, 90, 0))
            for x, z, r in ((1.36, 0.10, 0.075), (1.50, -0.10, 0.055), (1.44, 0.28, 0.045), (1.24, -0.02, 0.10)):
                ball(w, (x, -0.02, z), r, pollen)
            tube(root, [(0.18, -0.80, 1.54), (-0.20, -0.86, 1.36), (-0.52, -0.40, 1.60), (-0.40, 0.30, 1.96)], 0.085, mat('#4A4E59', 0.45, bumps=(60, 0.4)))
        p = group(root, (-0.42, 0.42, 1.94), (0, -34, 0))
        lathe(p, [(0, -0.30), (0.25, -0.28), (0.27, 0.10), (0, 0.12)], pollen)
        lathe(p, [(0, -0.36), (0.27, -0.34), (0.31, -0.26), (0.31, 0.26), (0.24, 0.38), (0, 0.40)], mat('#A9CFE0', 0.10, alpha=0.10))
        for z in (-0.27, 0.27):
            ring(p, (0, 0, z), 0.31, 0.045, brass)
    leafy, rim = film_material('#D3F2A6', '#5DB23C'), mat('#3F9A3A', 0.30, coat=0.8)
    up = 0.0 if asleep else 0.12

    def racer(r, at, turn, i):
        # Two on each side, long and pointed: the fastest pair in the hive.
        g = sail(r, at, turn, leaf(1.62 - 0.06 * i, 0.34, sharp=0.9, cup=0.10, bend=-0.14, ribs=4), leafy, rim, veins=4, thick=0.046)
        sail(g, (0, 0.05, 0), (0, -38, 0), leaf(0.98, 0.25, sharp=0.9, cup=0.10, bend=-0.10, ribs=4), leafy, rim, veins=4, thick=0.042)
        return g
    return winged(root.parent, [Vector((-0.34, -0.12, 1.92 + up)), Vector((-0.06, 0.32, 2.10 + up))], [(-8, -56, 18), (-6, -18, 10)], racer, rim, fur_, size=0.88, fold=30, front=True)


# MARK: Scout

def scout(root, asleep=False, air=False, bare=False):
    """All eyes and neck, up on one toe to see what is behind the horizon."""
    coat, dark = '#E8772B', '#4A2416'
    fur_, stripe = putty(coat), putty(dark, light='#7E4A34')
    skin, black = putty('#F2AC50', rough=0.52), mat(dark, 0.38, coat=0.3)
    leather, fleece = putty('#9A5A2C', deep='#5E3216', light='#C98650'), putty('#F7E7C6', light='#FFFFFF')
    brass = mat('#E0A840', 0.22, metal=1)
    root = group(root, (-0.42, 0, 0.06 if air else 0), scale=0.92)
    # One stretched line from the toe to the brow.
    stripes(root, [((-0.10, 0.12, 1.30), 0.25), ((-0.28, 0.18, 1.12), 0.25), ((-0.46, 0.22, 0.94), 0.225), ((-0.62, 0.24, 0.77), 0.18), ((-0.75, 0.24, 0.63), 0.12)], fur_, stripe)
    lathe(root, [(0.05, 0), (0.03, 0.07), (0, 0.18)], black, at=(-0.82, 0.24, 0.55), turn=(0, -130, 0))
    clay(root, [[((-0.02, 0.02, 1.32), 0.21), ((0.16, 0.0, 1.62), 0.25), ((0.30, -0.02, 1.88), 0.22), ((0.42, -0.06, 2.12), 0.14), ((0.60, -0.10, 2.44), 0.13)]], leather, voxel=0.028, soft=5)
    pelt(root, [((0.42, -0.06, 2.08), (0.25, 0.25, 0.13), (0, 30, 0))], fleece, long=0.24, thick=0.080, gap=0.12, lift=0.20, seed=6)
    if asleep:
        legs = [((-0.10, -0.08, 1.20), (-0.20, -0.18, 0.62), (-0.14, -0.10, 0.12)), ((0.08, -0.06, 1.22), (0.30, -0.18, 0.64), (0.24, -0.12, 0.12))]
        turns = (0, 0)
    else:
        legs = [((-0.08, -0.08, 1.22), (-0.42, -0.24, 0.92), (-1.06, -0.20, 1.02)), ((0.06, -0.06, 1.22), (0.20, -0.10, 0.72), (0.08, -0.08, 0.28))]
        turns = (118, 62)
    for pts, turn in zip(legs, turns):
        limb(root, pts, black, 0.076)
        x, y, z = pts[2]
        shoe(root, (x + (0.05 if turn < 100 else -0.03), y - 0.03, z - 0.05), 1.196, leather, turn=(0, turn, 0))

    h = group(root, (0.82, -0.18, 2.66) if not asleep else (0.62, -0.20, 2.56), (6, 16, 34))
    clay(h, [((0, 0, 0.0), (0.44, 0.38, 0.34)), ((0, -0.24, -0.20), (0.24, 0.24, 0.17)), ((0, -0.40, -0.10), (0.075, 0.12, 0.07))], skin)
    mane(h, [((0, 0.10, 0.0), (0.46, 0.36, 0.37))], fur_, size=0.85, seed=7)
    # Eyes that take up the whole face and then some.
    for s in (-1, 1):
        if asleep:
            eye(h, (s * 0.24, -0.27, 0.13), 0.25, '#1F8A7A', skin, black, lid=-82)
        else:
            eye(h, (s * 0.265, -0.30, 0.15), 0.315, '#1F9A88', skin, black, look=(14, -4), lid=88, iris=0.44, pupil=0.20, tall=1.12)
        brow_line(h, [((s * 0.12, -0.42, 0.52), 0.028), ((s * 0.28, -0.40, 0.565), 0.04), ((s * 0.44, -0.30, 0.50), 0.028)], black)
    if asleep:
        tube(h, [(-0.07, -0.46, -0.24), (0, -0.485, -0.26), (0.07, -0.46, -0.24)], 0.018, mat('#3A1710', 0.5))
    else:
        mouth(h, (0.02, -0.455, -0.255), (0.065, 0.055), tongue=False)
    # Feelers reach further forward than she does.
    if asleep:
        ends = [[(-0.14, 0, 0.34), (-0.30, -0.04, 0.60), (-0.54, -0.08, 0.56)], [(0.14, 0, 0.34), (0.34, -0.04, 0.60), (0.58, -0.08, 0.50)]]
    else:
        ends = [[(-0.10, 0.04, 0.42), (0.02, -0.06, 0.78), (0.44, -0.30, 0.84)], [(0.20, 0.04, 0.40), (0.46, -0.06, 0.66), (0.82, -0.30, 0.52)]]
    for pts in ends:
        feeler(h, pts, black, 0.039, 0.086)

    # One hand over her eyes, the other thrown out behind for balance.
    if asleep:
        limb(root, [(0.02, -0.18, 1.80), (-0.22, -0.30, 1.40), (-0.18, -0.36, 1.02)], leather, 0.099)
        hand(root, (-0.18, -0.37, 0.98), (0.05, 0, -1), (-1, 0, 0), 0.186, black)
        limb(root, [(0.40, -0.02, 1.84), (0.66, -0.20, 1.44), (0.58, -0.34, 1.06)], leather, 0.099)
        hand(root, (0.58, -0.35, 1.02), (0.05, 0, -1), (1, 0, 0), 0.186, black)
    else:
        limb(root, [(0.08, -0.16, 1.82), (-0.44, -0.30, 1.92), (-0.86, -0.34, 2.24)], leather, 0.099)
        limb(root, [(0.44, -0.06, 1.86), (1.24, -0.40, 1.92), (1.56, -0.66, 2.56), (1.42, -0.72, 3.00)], leather, 0.099)
        hand(root, (1.38, -0.72, 3.04), (-0.95, -0.05, 0.22), (0.2, -0.5, 0.8), 0.224, black, curl=0.5, spread=0.12)
        if bare:
            hand(root, (-0.88, -0.34, 2.27), (-0.8, 0, 0.6), (0.4, -0.6, 0.6), 0.198, black, spread=0.5)
        else:
            fist(root, (-0.92, -0.35, 2.31), (-0.35, 0, 1), (-0.3, -1, 0), 0.218, black)
    if not bare:
        # Flying cap, goggles pushed up out of the way, and one long spyglass.
        cut_ball(h, (0, 0.07, 0.04), (0.50, 0.42, 0.44), leather, (0, 0.55, 1), offset=0.16, thick=0.05)
        for s in (-1, 1):
            flap = clay(h, [((s * 0.475, 0.02, -0.12), (0.07, 0.15, 0.25))], leather)
            tube(h, [(s * 0.47, -0.02, -0.34), (s * 0.44, -0.04, -0.50)], 0.020, leather)
        if not asleep:
            way = Vector((-0.35, 0.0, 1)).normalized()
            a = Vector((-0.90, -0.40, 2.30)) - way * 0.42
            rod(root, a, a + way * 0.42, 0.10, brass, bevel=0.015)
            rod(root, a + way * 0.36, a + way * 0.74, 0.135, mat('#5A2F18', 0.5, bumps=(14, 0.4)), bevel=0.015)
            rod(root, a + way * 0.70, a + way * 1.06, 0.16, brass, tip=0.20, bevel=0.015)
            ball(root, a + way * 1.04, 0.165, mat('#8FE8FF', 0.05, coat=1))
        # A teal scarf, off in the wind.
        teal = mat('#1FA596', 0.8, bumps=(38, 0.35))
        g = group(root, (0.47, -0.08, 2.20), (0, 28, 0))
        tube(g, [(0.19 * math.cos(a), 0.19 * math.sin(a), 0.015 * math.sin(3 * a)) for a in [i * math.pi / 5 for i in range(10)]], 0.095, teal, closed=True)
        ribbon(root, [(0.32, 0.10, 2.20), (0.02, 0.18, 2.32), (-0.26, 0.20, 2.20), (-0.56, 0.22, 2.34)] if not asleep else [(0.34, -0.26, 2.16), (0.26, -0.34, 1.90), (0.30, -0.34, 1.62)], 0.085, teal)
    mint, rim = film_material('#B4F2E2', '#1FA596'), mat('#148577', 0.28, coat=0.9)
    dz = 0.06 if air else 0

    def swept(r, at, turn, i):
        return sail(r, at, turn, leaf(1.62 - 0.10 * i, 0.23, sharp=0.75, cup=0.06, bend=-0.10, puff=0.02, ribs=4), mint, rim, veins=4, thick=0.040)
    return winged(root.parent, [Vector((-0.42, -0.14, 1.56 + dz)), Vector((-0.34, 0.20, 1.70 + dz))], [(-6, -96, 14), (-4, -66, 8)], swept, rim, None, size=0.80, fold=14, front=True)


# MARK: Fanner

def fanner(root, asleep=False, air=False, bare=False):
    """Feet planted, wings like two great paddles: she moves the air, not herself."""
    coat, dark, ice, deep = '#FFCB3A', '#24485C', '#35B8DE', '#1B7FAE'
    fur_, stripe, ruff = putty(coat, deep='#D9871C', light='#FFE27C'), putty(dark, light='#3F7088'), putty('#EAF6FA', deep='#8FC4D8', light='#FFFFFF')
    skin, black = putty('#FFC94C', deep='#E0962F', light='#FFD978', rough=0.52), mat('#24485C', 0.42, coat=0.25)
    glove, white, blue = mat(ice, 0.34, coat=0.6), mat('#F7FBFF', 0.36, coat=0.5), putty('#2B9FCB', deep='#17688F', light='#63C9EA')
    up = 0.10 if air else 0
    root = group(root, (0.10, 0, up))
    # A wedge leaning into its own wind: the tail low behind, the head low in front.
    if asleep:
        spots = [((-0.44, 0.14, 1.06), 0.36), ((-0.72, 0.18, 0.90), 0.34), ((-0.98, 0.20, 0.72), 0.27), ((-1.16, 0.20, 0.56), 0.17)]
    else:
        spots = [((-0.46, 0.14, 1.14), 0.38), ((-0.78, 0.18, 1.05), 0.37), ((-1.08, 0.20, 1.02), 0.30), ((-1.32, 0.20, 1.06), 0.19)]
    tail = [Vector(p) for p, _ in spots]
    way = (tail[-1] - tail[0]).normalized()
    for i, (p, r) in enumerate(spots):
        pelt(root, [(p, r)], fur_ if i % 2 == 0 else stripe, long=0.36, thick=0.080, gap=0.145, flow=way, lift=0.10, seed=3 + i,
             where=lambda q, n: n.dot(way) > -0.35)
    rod(root, tail[-1] + way * 0.10, tail[-1] + way * 0.42, 0.075, black, tip=0.006)
    pelt(root, [((-0.10, 0.02, 1.30), (0.50, 0.38, 0.37), (0, 10, 0)), ((0.18, 0.0, 1.36), (0.38, 0.36, 0.37))], ruff, long=0.40, thick=0.095, gap=0.165,
         flow=(-0.8, 0, -0.6), lift=0.14, seed=9)
    if asleep:
        legs = [((-0.28, -0.18, 1.02), (-0.42, -0.30, 0.58), (-0.40, -0.18, 0.20)), ((0.06, -0.12, 1.02), (0.30, -0.30, 0.58), (0.24, -0.20, 0.20))]
    else:
        legs = [((-0.34, -0.14, 1.06), (-0.60, -0.22, 0.66), (-0.98, -0.14, 0.20)), ((0.06, -0.16, 1.02), (0.62, -0.36, 0.80), (0.48, -0.32, 0.20))]
    for pts in legs:
        limb(root, pts, black, 0.125, taper=[1.35, 1.1, 0.9])
        shoe(root, (pts[2][0] + 0.10, pts[2][1] - 0.04, 0.12), 1.55, glove)

    h = group(root, (0.74, -0.26, 1.78) if not asleep else (0.52, -0.26, 1.92), (4, 14 if not asleep else 12, 30))
    clay(h, [((0, 0.02, 0.05), (0.50, 0.46, 0.45)), ((0, -0.20, -0.18), (0.40, 0.34, 0.26)), ((0, -0.45, -0.04), (0.11, 0.10, 0.09)), ((-0.32, -0.29, -0.20), 0.19), ((0.32, -0.29, -0.20), 0.19)], skin)
    # The fur grows out over the edge of the face, so the face sits in it, not on it.
    pelt(h, [((0, 0.13, 0.05), (0.52, 0.41, 0.48))], fur_, long=0.34, thick=0.090, gap=0.15, flow=lambda p: (-p.x * 0.4, -1, 0.2) if p.y < 0.0 else (p.x * 0.4, 1, -0.5), lift=0.10, seed=7,
         where=lambda p, n: n.y > -0.42)
    lumps = []
    for x, z, back, r in ((0, 0.92, 0.10, 0.13), (-0.13, 0.84, 0.30, 0.12), (0.13, 0.82, 0.30, 0.12), (0.02, 0.78, 0.52, 0.12), (-0.10, 0.66, 0.70, 0.11), (0.14, 0.64, 0.68, 0.11)):
        a = Vector((x * 0.7, -0.26 + back * 0.55, 0.44))
        b = Vector((x * 1.3 - 0.05, back + 0.10, z))
        lumps.append([(a, r), (a.lerp(b, 0.5) + Vector((0, -0.05, 0.05)), r * 0.95), (a.lerp(b, 0.8) + Vector((0, 0, 0.04)), r * 0.6), (b, r * 0.15)])
    clay(h, lumps, fur_, voxel=0.02, soft=2)
    for s in (-1, 1):
        eye(h, (s * 0.205, -0.35, 0.11), 0.175, '#1E86A8', skin, black, look=(10, 6), lid=-82 if asleep else 8, slant=-s * 0.22, lower=26, iris=0.66, pupil=0.36, tall=1.0)
        brow_line(h, [((s * 0.04, -0.50, 0.245), 0.050), ((s * 0.21, -0.50, 0.32), 0.074), ((s * 0.43, -0.34, 0.40), 0.034)], stripe)
    if asleep:
        tube(h, [(-0.10, -0.54, -0.20), (0, -0.555, -0.225), (0.10, -0.54, -0.20)], 0.026, black)
    else:
        ball(h, (0.02, -0.535, -0.20), (0.105, 0.06, 0.105), putty('#E58A2E'))
        ball(h, (0.02, -0.585, -0.20), (0.062, 0.022, 0.062), mat('#4A1512', 0.5))
    for pts in ([(-0.14, 0.02, 0.44), (-0.40, 0.20, 0.68), (-0.86, 0.30, 0.66)], [(0.10, 0.06, 0.46), (-0.10, 0.24, 0.94), (-0.56, 0.34, 0.98)]):
        feeler(h, pts, black, 0.045, 0.095)
    if asleep:
        a = [[(-0.08, -0.30, 1.38), (-0.36, -0.46, 1.08), (-0.14, -0.58, 0.84)], [(0.40, -0.16, 1.40), (0.68, -0.36, 1.10), (0.56, -0.52, 0.84)]]
    else:
        a = [[(0.02, -0.16, 1.36), (-0.34, -0.50, 1.10), (0.06, -0.72, 0.94)], [(0.42, -0.14, 1.34), (0.94, -0.36, 1.20), (1.12, -0.54, 0.84)]]
    for pts in a:
        limb(root, pts, black, 0.110)
        fist(root, Vector(pts[2]) + (Vector(pts[2]) - Vector(pts[1])).normalized() * 0.10, (1, 0.25, 0.1), (0.3, -1, -0.5), 0.235, glove)
    if not bare:
        for s in (-1, 1):
            rod(h, (s * 0.44, 0.06, 0.0), (s * 0.56, 0.06, 0.0), 0.27, black, bevel=0.04)
            rod(h, (s * 0.54, 0.06, 0.0), (s * 0.76, 0.06, 0.0), 0.25, glove, bevel=0.07)
        tube(h, [(-0.62, 0.06, 0.0), (-0.54, 0.07, 0.42), (0, 0.08, 0.66), (0.54, 0.07, 0.42), (0.62, 0.06, 0.0)], 0.075, white)
        g = group(root, (0.38, -0.06, 1.56), (0, 42, 0))
        tube(g, [(0.28 * math.cos(b), 0.28 * math.sin(b), 0.02 * math.sin(3 * b)) for b in [i * math.pi / 5 for i in range(10)]], 0.12, blue, closed=True)

    # The wings: hand fans grown out of her back, each on a joint as thick as a fist.
    joints = [Vector((-0.24, -0.16, 1.60 + up)), Vector((-0.02, 0.26, 1.64 + up))]
    turns = [(-10, -68, 22), (-6, -6, 12)]
    longs = [1.70, 1.92]
    top = root.parent
    for i, p in enumerate(joints):
        aim = Matrix.Rotation(math.radians(turns[i][1]), 3, 'Y') @ Vector((0, 0, 1))
        # Fur pushed apart where it comes out.
        ring_ = []
        side, other = aim.orthogonal().normalized(), None
        other = aim.cross(side)
        for k in range(8):
            a = k * math.pi / 4
            out = side * math.cos(a) + other * math.sin(a)
            q = p - aim * 0.10 + out * 0.19
            ring_.append([(q - aim * 0.10, 0.085), (q + aim * 0.03 + out * 0.05, 0.075), (q + aim * 0.10 + out * 0.13, 0.022)])
        clay(top, ring_, ruff, voxel=0.018, soft=2)

    def wings(r, i, fold=0):
        long, pleats, reach = longs[i], 5, math.radians(38)

        def spot(u, t):
            # The outermost rib runs out into a round corner.
            fold = 1 if abs(u) > 1 - 1 / pleats else abs(math.sin(math.pi * (u + 1) / 2 * pleats))
            far = long * (1 - 0.30 * abs(u) ** 3.2) * (1 - 0.055 * (1 - fold) * t ** 3)
            a = u * reach * (0.62 + 0.38 * t ** 0.7)
            x, z = math.sin(a) * far * t, math.cos(a) * far * t
            # Cupped like a palm, and puffed up between the ribs.
            y = -0.30 * long * (u * t) ** 2 - 0.16 * long * t ** 3 + 0.075 * fold * math.sin(math.pi * min(1, t * 0.95))
            return Vector((x, y, z))
        tilt, angle, yaw = turns[i]
        g = sail(r, joints[i], (tilt, angle - fold, yaw), spot, film_material('#A9E9FA', '#3FB4DA'), mat('#1F93C2', 0.28, coat=0.9), veins=pleats, thick=0.046)
        joint = clay(g, [[((0, 0, -0.08), 0.17), ((0, 0, 0.06), 0.15), ((0, 0, 0.17), 0.11)]], mat(deep, 0.35, coat=0.6), voxel=0.018)
        joint['stays'] = True  # On her back in every picture, so there is no hole under a beating wing.
        return g
    return dict(wings=[(*p, 0, 0, 0) for p in joints], sail=wings, fold=25)


# MARK: Queen

def queen(root, asleep=False, air=False, bare=False):
    """Twice as long as anyone, most of it train. She looks down on you because you are down there."""
    coat, dark = '#E8871A', '#4A1E12'
    fur_, stripe = putty(coat), putty(dark, light='#80402A')
    skin, black = putty('#F8BA58', rough=0.52), mat(dark, 0.35, coat=0.35)
    gold, violet = mat('#F2B63A', 0.18, metal=1), mat('#6B2FA0', 0.6, bumps=(50, 0.2))
    gem = mat('#B06BFF', 0.05, coat=1, glow=0.25)
    up = 0.10 if air else 0
    root = group(root, (0.42, 0, up), scale=0.96)
    # The abdomen sweeps from her waist along the floor like the train of a gown.
    path = [((0.02, 0.10, 1.36), 0.29), ((-0.06, 0.16, 1.10), 0.37), ((-0.20, 0.20, 0.82), 0.42), ((-0.42, 0.22, 0.58), 0.42), ((-0.72, 0.22, 0.44), 0.39), ((-1.04, 0.20, 0.38), 0.34), ((-1.34, 0.18, 0.38), 0.28), ((-1.60, 0.16, 0.44), 0.215), ((-1.80, 0.14, 0.54), 0.15)]
    stripes(root, path, fur_, stripe)
    rod(root, (-1.86, 0.14, 0.58), (-2.06, 0.12, 0.74), 0.06, gold, tip=0.004)
    # A straight back and a long neck.
    pelt(root, [[((0.02, 0.06, 1.40), 0.22), ((0.05, 0.02, 1.72), 0.29), ((0.02, 0.02, 1.98), 0.25), ((0.04, 0.0, 2.24), 0.125), ((0.08, -0.02, 2.44), 0.12)]], putty('#FFE2A6', light='#FFF4D0'), long=0.24, thick=0.070, gap=0.12, lift=0.08, seed=15)
    for pts, foot in ((((0.0, -0.20, 1.02), (0.06, -0.36, 0.56), (0.08, -0.30, 0.12)), 0), (((0.20, -0.10, 1.04), (0.38, -0.30, 0.60), (0.40, -0.26, 0.12)), 1)):
        limb(root, pts, black, 0.08)
        shoe(root, (pts[2][0] + 0.10, pts[2][1] - 0.03, 0.09), 1.235, violet, turn=(0, 0 if not air else 40, 0))

    # Chin up, so the eyes have to look down.
    h = group(root, (0.14, -0.10, 2.78), (-15, -12, 30) if not asleep else (6, 8, 30))
    clay(h, [((0, 0.02, 0.08), (0.37, 0.36, 0.38)), ((0, -0.12, -0.16), (0.27, 0.27, 0.24)), ((0, -0.24, -0.32), (0.12, 0.11, 0.09)), ((0, -0.36, -0.06), (0.05, 0.10, 0.06))], skin)
    mane(h, [((0, 0.14, 0.10), (0.39, 0.33, 0.40))], fur_, size=0.75, seed=7)
    for s in (-1, 1):
        eye(h, (s * 0.165, -0.255, 0.08), 0.142, '#7A3FC0', mat('#B884E0', 0.4, coat=0.3), black, look=(4, 26), lid=-82 if asleep else 2, slant=-s * 0.22, iris=0.66, pupil=0.34, tall=1.05)
        for k in range(3):
            p = Vector((s * (0.255 + 0.025 * k), -0.35 + 0.03 * k, 0.11 - 0.02 * k))
            tube(h, [p, p + Vector((s * 0.10, -0.05, 0.06 - 0.03 * k))], 0.016, black, taper=[1, 0.3])
        # One brow does the talking.
        lift = 0.07 if s > 0 and not asleep else 0
        brow_line(h, [((s * 0.06, -0.34, 0.27 + lift * 0.5), 0.018), ((s * 0.17, -0.33, 0.33 + lift), 0.026), ((s * 0.30, -0.24, 0.27 + lift * 0.6), 0.015)], black, voxel=0.008)
        o = ball(h, (s * 0.225, -0.285, -0.12), (0.07, 0.02, 0.045), mat('#EE6A62', 0.6, alpha=0.5))
        o.rotation_euler = (0, 0, s * math.radians(34))
    ball(h, (0.15, -0.345, -0.13), 0.018, black)
    clay(h, [((-0.045, -0.365, -0.195), (0.05, 0.035, 0.026), (0, 12, 0)), ((0.045, -0.365, -0.195), (0.05, 0.035, 0.026), (0, -12, 0)), ((0, -0.36, -0.228), (0.055, 0.035, 0.026))], mat('#C02848', 0.25, coat=0.8), voxel=0.008, soft=1)
    # Feelers in one long, tall curve each.
    feeler(h, [(-0.14, 0.06, 0.42), (-0.32, 0.08, 0.72), (-0.62, 0.08, 0.80)], black, 0.033, 0.069)
    feeler(h, [(0.14, 0.06, 0.42), (0.30, 0.08, 0.74), (0.60, 0.08, 0.82)], black, 0.033, 0.069)

    # One hand on her hip, the other holds the scepter out as if somebody ought to take it.
    limb(root, [(-0.20, -0.06, 1.98), (-0.62, -0.18, 1.66), (-0.22, -0.32, 1.40)], black, 0.086)
    hand(root, (-0.22, -0.33, 1.40), (1, -0.1, -0.25), (0, -1, 0.2), 0.16, black, curl=0.4)
    limb(root, [(0.26, -0.02, 1.98), (0.66, -0.20, 1.66), (1.02, -0.40, 1.92)], black, 0.086)
    fist(root, (1.06, -0.42, 1.96), (0.1, 0, 1), (0.6, -1, 0), 0.186, black)
    if not bare:
        white = putty('#FBF6EE', deep='#C9BBA8')
        # A collar that stands up behind her head, and the mantle over the train.
        fan = [(-0.10, 0.0), (-0.42, 0.30), (-0.62, 0.74), (-0.40, 0.70), (-0.22, 0.92), (0.0, 0.76), (0.22, 0.92), (0.40, 0.70), (0.62, 0.74), (0.42, 0.30), (0.10, 0.0)]
        slab(root, fan, 0.05, violet, at=(0.06, 0.26, 2.02), turn=(-10, 0, 14), bevel=0.02)
        tube(group(root, (0.06, 0.24, 2.02), (-10, 0, 14)), [(x, 0, z) for x, z in fan], 0.024, gold)
        for i in range(9):
            a = math.radians(200 + 20 * i)
            q = Vector((0.27 * math.cos(a), 0.25 * math.sin(a), 0))
            pelt(root, [((0.05 + q.x, 0.02 + q.y, 2.05), 0.115)], white, long=0.16, thick=0.060, gap=0.09, flow=(q.x, q.y, -0.2), lift=0.2, seed=40 + i)
        slab(root, hexagon(0.10, 90), 0.06, gem, at=(0.09, -0.31, 1.90), turn=(-8, 0, 10), bevel=0.03)
        # The crown, as tall as her face.
        c = group(h, (0, 0.04, 0.36), (-6, 0, 0), scale=0.74)
        ring(c, (0, 0, 0), 0.40, 0.055, gold)
        for i in range(8):
            a = math.radians(i * 45 - 90)
            q = group(c, (0.41 * math.cos(a), 0.41 * math.sin(a), 0), (0, 0, math.degrees(a) + 90))
            tall = 0.62 if i % 2 == 0 else 0.44
            slab(group(q, (0, 0, 0), (12, 0, 0)), [(-0.155, 0), (0.155, 0), (0.10, tall * 0.55), (0, tall), (-0.10, tall * 0.55)], 0.05, gold, bevel=0.015)
            ball(group(q, (0, 0, 0), (12, 0, 0)), (0, 0, tall + 0.03), 0.055, gold)
            slab(group(q, (0, -0.03, 0), (12, 0, 0)), hexagon(0.06, 90), 0.05, gem, at=(0, 0, 0.19), bevel=0.012)
        lathe(c, [(0.36, 0.0), (0.38, 0.24), (0.22, 0.38), (0, 0.42)], violet)
        # The scepter.
        g = group(root, (1.06, -0.44, 1.96), (0, 6, 0))
        rod(g, (0, 0, -1.20), (0, 0, 0.62), 0.048, gold)
        for z in (-1.20, 0.22, 0.58):
            ball(g, (0, 0, z), 0.085, gold)
        lathe(g, [(0, 0.62), (0.18, 0.69), (0.22, 0.82), (0.16, 0.98), (0.05, 1.12), (0, 1.18)], mat('#FFB01F', 0.05, coat=1, soft=0.4, glow=0.2), detail=1)
        for i in range(4):
            a = i * math.pi / 2 + 0.4
            tube(g, [(0.05 * math.cos(a), 0.05 * math.sin(a), 0.58), (0.25 * math.cos(a), 0.25 * math.sin(a), 0.76), (0.21 * math.cos(a), 0.21 * math.sin(a), 0.96)], 0.028, gold)
    # Long, narrow wings, folded down over the train like lace.
    veil = film_material('#D9B8F6', '#7B3FC0')

    def cape(r, at, turn, i):
        return sail(r, at, turn, leaf(2.08 - 0.14 * i, 0.54, sharp=0.25, cup=0.10, bend=-0.16, ribs=6, wave=0.05), veil, gold, veins=6, thick=0.042)
    return winged(root.parent, [Vector((0.24, 0.02, 1.84 + up)), Vector((0.32, 0.30, 1.96 + up))], [(-6, -112, 12), (-4, -84, 8)], cape, gold, None, size=0.80, fold=14)


# MARK: Hunee

def hunee(root, asleep=False, air=False, bare=False, alarmed=False):
    """The old forager who has taught them all: small, stooped, half eyebrow, never without a story."""
    coat, dark = '#DDB05A', '#5A3E2C'
    fur_, stripe = putty(coat), putty(dark, light='#86654E')
    skin, black = putty('#FBC862', rough=0.52), mat(dark, 0.38, coat=0.3)
    leather, frame = mat('#8A4F28', 0.55, bumps=(16, 0.5)), mat('#7B4AA8', 0.22, coat=1)
    brass, wood_ = mat('#D9A038', 0.25, metal=1), mat('#B0763C', 0.5, bumps=(12, 0.4), coat=0.2)
    grey = putty('#F4EFE8', deep='#B5AAA0', light='#FFFFFF')
    up = 0.34 if alarmed else 0
    root = group(root, (-0.10, 0, up))
    # A bean: round behind, bent forward over the stick. Startled, it snaps straight.
    if alarmed:
        spots = [((-0.22, 0.24, 0.94), 0.55), ((-0.46, 0.32, 0.72), 0.47), ((-0.66, 0.36, 0.54), 0.33)]
        shape = [((-0.02, 0.02, 1.22), (0.56, 0.48, 0.60), (0, 4, 0))]
    else:
        spots = [((-0.46, 0.24, 0.90), 0.58), ((-0.74, 0.30, 0.74), 0.50), ((-0.96, 0.34, 0.60), 0.36)]
        shape = [((-0.24, 0.02, 1.24), (0.62, 0.50, 0.56), (0, 28, 0)), ((0.04, -0.02, 1.50), 0.42)]
    stripes(root, spots, fur_, stripe)
    pelt(root, shape, putty('#FFF4DC', deep='#D2B896', light='#FFFFFF'), long=0.46, thick=0.105, gap=0.175, lift=0.14, seed=5)
    if alarmed:
        legs = [((-0.24, -0.16, 0.66), (-0.52, -0.26, 0.34), (-0.62, -0.10, -0.02)), ((0.16, -0.14, 0.66), (0.46, -0.30, 0.42), (0.52, -0.20, 0.02))]
    else:
        legs = [((-0.40, -0.12, 0.76), (-0.44, -0.24, 0.42), (-0.46, -0.10, 0.12)), ((-0.06, -0.14, 0.78), (0.14, -0.30, 0.44), (0.02, -0.18, 0.12))]
    for k, pts in enumerate(legs):
        limb(root, pts, black, 0.11)
        shoe(root, (pts[2][0] + 0.08, pts[2][1] - 0.05, pts[2][2] - 0.02), 1.43, leather, turn=(0, (34 if k == 0 else -18) if alarmed else 0, 0))

    h = group(root, (0.10, -0.24, 2.18) if alarmed else (0.36, -0.30, 2.04), (-4, -6, 14) if alarmed else (8, 11, 18))
    clay(h, [((0, 0, 0.04), (0.64, 0.54, 0.52)), ((-0.34, -0.26, -0.20), 0.26), ((0.34, -0.26, -0.20), 0.26), ((0, -0.24, -0.28), (0.34, 0.28, 0.20)), ((0, -0.53, -0.08), (0.12, 0.10, 0.10))], skin)
    mane(h, [((0, 0.12, 0.02), (0.67, 0.50, 0.54))], fur_, size=1.1, seed=7)
    # Eyes made bigger by the glasses, brows that need their own chair.
    for s in (-1, 1):
        if alarmed:
            eye(h, (s * 0.245, -0.42, 0.10), 0.235, '#7A4A22', skin, black, look=(4, 0), lid=89, iris=0.36, pupil=0.17, tall=1.15)
        else:
            eye(h, (s * 0.245, -0.42, 0.09), 0.215, '#7A4A22', skin, black, look=(10, 4), lid=52, slant=0, lower=50, iris=0.60, pupil=0.34, tall=1.1)
        c = Vector((s * 0.265, -0.66, 0.09))
        ring(h, c, 0.265, 0.034, frame, turn=(86, 0, s * 14))
        tube(h, [c + Vector((s * 0.25, 0.05, 0.03)), (s * 0.66, -0.20, 0.14), (s * 0.70, 0.10, 0.08)], 0.028, frame)
        rise = 0.27 if alarmed else 0.08
        tilt = -0.08 if alarmed else -0.06
        pelt(h, [[((s * 0.09, -0.58, 0.40 + rise - tilt), 0.075), ((s * 0.28, -0.60, 0.47 + rise), 0.105), ((s * 0.50, -0.50, 0.42 + rise + tilt), 0.085), ((s * 0.64, -0.40, 0.33 + rise + tilt), 0.05)]], grey, long=0.26, thick=0.065, gap=0.095, lift=0.16, flow=(s * 0.8, -0.2, -0.7), seed=80 + s)
        o = ball(h, (s * 0.44, -0.495, -0.19), (0.12, 0.03, 0.085), mat('#F0703E', 0.6, alpha=0.55))
        o.rotation_euler = (0, 0, s * math.radians(32))
    tube(h, [(-0.03, -0.70, 0.12), (0, -0.72, 0.14), (0.03, -0.70, 0.12)], 0.032, frame)
    if alarmed:
        mouth(h, (0.0, -0.515, -0.33), (0.115, 0.15))
    else:
        mouth(h, (0.03, -0.515, -0.285), (0.17, 0.085), turn=(0, -8, 0), teeth=True)
    if alarmed:
        feeler(h, [(-0.20, 0, 0.50), (-0.34, 0, 0.82), (-0.30, 0, 1.12)], black, 0.05)
        feeler(h, [(0.20, 0, 0.50), (0.34, 0, 0.82), (0.44, 0, 1.10)], black, 0.05)
    else:
        feeler(h, [(-0.20, 0, 0.50), (-0.40, -0.02, 0.76), (-0.66, -0.06, 0.62)], black, 0.05)
        feeler(h, [(0.20, 0, 0.50), (0.44, -0.02, 0.74), (0.70, -0.06, 0.58)], black, 0.05)

    if alarmed:
        limb(root, [(-0.40, -0.14, 1.50), (-0.92, -0.26, 1.60), (-1.06, -0.36, 2.14)], black, 0.117)
        hand(root, (-1.07, -0.36, 2.18), (-0.15, 0, 1), (0, 1, 0), 0.256, black, curl=0.1, spread=0.6)
        limb(root, [(0.42, -0.10, 1.50), (0.98, -0.26, 1.56), (1.16, -0.40, 2.08)], black, 0.117)
        hand(root, (1.17, -0.40, 2.12), (0.2, 0, 1), (0, 1, 0), 0.256, black, curl=0.1, spread=0.6)
    else:
        # One hand on the stick, one finger up: this is the important part.
        limb(root, [(-0.40, -0.34, 1.46), (-0.52, -0.66, 1.06), (0.08, -0.86, 1.02)], black, 0.117)
        fist(root, (0.18, -0.88, 1.04), (0, 0, 1), (0.6, -1, 0), 0.243, black)
        limb(root, [(0.36, -0.06, 1.46), (1.08, -0.26, 1.22), (1.40, -0.48, 1.64)], black, 0.117)
        w = Vector((1.42, -0.50, 1.72))
        clay(root, [(w, 0.155), [(w + Vector((-0.02, -0.02, 0.08)), 0.070), (w + Vector((0.02, -0.02, 0.27)), 0.064), (w + Vector((0.03, -0.02, 0.42)), 0.058)],
                    (w + Vector((0.10, -0.10, 0.03)), 0.075), (w + Vector((0.13, -0.08, -0.07)), 0.072), [(w + Vector((-0.12, -0.08, 0.0)), 0.065), (w + Vector((0.02, -0.16, 0.05)), 0.058)]], black, voxel=0.016, soft=2)
    if not bare:
        # A honey dipper for a walking stick.
        g = group(root, (0.18, -0.90, 0) if not alarmed else (1.52, -0.30, 0.16), (0, 3, 0) if not alarmed else (0, -18, 0))
        rod(g, (0, 0, 0.30), (0, 0, 1.36), 0.048, wood_)
        ball(g, (0, 0, 1.38), 0.085, wood_)
        profile = [(0, 0.0)]
        for k, r in enumerate((0.11, 0.155, 0.17, 0.155, 0.11)):
            profile += [(r, 0.02 + k * 0.075), (r, 0.06 + k * 0.075), (r * 0.62, 0.068 + k * 0.075), (r * 0.62, 0.088 + k * 0.075)]
        lathe(g, profile + [(0.05, 0.42), (0, 0.42)], wood_, bevel=0.008)
        # The old satchel, still full.
        strap = [(-0.42, 0.10, 1.78), (-0.30, -0.46, 1.56), (0.02, -0.62, 1.16), (0.10, -0.52, 0.86)] if not alarmed else [(-0.36, 0.0, 1.72), (-0.26, -0.48, 1.50), (0.16, -0.60, 1.10), (0.44, -0.46, 0.86)]
        tube(root, strap, 0.055, leather)
        b = group(root, (-0.52, -0.62, 0.76) if not alarmed else (0.62, -0.50, 0.74), (0, 6, -14) if not alarmed else (0, -24, 14), scale=1.05)
        box(b, (0, 0, 0), (0.25, 0.12, 0.19), leather, bevel=0.06)
        slab(b, [(-0.26, 0.20), (0.26, 0.20), (0.24, 0.02), (0.0, -0.09), (-0.24, 0.02)], 0.04, mat('#A8683A', 0.55, bumps=(16, 0.5)), at=(0, -0.14, 0), bevel=0.018)
        slab(b, hexagon(0.06, 90), 0.04, brass, at=(0, -0.17, -0.03), bevel=0.012)
        for x, y, z, r in ((-0.15, 0, 0.23, 0.10), (0.02, -0.02, 0.27, 0.12), (0.17, 0.01, 0.23, 0.10)):
            ball(b, (x, y, z), r, mat('#FFC21A', 0.85, bumps=(26, 1.0)))
    # Frayed at the edges from a lifetime of flying.
    veil, rim = film_material('#EBDDF7', '#A07CC8'), mat('#8A62B8', 0.38, coat=0.5)
    cloth = mat('#E8667A', 0.8, bumps=(45, 0.2))

    def worn(r, at, turn, i):
        spot = leaf(1.02, 0.46, cup=0.16, ribs=6, notches=[(-0.36, 0.20, 0.06), (0.30, 0.14, 0.05)])
        g = sail(r, at, turn, spot, veil, rim, veins=6, thick=0.044)
        # Darned more often than she can count.
        p = spot(0.16 if i == 0 else -0.1, 0.70) + Vector((0, -0.05, 0))
        box(g, p, (0.13, 0.014, 0.12), cloth if i == 0 else mat('#F2C14E', 0.8), turn=(0, 14, 0), bevel=0.012)
        for k in range(4):
            a = math.radians(14 + 90 * k)
            e = Vector((math.cos(a), 0, -math.sin(a)))
            f = Vector((e.z, 0, -e.x))
            for m in (-0.06, 0.06):
                rod(g, p + e * 0.095 + f * m + Vector((0, -0.022, 0)), p + e * 0.165 + f * m + Vector((0, -0.010, 0)), 0.013, mat('#FFFBEF', 0.6))
        return g
    if alarmed:
        return winged(root.parent, [Vector((-0.58, -0.04, 1.62 + up)), Vector((-0.44, 0.34, 1.76 + up))], [(-8, -76, 18), (-6, -44, 12)], worn, rim, fur_, size=0.85)
    return winged(root.parent, [Vector((-0.72, -0.10, 1.62)), Vector((-0.58, 0.30, 1.76))], [(-8, -100, 18), (-6, -70, 12)], worn, rim, fur_, size=0.85)


def hunee_alarmed(root, **how):
    return hunee(root, alarmed=True, **how)
