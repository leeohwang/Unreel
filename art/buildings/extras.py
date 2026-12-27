"""Everything small: walls, flowers, things to clear away, building sites, the gate, meadow plants."""
import random
from chambers import *

PLANT = (100, 150, 6)

# The seasons' flowers, by `Bloom.key`: petals, root color, tip color, middle, and how it is built.
SEASONS = {
    'snowdrop': dict(kind='bells', color=('#CDE8C8', '#FFFFFF'), count=3),
    'crocus': dict(kind='cup', color=('#5E2FB0', '#B58AF5'), eye='#FF9A1F'),
    'willow': dict(kind='catkin', color=('#B9C64A', '#F1EE8A')),
    'dandelion': dict(kind='open', petals=16, rows=3, color=('#F2A500', '#FFE04A'), eye='#E89A10'),
    'apple': dict(kind='open', petals=5, color=('#F58FAE', '#FFEDF2'), eye='#F2C53A', wide=0.62, fluffy=True),
    'clover': dict(kind='puff', color=('#E58BC0', '#FFF0FA')),
    'linden': dict(kind='open', petals=5, rows=2, color=('#C9C24A', '#FBF6B4'), eye='#D98E1A', wide=0.42, fluffy=True),
    'sunflower': dict(kind='open', petals=15, rows=2, color=('#F08A00', '#FFD02E'), eye='#5A2C12', eye_size=0.46, fluffy=True),
    'goldenrod': dict(kind='plume', color=('#D99A00', '#FFD93A')),
    'ivy': dict(kind='ivy', color=('#7FA63F', '#D8EE8E')),
    'mahonia': dict(kind='plume', color=('#E0B000', '#FFF07A')),
    'hellebore': dict(kind='open', petals=5, color=('#9A3F78', '#F2C4E0'), eye='#C9DD6A', wide=0.66, fluffy=True),
}


# MARK: Walls

STEPS = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]


def wall(root, look, joins):
    """A post of propolis with a cap of wax, and a ridge to each neighbor that has a wall."""
    brick = mat('#A9551F', 0.42, coat=0.35, bumps=(5, 0.4))
    trim = mat('#F2B441', 0.42, coat=0.3, soft=0.15)
    for i, (q, r) in enumerate(STEPS):
        if not joins >> i & 1:
            continue
        x, y = CELL * (q + r / 2) * 0.52, -RADIUS * 1.5 * r * 0.52
        turn = math.degrees(math.atan2(y, x))
        g = group(root, (0, 0, 0), (0, 0, turn))
        long = math.hypot(x, y)
        box(g, (long / 2, 0, 0.21), (long / 2, 0.17, 0.21), brick, bevel=0.03)
        box(g, (long / 2, 0, 0.46), (long / 2, 0.205, 0.065), trim, bevel=0.03)
    hexa(root, (0, 0, 0), 0.40, 0.56, brick, top=0.35, bevel=0.05)
    hexa(root, (0, 0, 0.54), 0.41, 0.12, trim, bevel=0.04)
    hexa(root, (0, 0, 0.65), 0.26, 0.12, look.propolis, top=0.15, bevel=0.04)


# MARK: Flowers

