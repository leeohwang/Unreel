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


def striped(parent, spots, light, dark, fluff=0.06, seed=3):
    """An abdomen of fat rings along `spots`, [(point, radius)], light and dark in turn."""
    for i, (p, r) in enumerate(spots):
        o = ball(parent, p, r, fur([(0, light if i % 2 == 0 else dark)]))
        fuzz(o, fluff, 2600, kids=8, droop=0.3, seed=seed + i)


def blade(parent, at, angle, long, wide, tint='#8CCBF5', vein='#5E7486', bend=0.0, torn=False, sharp=0.0):
    """One wing, `angle` degrees from straight up (to the right above 0). `bend` lets it hang."""
    film, rib = wing_material(tint), mat(vein, 0.5)
    g = group(parent, at, (-6, angle, 0))

    def curved(x, z):
        return (x + bend * (z / long) ** 2 * long, z)
    edge = []
    for i in range(48):
        t = 2 * math.pi * i / 48
        up = (1 - math.cos(t)) / 2
        x = math.sin(t) * (0.35 + 0.65 * up ** (0.9 + sharp)) * wide
        notch = {14: 0.09, 15: 0.16, 16: 0.05, 31: 0.07, 32: 0.13}.get(i, 0) if torn else 0
        edge.append(curved(x * (1 - notch * 2.2), up * long * (1 - notch)))
    slab(g, edge, 0.012, film, bevel=0)
    tube(g, [(x, 0, z) for x, z in edge[::3]], 0.019, rib, closed=True)
    for e in (0.5, 0.0, -0.5):
        pts = [curved(0, 0.05), curved(e * wide * 0.5, long * 0.45), curved(e * wide * 1.05, long * (0.86 - abs(e) * 0.25))]
        tube(g, [(x, -0.01, z) for x, z in pts], 0.013, rib, taper=[1.4, 1, 0.5])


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
    """A body of clay with fat locks of fur pressed into it, all one piece. The locks lie along `flow`
    (a direction, or a function of the place); `where(p, n)` says if one grows there."""
    base = clay(parent, lumps, material)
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


def sail(parent, at, turn, spot, film, rim, veins=4, thick=0.05, sides=True):
    """One wing as a solid thing. `spot(u, t)` is where it is: u from -1 to 1 across, t from the root (0)
    to the edge (1). Between the veins the film bulges like a sail in the wind."""
    g = group(parent, at, turn)
    across, along = veins * 14, 26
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
        tube(g, [spot(u, 0.04 + 0.95 * j / 6) for j in range(7)], thick * 0.80, rim, taper=[1.5, 1.2, 1.0, 0.9, 0.8, 0.7, 0.6])
    return g


# MARK: Builder

def builder(root, asleep=False, air=False, bare=False):
    """All forearm. The mallet is on its way down, the tongue is out, and the hat is two sizes too small."""
    skin, coat, dark = mat('#F0A62E', 0.45, soft=0.2, coat=0.12), '#F2A01C', '#2A1A12'
    black, boot = mat(dark, 0.38, coat=0.3), mat('#8A4F26', 0.55, bumps=(18, 0.4), coat=0.2)
    glove = mat('#D9863A', 0.55, bumps=(22, 0.25), coat=0.1)
    leather = mat('#6E3C1E', 0.6, bumps=(20, 0.5))
    root = group(root, (0.02, 0, 0), scale=0.90)
    # Her whole weight goes into the swing. Off duty she stands straight.
    lean = group(root, (0, 0, 0.0 if not air else 0.12), (0, 0 if asleep else 6, 0))

    # A small round tail end, for balance.
    striped(lean, [((-0.36, 0.30, 0.98), 0.40), ((-0.55, 0.36, 0.80), 0.385), ((-0.72, 0.42, 0.63), 0.33), ((-0.86, 0.46, 0.50), 0.25)], coat, dark)
    lathe(lean, [(0.075, 0), (0.05, 0.10), (0, 0.26)], black, at=(-0.97, 0.48, 0.40), turn=(0, -132, 0))
    # A wedge: shoulders like a wardrobe, no hips at all.
    trunk = clay(lean, [((0.04, 0, 1.62), (0.80, 0.54, 0.50), (0, 10, 0)), ((-0.42, -0.02, 1.80), 0.42), ((0.52, 0.04, 1.66), 0.40), ((-0.08, 0.02, 1.02), (0.42, 0.38, 0.40))],
                 fur([(0, dark), (0.13, coat), (0.24, dark), (0.36, '#F6B848')], low=0.62, high=2.25, wobble=0.02))
    fuzz(trunk, 0.10, 9000, kids=8, droop=0.4, seed=5)
    ring(lean, (-0.10, 0.02, 0.86), 0.43, 0.075, leather, turn=(0, 6, 0), squash=0.92)
    slab(lean, hexagon(0.13, 90), 0.06, mat('#E0A840', 0.25, metal=1), at=(0.06, -0.42, 0.87), turn=(0, 0, 10), bevel=0.02)

    # Legs hardly worth the name.
    feet = ((-0.52, 0.02, 0.10), (0.26, -0.10, 0.10)) if not air else ((-0.42, 0.02, 0.20), (0.12, -0.10, 0.12))
    for (x, y, z), hip in zip(feet, (-0.26, 0.10)):
        tube(lean if air else root, [(hip, 0, 0.78), ((hip + x) / 2 + 0.03, y - 0.08, 0.46), (x, y + 0.03, z + 0.05)], 0.095, black, taper=[1.2, 1, 0.9])
        ball(lean if air else root, (x + 0.06, y - 0.06, z), (0.21, 0.17, 0.115), boot, turn=(0, 0 if not air else 28, 0))

    # The arms. Everything else is there to carry them.
    def arm(shoulder, elbow, wrist, seed):
        s, e, w = Vector(shoulder), Vector(elbow), Vector(wrist)
        clay(lean, [[(s, 0.27), (e, 0.19)]], fur([(0, coat)]))
        way = (w - e).normalized()
        fore = clay(lean, [[(e, 0.23), (e.lerp(w, 0.38), 0.405), (e.lerp(w, 0.62), 0.375), (w, 0.21)]], fur([(0, coat)]))
        fuzz(fore, 0.085, 5200, kids=8, droop=0.2, seed=seed)
        g = group(lean, w + way * 0.03)
        g.rotation_mode = 'QUATERNION'
        g.rotation_quaternion = way.to_track_quat('Z', 'Y')
        ring(g, (0, 0, 0), 0.245, 0.10, leather)

    if asleep:
        # The mallet stands on its head and holds her up.
        grip, haft = Vector((-0.98, -0.46, 0.98)), Vector((0.05, 0, -1))
        arm((-0.62, -0.12, 1.88), (-1.24, -0.16, 1.62), (-1.06, -0.40, 1.16), 11)
        arm((0.66, 0.0, 1.72), (1.22, -0.10, 1.36), (1.06, -0.30, 0.72), 12)
        fist(lean, (1.03, -0.34, 0.58), (0.2, -1, 0.1), (0.2, -0.2, -1), 0.305, glove)
    else:
        grip, haft = Vector((-1.00, -0.36, 3.10)), Vector((-0.80, -0.06, 0.34)).normalized()
        arm((-0.62, -0.12, 1.92), (-1.40, -0.16, 1.94), (-1.12, -0.32, 2.82), 11)
        if air:
            arm((0.66, 0.0, 1.72), (1.10, -0.10, 1.20), (0.62, -0.62, 1.02), 12)
            fist(lean, (0.44, -0.72, 1.00), (0.25, 0, 1), (0.5, -1, 0), 0.315, glove)
        else:
            arm((0.66, 0.0, 1.76), (1.42, -0.06, 1.72), (1.08, -0.46, 1.12), 12)
            fist(lean, (1.00, -0.54, 0.90), (0.12, 0, 1), (0.4, -1, 0), 0.305, glove)
    fist(lean, grip, haft, (0.45, -1, 0.1), 0.315, glove)

    # The head: jaw first, pushed out in front of the shoulders.
    h = group(lean, (0.50, -0.46, 2.22), (0, 9, 24))
    clay(h, [((0, 0, 0.10), (0.44, 0.40, 0.38)), ((0, -0.13, -0.20), (0.45, 0.36, 0.25)), ((0, -0.36, -0.29), (0.26, 0.15, 0.14)), ((0, -0.42, -0.02), (0.13, 0.11, 0.10))], skin)
    beard = clay(h, [((0, 0.06, 0.05), (0.455, 0.36, 0.38)), ((-0.36, -0.02, -0.16), (0.13, 0.22, 0.24)), ((0.36, -0.02, -0.16), (0.13, 0.22, 0.24))], fur([(0, coat)]))
    fuzz(beard, 0.10, 3600, where=lambda v: 1 if v.y > -0.20 else 0, kids=8, seed=7)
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
        rod(lean, grip - haft * 0.55, grip + haft * 0.84, 0.065, wood_)
        m = grip + haft * 0.80
        across = Vector((1, 0, 0.05) if asleep else (0.34, 0.0, 0.80)).normalized()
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
    return dict(wings=[(-0.10, 0.52, 1.84, -25, 1.04, 0.31), (0.02, 0.60, 1.90, 1, 0.84, 0.27)])


