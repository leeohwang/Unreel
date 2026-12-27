"""Characters with a body of their own: Builder, Guard and Drone.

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

def _capsule(bm, a, b, ra, rb, steps=9):
    a, b = Vector(a), Vector(b)
    for i in range(steps):
        t = i / (steps - 1)
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=ra + (rb - ra) * t, matrix=Matrix.Translation(a.lerp(b, t)))


def clay(parent, lumps, material, at=(0, 0, 0), turn=(0, 0, 0), voxel=0.028, soft=5):
    """Lumps pressed together into one smooth form. A lump is (middle, size) or (middle, size, turn),
    or a list of (point, radius) for a limb."""
    bm = bmesh.new()
    for lump in lumps:
        if isinstance(lump, list):
            for (a, ra), (b, rb) in zip(lump, lump[1:]):
                _capsule(bm, a, b, ra, rb)
            continue
        p, s = lump[0], lump[1]
        s = (s,) * 3 if isinstance(s, (int, float)) else s
        m = Matrix.Translation(p)
        if len(lump) > 2:
            for axis, a in zip('ZYX', reversed(lump[2])):
                m = m @ Matrix.Rotation(math.radians(a), 4, axis)
        bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=1, matrix=m @ Matrix.Diagonal((*s, 1)))
    o = from_bmesh(bm)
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
