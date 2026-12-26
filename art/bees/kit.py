"""Building blocks for the bees: materials, fuzz, simple solids and the bee body itself.

A bee stands on z = 0 and looks along -y. Her right hand is at -x. Every bee has her chest
at the same height, so one pair of wings fits them all (see WING_ROOT).
"""
import math
import bpy
import bmesh
from mathutils import Matrix, Vector

CHEST = 1.52
WING_ROOT = Vector((0, 0.42, CHEST + 0.16))


def lin(color):
    """'#RRGGBB' to linear rgba."""
    h = color.lstrip('#')
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1)


# MARK: Scene

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = bpy.data.objects.new('root', None)
    bpy.context.scene.collection.objects.link(root)
    return root


def link(obj, parent=None):
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def group(parent, at=(0, 0, 0), turn=(0, 0, 0), scale=1.0):
    """An empty to hang a prop on. `turn` in degrees."""
    e = link(bpy.data.objects.new('group', None), parent)
    e.location = at
    e.rotation_euler = [math.radians(a) for a in turn]
    e.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    return e


# MARK: Materials

def mat(color, rough=0.5, metal=0.0, coat=0.0, soft=0.0, glass=0.0, alpha=1.0, glow=0.0, bumps=None):
    m = bpy.data.materials.new('m')
    m.use_nodes = True
    n = m.node_tree.nodes['Principled BSDF']
    n.inputs['Base Color'].default_value = lin(color)
    n.inputs['Roughness'].default_value = rough
    n.inputs['Metallic'].default_value = metal
    n.inputs['Coat Weight'].default_value = coat
    n.inputs['Coat Roughness'].default_value = 0.08
    n.inputs['Subsurface Weight'].default_value = soft
    n.inputs['Subsurface Radius'].default_value = (0.12, 0.06, 0.03)
    n.inputs['Transmission Weight'].default_value = glass
    n.inputs['Alpha'].default_value = alpha
    if glow:
        n.inputs['Emission Color'].default_value = lin(color)
        n.inputs['Emission Strength'].default_value = glow
    if bumps:
        size, depth = bumps
        t = m.node_tree
        noise = t.nodes.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = size
        noise.inputs['Detail'].default_value = 4
        bump = t.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value = depth
        bump.inputs['Distance'].default_value = 0.02
        co = t.nodes.new('ShaderNodeTexCoord')
        t.links.new(co.outputs['Object'], noise.inputs['Vector'])
        t.links.new(noise.outputs['Fac'], bump.inputs['Height'])
        t.links.new(bump.outputs['Normal'], n.inputs['Normal'])
    return m


def fur(stops, axis='Z', low=-1.0, high=1.0, wobble=0.05, shine=0.55):
    """Fuzz colored in bands along an object's axis. `stops`: [(share from low to high, color)]."""
    m = bpy.data.materials.new('fur')
    m.use_nodes = True
    t = m.node_tree
    n = t.nodes['Principled BSDF']
    n.inputs['Roughness'].default_value = shine
    n.inputs['Specular IOR Level'].default_value = 0.25 if shine < 0.4 else 0.04
    co = t.nodes.new('ShaderNodeTexCoord')
    noise = t.nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 9
    sep = t.nodes.new('ShaderNodeSeparateXYZ')
    t.links.new(co.outputs['Object'], sep.inputs[0])
    t.links.new(co.outputs['Object'], noise.inputs['Vector'])

    def math_node(op, a, b=None, c=None):
        k = t.nodes.new('ShaderNodeMath')
        k.operation = op
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                k.inputs[i].default_value = v
            else:
                t.links.new(v, k.inputs[i])
        return k.outputs[0]

    rough_edge = math_node('MULTIPLY_ADD', noise.outputs['Fac'], wobble * 2, -wobble)
    share = math_node('DIVIDE', math_node('SUBTRACT', sep.outputs[axis], low), high - low)
    ramp = t.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.interpolation = 'LINEAR'
    t.links.new(math_node('ADD', share, rough_edge), ramp.inputs[0])
    e = ramp.color_ramp.elements
    keys = []
    for i, (at, color) in enumerate(stops):
        if i:
            keys.append((max(0, at - 0.012), stops[i - 1][1]))
        keys.append((min(1, at + (0.012 if i else 0)), color))
    if len(keys) == 1:
        keys.append((1, keys[0][1]))
    while len(e) < len(keys):
        e.new(0.5)
    for i, (at, color) in enumerate(keys):
        e[i].position = at
        e[i].color = lin(color)
    # Darker at the skin and lighter at the tips, which is what makes it look deep.
    hair = t.nodes.new('ShaderNodeHairInfo')
    tone = t.nodes.new('ShaderNodeMapRange')
    tone.inputs['To Min'].default_value = 1.0 if shine < 0.4 else 0.62
    tone.inputs['To Max'].default_value = 1.30
    t.links.new(hair.outputs['Intercept'], tone.inputs['Value'])
    hsv = t.nodes.new('ShaderNodeHueSaturation')
    t.links.new(ramp.outputs[0], hsv.inputs['Color'])
    t.links.new(tone.outputs[0], hsv.inputs['Value'])
    t.links.new(hsv.outputs[0], n.inputs['Base Color'])
    return m


