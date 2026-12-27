"""Renders the characters to PNG. See README.md.

    python render.py OUT [names...] [--size 512] [--samples 64]

Body and wings are rendered apart, so the app can beat the wings. For NAME this writes
  NAME-body.png    without wings
  NAME-asleep.png  the same with her eyes shut (bees with a job only)
  NAME.png         with wings, for portraits and lists
The bees in cast.py have wings of their own, NAME-wing-near.png and -far.png, and NAME-shape.png is
their black shape without hat or tools. Their NAME.png is the full action; NAME-body.png is how they fly.
"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bees
import cast
from kit import *
from PIL import Image, ImageChops, ImageDraw, ImageFilter

JOBS = ['nurse', 'builder', 'receiver', 'fanner', 'guard', 'undertaker', 'forager', 'scout', 'drone']
# name: degrees turned to the right, canvas (height over all, middle, width over height), wings
INTRO = dict(aspect=600 / 652, tall=3.95, middle=1.80)
CAST = JOBS + ['queen', 'hunee', 'hunee_alarmed']  # modelled in cast.py, one by one
SOLID = ['fanner']  # wings modelled as thick as the rest of her; the others follow
SPECIAL = {
    'dancer': dict(turn=0, top=True, tall=4.25),
    'face': dict(turn=22, tall=1.85, middle=2.50),
    'wasp': dict(turn=38, wings=dict(tint='#F3D9B0', vein='#5A3A22', sharp=0.9)),
    'buzzkill': dict(turn=-24, wings=dict(tint='#C9CFE0', vein='#3A3D4C', sharp=0.9), **INTRO),
    'buzzkill_beaten': dict(turn=-24, wings=dict(tint='#C9CFE0', vein='#3A3D4C', sharp=0.9, turn=26, ragged=True), **INTRO),
}
FILM = 0.80  # how solid the wings are
args = sys.argv[1:]


def option(name, usual):
    if name in args:
        i = args.index(name)
        value = args[i + 1]
        del args[i:i + 2]
        return type(usual)(value)
    return usual


size, samples = option('--size', 512), option('--samples', 64)
out, names = args[0], args[1:]
os.makedirs(out, exist_ok=True)


def take(path, make, turn=38, wings=None, samples=samples, **view):
    root = reset()
    make(root)
    root.rotation_euler = (0, 0, math.radians(turn))
    studio(size, **view)
    shoot(path, samples)
    return Image.open(path).convert('RGBA')


def hide(top, how, joints=True):
    """Leaves something out of the picture (`visible_camera`), or out of the shadows too (`visible_shadow`)."""
    for o in [top, *top.children_recursive]:
        if joints or 'stays' not in o:
            setattr(o, how, False)


def outlined(im, width=None, keep_off=None):
    """A thin dark edge, so a yellow bee stands out on yellow comb. None inside the circle `keep_off`."""
    width = width or max(3, round(size / 512 * 2) * 2 + 1)
    alpha = im.getchannel('A')
    solid = alpha.filter(ImageFilter.MaxFilter(width)).filter(ImageFilter.GaussianBlur(size / 512 * 0.8))
    edge = Image.new('RGBA', im.size, (52, 26, 10, 0))
    # Only around it: under something see-through it would look like dirt.
    inside = ImageChops.invert(alpha.point(lambda v: min(255, v * 6)).filter(ImageFilter.MinFilter(2 * round(size / 256) + 1)))
    if keep_off:
        x, y, r = (v * size for v in keep_off)
        near = Image.new('L', im.size, 255)
        ImageDraw.Draw(near).ellipse((x - r, y - r, x + r, y + r), fill=0)
        inside = ImageChops.multiply(inside, near.filter(ImageFilter.GaussianBlur(size / 100)))
    edge.putalpha(ImageChops.multiply(solid, inside).point(lambda v: round(v * 0.85)))
    return Image.alpha_composite(edge, im)


def flat_wings(root):
    """Folded back over the body, as seen from above."""
    for side in (-1, 1):
        g = group(root, (side * 0.16, 0.12, 0.7), (-90, 0, 0))
        w = group(g, -WING_ROOT)
        turn = group(g, (0, 0, 0), (0, side * 142, 0), scale=1.15)
        w.parent = turn
        wing(w, side, lower=False, flat=True)


def film(im):
    im.putalpha(im.getchannel('A').point(lambda v: round(v * FILM)))
    return im


def in_one(name):
    """A bee whose wings are solid things, in the same light as her body and throwing their shadow on it."""
    make = getattr(cast, name)
    view = dict(turn=0, **(INTRO if name.startswith('hunee') else {}))

    def shot(path, body=True, wings=(0, 1), **how):
        def build(r):
            made = make(r, **how)
            own = list(r.children)
            for i in (0, 1):
                g = made['sail'](r, i, fold=made['fold'] if how.get('asleep') else 0)
                if not body:
                    # The joint is in the picture of her body; here it only covers the roots of the ribs.
                    for o in g.children_recursive:
                        o.is_holdout = 'stays' in o
                if i not in wings:
                    hide(g, 'visible_camera', joints=not body)
                    if not body:
                        hide(g, 'visible_shadow')
            if not body:
                for c in own:
                    hide(c, 'visible_camera')
            holds.update(made)
        im = take(path, build, **view)
        # A wing grows out of her back, so no line around its root.
        im = outlined(im, keep_off=None if body else (*where(holds['wings'][wings[0]]), 0.085))
        im.save(path)
        return im
    holds = {}
    shot(f'{out}/{name}.png')
    if not name.startswith('hunee'):
        shot(f'{out}/{name}-body.png', wings=(), air=True)
        for i, label in enumerate(('near', 'far')):
            shot(f'{out}/{name}-wing-{label}.png', body=False, wings=(i,), air=True)
            roots(name, label, holds['wings'][i])
        if name in JOBS:
            shot(f'{out}/{name}-asleep.png', wings=(), asleep=True)
    # As a black shape, without hat or tools but with wings: who is it?
    def bare(r):
        made = make(r, bare=True)
        for i in (0, 1):
            made['sail'](r, i)
    shape = take(f'{out}/{name}-shape.png', bare, samples=8, **view)
    black = Image.new('RGBA', shape.size, (0, 0, 0, 0))
    black.putalpha(shape.getchannel('A').point(lambda v: min(255, v * 6)))
    black.save(f'{out}/{name}-shape.png')


def roots(name, label, wing):
    """Where a wing turns, from the left and the bottom of the picture, for HiveTextures.swift."""
    x, y = where(wing)
    print(name, label, round(x, 3), round(1 - y, 3))


def where(wing):
    """The place of a wing's root in the picture, as shares of its width and height from the top left."""
    (x, y, z), lift = wing[:3], math.radians(12)
    return 0.5 + x / 4.1, 0.5 - ((z - 1.69) * math.cos(lift) + y * math.sin(lift)) / 4.1