# MARK: Guard

def guard(root, asleep=False, air=False, bare=False):
    """A gatepost with a temper: as wide as she is tall, dug in behind the shield, stinger over her shoulder."""
    cream, dark = '#F4ECD8', '#1B181E'
    skin, black = mat('#E9DBBB', 0.5, soft=0.2, coat=0.1), mat(dark, 0.36, coat=0.35)
    steel, brass, iron = mat('#8C95A3', 0.28, metal=1, bumps=(7, 0.25)), mat('#D9A038', 0.25, metal=1), mat('#2B2C33', 0.35, metal=0.8)

    # The abdomen, raised like a scorpion's: what a guard bee does when she means it.
    spots = [((-0.66, 0.42, 0.98), 0.50), ((-1.08, 0.50, 1.10), 0.485), ((-1.40, 0.54, 1.42), 0.46), ((-1.54, 0.54, 1.84), 0.415), ((-1.50, 0.50, 2.24), 0.355),
             ((-1.32, 0.44, 2.58), 0.29), ((-1.08, 0.38, 2.80), 0.215)]
    for i, (p, size) in enumerate(spots):
        o = ball(root, p, size, black if i % 2 else fur([(0, cream)]))
        if i % 2 == 0:
            fuzz(o, 0.045, 2600, kids=8, droop=0.3, seed=3 + i)
    lathe(root, [(0.17, -0.02), (0.20, 0.06), (0.13, 0.16), (0, 0.17)], brass, at=(-0.95, 0.35, 2.86), turn=(0, 70, 0))
    tube(root, [(-0.86, 0.33, 2.90), (-0.56, 0.28, 2.98), (-0.16, 0.22, 2.84)], 0.125, black, taper=[1.15, 0.8, 0.05])

    # A block for a body, broadest at the top.
    trunk = block(root, (0.0, 0.02, 1.36), (0.80, 0.52, 0.70), fur([(0, dark), (0.20, cream)], low=-0.70, high=0.70), corner=3.6, top=1.24, turn=(0, 7, 8))
    fuzz(trunk, 0.13, 9500, kids=8, droop=0.5, seed=5)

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
        fist(root, Vector(wrist) + Vector((-s * 0.18, -0.10, 0.0)), (0.1, 0, 1), (-s * 0.6, -1, 0), 0.265, iron)
        cut_ball(root, Vector(shoulder) + Vector((s * 0.05, -0.02, 0.06)), (0.43, 0.42, 0.38), steel, (s * 0.45, -0.1, 1), offset=-0.05, thick=0.055)
        g = group(root, Vector(shoulder) + Vector((s * 0.26, -0.10, 0.38)))
        lathe(g, [(0.10, 0), (0.075, 0.06), (0, 0.24)], brass, turn=(0, s * 24, 0))

    # The head is another block, pushed straight into the shoulders.
    h = group(root, (0.20, -0.42, 2.16), (6, 5, 20))
    block(h, (0, 0, 0), (0.58, 0.46, 0.42), skin, corner=3.4, top=0.86)
    clay(h, [((0, -0.20, -0.32), (0.50, 0.32, 0.17)), ((-0.40, -0.10, -0.24), (0.17, 0.26, 0.20)), ((0.40, -0.10, -0.24), (0.17, 0.26, 0.20))], skin)
    ruff = clay(h, [((0, 0.16, -0.34), (0.66, 0.40, 0.16)), ((-0.52, 0.06, -0.16), (0.14, 0.26, 0.26)), ((0.52, 0.06, -0.16), (0.14, 0.26, 0.26))], fur([(0, cream)]))
    fuzz(ruff, 0.15, 4200, kids=8, droop=0.2, seed=9)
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
    return dict(wings=[(0.30, 0.62, 1.90, 34, 1.22, 0.34), (0.40, 0.68, 1.80, 66, 1.15, 0.32)], sharp=0.5)


# MARK: Drone