# MARK: Solids

def finish(obj, material, parent, at=(0, 0, 0), turn=(0, 0, 0), bevel=0.0, smooth=True, detail=0, thick=0.0):
    obj.parent = parent
    obj.location = at
    obj.rotation_euler = [math.radians(a) for a in turn]
    if material:
        obj.data.materials.clear()
        obj.data.materials.append(material)
    if hasattr(obj.data, 'polygons'):
        for p in obj.data.polygons:
            p.use_smooth = smooth
    if thick:
        s = obj.modifiers.new('thick', 'SOLIDIFY')
        s.thickness = thick
        s.offset = 0
    if bevel:
        b = obj.modifiers.new('bevel', 'BEVEL')
        b.width = bevel
        b.segments = 4
        b.limit_method = 'ANGLE'
        b.harden_normals = True
    if detail:
        d = obj.modifiers.new('detail', 'SUBSURF')
        d.levels = d.render_levels = detail
    return obj


def from_bmesh(bm):
    mesh = bpy.data.meshes.new('mesh')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return link(bpy.data.objects.new('part', mesh))


def ball(parent, at, size, material, turn=(0, 0, 0), keep=None, fine=1):
    """An ellipsoid with half axes `size`. `keep(v)`: which part of the unit sphere to keep."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=64 * fine, v_segments=40 * fine, radius=1)
    if keep:
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context='VERTS')
    s = (size,) * 3 if isinstance(size, (int, float)) else size
    bmesh.ops.scale(bm, vec=s, verts=bm.verts)
    return finish(from_bmesh(bm), material, parent, at, turn)


def cut_ball(parent, at, size, material, normal, offset=0.0, turn=(0, 0, 0), thick=0.02):
    """The part of an ellipsoid on the `normal` side of a plane, as a shell with a clean edge."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=64, v_segments=40, radius=1)
    n = Vector(normal).normalized()
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * offset, plane_no=n, clear_inner=True)
    s = (size,) * 3 if isinstance(size, (int, float)) else size
    bmesh.ops.scale(bm, vec=s, verts=bm.verts)
    return finish(from_bmesh(bm), material, parent, at, turn, thick=thick, bevel=min(thick * 0.45, 0.02))