def flower_head(root, look, at, size, spec, face=(38, 6)):
    kind = spec.get('kind', 'open')
    a, b = spec['color']
    x, y, z = at
    if kind == 'open':
        bloom(root, look, at, size, spec['petals'], a, b, eye=spec['eye'], face=face, wide=size * spec['wide'] if 'wide' in spec else None,
              rows=spec.get('rows', 1), eye_size=spec.get('eye_size', 0.30), fluffy=spec.get('fluffy', False))
    elif kind == 'cup':
        g = group(root, (x, y, z - size * 0.45), (10, 0, 0))
        for row, (lean, k) in enumerate(((8, 1.0), (16, 1.08))):
            for i in range(3):
                petal(g, (0, 0, 0), 120 * i + 60 * row + 90 - 60, size * 1.45 * k, size * 0.62, a, tip=b, lean=lean + 14, curl=-6, cup=0.55, material=look.painted, point=0.25, start=0.4)
        ball(g, (0, 0, size * 0.75), (size * 0.12, size * 0.12, size * 0.55), mat(spec['eye'], 0.6))
    elif kind == 'puff':
        heap(root, (x, y, z - size * 0.3), size * 0.72, b, a, seed=3, tall=size * 0.95, grain=size * 0.15)
        for i in range(3):
            leaf(root, (x, y, z - size * 0.35), 120 * i - 90, size * 0.75, size * 0.26, look, lean=80, curl=20)
    elif kind == 'bells':
        for i in range(spec['count']):
            s = (-1, 1, 0)[i % 3]
            bx, by, bz = x + s * size * 0.75, y - 0.12, z - size * (0.35 if s else 0.0)
            tube(root, [(x, y, z - size * 0.5), (x + s * size * 0.4, y, z + size * (0.45 if s else 0.7)), (bx, by, bz + size * 0.42)], 0.028, look.leaf)
            for k in range(5):
                petal(root, (bx, by, bz + size * 0.40), 72 * k - 90, size * 0.92, size * 0.34, a, tip=b, lean=128, curl=40 if spec.get('flare') is None else -10, cup=-0.35, material=look.painted, point=0.2, start=0.5)
            ball(root, (bx, by, bz + size * 0.42), size * 0.16, look.leaf)
    elif kind in ('plume', 'catkin'):
        rnd = random.Random(5)
        ma, mb = mat(a, 0.6, soft=0.2), mat(b, 0.6, soft=0.2)
        stems = ((0, 1.9, 0), (-0.62, 1.35, 1), (0.62, 1.30, 1)) if kind == 'plume' else ((0, 1.5, 0), (-0.55, 0.9, 1), (0.55, 1.1, 1))
        for dx, long, _ in stems:
            for i in range(46):
                t = i / 45
                r = size * (0.30 * (1 - t) + 0.06) if kind == 'plume' else size * 0.26 * math.sin(math.pi * min(0.98, 0.15 + 0.8 * t)) ** 0.6
                an = i * 2.4
                cx = x + dx * size * (0.5 + t * 1.0)
                ball_low(root, (cx + r * math.cos(an), y + r * math.sin(an), z - size * 0.55 + t * long * size * 1.15), size * rnd.uniform(0.09, 0.14), mb if rnd.random() < 0.5 else ma)
    elif kind == 'ivy':
        for i in range(5):
            leaf(root, (x, y, z - size * 0.5 + 0.12 * i), 72 * i * 2 - 90, size * 1.05, size * 0.5, look, lean=62, curl=25)
        heap(root, (x, y, z), size * 0.42, b, a, seed=8, tall=size * 0.5, grain=size * 0.12)


def flower(root, look, at, tall, size, spec, leaves=2, thick=0.05):
    x, y, z = at
    stalk(root, look, at, (x + 0.05, y, z + tall - (size * 0.1)), thick=thick)
    for i in range(leaves):
        s = -1 if i % 2 else 1
        leaf(root, (x, y, z + tall * (0.10 + 0.12 * i)), 90 - s * 82, min(0.62, tall * 0.42), 0.15, look, lean=40, curl=42)
    flower_head(root, look, (x + 0.05, y - 0.04, z + tall), size, spec)


DAISY = dict(kind='open', petals=11, color=('#F3E2C0', '#FFFFFF'), eye='#F7B21B', fluffy=True)
POPPY = dict(kind='open', petals=5, color=('#B51E16', '#FF5B3A'), eye='#2B1512', wide=0.72, eye_size=0.26, fluffy=True)
CORNFLOWER = dict(kind='open', petals=9, rows=2, color=('#3046C8', '#7F9BFF'), eye='#8F5BE8', eye_size=0.28, fluffy=True)
CLOVER = dict(kind='puff', color=('#D84F9A', '#FFB3DA'))
BELLS = dict(kind='bells', color=('#4A5BE0', '#A8B6FF'), count=3)


