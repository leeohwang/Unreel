# The bees

Every character in the hive is a 3D model made in code and rendered with Blender's Cycles.
Nothing here ships in the app; only the pictures do.

- `kit.py`: materials, fuzz and simple solids, and the plain body the wasps and the icon are built on
- `bees.py`: the wasps, Buzzkill, the dancing scout from above and the face icon
- `cast.py`: the bees. One function per character, each with a body, a pose and a face of her own,
  and the clay, hands, eyes and wings they are made with
- `render.py`: takes the pictures
- `install.py`: copies them into `Unreel/Assets.xcassets/Bees`

To change one, edit its function, then (Python 3.13):

    pip install bpy pillow
    python render.py out guard --samples 72
    python install.py out

The intro's characters (`hunee`,
`hunee_alarmed`, `buzzkill`, `buzzkill_beaten`) are rendered with `--size 652`, the `face`
icon with `--size 256`.

The rule for a character: one idea, a body no other bee has, caught in the middle of doing
something. `render.py` also writes `NAME-shape.png`, her black shape without hat or tools.
If you can't tell from that who she is, change the body or the pose, not the details.

`render.py` prints where the wings turn. If those numbers or the camera in `studio()` change, the
roots and feet in `HiveTextures.swift` have to change with them.

The Undertaker has two more pictures, `undertaker-windup` and `undertaker-swing`: bare hands at a rock
(`AT_ROCK` in cast.py). Render them again whenever the Undertaker changes,
and `builder-swing`, a Builder's mallet down on what she builds, whenever the Builder does.