def drone(root, asleep=False, air=False, bare=False):
    """A pear that sat down. Enormous eyes, hardly open; nothing he owns is being held up by him."""
    coat, dark = '#CE8E3C', '#3A2430'
    skin, black = mat('#E3A857', 0.45, soft=0.25, coat=0.12), mat(dark, 0.4, coat=0.25)
    violet = mat('#7C55D6', 0.28, coat=1)
    root = group(root, (0.02, 0, 0.34 if air else 0), scale=0.95)
    body = group(root, (-0.24, 0.05, 0.0), (0, -7, 0))
    # The pear.
    profile = [(0, 0.0), (0.50, 0.02), (0.84, 0.18), (0.99, 0.46), (1.00, 0.76), (0.88, 1.06), (0.68, 1.34), (0.53, 1.58), (0.46, 1.80), (0.36, 1.98), (0, 2.06)]
    pear = lathe(body, profile, fur([(0, coat), (0.14, dark), (0.27, coat), (0.41, dark), (0.53, '#EBC68C')], low=0, high=2.06, wobble=0.02), squash=0.86)
    d = pear.modifiers.new('d', 'SUBSURF')
    d.levels = d.render_levels = 1
    fuzz(pear, 0.10, 12000, kids=8, droop=0.6, seed=5)

    limp = air
    # Legs that lie where they fell, or hang where they hang.
    if limp:
        legs = [[(-0.62, -0.42, 0.34), (-0.74, -0.62, 0.02), (-0.66, -0.60, -0.24)], [(0.24, -0.50, 0.30), (0.34, -0.66, 0.00), (0.46, -0.62, -0.22)]]
    else:
        legs = [[(-0.70, -0.62, 0.30), (-0.98, -1.06, 0.40), (-1.18, -1.36, 0.17)], [(0.30, -0.70, 0.30), (0.86, -0.94, 0.42), (1.30, -1.02, 0.17)]]
    for k, pts in enumerate(legs):
        tube(root, pts, 0.082, black, taper=[1.2, 1.0, 0.9])
        x, y, z = pts[-1]
        if limp:
            ball(root, (x + 0.02, y - 0.06, z - 0.04), (0.14, 0.20, 0.11), violet, turn=(38, 0, 10))
        else:
            # Toes up.
            ball(root, (x + (0.07 if k else -0.06), y - 0.03, z + 0.09), (0.13, 0.15, 0.23), violet, turn=(0, 24 if k else -22, 0))

    # One arm lies on the ground, the other has nearly let go.
    if limp:
        tube(root, [(-0.80, -0.14, 1.62), (-1.10, -0.26, 1.16), (-1.10, -0.36, 0.66)], 0.078, black, taper=[1.25, 1, 0.85])
        hand(root, (-1.10, -0.37, 0.60), (0.04, -0.1, -1), (-0.6, -0.6, 0), 0.20, black, curl=0.5, spread=0.25)
    else:
        tube(root, [(-0.80, -0.14, 1.62), (-1.22, -0.30, 1.02), (-1.42, -0.52, 0.24)], 0.078, black, taper=[1.25, 1, 0.85])
        hand(root, (-1.46, -0.58, 0.15), (-0.75, -0.55, -0.12), (0, -0.2, -1), 0.21, black, curl=0.8, spread=0.45)
    tube(root, [(0.12, -0.22, 1.60), (0.70, -0.46, 1.22), (1.16, -0.56, 1.40), (1.34, -0.58, 1.36)], 0.078, black, taper=[1.25, 1, 0.85, 0.8])
    hand(root, (1.36, -0.58, 1.33), (0.62, -0.10, -0.80), (0.75, -0.15, 0.6), 0.20, black, curl=0.9, spread=0.2)

    # The head has slid off to one side, chin on chest.
    h = group(root, (-0.02, -0.40, 2.16), (12, 15, 16))
    clay(h, [((0, 0, 0.02), (0.62, 0.48, 0.44)), ((0, -0.16, -0.27), (0.50, 0.34, 0.22)), ((0, -0.14, -0.42), (0.42, 0.30, 0.15))], skin)
    mop = clay(h, [((0, 0.10, 0.10), (0.64, 0.44, 0.44)), ((0, -0.08, 0.40), (0.30, 0.24, 0.13))], fur([(0, coat)]))
    fuzz(mop, 0.13, 4600, where=lambda v: 1 if v.y > -0.04 or v.z > 0.40 else 0, kids=8, droop=0.2, seed=7)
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
    return dict(wings=[(-0.52, 0.52, 1.55 + k, -84 if air else -136, 1.25, 0.42), (-0.42, 0.62, 1.66 + k, -52 if air else -104, 1.20, 0.40)], bend=-0.18)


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
    coat, dark = '#FFDC92', '#8A5834'
    skin, black = mat('#FFD388', 0.45, soft=0.3, coat=0.12), mat('#6B4026', 0.38, coat=0.3)
    white, pink = mat('#F3EEF2', 0.7, bumps=(45, 0.12)), mat('#F27C98', 0.55)
    up = 0.25 if air else 0
    body = group(root, (-0.12, 0, up), (0, -9, 0))
    for i, (p, r) in enumerate([((-0.12, 0.22, 0.72), 0.44), ((-0.30, 0.34, 0.56), 0.36), ((-0.45, 0.42, 0.44), 0.24)]):
        o = ball(body, p, r, fur([(0, coat if i % 2 == 0 else dark)]))
        fuzz(o, 0.11, 2600, kids=8, droop=0.4, seed=3 + i)
    trunk = clay(body, [((0, 0.02, 0.90), (0.40, 0.36, 0.42))], fur([(0, '#FFF1CC')]))
    fuzz(trunk, 0.14, 4600, kids=8, droop=0.4, seed=6)
    # Rocking back on her heels to carry the weight.
    feet = ((-0.26, 0.06), (0.16, -0.10))
    for x, y in feet:
        limb(body if air else root, [(x * 0.8 - (0 if air else 0.10), y, 0.56 + (0 if air else 0)), (x + 0.06, y - 0.08, 0.32), (x + 0.02, y, 0.12)], black, 0.075)
        shoe(body if air else root, (x + 0.08, y - 0.05, 0.10), 0.85, white, turn=(0, -16 if not air else 24, 0))

    # The head, twice the size it should be.
    h = group(body, (0.10, -0.12, 2.02), (10, 13, 26))
    clay(h, [((0, 0, 0.06), (0.86, 0.74, 0.74)), ((0, -0.22, -0.28), (0.70, 0.52, 0.42)), ((-0.42, -0.34, -0.28), 0.26), ((0.42, -0.34, -0.28), 0.26)], skin)
    mop = clay(h, [((0, 0.10, 0.08), (0.89, 0.72, 0.77)), ((-0.62, 0.0, -0.30), (0.26, 0.36, 0.36)), ((0.62, 0.0, -0.30), (0.26, 0.36, 0.36))], fur([(0, coat)]))
    fuzz(mop, 0.19, 7600, where=lambda v: 1 if v.y > -0.10 else 0, kids=8, droop=0.3, seed=7)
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
    limb(body, [(-0.36, -0.14, 1.12), (-0.46, -0.56, 0.84), (0.10, -0.74, 0.72)], black, 0.08)
    hand(body, (0.10, -0.75, 0.72), (1, -0.05, 0.1), (0, -1, -0.4), 0.17, black, curl=0.3, spread=0.3)
    limb(body, [(0.36, -0.10, 1.12), (0.86, -0.40, 1.02), (0.98, -0.68, 1.22)], black, 0.08)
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
    fist(body, (1.00, -0.76, 1.26), (0.85, 0, 0.5), (0.1, -1, 0.3), 0.175, black)
    # Stubs of wings, not used yet.
    return dict(wings=[(-0.46, 0.48, 1.02 + up, -104, 0.98, 0.34), (-0.40, 0.54, 1.12 + up, -74, 0.92, 0.30)])


# MARK: Receiver