def lawn(root, look):
    """The tile a decoration stands on: moss in a rim of wax."""
    slab_under(root, look, 1)
    hexa(root, (0, 0, FLOOR - 0.03), RADIUS * 0.80, 0.09, look.moss, top=RADIUS * 0.74, bevel=0.04)
    rnd = random.Random(2)
    for i in range(12):
        a, r = rnd.uniform(0, 6.28), rnd.uniform(0.35, 0.68)
        blade(root, look, (r * math.cos(a), r * math.sin(a) * 0.9, FLOOR), rnd.uniform(0.14, 0.24), math.degrees(a))
    return FLOOR + 0.04


def blade(root, look, at, tall, around, wide=0.035, lean=14):
    petal(root, at, around, tall, wide, '#3F8A2C', tip='#A5D957', lean=lean, curl=30, cup=0.2, material=look.painted, point=1.0, start=0.6, thick=0.012)


def decoration(root, look, which):
    f = lawn(root, look)
    if '-' in which:
        key, slot = which.rsplit('-', 1)
        spec = SEASONS[key]
        if slot == '1':
            flower(root, look, (0, 0, f), 1.0, 0.50, spec)
        else:
            flower(root, look, (0.02, 0.28, f), 1.12, 0.36, spec, leaves=1)
            flower(root, look, (-0.40, -0.05, f), 0.66, 0.33, spec, leaves=1)
            flower(root, look, (0.42, -0.10, f), 0.54, 0.31, spec, leaves=1)
        return
    which = int(which)
    if which == 0:
        flower(root, look, (0.05, 0.05, f), 0.98, 0.46, DAISY)
        flower(root, look, (-0.42, -0.12, f), 0.46, 0.26, DAISY, leaves=0)
    elif which == 1:
        flower(root, look, (0, 0.05, f), 0.95, 0.46, POPPY)
        flower(root, look, (0.44, -0.12, f), 0.45, 0.27, POPPY, leaves=0)
    elif which == 2:
        flower(root, look, (0.0, 0.05, f), 1.05, 0.44, CORNFLOWER)
        flower(root, look, (-0.42, -0.08, f), 0.55, 0.27, CORNFLOWER, leaves=0)
    elif which == 3:
        flower(root, look, (0.0, 0.10, f), 0.82, 0.38, CLOVER, leaves=0)
        for x, y, h in ((-0.42, -0.08, 0.34), (0.44, -0.02, 0.42), (0.12, -0.38, 0.22)):
            clover_leaf(root, look, (x, y, f), h, 0.24)
    elif which == 4:
        flower(root, look, (0, 0.05, f), 1.0, 0.36, BELLS)
    elif which == 5:
        # A bowl of dew.
        hexa(root, (0, 0, f), 0.24, 0.24, look.cream, top=0.18, bevel=0.03, point=False)
        lathe(root, [(0.12, 0.20), (0.46, 0.36), (0.60, 0.62), (0.52, 0.62), (0.42, 0.46), (0, 0.42)], look.cream, at=(0, 0, f), detail=1)
        lathe(root, [(0, 0.57), (0.53, 0.565)], mat('#58BDF5', 0.05, coat=1, glow=0.25), at=(0, 0, f))
        ball(root, (-0.18, 0.12, f + 0.58), (0.14, 0.06, 0.01), look.shine)
        ring(root, (0, 0, f + 0.62), 0.56, 0.045, look.gold)
        for x, y in ((-0.5, -0.3), (0.52, -0.25)):
            ball(root, (x, y, f + 0.06), 0.09, mat('#8AD4FF', 0.05, coat=1, glow=0.25))
    elif which == 6:
        # Pebbles, one on the other.
        z = f
        for i, (x, r, h) in enumerate(((0, 0.54, 0.20), (0.04, 0.41, 0.17), (-0.03, 0.30, 0.14), (0.02, 0.19, 0.11))):
            m = mat(['#A9A6A6', '#C9C2B6', '#98A2AE', '#DDD5C6'][i], 0.5, coat=0.2, bumps=(4, 0.3))
            ball(root, (x, 0, z + h * 0.92), (r, r * 0.86, h), m)
            z += h * 1.72
        ball(root, (-0.45, -0.25, f + 0.06), (0.16, 0.13, 0.09), look.stone)
        clover_leaf(root, look, (0.50, -0.2, f), 0.20, 0.16)
    else:
        # A drop of honey that glows on a bent stalk.
        tube(root, [(-0.28, 0.1, f), (-0.36, 0.1, f + 0.8), (-0.02, 0.05, f + 1.42), (0.26, 0.0, f + 1.24)], 0.06, look.leaf, taper=[1.4, 1.1, 0.9, 0.6])
        leaf(root, (-0.30, 0.1, f + 0.25), 175, 0.55, 0.14, look)
        leaf(root, (-0.32, 0.1, f + 0.40), 10, 0.45, 0.13, look)
        for k in range(5):
            petal(root, (0.26, 0, f + 1.24), 72 * k - 90, 0.26, 0.10, '#6DB33A', tip='#93D048', lean=110, curl=20, material=look.painted)
        drop = mat('#FFAE1F', 0.1, coat=1.0, glow=1.1)
        lathe(root, [(0, 0.42), (0.05, 0.34), (0.16, 0.12), (0.245, -0.10), (0.21, -0.28), (0.10, -0.38), (0, -0.40)], drop, at=(0.26, 0, f + 0.88), sides=40, detail=1)
        ball(root, (0.16, -0.19, f + 0.90), (0.03, 0.02, 0.06), look.shine)