def lathe(parent, profile, material, at=(0, 0, 0), turn=(0, 0, 0), sides=64, thick=0.0, bevel=0.0, smooth=True, squash=1.0, detail=0):
    """Turns [(radius, z)] around the z axis. Six `sides` make comb-shaped things."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / sides), r * squash * math.sin(2 * math.pi * i / sides), z))
                          for i in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            face = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
            face = list(dict.fromkeys(face))
            if len(face) > 2:
                bm.faces.new(face)
    return finish(from_bmesh(bm), material, parent, at, turn, thick=thick, bevel=bevel, smooth=smooth, detail=detail)


def rod(parent, a, b, radius, material, tip=None, sides=32, bevel=0.0):
    """A straight bar from a to b; `tip` is the radius at b."""
    a, b = Vector(a), Vector(b)
    long = (b - a).length
    o = lathe(parent, [(0, 0), (radius, 0), (radius if tip is None else tip, long), (0, long)], material, sides=sides, bevel=bevel,
              smooth=sides > 12)
    if sides > 12 and not bevel:
        o.modifiers.new('edge', 'EDGE_SPLIT').split_angle = math.radians(40)
    o.location = a
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = (b - a).to_track_quat('Z', 'Y')
    return o


def tube(parent, points, radius, material, taper=None, closed=False, flat=1.0):
    """A smooth hose through the points. `taper`: a radius factor for each point."""
    c = bpy.data.curves.new('tube', 'CURVE')
    c.dimensions = '3D'
    c.bevel_depth = radius
    c.bevel_resolution = 6
    c.resolution_u = 16
    c.use_fill_caps = True
    s = c.splines.new('BEZIER')
    s.bezier_points.add(len(points) - 1)
    s.use_cyclic_u = closed
    for i, p in enumerate(points):
        b = s.bezier_points[i]
        b.co = p
        b.handle_left_type = b.handle_right_type = 'AUTO'
        b.radius = taper[i] if taper else 1
    o = link(bpy.data.objects.new('tube', c), parent)
    c.materials.append(material)
    o.scale = (1, 1, flat)
    return o


def box(parent, at, size, material, turn=(0, 0, 0), bevel=0.03):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    return finish(from_bmesh(bm), material, parent, at, turn, bevel=bevel)


def slab(parent, outline, depth, material, at=(0, 0, 0), turn=(0, 0, 0), bevel=0.02):
    """A flat shape drawn in x and z, `depth` thick along y."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -depth / 2, z)) for x, z in outline]
    back = [bm.verts.new((x, depth / 2, z)) for x, z in outline]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new([front[j], front[i], back[i], back[j]])
    return finish(from_bmesh(bm), material, parent, at, turn, bevel=bevel, smooth=False)


def ring(parent, at, radius, thick, material, turn=(0, 0, 0), squash=1.0):
    pts = [(radius * math.cos(a), radius * squash * math.sin(a), 0) for a in [i * math.pi / 6 for i in range(12)]]
    g = group(parent, at, turn)
    tube(g, pts, thick, material, closed=True)
    return g


def hexagon(radius, turn=30):
    return [(radius * math.cos(math.radians(turn + 60 * i)), radius * math.sin(math.radians(turn + 60 * i))) for i in range(6)]


def heart(size):
    pts = []
    for i in range(40):
        t = 2 * math.pi * i / 40
        pts.append((size * 16 * math.sin(t) ** 3 / 17, size * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17))
    return pts


# MARK: Fuzz

def fuzz(obj, length, count=5000, where=None, kids=10, thick=0.009, curl=0.0, droop=0.15, seed=1):
    """Grows fuzz on an object. `where(v)` gives how long it is (0...1) at a point of the mesh."""
    if where:
        g = obj.vertex_groups.new(name='fuzz')
        for v in obj.data.vertices:
            w = max(0, min(1, where(v.co)))
            if w > 0:
                g.add([v.index], w, 'REPLACE')
    obj.modifiers.new('fuzz', 'PARTICLE_SYSTEM')
    system = obj.particle_systems[0]
    system.seed = seed
    if where:
        system.vertex_group_density = 'fuzz'
        system.vertex_group_length = 'fuzz'
    p = system.settings
    p.type = 'HAIR'
    p.count = count
    p.hair_length = length
    p.hair_step = 4
    p.use_advanced_hair = True
    p.normal_factor = 0.02
    p.object_align_factor = (0, 0, -droop * 0.05)
    p.brownian_factor = 0.012
    p.child_type = 'INTERPOLATED'
    p.rendered_child_count = kids * 2
    p.child_length = 1
    p.child_length_threshold = 0
    p.clump_factor = 0.35
    p.roughness_1 = 0.02 * length / 0.1
    p.roughness_2 = 0.03 * length / 0.1
    p.root_radius = thick * 100 / 100
    p.tip_radius = thick * 0.15
    p.radius_scale = 1
    p.display_step = p.render_step = 4
    return obj