def receiver(root, asleep=False, air=False, bare=False):
    """A ball on two short legs, losing a wrestling match with a pot of nectar."""
    coat, dark = '#F58E1E', '#4A2413'
    skin, black = mat('#F7AB42', 0.45, soft=0.25, coat=0.12), mat(dark, 0.38, coat=0.3)
    cloth, clay_ = mat('#D8402F', 0.8, bumps=(45, 0.2)), mat('#B5562C', 0.42, coat=0.5, bumps=(9, 0.2))
    honey = mat('#FFB01F', 0.06, coat=1, soft=0.5, glow=0.10)
    root = group(root, (-0.10, 0, 0.22 if air else 0))
    lean = group(root, (0, 0, 0.30), (0, -17, 0))
    # One ball: belly, chest and seat in one.
    round_ = clay(lean, [((0, 0.02, 0.82), (0.98, 0.84, 0.86)), ((-0.05, 0.02, 1.42), (0.62, 0.56, 0.40))],
                  fur([(0, coat), (0.12, dark), (0.25, coat), (0.38, dark), (0.52, '#FFC774')], low=-0.04, high=1.80, wobble=0.02))
    fuzz(round_, 0.09, 10000, kids=8, droop=0.5, seed=5)
    lathe(lean, [(0.08, 0), (0.05, 0.08), (0, 0.22)], black, at=(-0.86, 0.36, 0.42), turn=(0, -110, 0))
    # Legs too short to see her own feet, planted wide.
    for (x, y), hip in zip(((-0.42, -0.10), (0.52, -0.22)), (-0.34, 0.36)):
        clay(root, [[((hip, y, 0.42), 0.17), ((x, y - 0.04, 0.14), 0.13)]], black)
        shoe(root, (x + 0.05, y - 0.08, 0.10), 1.15, black, turn=(0, 0 if not air else 20, 0))

    # No neck: the face sits on the ball, thrown back to look at what is coming.
    h = group(lean, (0.14, -0.28, 1.92), (-12, -6, 24))
    clay(h, [((0, 0, 0.0), (0.62, 0.50, 0.46)), ((-0.42, -0.26, -0.16), 0.27), ((0.42, -0.26, -0.16), 0.27), ((0, -0.30, -0.26), (0.34, 0.24, 0.17))], skin)
    mop = clay(h, [((0, 0.10, 0.02), (0.65, 0.48, 0.49))], fur([(0, coat)]))
    fuzz(mop, 0.10, 4600, where=lambda v: 1 if v.y > -0.06 else 0, kids=8, droop=0.3, seed=7)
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
    feeler(h, [(-0.24, -0.02, 0.44), (-0.44, 0.0, 0.60), (-0.74, 0.02, 0.58)], black, 0.038)
    feeler(h, [(0.12, 0.10, 0.46), (-0.06, 0.14, 0.68), (-0.36, 0.14, 0.78)], black, 0.038)

    # Both arms round the pot, or round where it was.
    top = 0
    limb(lean, [(-0.52, -0.40, 1.34), (-0.10, -0.98, 1.16), (0.52, -1.12, 1.20)], black, 0.105)
    hand(lean, (0.52, -1.12, 1.20), (1, 0.05, 0.25), (0, -1, 0), 0.215, black, curl=0.4, spread=0.35)
    limb(lean, [(0.60, -0.05, 1.42), (1.16, 0.0, 1.24), (1.46, -0.40, 1.50)], black, 0.105)
    hand(lean, (1.46, -0.42, 1.52), (-0.1, -0.5, 1), (1, 0, 0), 0.215, black, curl=0.4, spread=0.35)
    if not bare:
        g = group(lean, (0.92, -0.62, 1.12), (0, 17 + 9, 0), scale=1.42)
        lathe(g, [(0, 0), (0.24, 0.0), (0.40, 0.14), (0.47, 0.34), (0.41, 0.54), (0.30, 0.64), (0.35, 0.73), (0.30, 0.75), (0.25, 0.66), (0, 0.66)], clay_, detail=1)
        slab(g, hexagon(0.15, 90), 0.04, mat('#FFE2A0', 0.5), at=(0, -0.46, 0.34), turn=(6, 0, 0), bevel=0.012)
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
    return dict(wings=[(-0.72, 0.60, 1.60 + (0.22 if air else 0), -78, 0.98, 0.36), (-0.62, 0.66, 1.72 + (0.22 if air else 0), -46, 0.90, 0.32)])


# MARK: Undertaker

def undertaker(root, asleep=False, air=False, bare=False):
    """A question mark in a tailcoat. He has seen it all, and it was all sad."""
    coat, dark = '#A9A6B4', '#26232C'
    skin, black = mat('#CBC4CF', 0.5, soft=0.2, coat=0.08), mat(dark, 0.4, coat=0.25)
    cloth, silk = mat('#1C1A22', 0.6, bumps=(50, 0.15)), mat('#17151C', 0.22, coat=0.6)
    violet, silver, glove = mat('#7A5BB0', 0.6), mat('#B9BEC9', 0.25, metal=1), mat('#EFEAF2', 0.6)
    up = 0.10 if air else 0
    root = group(root, (-0.02, 0, up), scale=0.87)
    # A long back, bent by the job.
    clay(root, [[((-0.34, 0.06, 1.18), 0.27), ((-0.62, 0.08, 1.70), 0.31), ((-0.66, 0.06, 2.22), 0.35), ((-0.38, 0.0, 2.62), 0.30), ((-0.10, -0.06, 2.72), 0.20)]], cloth, voxel=0.03, soft=6)
    ruff = clay(root, [((-0.04, -0.10, 2.74), (0.24, 0.25, 0.20))], fur([(0, '#D6D2DC')]))
    fuzz(ruff, 0.13, 2600, kids=8, droop=0.3, seed=5)
    # Thin and drooping behind, between the tails of the coat.
    for i, (p, r) in enumerate([((-0.40, 0.22, 1.06), 0.30), ((-0.58, 0.30, 0.86), 0.29), ((-0.74, 0.34, 0.66), 0.25), ((-0.86, 0.36, 0.48), 0.19), ((-0.94, 0.36, 0.33), 0.12)]):
        o = ball(root, p, r, fur([(0, coat if i % 2 == 0 else dark)]))
        fuzz(o, 0.05, 1800, kids=8, droop=0.4, seed=8 + i)
    for y, x in ((-0.20, 0.0), (0.50, 0.08)):
        slab(root, [(x - 0.62, 1.50), (x - 0.20, 1.42), (x - 0.34, 1.02), (x - 0.98, 0.30), (x - 0.98, 0.62), (x - 0.74, 1.06)], 0.05, cloth, at=(0, y, 0), bevel=0.02)
    # Legs like broomsticks.
    legs = [((-0.36, 0.0, 1.06), (-0.52, -0.06, 0.56), (-0.40, 0.0, 0.12)), ((-0.14, -0.04, 1.06), (0.10, -0.16, 0.60), (0.02, -0.10, 0.12))]
    for pts in legs:
        limb(root, pts, black, 0.062)
        shoe(root, (pts[2][0] + 0.10, pts[2][1] - 0.04, 0.09), 1.05, silk, turn=(0, 0 if not air else 34, 0))

    # The head hangs in front like a lamp.
    h = group(root, (0.36, -0.22, 2.66), (12, 20, 30))
    clay(h, [((0, 0, 0.14), (0.38, 0.38, 0.40)), ((0, -0.10, -0.24), (0.29, 0.29, 0.34)), ((0, -0.36, -0.10), (0.10, 0.16, 0.20)), ((0, -0.42, -0.24), (0.105, 0.12, 0.10)), ((0, -0.24, -0.50), (0.18, 0.16, 0.12))], skin)
    side = clay(h, [((-0.36, 0.02, -0.12), (0.10, 0.18, 0.34)), ((0.36, 0.02, -0.12), (0.10, 0.18, 0.34)), ((0, 0.18, 0.0), (0.37, 0.26, 0.44))], fur([(0, coat)]))
    fuzz(side, 0.09, 3400, kids=8, droop=0.6, seed=7)
    for s in (-1, 1):
        eye(h, (s * 0.165, -0.31, 0.10), 0.135, '#6A4FA3', skin, black, look=(4, 18), lid=-82 if asleep else -4, slant=s * 0.36, lower=34, iris=0.62, pupil=0.32)
        brow_line(h, [((s * 0.06, -0.42, 0.33), 0.035), ((s * 0.18, -0.40, 0.27), 0.042), ((s * 0.33, -0.28, 0.12), 0.026)], mat('#4A4553', 0.6))
        for k in (0, 1):
            tube(h, [(s * (0.165 + x), -0.405 + abs(x) * 0.5, -0.085 - 0.045 * k - 0.02 * (x == 0)) for x in (-0.08, 0, 0.08)], 0.012, mat('#8F84A0', 0.7), taper=[0.4, 1, 0.4])
    # A mouth that turns down all the way.
    tube(h, [(-0.17, -0.31, -0.44), (-0.09, -0.40, -0.375), (0, -0.425, -0.36), (0.09, -0.40, -0.375), (0.17, -0.31, -0.44)], 0.020, mat('#3A3040', 0.5), taper=[0.6, 1, 1.1, 1, 0.6])
    feeler(h, [(-0.18, -0.02, 0.44), (-0.34, -0.10, 0.60), (-0.60, -0.16, 0.30), (-0.62, -0.16, 0.0)], black, 0.028, 0.06)
    feeler(h, [(0.18, -0.02, 0.44), (0.40, -0.10, 0.56), (0.62, -0.16, 0.22), (0.62, -0.16, -0.12)], black, 0.028, 0.06)

    # Long arms, and both hands on the spade to stay upright.
    limb(root, [(-0.52, -0.26, 2.36), (-0.30, -0.50, 1.62), (0.56, -0.66, 1.66)], cloth, 0.092)
    limb(root, [(-0.20, 0.06, 2.46), (0.34, -0.10, 1.72), (0.74, -0.52, 1.84)], cloth, 0.092)
    grip = Vector((0.74, -0.70, 1.72))
    fist(root, grip, (0, 0, 1), (0.6, -1, 0), 0.20, glove)
    fist(root, grip + Vector((0.02, 0.06, 0.26)), (0, 0, 1), (1, -0.4, 0), 0.20, glove)
    if not bare:
        g = group(root, (0.76, -0.68, 0 if not air else 0.1))
        rod(g, (0, 0, 0.50), (0, 0, 2.12), 0.045, mat('#6B4A33', 0.6, bumps=(12, 0.4)))
        rod(g, (-0.18, 0, 2.14), (0.18, 0, 2.14), 0.055, silver, bevel=0.02)
        slab(g, [(-0.25, 0.66), (0.25, 0.66), (0.27, 0.30), (0.15, 0.08), (0, 0.0), (-0.15, 0.08), (-0.27, 0.30)], 0.05, silver, turn=(0, 0, 18), bevel=0.02)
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
    return dict(wings=[(-0.76, 0.42, 2.02 + up, -148 if not air else -118, 1.32, 0.32), (-0.72, 0.50, 2.08 + up, -126 if not air else -88, 1.22, 0.28)], bend=-0.10, torn=True)