def clover_leaf(root, look, at, tall, size):
    x, y, z = at
    stalk(root, look, at, (x, y, z + tall), 0.03, 0.03)
    for i in range(3):
        a = math.radians(120 * i - 90)
        ball(root, (x + size * 0.62 * math.cos(a), y + size * 0.62 * math.sin(a), z + tall), (size * 0.56, size * 0.56, size * 0.16), look.leaf, turn=(0, 0, 0))


# MARK: Things to clear away, plants of the meadow

def twig(root, look, _):
    bark = wood('#8A5730', '#4E2C14', axis='Z')
    rod(root, (-0.66, -0.12, 0.10), (0.68, 0.22, 0.16), 0.095, bark, tip=0.07)
    rod(root, (-0.06, 0.03, 0.14), (-0.34, 0.36, 0.42), 0.065, bark, tip=0.04)
    rod(root, (0.20, 0.10, 0.14), (0.50, -0.22, 0.20), 0.055, bark, tip=0.035)
    leaf(root, (-0.34, 0.36, 0.42), 120, 0.28, 0.10, look, dry=True)


def pebble(root, look, _):
    for x, y, r, c in ((0.18, 0.10, 0.44, '#A7A19A'), (-0.36, -0.10, 0.30, '#BDB5A8'), (0.42, -0.30, 0.16, '#97938F')):
        ball(root, (x, y, r * 0.42), (r, r * 0.84, r * 0.62), mat(c, 0.6, coat=0.12, bumps=(4, 0.4)), turn=(0, 6, 20))


def dead_leaf(root, look, _):
    g = group(root, (-0.68, -0.14, 0.05), (0, 0, 12))
    petal(g, (0, 0, 0), 0, 1.42, 0.38, '#8F5E2C', tip='#C08A48', lean=74, curl=22, cup=0.35, material=painted(rough=0.7, coat=0.05), point=0.9, start=0.1)
    tube(g, [(0.06, 0, 0.02), (-0.16, -0.02, 0.05)], 0.03, look.wood)