def own_cast(name):
    make = getattr(cast, name)
    view = dict(turn=0, **(INTRO if name.startswith('hunee') else {}))

    def wings(r, air, pick=(0, 1)):
        for i in pick:
            x, y, z, *rest = holds[air]['wings'][i]
            cast.blade(r, (x, y, z), *rest, bend=holds[air].get('bend', 0), sharp=holds[air].get('sharp', 0), torn=holds[air].get('torn', False))
    holds = {}

    def body(r, air=False, asleep=False):
        holds[air] = make(r, asleep=asleep, air=air)
    whole = outlined(take(f'{out}/{name}.png', body, **view))
    both = film(outlined(take(f'{out}/{name}-wings.png', lambda r: wings(r, False), **view, samples=max(16, samples // 2))))
    os.remove(f'{out}/{name}-wings.png')
    Image.alpha_composite(both, whole).save(f'{out}/{name}.png')
    if not name.startswith('hunee'):  # who only ever stands and talks
        outlined(take(f'{out}/{name}-body.png', lambda r: body(r, air=True), **view)).save(f'{out}/{name}-body.png')
        if name in JOBS:
            outlined(take(f'{out}/{name}-asleep.png', lambda r: body(r, asleep=True), **view)).save(f'{out}/{name}-asleep.png')
        for i, label in enumerate(('near', 'far')):
            path = f'{out}/{name}-wing-{label}.png'
            film(outlined(take(path, lambda r: wings(r, True, (i,)), **view, samples=max(16, samples // 2)))).save(path)
            roots(name, label, holds[True]['wings'][i])
    # The test every one of them has to pass: who is it, as a black shape without hat or tools?
    shape = take(f'{out}/{name}-shape.png', lambda r: make(r, bare=True), **view, samples=4)
    black = Image.new('RGBA', shape.size, (0, 0, 0, 0))
    black.putalpha(shape.getchannel('A').point(lambda v: 255 if v > 90 else 0))
    black.save(f'{out}/{name}-shape.png')


for name in names:
    if name in SOLID:
        in_one(name)
        continue
    if name in CAST:
        own_cast(name)
        continue
    view = dict(SPECIAL.get(name, {}))
    wings = view.pop('wings', {})
    make = getattr(bees, name)
    if name == 'face':
        outlined(take(f'{out}/{name}.png', make, **view), width=2 * round(size / 80) + 1).save(f'{out}/{name}.png')
        continue
    if name == 'dancer':
        body = outlined(take(f'{out}/{name}.png', make, **view))
        both = film(outlined(take(f'{out}/{name}.png', lambda r: flat_wings(r), **view)))
        Image.alpha_composite(body, both).save(f'{out}/{name}.png')
        continue
    body = outlined(take(f'{out}/{name}-body.png', make, **view))
    body.save(f'{out}/{name}-body.png')
    both = film(outlined(take(f'{out}/{name}.png', lambda r: (wing(r, -1, **wings), wing(r, 1, **wings)), samples=max(16, samples // 2), **view)))
    if name == 'wasp':
        both.save(f'{out}/wasp-wings.png')
    Image.alpha_composite(both, body).save(f'{out}/{name}.png')