# MARK: Forager

def forager(root, asleep=False, air=False, bare=False):
    """Never on the ground: a flying leap behind a pollen vacuum, her legs stuffed with the day's haul."""
    coat, dark = '#F6AE1E', '#2A1A12'
    skin, black = mat('#F6B53C', 0.45, soft=0.25, coat=0.12), mat(dark, 0.38, coat=0.3)
    suit, brass = mat('#23262E', 0.42, coat=0.25), mat('#D9A038', 0.25, metal=1)
    pollen = mat('#FFC21A', 0.85, bumps=(26, 1.0))
    root = group(root, (0, 0, 0.0 if asleep else 0.12))
    # A dart: tail end low on the left, chest first.
    for i, (p, r) in enumerate([((-0.42, 0.14, 1.32), 0.34), ((-0.68, 0.18, 1.14), 0.33), ((-0.92, 0.20, 0.95), 0.285), ((-1.12, 0.20, 0.77), 0.215), ((-1.25, 0.20, 0.64), 0.13)]):
        o = ball(root, p, r, fur([(0, coat if i % 2 == 0 else dark)]))
        fuzz(o, 0.06, 2200, kids=8, droop=0.3, seed=3 + i)
    lathe(root, [(0.06, 0), (0.04, 0.08), (0, 0.20)], black, at=(-1.33, 0.20, 0.56), turn=(0, -130, 0))
    trunk = clay(root, [((0.02, 0.02, 1.66), (0.50, 0.42, 0.42), (0, -38, 0)), ((-0.24, 0.08, 1.42), 0.30)], fur([(0, '#F9D27C')]))
    fuzz(trunk, 0.14, 6000, kids=8, droop=0.4, seed=5)
    # Legs in a leap, each with a ball of pollen on it.
    if asleep:
        legs = [((-0.36, -0.20, 1.10), (-0.10, -0.46, 0.66), (-0.16, -0.30, 0.14)), ((-0.10, -0.10, 1.12), (0.42, -0.36, 0.70), (0.36, -0.24, 0.14))]
    else:
        legs = [((-0.36, -0.24, 1.12), (-0.62, -0.42, 0.66), (-1.10, -0.40, 0.30)), ((-0.06, -0.06, 1.18), (0.52, -0.30, 0.84), (0.50, -0.30, 0.22))]
    for k, pts in enumerate(legs):
        limb(root, pts, black, 0.080)
        x, y, z = pts[2]
        shoe(root, (x + (0.06 if k or asleep else -0.05), y - 0.03, z - 0.02), 1.0, mat('#C98A28', 0.45), turn=(0, 0 if asleep else (76 if k == 0 else -12), 0))
        a, b = Vector(pts[1]), Vector(pts[2])
        m = a.lerp(b, 0.42)
        clay(root, [(m, (0.29, 0.26, 0.31)), (m + Vector((-0.12, -0.04, 0.14)), 0.20), (m + Vector((0.12, -0.02, -0.10)), 0.21)], pollen, voxel=0.03, soft=3)

    h = group(root, (0.40, -0.18, 2.26), (4, 14, 34))
    clay(h, [((0, 0, 0.06), (0.52, 0.48, 0.46)), ((0, -0.18, -0.20), (0.44, 0.36, 0.28)), ((0, -0.44, -0.06), (0.10, 0.09, 0.08))], skin)
    mop = clay(h, [((0, 0.10, 0.06), (0.55, 0.46, 0.49))], fur([(0, coat)]))
    fuzz(mop, 0.12, 4600, where=lambda v: 1 if v.y > -0.10 else 0, kids=8, droop=0.0, seed=7)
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
        limb(root, [(-0.28, -0.26, 1.74), (-0.62, -0.44, 1.34), (-0.52, -0.56, 0.94)], black, 0.085)
        limb(root, [(0.34, -0.10, 1.74), (0.62, -0.34, 1.32), (0.52, -0.52, 0.94)], black, 0.085)
        hand(root, (-0.52, -0.57, 0.90), (0.05, 0, -1), (-1, 0, 0), 0.17, black)
        hand(root, (0.52, -0.53, 0.90), (0.05, 0, -1), (1, 0, 0), 0.17, black)
    else:
        limb(root, [(-0.22, -0.28, 1.80), (-0.10, -0.66, 1.42), (0.42, -0.78, 1.44)], black, 0.088)
        fist(root, (0.50, -0.80, 1.44), (0.1, 0, 1), (0.5, -1, 0), 0.19, black)
        limb(root, [(0.38, 0.0, 1.80), (0.84, -0.30, 1.56), (1.14, -0.66, 1.62)], black, 0.088)
        fist(root, (1.18, -0.70, 1.62), (1, 0, 0.18), (0, -1, 0.3), 0.19, black)
    if not bare:
        # Crash helmet, a size too big and tipped back.
        shell = mat('#3F9A3A', 0.22, coat=1.0)
        t = group(h, (-0.03, 0.06, 0.12), (-14, 0, 0))
        cut_ball(t, (0, 0, 0), (0.62, 0.58, 0.56), shell, (0, 0.42, 1), offset=0.22, thick=0.06)
        for s in (-1, 1):
            tube(t, [(s * 0.10, -0.44, 0.40), (s * 0.11, -0.10, 0.565), (s * 0.11, 0.25, 0.51), (s * 0.10, 0.50, 0.26)], 0.035, mat('#F5E9C8', 0.35, coat=0.8))
        # The vacuum: a drum on her back, a hose, and a mouth like a trumpet.
        if not asleep:
            w = group(root, (0.40, -0.80, 1.58), (0, -8, 0))
            rod(w, (-0.24, 0, 0), (0.86, 0, 0), 0.125, suit, bevel=0.03)
            for x in (0.0, 0.62):
                rod(w, (x, 0, 0), (x + 0.12, 0, 0), 0.15, brass, bevel=0.02)
            lathe(w, [(0.10, 0.80), (0.14, 0.90), (0.20, 1.04), (0.34, 1.18), (0.36, 1.18), (0.36, 1.21), (0.31, 1.21), (0.15, 1.02), (0, 0.98)], mat('#F5E9C8', 0.3, coat=0.8), turn=(0, 90, 0))
            for x, z, r in ((1.36, 0.10, 0.075), (1.50, -0.10, 0.055), (1.44, 0.28, 0.045), (1.24, -0.02, 0.10)):
                ball(w, (x, -0.02, z), r, pollen)
            tube(root, [(0.18, -0.80, 1.54), (-0.20, -0.86, 1.36), (-0.52, -0.40, 1.60), (-0.40, 0.30, 1.96)], 0.062, mat('#4A4E59', 0.45, bumps=(60, 0.4)))
        p = group(root, (-0.42, 0.42, 1.94), (0, -34, 0))
        lathe(p, [(0, -0.30), (0.25, -0.28), (0.27, 0.10), (0, 0.12)], pollen)
        lathe(p, [(0, -0.36), (0.27, -0.34), (0.31, -0.26), (0.31, 0.26), (0.24, 0.38), (0, 0.40)], mat('#A9CFE0', 0.10, alpha=0.10))
        for z in (-0.27, 0.27):
            ring(p, (0, 0, z), 0.31, 0.045, brass)
    return dict(wings=[(-0.30, 0.55, 1.98, -58, 1.45, 0.40), (-0.22, 0.62, 2.02, -30, 1.35, 0.38)], sharp=0.35)