def stone(root, at, size, material, seed, turn=0):
    """A boulder with flat, chunky faces: a ball that `seed` has cut pieces off."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
    for i in range(15):
        a, up_ = i * 2.4 + rnd.uniform(-0.5, 0.5), rnd.uniform(-0.25, 1.0)
        flat = math.sqrt(max(0, 1 - up_ * up_))
        way = Vector((flat * math.cos(a), flat * math.sin(a), up_))
        cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=way * rnd.uniform(0.72, 0.86), plane_no=way, clear_outer=True)
        edges = [e for e in cut['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            bmesh.ops.contextual_create(bm, geom=edges)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    return finish(from_bmesh(bm), material, root, at, turn=(0, 0, turn), bevel=0.035)


def rock(root, look, cells):
    """Too big for a bee to move: one great stone with smaller ones around it, 3 or 4 cells wide."""
    dark, mid, pale = (mat(c, 0.7, coat=0.08, bumps=(5, 0.45)) for c in ('#77747C', '#918D92', '#AFA9A6'))
    if cells == 3:
        stone(root, (0.06, 0.08, 0.50), (1.02, 0.80, 1.02), mid, 4)
        stone(root, (-0.92, -0.10, 0.22), (0.50, 0.44, 0.48), dark, 9, turn=30)
        stone(root, (0.72, -0.62, 0.14), (0.36, 0.32, 0.30), pale, 5)
        moss = [(-0.10, 0.02, 1.36, 0.42), (0.34, 0.06, 1.26, 0.26)]
        grass = [(-0.42, -0.70, 0.42), (1.12, -0.10, 0.36), (-1.28, 0.10, 0.34)]
    else:
        stone(root, (-0.42, 0.24, 0.68), (1.12, 0.92, 1.42), mid, 12)
        stone(root, (0.86, 0.06, 0.40), (0.82, 0.70, 0.84), dark, 7, turn=50)
        stone(root, (0.18, -0.74, 0.20), (0.52, 0.42, 0.44), pale, 3, turn=15)
        stone(root, (-1.36, -0.34, 0.14), (0.36, 0.32, 0.32), pale, 8)
        moss = [(-0.50, 0.14, 1.86, 0.44), (-0.12, 0.16, 1.72, 0.28), (0.92, -0.02, 1.08, 0.34)]
        grass = [(-0.86, -0.76, 0.46), (0.86, -0.70, 0.38), (1.66, 0.0, 0.42), (-1.70, 0.05, 0.36)]
    green = mat('#6F9440', 0.85, bumps=(16, 0.9))
    for i, (x, y, z, r) in enumerate(moss):
        for k in range(5):
            a = k * 2.4 + i
            ball(root, (x + r * 0.5 * math.cos(a), y + r * 0.35 * math.sin(a), z - 0.03 * k), (r * 0.52, r * 0.42, r * 0.20), green, turn=(0, 8 - 16 * (i % 2), 20 * k))
    for x, y, tall in grass:
        for k in (-1, 0, 1):
            blade(root, look, (x + 0.07 * k, y, 0), tall * (1 - 0.2 * abs(k)), 90 - 70 * k, wide=0.05)


def weather(material, fade=0.40, dark=0.60):
    """Takes the shine and most of the color out of it."""
    n = material.node_tree.nodes
    for node in [x for x in n if x.type == 'BSDF_PRINCIPLED']:
        color = node.inputs['Base Color']
        dull = n.new('ShaderNodeHueSaturation')
        dull.inputs['Saturation'].default_value, dull.inputs['Value'].default_value = fade, dark
        if color.is_linked:
            material.node_tree.links.new(color.links[0].from_socket, dull.inputs['Color'])
        else:
            dull.inputs['Color'].default_value = color.default_value
        material.node_tree.links.new(dull.outputs['Color'], color)
        node.inputs['Coat Weight'].default_value = 0
        node.inputs['Emission Strength'].default_value = 0
        node.inputs['Roughness'].default_value = 0.8


# For each chamber that can lie in ruins: its cells, how high it still stands on the left and on the right.
RUINS = {'honeyStores': (4, 1.42, 0.42), 'guardPost': (3, 0.75, 1.75)}


def ruin(root, look, kind):
    """What is left of a chamber: broken off at a slant, faded, with its pieces lying around and moss on top."""
    cells, left, right = RUINS[kind]
    rnd = random.Random(11)
    CHAMBERS[kind][0](root, look, 1)
    bpy.context.view_layer.update()
    seen = bpy.context.evaluated_depsgraph_get()
    wide = 1.3
    for o in [o for o in root.children_recursive if o.type in ('MESH', 'CURVE')]:
        whole = o.evaluated_get(seen)
        bm = bmesh.new()
        bm.from_mesh(whole.to_mesh())
        bm.transform(o.matrix_world)
        material = o.data.materials[0] if o.data.materials else None
        high = (left + right) / 2 + rnd.uniform(-0.16, 0.16)
        lean = Vector(((left - right) / (2 * wide) + rnd.uniform(-0.12, 0.12), rnd.uniform(-0.15, 0.15), 1)).normalized()
        cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, high), plane_no=lean, clear_outer=True)
        edges = [e for e in cut['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            # Hollow and dark inside.
            for face in bmesh.ops.holes_fill(bm, edges=edges)['faces']:
                face.material_index = 1
        smooth = not o.data.polygons or o.data.polygons[0].use_smooth if o.type == 'MESH' else True
        bpy.data.objects.remove(o)
        if bm.verts:
            hollow = [face.material_index == 1 for face in bm.faces]
            mesh = finish(from_bmesh(bm), material, None, smooth=smooth).data
            mesh.materials.append(look.hole)
            for face, is_cut in zip(mesh.polygons, hollow):
                face.material_index = int(is_cut)
        else:
            bm.free()
    for m in list(bpy.data.materials):
        if m.use_nodes:
            weather(m)
    stones = [mat(c, 0.75, bumps=(5, 0.5)) for c in ('#8F7B62', '#A8906E', '#77695A')]
    k = 1.35 if cells == 4 else 1.05
    for i, (x, y, r) in enumerate(((-0.95, -0.62, 0.24), (-0.55, -0.88, 0.17), (0.90, -0.60, 0.28), (0.45, -0.95, 0.15), (1.20, -0.12, 0.18), (-1.25, -0.10, 0.16), (0.15, -0.78, 0.12))):
        stone(root, (x * k, y, 0.24 + r * 0.3), (r, r * 0.85, r * 0.9), stones[i % 3], 20 + i, turn=40 * i)
    beam = wood('#8A6A4A', '#4E3826')
    rod(root, (-0.75 * k, -0.95, 0.30), (0.05 * k, -0.62, 0.62), 0.07, beam, tip=0.05)
    rod(root, (0.72 * k, -0.85, 0.28), (1.05 * k, -0.05, 0.95), 0.065, beam, tip=0.045)
    green = mat('#6F9440', 0.85, bumps=(16, 0.9))
    for x, y, z, r in ((-0.98 * k, -0.30, 0.30, 0.24), (0.62 * k, -0.42, 0.32, 0.20), (0.98 * k, 0.30, 0.30, 0.22)):
        for j in range(4):
            a = j * 2.4
            ball(root, (x + r * 0.6 * math.cos(a), y + r * 0.45 * math.sin(a), z), (r * 0.55, r * 0.45, r * 0.28), green)
    for x, y, tall in ((-1.10, -0.45, 0.42), (0.22, -0.85, 0.36), (1.18, -0.36, 0.44), (-0.20, -0.92, 0.32)):
        for j in (-1, 0, 1):
            blade(root, look, (x * k + 0.07 * j, y, 0.22), tall * (1 - 0.2 * abs(j)), 90 - 70 * j, wide=0.05)



def site(root, look, cells):
    """Foundations: bare ground, string, the first blocks of wax."""
    slab_under(root, look, cells, top=mat('#A8743A', 0.8, bumps=(5, 0.7)), side=look.propolis)
    f = FLOOR
    k = {7: 1.35, 4: 1.0, 3: 0.92}[cells]
    for x, y, layer in ((-0.52, 0.22, 0), (0.42, 0.26, 0), (-0.05, -0.36, 0), (-0.50, 0.22, 1)):
        g = group(root, (x * k, y * k, f + 0.36 * layer * k), scale=k)
        wax_block(g, look, 0, 0, 0, turn=int(x * 20), m=look.wax)
    pegs = [(-1.05, -0.35), (1.05, -0.35), (-1.0, 0.72), (1.0, 0.72)]
    for x, y in pegs:
        rod(root, (x * k, y * k, f), (x * k, y * k, f + 0.42), 0.055, look.wood, sides=14)
        ball(root, (x * k, y * k, f + 0.43), 0.07, look.red)
    for a, b in ((0, 1), (0, 2), (1, 3), (2, 3)):
        p, q = pegs[a], pegs[b]
        tube(root, [(p[0] * k, p[1] * k, f + 0.34), ((p[0] + q[0]) / 2 * k, (p[1] + q[1]) / 2 * k, f + 0.28), (q[0] * k, q[1] * k, f + 0.34)], 0.018, look.white)
    g = group(root, (0.86 * k, -0.42 * k, f + 0.05), (0, 84, 40))
    rod(g, (0, 0, -0.4), (0, 0, 0.32), 0.045, look.wood, sides=14)
    box(g, (0, 0, 0.32), (0.19, 0.10, 0.10), look.iron, bevel=0.03)


def gate(root, look, _):
    """The way in: an arch of coiled wax and a landing board."""
    bm = bmesh.new()
    for i in range(7):
        t0, t1 = -1 + 2 * i / 7 + 0.012, -1 + 2 * (i + 1) / 7 - 0.012
        o = bmesh.new()
        pts = [(t0 * 1.35, -0.15), (t1 * 1.35, -0.15), (t1 * 1.85, -2.25 - 0.08 * (i % 2)), (t0 * 1.85, -2.25 - 0.08 * (i % 2))]
        low = [o.verts.new((x, y, -0.06)) for x, y in pts]
        high = [o.verts.new((x, y, 0.09)) for x, y in pts]
        o.faces.new(high)
        o.faces.new(low[::-1])
        for a in range(4):
            b = (a + 1) % 4
            o.faces.new([low[a], low[b], high[b], high[a]])
        finish(from_bmesh(o), look.deck, root, bevel=0.03, smooth=False)
    bm.free()
    for y, k in ((-0.62, 1.47), (-1.85, 1.77)):
        box(root, (0, y, 0.12), (k, 0.09, 0.05), look.plank, bevel=0.02)
    for s in (-1, 1):
        x = s * 1.80
        hexa(root, (x, 0, 0), 0.74, 0.30, look.propolis, top=0.66, bevel=0.05)
        coils(root, (x, 0, 0.28), lambda t: (0.52 - 0.04 * t, 1.55 * t), 0.13, look.rope, look.deep)
        window(root, look, (x, -0.62, 1.10), 0.17, frame=look.gold)
        petal_roof(root, look, (x, 0, 2.62), 0.62, 0.72, 7, '#FFC93A', '#F08A1A', fringe='#FFF0B8', wide=1.55, lean=104, curl=52)
        lathe(root, [(0.15, 0), (0.09, 0.12), (0.04, 0.32), (0, 0.4)], look.gold, at=(x, 0, 2.55), sides=24)
        rod(root, (s * 1.18, -0.42, 0), (s * 1.18, -0.42, 0.95), 0.05, look.gold, sides=14)
        lantern(root, look, (s * 1.18, -0.42, 1.10), 0.16)
    arc = [(-1.45, 0, 1.35), (-1.05, 0, 2.05), (0, 0, 2.42), (1.05, 0, 2.05), (1.45, 0, 1.35)]
    for dy in (-0.17, 0.17):
        tube(root, [(x, dy, z) for x, _, z in arc], 0.17, look.wax)
    tube(root, [(x, 0, z + 0.17) for x, _, z in arc], 0.15, look.deep)
    for t in (-0.62, -0.32, 0.32, 0.62):
        slab(root, hexagon(0.14), 0.10, look.honey, at=(t * 1.62, -0.34, 2.42 - 0.95 * t * t), bevel=0.02)
    slab(root, hexagon(0.36), 0.16, look.gold, at=(0, -0.34, 2.44), bevel=0.03)
    slab(root, hexagon(0.24), 0.20, look.honey, at=(0, -0.34, 2.44), bevel=0.03)


def plant(root, look, which):
    which = int(which)
    rnd = random.Random(which)
    if which in (0, 1, 2):
        spec, tall, size = [(DAISY, 2.75, 0.74), (POPPY, 2.35, 0.78), (CORNFLOWER, 2.95, 0.66)][which]
        flower(root, look, (0, 0, 0), tall, size, spec, leaves=0, thick=0.075)
        for s, h in ((-1, 0.20), (1, 0.36)):
            leaf(root, (0.02, 0, tall * h), 90 - s * 80, 0.95, 0.24, look, lean=35, curl=48)
    elif which == 3:
        for x, y, h in ((-0.58, 0.1, 0.80), (0.55, 0.0, 0.98), (0.0, 0.2, 1.5)):
            clover_leaf(root, look, (x, y, 0), h, 0.40)
    elif which in (4, 5):
        for x, h in ([(-20, 40), (-10, 62), (0, 78), (11, 58), (21, 42)] if which == 4 else [(-14, 26), (-5, 40), (5, 36), (14, 24)]):
            for k in range(2):
                blade(root, look, (x / 40 * 0.6 + 0.08 * k, 0.12 * k, 0), h / 34 * rnd.uniform(0.85, 1.05), (0 if x > 0 else 180) + rnd.uniform(-25, 25), wide=0.10, lean=6)
    elif which == 6:
        flower(root, look, (0, 0, 0), 2.2, 0.56, BELLS, leaves=0, thick=0.07)
        for s in (-1, 1):
            leaf(root, (0, 0, 0.1), 90 - s * 78, 1.2, 0.17, look, lean=14, curl=40)
    else:
        for x, y, r, c in ((0.22, 0.60, 0.60, '#A7A19A'), (-0.52, 0.42, 0.40, '#BDB5A8'), (0.60, 0.18, 0.20, '#97938F')):
            ball(root, (x, y, r * 0.45), (r, r * 0.84, r * 0.66), mat(c, 0.6, coat=0.12, bumps=(4, 0.4)), turn=(0, 6, 20))
        for x, a in ((-0.95, 170), (0.95, 10), (-0.1, 200)):
            blade(root, look, (x * 0.9, 0.5, 0), 0.6, a, wide=0.07)


def scaffold(root, look, which):
    """Poles, planks and rope around a chamber being worked on: cells-height, in points."""
    cells, tall = (int(v) for v in which.split('-'))
    tall = up(tall)
    k = {7: 2.42, 4: 1.62, 3: 1.42}[cells]
    corners = [(k * math.cos(math.radians(a)), k * 0.92 * math.sin(math.radians(a)) + (0.1 if cells != 7 else 0)) for a in (0, -60, -120, 180)]
    pole = wood('#D9A757', '#9A6A2C')
    floors = max(1, round(tall / 1.25))
    step = tall / floors
    for x, y in corners:
        rod(root, (x, y, 0), (x, y, tall + 0.25), 0.075, pole, sides=16)
        for i in range(floors):
            ring(root, (x, y, step * (i + 1)), 0.09, 0.035, look.white)
    for (x0, y0), (x1, y1) in zip(corners, corners[1:]):
        for i in range(floors):
            z = step * (i + 1)
            long = math.hypot(x1 - x0, y1 - y0)
            g = group(root, ((x0 + x1) / 2, (y0 + y1) / 2, z), (0, 0, math.degrees(math.atan2(y1 - y0, x1 - x0))))
            box(g, (0, 0, 0), (long / 2 + 0.10, 0.10, 0.045), look.plank, bevel=0.02)
            a, b = (0, 1) if i % 2 else (1, 0)
            rod(root, (x0, y0, z - step * a), (x1, y1, z - step * b), 0.032, look.rope, sides=12)


def make(root, look, kind, rest):
    """Models it and returns its canvas."""
    table = {'wall': wall, 'decoration': decoration, 'twig': twig, 'pebble': pebble, 'leaf': dead_leaf, 'rock': rock, 'ruin': ruin, 'site': site, 'gate': gate, 'plant': plant, 'scaffold': scaffold}
    table[kind](root, look, int(rest) if kind in ('wall', 'site', 'rock') else rest)
    if kind in ('site', 'rock'):
        return CANVAS[int(rest)]
    if kind == 'ruin':
        return CANVAS[RUINS[rest][0]]
    if kind == 'scaffold':
        return CANVAS[int(rest.split('-')[0])]
    if kind == 'gate':
        return CANVAS[7]
    return PLANT if kind == 'plant' else CANVAS[1]