# MARK: The bee

class Bee:
    """The body every bee shares. Subtle changes of build come from the arguments."""

    def __init__(self, root, coat='#F4A91C', dark='#2A1A12', ruff='#F7CF76', skin='#F2B33C', limbs='#2A1A12', eye='#6B3A12',
                 belly=(0.50, 0.47, 0.72), chest=(0.50, 0.44, 0.44), head=(0.62, 0.54, 0.56), bands=3, sting=True,
                 ruff_length=0.17, ruff_from=None, coat_length=0.07, head_z=2.40, head_scale=1.10, tail_turn=24, feet=None, fuzzy_head=0.09, hatted=False, shiny=False):
        self.root = root
        self.limb = mat(limbs, 0.35, coat=0.3)
        self.dark = mat(dark, 0.4)
        self.skin = mat(skin, 0.42, soft=0.25, coat=0.1)
        self.head_size = Vector(head)
        self.coat, self.shiny = coat, shiny

        # The striped abdomen hangs down behind the legs.
        self.tail = group(root, (0, 0.16, CHEST - 0.30), (tail_turn, 0, 0))
        a, b, long = belly
        shape = []
        for i in range(33):
            t = i / 32
            # Fullest a little above the middle, narrowing to a point.
            r = math.sin(math.pi * min(1, t * 0.93 + 0.05)) ** 0.62 * (1 - 0.30 * t ** 2.4)
            shape.append((max(r, 0.0) * a if 0 < i < 32 else 0, -t * long * 1.62))
        self.belly = lathe(self.tail, shape, None, squash=b / a)
        end = -long * 1.62
        self.belly_end = end
        stops, at = [(0, dark)], 0.10
        step = 0.86 / bands
        for _ in range(bands):
            stops += [(at, coat), (at + step * 0.52, dark)]
            at += step
        self.belly.data.materials.append(fur([(1 - s, c) for s, c in []] or flip(stops), low=end, high=0, wobble=0.012 if shiny else 0.03,
                                             shine=0.22 if shiny else 0.55))
        if not shiny:
            fuzz(self.belly, coat_length, 7000, kids=8, droop=0.5, seed=3)
        if sting:
            lathe(self.tail, [(0.085, 0.10), (0.05, 0.0), (0.0, -0.20)], self.dark, at=(0, 0, end))

        # The chest with its thick ruff.
        self.chest = ball(root, (0, 0.05, CHEST), chest, fur([(0, ruff)], shine=0.25 if shiny else 0.55))
        self.chest_size = Vector(chest)
        if not shiny and ruff_length > 0:
            where = None
            if ruff_from is not None:
                # Under a coat only the collar shows.
                where = lambda v: 1 if v.z / chest[2] > ruff_from else 0
            fuzz(self.chest, ruff_length, 6000, where=where, kids=9, droop=0.5, seed=5)

        # The head: a bare face with fuzz around it.
        self.head = group(root, (0, -0.10, head_z), scale=head_scale)
        self.skull = ball(self.head, (0, 0, 0), head, self.skin)
        if fuzzy_head and not shiny:
            hood = ball(self.head, (0, 0.015, 0), [s * 1.0 for s in head], fur([(0, coat)]))
            hx, hy, hz = head

            def cover(v):
                x, y, z = v.x / hx, v.y / hy, v.z / hz
                # Everything but the face: an oval opening in front.
                open_face = (x / 0.86) ** 2 + ((z + 0.12) / 0.80) ** 2
                w = 1 if y > 0 else min(1, max(0, (open_face - 0.86) * 3))
                if hatted and z > 0.25:
                    w = 0
                return w
            fuzz(hood, fuzzy_head, 5000, where=cover, kids=9, droop=0.1, seed=7)
        self.eye_color = eye
        self.brow = mat(dark, 0.6)

        # Legs, with shoes if she has any.
        self.feet = []
        shoe = feet or self.limb
        for s in (-1, 1):
            hip, knee, foot = (s * 0.17, 0.02, CHEST - 0.36), (s * 0.33, -0.14, 0.62), (s * 0.27, -0.04, 0.13)
            tube(root, [hip, knee, foot], 0.062, self.limb, taper=[1.25, 1.0, 0.8])
            self.feet.append(ball(root, (s * 0.28, -0.12, 0.10), (0.125, 0.21, 0.10), shoe))

    # MARK: Face

    def on_face(self, x, z, out=0.0):
        """The point on the front of the head at x, z."""
        a, b, c = self.head_size
        y = -b * math.sqrt(max(0.0, 1 - (x / a) ** 2 - (z / c) ** 2))
        n = Vector((x / a ** 2, y / b ** 2, z / c ** 2)).normalized()
        return Vector((x, y, z)) + n * out

    def eyes(self, size=0.215, apart=0.235, z=0.05, lids=52, slant=0.0, look=(6, 0), iris=0.62, pupil=0.36, white='#FFFDF6', lower=None, lid=None):
        """`lids`: 90 is wide open, 0 half closed, -90 shut. `slant`: above 0 is cross. `look`: degrees right and up."""
        lid_mat = mat(lid, 0.45, soft=0.2) if lid else self.skin
        for s in (-1, 1):
            p = self.on_face(s * apart, z, -size * 0.42)
            ball(self.head, p, (size, size, size * 1.12), eye_material(self.eye_color, iris, pupil, white, size),
                 turn=(look[1], 0, look[0]))
            b = math.radians(lids)
            cut_ball(self.head, p, (size * 1.07, size * 1.07, size * 1.19), lid_mat, (-s * slant, math.sin(b), math.cos(b)), thick=0.03)
            if lower is not None:
                b = math.radians(lower)
                cut_ball(self.head, p, (size * 1.06, size * 1.06, size * 1.18), lid_mat, (0, math.sin(b), -math.cos(b)), thick=0.03)
            if lids <= -40:
                # Shut: a lash line along the bottom of the lid.
                pts = []
                for t in (-1, -0.5, 0, 0.5, 1):
                    n = Vector((0.80 * t, 0, -0.42 + 0.30 * t * t))
                    n.y = -math.sqrt(max(0.05, 1 - n.x ** 2 - n.z ** 2))
                    pts.append(p + Vector((n.x, n.y, n.z * 1.12)) * size * 1.10)
                tube(self.head, pts, size * 0.075, self.brow, taper=[0.5, 1, 1.1, 1, 0.5])
            else:
                # A drawn catchlight, so the eyes stay alive at any size.
                q = p + Vector((-0.30 + look[0] / 90, -0.93, 0.40)).normalized() * size * 1.02
                ball(self.head, q, size * 0.17, mat('#FFFFFF', 0.3, glow=1.4))

    def brows(self, z=0.33, apart=0.25, tilt=0, width=0.16, thick=0.042, color=None, arch=0.05, fluffy=False):
        """`tilt` above 0 is cross, below 0 is worried."""
        m = mat(color, 0.7) if color else self.brow
        for s in (-1, 1):
            pts = []
            for t in (-1, 0, 1):
                x = s * apart + t * width
                up = arch * (1 - t * t) + s * t * tilt
                pts.append(self.on_face(x, z + up, 0.045))
            o = tube(self.head, pts, thick, m, taper=[0.6, 1.15, 0.6])
            if fluffy:
                for t in (-0.8, -0.4, 0, 0.4, 0.8):
                    x = s * apart + t * width
                    b = ball(self.head, self.on_face(x, z + arch * (1 - t * t) + s * t * tilt, 0.05), (0.055, 0.045, 0.05), m)
                    fuzz(b, 0.06, 260, kids=6, seed=11)

    def smile(self, width=0.17, z=-0.27, curve=0.07, lean=0.0, thick=0.02, color='#3A1710'):
        pts = [self.on_face(width * t, z + curve * t * t + lean * t, 0.004) for t in (-1, -0.5, 0, 0.5, 1)]
        tube(self.head, pts, thick, mat(color, 0.5), taper=[0.5, 1, 1.1, 1, 0.5])

    def grin(self, width=0.19, z=-0.26, depth=0.15, teeth=True, tongue=True):
        """An open, laughing mouth."""
        def mouth(scale, out, material, top=0.0, low=1.0):
            bm = bmesh.new()
            rows, cols = 10, 24
            grid = []
            for r in range(rows + 1):
                v = top + (low - top) * r / rows
                row = []
                for c in range(cols + 1):
                    u = c / cols * 2 - 1
                    drop = v * math.sqrt(max(0, 1 - u * u)) * depth
                    row.append(bm.verts.new(self.on_face(u * width * scale, z + 0.05 * u * u - drop * scale, out)))
                grid.append(row)
            for r in range(rows):
                for c in range(cols):
                    bm.faces.new([grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]])
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
            finish(from_bmesh(bm), material, self.head)
        mouth(1.0, 0.006, mat('#4A1512', 0.5))
        if tongue:
            mouth(0.80, 0.010, mat('#E0685C', 0.4), top=0.62, low=0.98)
        if teeth:
            mouth(0.90, 0.012, mat('#FFFBEF', 0.25), top=0.02, low=0.36)

    def cheeks(self, color='#F0784A', size=0.085, z=-0.17, x=0.40):
        for s in (-1, 1):
            o = ball(self.head, self.on_face(s * x, z, -0.012), (size, 0.03, size * 0.7), mat(color, 0.6, alpha=0.55))
            o.rotation_euler = (0, 0, s * math.radians(42))

    def feelers(self, lean=0.0, spread=0.20, high=0.40, start=0.42, color=None, droop=0.0, tip=0.062):
        m = mat(color, 0.35) if color else self.limb
        for s in (-1, 1):
            a = Vector((s * spread * 0.75, -0.12, start))
            b = a + Vector((s * 0.05 + lean * 0.4, -0.04, high * 0.65))
            c = a + Vector((s * (0.20 + droop) + lean, -0.18, high - droop))
            tube(self.head, [a, b, c], 0.026, m)
            ball(self.head, c, tip, m)

    # MARK: Arms

    def arm(self, side, elbow, hand, sleeve=None, glove=None, thick=0.066, cuff=None, fist=0.105):
        """`side` -1 is her right arm. Points are in the bee's own space."""
        shoulder = Vector((side * self.chest_size.x * 0.80, -0.06, CHEST + 0.10))
        tube(self.root, [shoulder, elbow, hand], thick, sleeve or self.limb, taper=[1.25, 1.05, 0.9])
        glove = glove or self.limb
        h = Vector(hand)
        way = (h - Vector(elbow)).normalized()
        ball(self.root, h + way * 0.03, fist, glove)
        # A thumb, so the hand holds things.
        ball(self.root, h + way * 0.05 + Vector((-side * 0.07, -0.05, 0.05)), fist * 0.48, glove)
        if cuff:
            g = group(self.root, h - way * 0.09)
            g.rotation_mode = 'QUATERNION'
            g.rotation_quaternion = way.to_track_quat('Z', 'Y')
            ring(g, (0, 0, 0), thick * 1.15, 0.035, cuff)

    # MARK: Clothes

    def scarf(self, color, ends=True, z=CHEST + 0.37, r=0.36, thick=0.095, wind=1.0):
        m = mat(color, 0.8, bumps=(38, 0.35))
        g = group(self.root, (0, -0.03, z), (8, 0, 0))
        tube(g, [(r * math.cos(a), r * 0.94 * math.sin(a), 0.02 * math.sin(3 * a)) for a in [i * math.pi / 5 for i in range(10)]],
             thick, m, closed=True)
        if ends:
            for k, (dx, dz) in enumerate([(-0.10, 0.03), (0.06, -0.12)]):
                pts = [(-0.28, 0.16, 0.0), (-0.55 * wind, 0.42, 0.06 + dz), (-0.85 * wind + dx, 0.62, -0.04 + dz), (-1.12 * wind + dx, 0.80, 0.10 + dz)]
                ribbon(g, pts, 0.10, m)
        return m

    def vest(self, material, low=-0.55, size=1.10, gap=None, trim=None):
        """A close coat over the chest."""
        a, b, c = [s * size for s in self.chest_size]
        o = ball(self.root, (0, 0.05, CHEST - 0.02), (a, b, c), material, keep=lambda v: v.z > low * 0.98 - 0.02 and v.z < 0.80)
        o.modifiers.new('thick', 'SOLIDIFY').thickness = 0.03
        if trim:
            for z, s in ((low, 1), (0.79, 1)):
                r = math.sqrt(1 - z * z)
                ring(self.root, (0, 0.05, CHEST - 0.02 + z * c), r * a * 1.01, 0.032, trim, squash=b / a)
        return (a, b, c)