# MARK: Scout

def scout(root, asleep=False, air=False, bare=False):
    """All eyes and neck, up on one toe to see what is behind the horizon."""
    coat, dark = '#E8892B', '#3B1D12'
    skin, black = mat('#F2AC50', 0.45, soft=0.25, coat=0.12), mat(dark, 0.38, coat=0.3)
    leather, fleece = mat('#8A5128', 0.55, bumps=(14, 0.5), coat=0.15), fur([(0, '#F7E7C6')])
    brass = mat('#E0A840', 0.22, metal=1)
    root = group(root, (-0.42, 0, 0.06 if air else 0), scale=0.92)
    # One stretched line from the toe to the brow.
    for i, (p, r) in enumerate([((-0.10, 0.12, 1.30), 0.25), ((-0.28, 0.18, 1.12), 0.25), ((-0.46, 0.22, 0.94), 0.225), ((-0.62, 0.24, 0.77), 0.18), ((-0.75, 0.24, 0.63), 0.12)]):
        o = ball(root, p, r, fur([(0, coat if i % 2 == 0 else dark)]))
        fuzz(o, 0.05, 1800, kids=8, droop=0.3, seed=3 + i)
    lathe(root, [(0.05, 0), (0.03, 0.07), (0, 0.18)], black, at=(-0.82, 0.24, 0.55), turn=(0, -130, 0))
    clay(root, [[((-0.02, 0.02, 1.32), 0.21), ((0.16, 0.0, 1.62), 0.25), ((0.30, -0.02, 1.88), 0.22), ((0.42, -0.06, 2.12), 0.14), ((0.60, -0.10, 2.44), 0.13)]], leather, voxel=0.028, soft=5)
    collar = clay(root, [((0.42, -0.06, 2.08), (0.25, 0.25, 0.13), (0, 30, 0))], fleece)
    fuzz(collar, 0.08, 2000, kids=8, droop=0.2, seed=6)
    if asleep:
        legs = [((-0.10, -0.08, 1.20), (-0.20, -0.18, 0.62), (-0.14, -0.10, 0.12)), ((0.08, -0.06, 1.22), (0.30, -0.18, 0.64), (0.24, -0.12, 0.12))]
        turns = (0, 0)
    else:
        legs = [((-0.08, -0.08, 1.22), (-0.42, -0.24, 0.92), (-1.06, -0.20, 1.02)), ((0.06, -0.06, 1.22), (0.20, -0.10, 0.72), (0.08, -0.08, 0.28))]
        turns = (118, 62)
    for pts, turn in zip(legs, turns):
        limb(root, pts, black, 0.055)
        x, y, z = pts[2]
        shoe(root, (x + (0.05 if turn < 100 else -0.03), y - 0.03, z - 0.05), 0.92, leather, turn=(0, turn, 0))

    h = group(root, (0.82, -0.18, 2.66) if not asleep else (0.62, -0.20, 2.56), (6, 16, 34))
    clay(h, [((0, 0, 0.0), (0.44, 0.38, 0.34)), ((0, -0.24, -0.20), (0.24, 0.24, 0.17)), ((0, -0.40, -0.10), (0.075, 0.12, 0.07))], skin)
    mop = clay(h, [((0, 0.10, 0.0), (0.46, 0.36, 0.37))], fur([(0, coat)]))
    fuzz(mop, 0.09, 3400, where=lambda v: 1 if v.y > -0.06 else 0, kids=8, droop=0.1, seed=7)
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
        feeler(h, pts, black, 0.028, 0.062)

    # One hand over her eyes, the other thrown out behind for balance.
    if asleep:
        limb(root, [(0.02, -0.18, 1.80), (-0.22, -0.30, 1.40), (-0.18, -0.36, 1.02)], leather, 0.072)
        hand(root, (-0.18, -0.37, 0.98), (0.05, 0, -1), (-1, 0, 0), 0.145, black)
        limb(root, [(0.40, -0.02, 1.84), (0.66, -0.20, 1.44), (0.58, -0.34, 1.06)], leather, 0.072)
        hand(root, (0.58, -0.35, 1.02), (0.05, 0, -1), (1, 0, 0), 0.145, black)
    else:
        limb(root, [(0.08, -0.16, 1.82), (-0.44, -0.30, 1.92), (-0.86, -0.34, 2.24)], leather, 0.072)
        limb(root, [(0.44, -0.06, 1.86), (1.24, -0.40, 1.92), (1.56, -0.66, 2.56), (1.42, -0.72, 3.00)], leather, 0.072)
        hand(root, (1.38, -0.72, 3.04), (-0.95, -0.05, 0.22), (0.2, -0.5, 0.8), 0.175, black, curl=0.5, spread=0.12)
        if bare:
            hand(root, (-0.88, -0.34, 2.27), (-0.8, 0, 0.6), (0.4, -0.6, 0.6), 0.155, black, spread=0.5)
        else:
            fist(root, (-0.92, -0.35, 2.31), (-0.35, 0, 1), (-0.3, -1, 0), 0.170, black)
    if not bare:
        # Flying cap, goggles pushed up out of the way, and one long spyglass.
        cut_ball(h, (0, 0.07, 0.04), (0.50, 0.42, 0.44), leather, (0, 0.55, 1), offset=0.16, thick=0.05)
        for s in (-1, 1):
            flap = clay(h, [((s * 0.475, 0.02, -0.12), (0.07, 0.15, 0.25))], leather)
            tube(h, [(s * 0.47, -0.02, -0.34), (s * 0.44, -0.04, -0.50)], 0.020, leather)
        if not asleep:
            way = Vector((-0.35, 0.0, 1)).normalized()
            a = Vector((-0.90, -0.40, 2.30)) - way * 0.42
            rod(root, a, a + way * 0.42, 0.075, brass, bevel=0.015)
            rod(root, a + way * 0.36, a + way * 0.74, 0.10, mat('#5A2F18', 0.5, bumps=(14, 0.4)), bevel=0.015)
            rod(root, a + way * 0.70, a + way * 1.06, 0.12, brass, tip=0.15, bevel=0.015)
            ball(root, a + way * 1.04, 0.12, mat('#8FE8FF', 0.05, coat=1))
        # A teal scarf, off in the wind.
        teal = mat('#1FA596', 0.8, bumps=(38, 0.35))
        g = group(root, (0.47, -0.08, 2.20), (0, 28, 0))
        tube(g, [(0.19 * math.cos(a), 0.19 * math.sin(a), 0.015 * math.sin(3 * a)) for a in [i * math.pi / 5 for i in range(10)]], 0.075, teal, closed=True)
        ribbon(root, [(0.32, 0.10, 2.20), (0.02, 0.18, 2.32), (-0.26, 0.20, 2.20), (-0.56, 0.22, 2.34)] if not asleep else [(0.34, -0.26, 2.16), (0.26, -0.34, 1.90), (0.30, -0.34, 1.62)], 0.085, teal)
    dx, dz = -0.42, 0.06 if air else 0
    return dict(wings=[(-0.06 + dx, 0.36, 1.78 + dz, -92, 1.25, 0.26), (0.0 + dx, 0.42, 1.86 + dz, -64, 1.15, 0.24)], sharp=0.8)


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
    coat, dark = '#E8921A', '#3A160C'
    skin, black = mat('#F8BA58', 0.42, soft=0.3, coat=0.15), mat(dark, 0.35, coat=0.35)
    gold, violet = mat('#F2B63A', 0.18, metal=1), mat('#6B2FA0', 0.6, bumps=(50, 0.2))
    gem = mat('#B06BFF', 0.05, coat=1, glow=0.25)
    up = 0.10 if air else 0
    root = group(root, (0.42, 0, up), scale=0.96)
    # The abdomen sweeps from her waist along the floor like the train of a gown.
    path = [((0.02, 0.10, 1.36), 0.29), ((-0.06, 0.16, 1.10), 0.37), ((-0.20, 0.20, 0.82), 0.42), ((-0.42, 0.22, 0.58), 0.42), ((-0.72, 0.22, 0.44), 0.39), ((-1.04, 0.20, 0.38), 0.34), ((-1.34, 0.18, 0.38), 0.28), ((-1.60, 0.16, 0.44), 0.215), ((-1.80, 0.14, 0.54), 0.15)]
    for i, (p, r) in enumerate(path):
        o = ball(root, p, r, fur([(0, coat if i % 2 == 0 else dark)]))
        fuzz(o, 0.035, 2000, kids=8, droop=0.3, seed=3 + i)
    rod(root, (-1.86, 0.14, 0.58), (-2.06, 0.12, 0.74), 0.06, gold, tip=0.004)
    # A straight back and a long neck.
    bodice = clay(root, [[((0.02, 0.06, 1.40), 0.22), ((0.05, 0.02, 1.72), 0.29), ((0.02, 0.02, 1.98), 0.25), ((0.04, 0.0, 2.24), 0.125), ((0.08, -0.02, 2.44), 0.12)]], fur([(0, '#FFE2A6')]), voxel=0.026, soft=5)
    fuzz(bodice, 0.045, 5200, kids=8, droop=0.4, seed=15)
    for pts, foot in ((((0.0, -0.20, 1.02), (0.06, -0.36, 0.56), (0.08, -0.30, 0.12)), 0), (((0.20, -0.10, 1.04), (0.38, -0.30, 0.60), (0.40, -0.26, 0.12)), 1)):
        limb(root, pts, black, 0.058)
        shoe(root, (pts[2][0] + 0.10, pts[2][1] - 0.03, 0.09), 0.95, violet, turn=(0, 0 if not air else 40, 0))

    # Chin up, so the eyes have to look down.
    h = group(root, (0.14, -0.10, 2.78), (-15, -12, 30) if not asleep else (6, 8, 30))
    clay(h, [((0, 0.02, 0.08), (0.37, 0.36, 0.38)), ((0, -0.12, -0.16), (0.27, 0.27, 0.24)), ((0, -0.24, -0.32), (0.12, 0.11, 0.09)), ((0, -0.36, -0.06), (0.05, 0.10, 0.06))], skin)
    hair = clay(h, [((0, 0.14, 0.10), (0.39, 0.33, 0.40))], fur([(0, coat)]))
    fuzz(hair, 0.06, 3000, where=lambda v: 1 if v.y > 0.0 else 0, kids=8, droop=0.3, seed=7)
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
    feeler(h, [(-0.14, 0.06, 0.42), (-0.32, 0.08, 0.72), (-0.62, 0.08, 0.80)], black, 0.024, 0.05)
    feeler(h, [(0.14, 0.06, 0.42), (0.30, 0.08, 0.74), (0.60, 0.08, 0.82)], black, 0.024, 0.05)

    # One hand on her hip, the other holds the scepter out as if somebody ought to take it.
    limb(root, [(-0.20, -0.06, 1.98), (-0.62, -0.18, 1.66), (-0.22, -0.32, 1.40)], black, 0.062)
    hand(root, (-0.22, -0.33, 1.40), (1, -0.1, -0.25), (0, -1, 0.2), 0.125, black, curl=0.4)
    limb(root, [(0.26, -0.02, 1.98), (0.66, -0.20, 1.66), (1.02, -0.40, 1.92)], black, 0.062)
    fist(root, (1.06, -0.42, 1.96), (0.1, 0, 1), (0.6, -1, 0), 0.145, black)
    if not bare:
        white = [(0, '#FBF6EE')]
        # A collar that stands up behind her head, and the mantle over the train.
        fan = [(-0.10, 0.0), (-0.42, 0.30), (-0.62, 0.74), (-0.40, 0.70), (-0.22, 0.92), (0.0, 0.76), (0.22, 0.92), (0.40, 0.70), (0.62, 0.74), (0.42, 0.30), (0.10, 0.0)]
        slab(root, fan, 0.05, violet, at=(0.06, 0.26, 2.02), turn=(-10, 0, 14), bevel=0.02)
        tube(group(root, (0.06, 0.24, 2.02), (-10, 0, 14)), [(x, 0, z) for x, z in fan], 0.024, gold)
        for i in range(9):
            a = math.radians(200 + 20 * i)
            q = ball(root, (0.05 + 0.27 * math.cos(a), 0.02 + 0.25 * math.sin(a), 2.05), 0.10, fur(white))
            fuzz(q, 0.05, 420, kids=6, seed=40 + i)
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
        rod(g, (0, 0, -1.20), (0, 0, 0.62), 0.034, gold)
        for z in (-1.20, 0.22, 0.58):
            ball(g, (0, 0, z), 0.062, gold)
        lathe(g, [(0, 0.62), (0.14, 0.68), (0.17, 0.80), (0.12, 0.94), (0.04, 1.08), (0, 1.14)], mat('#FFB01F', 0.05, coat=1, soft=0.4, glow=0.2), detail=1)
        for i in range(4):
            a = i * math.pi / 2 + 0.4
            tube(g, [(0.05 * math.cos(a), 0.05 * math.sin(a), 0.58), (0.19 * math.cos(a), 0.19 * math.sin(a), 0.74), (0.16 * math.cos(a), 0.16 * math.sin(a), 0.92)], 0.020, gold)
    # Long, narrow wings, folded down over the train like lace.
    return dict(wings=[(0.24, 0.42, 1.84 + up, -112, 1.70, 0.30), (0.30, 0.48, 1.90 + up, -88, 1.50, 0.27)], sharp=0.6)


