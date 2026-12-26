# The buildings

Every building of the hive, the walls, flowers, meadow plants and rubbish are small programs that
model them in Blender, like the bees next door. All of it is original.

- `parts.py`: materials, comb tiles, coiled wax, petals, doors, jars, flowers, and the camera.
- `chambers.py`: the eight chambers, each with five levels.
- `extras.py`: walls, decorations, the seasons' flowers, building sites, scaffolding, the gate, plants.
- `render.py`: makes the PNG files. `install.py`: puts them into `Unreel/Assets.xcassets/Buildings`.

## Making them again

    uv venv --python 3.13 venv && uv pip install --python venv/bin/python bpy pillow imagequant
    venv/bin/python render.py out queensChamber-1 queensChamber-2 wall-9 decoration-crocus-1
    venv/bin/python install.py out

A quick look: `--scale 1.5 --samples 12`. The final pictures use `--scale 3 --samples 32`.
A chamber takes about half a minute on four cores.

## Rules the app depends on

- One unit is 40 points. The camera looks down at the angle of the hive's floor (`HiveLayout.tilt`),
  and the middle of the covered cells sits at the anchor listed in `HiveTextures.swift`.
- The Guard Post's platform has to be at `lookout(level)`: the app stands a guard on it.
- The Ripening Gallery's ledge is where two bees fan (`HiveBees.post`).
- `install.py` prints how high each chamber rises. Copy that to `HiveStructureArt.height`, because
  bubbles, bars and the camera use it.
