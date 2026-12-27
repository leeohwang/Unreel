# The bees

Every character in the hive is a 3D model made in code and rendered with Blender's Cycles.
Nothing here ships in the app; only the pictures do.

- `kit.py`: materials, fuzz, simple solids, and the body, face and wings all bees share
- `bees.py`: one function per character, dressing that body for its job
- `cast.py`: characters with a body of their own (Builder, Guard, Drone), and the clay, hands,
  eyes and wings they are made with. This is the standard for the others, one by one
- `render.py`: takes the pictures
- `install.py`: copies them into `Unreel/Assets.xcassets/Bees`

To change one, edit its function, then (Python 3.13):

    pip install bpy pillow
    python render.py out guard --samples 72
    python install.py out

`python render.py out wings` renders the shared wings. The intro's characters (`hunee`,
`hunee_alarmed`, `buzzkill`, `buzzkill_beaten`) are rendered with `--size 652`, the `face`
icon with `--size 256`.

The rule for a character: one idea, a body no other bee has, caught in the middle of doing
something. `render.py` also writes `NAME-shape.png`, her black shape without hat or tools.
If you can't tell from that who she is, change the body or the pose, not the details.

If the camera in `studio()` or `WING_ROOT` in `kit.py` changes, the feet and wing roots in
`HiveTextures.swift` have to change with it.
