"""Run in background Blender after finish_rigs.py. Measure the bones used in the motion reel."""

import json
from pathlib import Path
import bpy as b

root = Path(__file__).resolve().parents[1]
rigs = root / "docs/petriverse-review/rigs"
subjects = set(json.loads((root / "prototype/data/creature_films.json").read_text()))
subjects.remove("bacterium")
subjects.update(
    ["copper", "mother", "cell", "centric", "pennate", "ciliate", "pond_amoeba"]
)
lengths = {}
actions = 0
bones = 0
for key in sorted(subjects):
    source = rigs / (key + ".blend")
    b.ops.wm.open_mainfile(filepath=str(source), load_ui=False)
    scene = b.context.scene
    assert scene.camera and scene.camera.name in scene.objects, key
    (arm,) = [o for o in scene.objects if o.type == "ARMATURE"]
    lengths[key] = {bone.name: round(bone.length, 5) for bone in arm.data.bones}
    bones += len(arm.data.bones)
    assert arm.animation_data.action.name == key + "_Idle", key
    tracks = arm.animation_data.nla_tracks
    assert all(t.mute and t.strips[0].action for t in tracks), key
    assert len(tracks) == (5 if key == "phage" else 7), key
    actions += len(tracks) + 1
    for image in b.data.images:
        if image.source == "FILE" and image.users:
            assert image.packed_file, (key, image.name)
    meshes = [o for o in scene.objects if o.type == "MESH"]
    assert any(o.data.shape_keys for o in meshes), key
    assert all(o.find_armature() == arm for o in meshes), key
    scene.frame_set(1)
    pose = [bone.matrix.copy() for bone in arm.pose.bones]
    scene.frame_set(11)
    assert any(j.matrix != m for j, m in zip(arm.pose.bones, pose)), key
(root / "prototype/tests/specimen_lengths.json").write_text(
    json.dumps(lengths, sort_keys=True) + "\n"
)
print("RIG SOURCES", len(lengths), "scenes", bones, "bones", actions, "actions")
