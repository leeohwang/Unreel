"""Puts rendered pictures into the app's asset catalog: python install.py RENDERS"""
import json
import os
import sys
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__))
catalog = os.path.join(here, '../../Unreel/Assets.xcassets/Bees')
source = sys.argv[1]
JOBS = ['nurse', 'builder', 'receiver', 'fanner', 'guard', 'undertaker', 'forager', 'scout', 'drone']
names = {f'{j}{part}': f'bee-{j}{part}' for j in JOBS for part in ('', '-body', '-asleep')}
names |= {f'{j}-wing-{side}': f'bee-{j}-wing-{side}' for j in JOBS + ['queen'] for side in ('near', 'far')}
names |= {f'undertaker-{pose}': f'bee-undertaker-{pose}' for pose in ('windup', 'swing')} | {'builder-swing': 'bee-builder-swing'}
names |= {'queen': 'bee-queen', 'queen-body': 'bee-queen-body',
          'face': 'bee-face', 'dancer': 'bee-dancer', 'wasp': 'wasp', 'wasp-body': 'wasp-body', 'wasp-wings': 'wasp-wings',
          'hunee': 'intro-hunee-calm', 'hunee_alarmed': 'intro-hunee-alarmed',
          'buzzkill': 'intro-buzzkill-taunt', 'buzzkill_beaten': 'intro-buzzkill-beaten'}
info = {'author': 'xcode', 'version': 1}
os.makedirs(catalog, exist_ok=True)
with open(f'{catalog}/Contents.json', 'w') as f:
    json.dump({'info': info}, f, indent=2)
for render, asset in names.items():
    if not os.path.exists(f'{source}/{render}.png'):
        print('missing', render)
        continue
    folder = f'{catalog}/{asset}.imageset'
    os.makedirs(folder, exist_ok=True)
    Image.open(f'{source}/{render}.png').save(f'{folder}/{asset}.png', optimize=True)
    with open(f'{folder}/Contents.json', 'w') as f:
        json.dump({'images': [{'filename': f'{asset}.png', 'idiom': 'universal'}], 'info': info}, f, indent=2)
