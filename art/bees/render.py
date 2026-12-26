"""Renders the characters to PNG. See README.md.

    python render.py OUT [names...] [--size 512] [--samples 64]

Body and wings are rendered apart, so the app can beat the wings. For NAME this writes
  NAME-body.png    without wings
  NAME-asleep.png  the same with her eyes shut (bees with a job only)
  NAME.png         with wings, for portraits and lists
and "wings" writes the pair every bee shares, wing-near.png and wing-far.png.
"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bees
from kit import *
from PIL import Image, ImageFilter

JOBS = ['nurse', 'builder', 'receiver', 'fanner', 'guard', 'undertaker', 'forager', 'scout', 'drone']
# name: degrees turned to the right, canvas (height over all, middle, width over height), wings
INTRO = dict(aspect=600 / 652, tall=3.95, middle=1.80)
SPECIAL = {
    'dancer': dict(turn=0, top=True, tall=4.25),
    'face': dict(turn=22, tall=1.85, middle=2.50),
    'wasp': dict(turn=38, wings=dict(tint='#F3D9B0', vein='#5A3A22', sharp=0.9)),
    'hunee': dict(turn=16, **INTRO), 'hunee_alarmed': dict(turn=16, **INTRO),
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
awake = '--awake' in args
args = [a for a in args if a != '--awake']
out, names = args[0], args[1:]
os.makedirs(out, exist_ok=True)


def take(path, make, turn=38, wings=None, samples=samples, **view):
    root = reset()
    make(root)
    root.rotation_euler = (0, 0, math.radians(turn))
    studio(size, **view)
    shoot(path, samples)
    return Image.open(path).convert('RGBA')


def outlined(im, width=None):
    """A thin dark edge, so a yellow bee stands out on yellow comb."""
    width = width or max(3, round(size / 512 * 2) * 2 + 1)
    alpha = im.getchannel('A')
    solid = alpha.filter(ImageFilter.MaxFilter(width)).filter(ImageFilter.GaussianBlur(size / 512 * 0.8))
    edge = Image.new('RGBA', im.size, (52, 26, 10, 0))
    edge.putalpha(solid.point(lambda v: round(v * 0.85)))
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


for name in names:
    view = dict(SPECIAL.get(name, {}))
    wings = view.pop('wings', {})
    if name == 'wings':
        for side, label in ((-1, 'near'), (1, 'far')):
            film(outlined(take(f'{out}/wing-{label}.png', lambda r: wing(r, side)))).save(f'{out}/wing-{label}.png')
        continue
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
    if name in JOBS and not awake:
        sleeper = outlined(take(f'{out}/{name}-asleep.png', lambda r: make(r, asleep=True), **view))
        sleeper.save(f'{out}/{name}-asleep.png')