def flip(stops):
    """Bands counted from the top, for a ramp that runs from the bottom."""
    edges = [s for s, _ in stops] + [1]
    out = []
    for i in range(len(stops) - 1, -1, -1):
        out.append((1 - edges[i + 1], stops[i][1]))
    return out


def ribbon(parent, points, width, material):
    """A flat strip of cloth along the points, wide along z."""
    c = tube(parent, points, 0.02, material)
    c.data.bevel_depth = 0
    c.data.extrude = width
    c.data.twist_mode = 'Z_UP'
    s = c.modifiers.new('thick', 'SOLIDIFY')
    s.thickness = 0.03
    return c


def eye_material(color, iris, pupil, white, size):
    m = bpy.data.materials.new('eye')
    m.use_nodes = True
    t = m.node_tree
    n = t.nodes['Principled BSDF']
    n.inputs['Roughness'].default_value = 0.06
    n.inputs['Coat Weight'].default_value = 0.6
    co = t.nodes.new('ShaderNodeTexCoord')
    sep = t.nodes.new('ShaderNodeSeparateXYZ')
    t.links.new(co.outputs['Object'], sep.inputs[0])
    flat = t.nodes.new('ShaderNodeCombineXYZ')
    t.links.new(sep.outputs['X'], flat.inputs[0])
    t.links.new(sep.outputs['Z'], flat.inputs[1])
    far = t.nodes.new('ShaderNodeVectorMath')
    far.operation = 'LENGTH'
    t.links.new(flat.outputs[0], far.inputs[0])
    share = t.nodes.new('ShaderNodeMath')
    share.operation = 'DIVIDE'
    t.links.new(far.outputs['Value'], share.inputs[0])
    share.inputs[1].default_value = size
    ramp = t.nodes.new('ShaderNodeValToRGB')
    t.links.new(share.outputs[0], ramp.inputs[0])
    base = lin(color)
    bright = tuple(min(1, c * 2.6 + 0.02) for c in base[:3]) + (1,)
    keys = [(0, (0.006, 0.004, 0.004, 1)), (pupil, (0.006, 0.004, 0.004, 1)), (pupil + 0.02, base), (iris - 0.07, bright),
            (iris - 0.03, tuple(c * 0.25 for c in base[:3]) + (1,)), (iris, lin(white)), (1, lin(white))]
    e = ramp.color_ramp.elements
    while len(e) < len(keys):
        e.new(0.5)
    for i, (at, c) in enumerate(keys):
        e[i].position = at
        e[i].color = c
    t.links.new(ramp.outputs[0], n.inputs['Base Color'])
    return m