# MARK: Hunee

def hunee(root, asleep=False, air=False, bare=False, alarmed=False):
    """The old forager who has taught them all: small, stooped, half eyebrow, never without a story."""
    coat, dark = '#F7BC3C', '#3A2415'
    skin, black = mat('#FBC862', 0.45, soft=0.3, coat=0.12), mat(dark, 0.38, coat=0.3)
    leather, frame = mat('#8A4F28', 0.55, bumps=(16, 0.5)), mat('#7B4AA8', 0.22, coat=1)
    brass, wood_ = mat('#D9A038', 0.25, metal=1), mat('#B0763C', 0.5, bumps=(12, 0.4), coat=0.2)
    grey = fur([(0, '#F4EFE8')])
    up = 0.34 if alarmed else 0
    root = group(root, (-0.10, 0, up))
    # A bean: round behind, bent forward over the stick. Startled, it snaps straight.
    if alarmed:
        spots = [((-0.22, 0.24, 0.94), 0.55), ((-0.46, 0.32, 0.72), 0.47), ((-0.66, 0.36, 0.54), 0.33)]
        shape = [((-0.02, 0.02, 1.22), (0.56, 0.48, 0.60), (0, 4, 0))]
    else:
        spots = [((-0.46, 0.24, 0.90), 0.58), ((-0.74, 0.30, 0.74), 0.50), ((-0.96, 0.34, 0.60), 0.36)]
        shape = [((-0.24, 0.02, 1.24), (0.62, 0.50, 0.56), (0, 28, 0)), ((0.04, -0.02, 1.50), 0.42)]
    for i, (p, r) in enumerate(spots):
        o = ball(root, p, r, fur([(0, coat if i % 2 == 0 else dark)]))
        fuzz(o, 0.08, 3600, kids=8, droop=0.4, seed=3 + i)
    trunk = clay(root, shape, fur([(0, '#FFF1D2')]))
    fuzz(trunk, 0.20, 7000, kids=8, droop=0.5, seed=5)
    if alarmed:
        legs = [((-0.24, -0.16, 0.66), (-0.52, -0.26, 0.34), (-0.62, -0.10, -0.02)), ((0.16, -0.14, 0.66), (0.46, -0.30, 0.42), (0.52, -0.20, 0.02))]
    else:
        legs = [((-0.40, -0.12, 0.76), (-0.44, -0.24, 0.42), (-0.46, -0.10, 0.12)), ((-0.06, -0.14, 0.78), (0.14, -0.30, 0.44), (0.02, -0.18, 0.12))]
    for k, pts in enumerate(legs):
        limb(root, pts, black, 0.080)
        shoe(root, (pts[2][0] + 0.08, pts[2][1] - 0.05, pts[2][2] - 0.02), 1.1, leather, turn=(0, (34 if k == 0 else -18) if alarmed else 0, 0))

    h = group(root, (0.10, -0.24, 2.18) if alarmed else (0.36, -0.30, 2.04), (-4, -6, 14) if alarmed else (8, 11, 18))
    clay(h, [((0, 0, 0.04), (0.64, 0.54, 0.52)), ((-0.34, -0.26, -0.20), 0.26), ((0.34, -0.26, -0.20), 0.26), ((0, -0.24, -0.28), (0.34, 0.28, 0.20)), ((0, -0.53, -0.08), (0.12, 0.10, 0.10))], skin)
    mop = clay(h, [((0, 0.12, 0.02), (0.67, 0.50, 0.54))], fur([(0, coat)]))
    fuzz(mop, 0.12, 5200, where=lambda v: 1 if v.y > -0.10 else 0, kids=8, droop=0.3, seed=7)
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
        tuft = clay(h, [[((s * 0.09, -0.58, 0.40 + rise - tilt), 0.075), ((s * 0.28, -0.60, 0.47 + rise), 0.105), ((s * 0.50, -0.50, 0.42 + rise + tilt), 0.085), ((s * 0.64, -0.40, 0.33 + rise + tilt), 0.05)]], grey, voxel=0.02, soft=2)
        fuzz(tuft, 0.15, 2600, kids=8, droop=0.4, seed=80 + s)
        o = ball(h, (s * 0.44, -0.495, -0.19), (0.12, 0.03, 0.085), mat('#F0703E', 0.6, alpha=0.55))
        o.rotation_euler = (0, 0, s * math.radians(32))
    tube(h, [(-0.03, -0.70, 0.12), (0, -0.72, 0.14), (0.03, -0.70, 0.12)], 0.032, frame)
    if alarmed:
        mouth(h, (0.0, -0.515, -0.33), (0.115, 0.15))
    else:
        mouth(h, (0.03, -0.515, -0.285), (0.17, 0.085), turn=(0, -8, 0), teeth=True)
    if alarmed:
        feeler(h, [(-0.20, 0, 0.50), (-0.34, 0, 0.82), (-0.30, 0, 1.12)], black, 0.036)
        feeler(h, [(0.20, 0, 0.50), (0.34, 0, 0.82), (0.44, 0, 1.10)], black, 0.036)
    else:
        feeler(h, [(-0.20, 0, 0.50), (-0.40, -0.02, 0.76), (-0.66, -0.06, 0.62)], black, 0.036)
        feeler(h, [(0.20, 0, 0.50), (0.44, -0.02, 0.74), (0.70, -0.06, 0.58)], black, 0.036)

    if alarmed:
        limb(root, [(-0.40, -0.14, 1.50), (-0.92, -0.26, 1.60), (-1.06, -0.36, 2.14)], black, 0.085)
        hand(root, (-1.07, -0.36, 2.18), (-0.15, 0, 1), (0, 1, 0), 0.20, black, curl=0.1, spread=0.6)
        limb(root, [(0.42, -0.10, 1.50), (0.98, -0.26, 1.56), (1.16, -0.40, 2.08)], black, 0.085)
        hand(root, (1.17, -0.40, 2.12), (0.2, 0, 1), (0, 1, 0), 0.20, black, curl=0.1, spread=0.6)
    else:
        # One hand on the stick, one finger up: this is the important part.
        limb(root, [(-0.40, -0.34, 1.46), (-0.52, -0.66, 1.06), (0.08, -0.86, 1.02)], black, 0.085)
        fist(root, (0.18, -0.88, 1.04), (0, 0, 1), (0.6, -1, 0), 0.19, black)
        limb(root, [(0.36, -0.06, 1.46), (1.08, -0.26, 1.22), (1.40, -0.48, 1.64)], black, 0.085)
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
    if alarmed:
        return dict(wings=[(-0.36, 0.52, 1.60 + up, -66, 1.25, 0.42), (-0.28, 0.58, 1.66 + up, -34, 1.20, 0.40)], torn=True)
    return dict(wings=[(-0.62, 0.52, 1.56, -84, 1.12, 0.38), (-0.54, 0.58, 1.64, -52, 1.12, 0.36)], torn=True)


def hunee_alarmed(root, **how):
    return hunee(root, alarmed=True, **how)
