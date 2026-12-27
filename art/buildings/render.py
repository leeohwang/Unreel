"""Renders the buildings to PNG. See README.md.

    python render.py OUT names... [--scale 3] [--samples 64]

Names: queensChamber-3 (a chamber and its level), wall-0 to wall-63, decoration-0 to -7,
decoration-crocus-1, twig, pebble, leaf, rock-3, rock-4, ruin-honeyStores, ruin-guardPost, gate, site-7, site-4, site-3, plant-0 to plant-7.
"""
import os
import sys
import time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from chambers import *
import extras
from PIL import Image, ImageFilter

args = sys.argv[1:]


def option(name, usual):
    if name in args:
        i = args.index(name)
        value = args[i + 1]
        del args[i:i + 2]
        return type(usual)(value)
    return usual


scale, samples = option('--scale', 3.0), option('--samples', 64)
out, names = args[0], args[1:]
os.makedirs(out, exist_ok=True)


def outlined(im, points=0.9):
    """The same thin dark edge the bees have."""
    width = max(3, round(points * scale) * 2 + 1)
    solid = im.getchannel('A').filter(ImageFilter.MaxFilter(width)).filter(ImageFilter.GaussianBlur(scale * 0.25))
    edge = Image.new('RGBA', im.size, (58, 28, 10, 0))
    edge.putalpha(solid.point(lambda v: round(v * 0.85)))
    return Image.alpha_composite(edge, im)


for name in names:
    began = time.time()
    root = reset()
    look = Look()
    kind, _, rest = name.partition('-')
    if kind in CHAMBERS:
        make, cells = CHAMBERS[kind]
        make(root, look, int(rest))
        canvas = CANVAS[cells]
    else:
        canvas = extras.make(root, look, kind, rest)
    stage(*canvas, scale=scale)
    path = f'{out}/{name}.png'
    shoot(path, samples)
    outlined(Image.open(path).convert('RGBA')).save(path)
    print('DONE', name, round(time.time() - began), flush=True)