# MARK: Wings

def wing_material(tint):
    m = bpy.data.materials.new('wing')
    m.use_nodes = True
    n = m.node_tree.nodes['Principled BSDF']
    n.inputs['Base Color'].default_value = lin(tint)
    n.inputs['Roughness'].default_value = 0.12
    n.inputs['Alpha'].default_value = 1
    n.inputs['Emission Color'].default_value = lin(tint)
    n.inputs['Emission Strength'].default_value = 0.45
    return m


def wing(root, side, tint='#8CCBF5', vein='#5E7486', scale=1.0, turn=0, lower=True, sharp=0.0, ragged=False, flat=False):
    """One side's two wings, spread up and back from WING_ROOT."""
    film, rib = wing_material(tint), mat(vein, 0.5)
    for k, (long, wide, tilt) in enumerate([(1.45, 0.50, 34), (0.98, 0.38, 74)][: 2 if lower else 1]):
        g = group(root, WING_ROOT + Vector((side * 0.12, 0.03 * k, -0.06 * k)), scale=scale)
        g.rotation_euler = (math.radians(-28), math.radians(side * (tilt + turn)), math.radians(side * 14))
        if flat:
            g.location, g.rotation_euler = WING_ROOT, (0, 0, 0)
        edge = []
        for i in range(48):
            t = 2 * math.pi * i / 48
            up = (1 - math.cos(t)) / 2
            bulge = math.sin(t) * (0.35 + 0.65 * up ** (0.9 + sharp)) * wide * (1 - sharp * 0.4)
            notch = 0.10 if ragged and i in (15, 16, 17) else 0
            edge.append((side * bulge * (1 if math.sin(t) * side > 0 else 0.8), up * long - notch))
        slab(g, edge, 0.012, film, bevel=0)
        tube(g, [(x, 0, z) for x, z in edge[::4]], 0.017, rib, closed=True)
        for end in (0.42, 0.0, -0.42):
            tube(g, [(0, 0, 0.05), (end * wide * 0.55, 0, long * 0.45), (end * wide * 1.15, 0, long * (0.88 - abs(end) * 0.25))],
                 0.011, rib, taper=[1.4, 1, 0.5])


