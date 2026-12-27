"""Puts rendered pictures into the app's asset catalog: python install.py RENDERS

Also prints how high each chamber rises, for `HiveStructureArt.height`."""
import json
import os
import sys
import imagequant
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__))
catalog = os.path.join(here, '../../Unreel/Assets.xcassets/Buildings')
source = sys.argv[1]
ROCKS = {'3': (200, 62), '4': (220, 76)}
CHAMBERS = {'queensChamber': (320, 80), 'broodNursery': (220, 76), 'nectarCells': (200, 62), 'ripeningGallery': (220, 76),
            'honeyStores': (220, 76), 'waxWorks': (220, 76), 'pollenPantry': (200, 62), 'guardPost': (200, 62)}
info = {'author': 'xcode', 'version': 1}


def asset(name):
    kind = name.split('-')[0]
    return ('structure-' if kind in CHAMBERS or kind in ('wall', 'decoration') else 'hive-') + name


def write(path, what):
    with open(path, 'w') as f:
        json.dump(what, f, indent=2)


os.makedirs(catalog, exist_ok=True)
write(f'{catalog}/Contents.json', {'info': info})
heights = {}
for file in sorted(os.listdir(source)):
    name = file[:-4]
    image = Image.open(f'{source}/{file}')
    folder = f'{catalog}/{asset(name)}.imageset'
    os.makedirs(folder, exist_ok=True)
    # A palette of its own for each picture makes it a third as large, with no difference to see.
    imagequant.quantize_pil_image(image, dithering_level=1.0, max_colors=256).save(f'{folder}/{asset(name)}.png', optimize=True)
    write(f'{folder}/Contents.json', {'images': [{'filename': f'{asset(name)}.png', 'idiom': 'universal'}], 'info': info})
    kind, _, level = name.partition('-')
    if kind in CHAMBERS:
        width, foot = CHAMBERS[kind]
        box = image.getchannel('A').point(lambda v: 255 if v > 60 else 0).getbbox()
        heights.setdefault(kind, {})[int(level)] = round((image.height - box[1]) * width / image.width - foot)
    if kind in ('rock', 'ruin'):
        width, foot = ROCKS[level] if kind == 'rock' else CHAMBERS[level]
        box = image.getchannel('A').point(lambda v: 255 if v > 60 else 0).getbbox()
        print(name, round((image.height - box[1]) * width / image.width - foot), '(HiveStructureArt.obstacleHeight)')
for kind, levels in heights.items():
    print(kind, [levels[k] for k in sorted(levels)])
