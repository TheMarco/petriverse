"""Turn the rig libraries into independent Blender files with a camera view.

Run after both mesh generators, from the repository root, in background Blender.
Supplying names after -- restricts the pass to those subjects.
"""

import sys
from pathlib import Path
import bpy as b

folder = Path(__file__).resolve().parents[1] / "docs/petriverse-review/rigs"
keys = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
files = (
    [folder / (key + ".blend") for key in keys]
    if keys
    else sorted(folder.glob("*.blend"))
)
for file in files:
    b.ops.wm.read_factory_settings(use_empty=True)
    b.context.preferences.filepaths.save_version = 0
    previous = b.context.scene
    with b.data.libraries.load(str(file), link=False) as (source, dest):
        dest.scenes = source.scenes[:1]
    scene = dest.scenes[0]
    b.context.window.scene = scene
    b.data.scenes.remove(previous)
    (arm,) = [o for o in scene.objects if o.type == "ARMATURE"]
    scene.view_layers[0].objects.active = arm
    arm.select_set(True)
    arm.data.show_names = False
    scene.frame_set(1)
    for area in b.context.screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.region_3d.view_perspective = "CAMERA"
            space.region_3d.view_camera_zoom = 9
            space.overlay.show_overlays = False
            space.shading.color_type = "TEXTURE"
    finished = file.with_suffix(".finished.blend")
    b.ops.wm.save_as_mainfile(filepath=str(finished), compress=True)
    finished.replace(file)
print("FINISHED", len(files), "editable rigs")