# MARK: Rendering

def studio(size=512, tall=4.1, middle=1.69, aspect=1.0, top=False):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 8
    s.cycles.transparent_max_bounces = 12
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = int(size * aspect), size
    s.view_settings.view_transform = 'Standard'
    s.view_settings.look = 'None'
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'

    world = bpy.data.worlds.new('sky')
    s.world = world
    world.use_nodes = True
    back = world.node_tree.nodes.get('Background')
    back.inputs[0].default_value = lin('#FFE9C9')
    back.inputs[1].default_value = 0.62

    def lamp(at, power, size, color, aim=(0, 0, 1.5)):
        light = bpy.data.lights.new('lamp', 'AREA')
        light.energy, light.size, light.color = power, size, lin(color)[:3]
        o = link(bpy.data.objects.new('lamp', light))
        o.location = at
        o.rotation_euler = (Vector(aim) - Vector(at)).to_track_quat('-Z', 'Y').to_euler()

    lamp((-3.6, -4.2, 6.2), 640, 2.2, '#FFF1D8')     # sun, upper left
    lamp((4.5, -4.5, 1.8), 170, 4.0, '#CFE3FF')      # soft fill
    lamp((3.2, 4.0, 4.6), 520, 1.8, '#FFE2B0')       # bright edge from behind
    lamp((-4.0, 3.2, 3.0), 180, 2.0, '#BFD8FF')

    cam = bpy.data.cameras.new('cam')
    cam.type = 'ORTHO'
    cam.ortho_scale = tall * max(1, aspect)
    o = link(bpy.data.objects.new('cam', cam))
    if top:
        o.location, o.rotation_euler = (0, 0, 12), (0, 0, 0)
    else:
        lift = math.radians(12)
        o.location = (0, -12 * math.cos(lift), middle + 12 * math.sin(lift))
        o.rotation_euler = (math.pi / 2 - lift, 0, 0)
    s.camera = o


def shoot(path, samples=64):
    s = bpy.context.scene
    s.cycles.samples = samples
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
