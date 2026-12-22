"""Bind Blender's game meshes before GLB export. Coordinates are in specimen space."""

from math import cos, sin, pi, tau
import bpy as b
import numpy as np
from mathutils import Vector, Quaternion, Matrix


def smooth(x):
    t = np.clip(x, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def bind(ob, arm, weights):
    # At most four influences. Quantise weights in batches so close, coincident
    # points on a hair, a shell and its rim get the same deformation.
    total = sum(weights.values())
    assert np.all(total > 0), ob.name
    for name, values in weights.items():
        w = np.rint(values / total * 255).astype(int)
        if w.max() == 0:
            continue
        vg = ob.vertex_groups.new(name=name)
        idx = w.argsort()
        for group in np.split(idx, np.where(np.diff(w[idx]))[0] + 1):
            value = w[group[0]]
            if value:
                vg.add(group.tolist(), float(value) / 255.0, "REPLACE")
    mod = ob.modifiers.new("Living tissue", "ARMATURE")
    mod.object = arm
    ob.parent = arm


def morph(ob, name, p):
    if not ob.data.shape_keys:
        ob.shape_key_add(name="Basis", from_mix=False)
    key = ob.shape_key_add(name=name, from_mix=False)
    key.data.foreach_set("co", np.ascontiguousarray(p, dtype="f").ravel())


def chain_points(k):
    a = k * tau / 6 + 0.23
    return [
        Vector((r * cos(a + twist), y, r * sin(a + twist)))
        for r, y, twist in (
            (0.24, -1.79, 0),
            (1.24, -1.15, 0),
            (2.22, -2.41, 0.11),
            (2.73, -4.03, 0.23),
        )
    ]


def phage_bones(bone):
    bone("Head", (0, 1.13, 0), (0, 3.9, 0))
    for k in range(6):
        points = chain_points(k)
        parent = "Root"
        for j, title in enumerate(["Hip", "Knee", "Grip"]):
            name = f"{title}_{k}"
            bone(name, points[j], points[j + 1], parent)
            parent = name


def phage_skin(ob, p):
    x, y, z = p.T
    if ob.name.startswith(
        ("Silver struts", "Pearl joints", "Opal tethers", "Pearl grips")
    ):
        # Rigid segments joined by short, smoothly weighted hinges.
        distances = {}
        for k in range(6):
            points = chain_points(k)
            for j, title in enumerate(["Hip", "Knee", "Grip"]):
                a = np.array(points[j])
                v = np.array(points[j + 1]) - a
                t = np.clip(((p - a) @ v) / (v @ v), 0, 1)
                distances[f"{title}_{k}"] = np.linalg.norm(
                    p - a - t[:, None] * v, axis=1
                )
        d0 = np.minimum.reduce(list(distances.values()))
        return {n: smooth(1 - (d - d0) / 0.11) for n, d in distances.items()}
    if ob.name.startswith(("Pearl sheath", "Silver twist", "Opal piston")):
        # Slide the top rings along the needle. Keep the base plate fixed.
        compress = np.clip((y + 1.7) / 2.82, 0, 1)
        q = p.copy()
        q[:, 1] -= 0.76 * compress
        if not ob.name.startswith("Opal piston"):
            q[:, [0, 2]] *= 1 + 0.21 * np.sin(compress * pi)[:, None]
        morph(ob, "Contract", q)
        return {"Root": np.ones(len(p))}
    return {"Root": (y < 0).astype(float), "Head": (y >= 0).astype(float)}


def phage_pose(clip, t, pose):
    # Cylindrical gait with a travelling wave. Successive segments oppose
    # each other so the feet unfold onto the host as the piston shortens.
    lock = smooth(t) if clip == "Dock" else 0.0
    wave = sin(t * pi) ** 2 if clip in ("Strike", "Recoil", "Capture") else 0.0
    snap = smooth(t) if clip == "Capture" else 0.0
    for k in range(6):
        a = k * tau / 6 + 0.23
        axis = (-sin(a), 0, cos(a))
        s = sin(t * tau + k * tau / 3)
        f = (0.042 if clip == "Idle" else 0.145) * s * (1 - lock) * (1 - snap)
        pose(f"Hip_{k}", axis, f - 0.31 * lock + 0.14 * wave - 0.42 * snap)
        pose(f"Knee_{k}", axis, -1.42 * f + 0.34 * lock - 0.47 * wave - 0.22 * snap)
        pose(f"Grip_{k}", axis, 1.14 * f - 0.39 * lock + 0.25 * wave - 0.43 * snap)
    pose(
        "Head",
        (1, 0, 0),
        (0.03 * sin(t * tau) - 0.22 * wave) * (1 - lock),
        (0, -0.76 * lock, 0),
    )


def animate(arm, subject, clips, driver):
    arm.animation_data_create()
    data = arm.animation_data

    def pose(name, axis, angle, offset=(0, 0, 0)):
        pb = arm.pose.bones[name]
        inv = pb.bone.matrix_local.to_3x3().transposed()
        pb.rotation_quaternion = Quaternion(inv @ Vector(axis), float(angle))
        pb.location = inv @ Vector(offset)
        pb.keyframe_insert("rotation_quaternion", frame=frame, group=name)
        pb.keyframe_insert("location", frame=frame, group=name)

    first = None
    for clip, span in clips.items():
        action = b.data.actions.new(subject + "_" + clip)
        data.action = action
        for frame in range(1, span + 2, 2):
            driver(clip, (frame - 1) / span, pose)
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve in bag.fcurves:
                        for key in curve.keyframe_points:
                            key.interpolation = "LINEAR"
        if first is None:
            first = action
        else:
            track = data.nla_tracks.new()
            track.name = clip
            track.strips.new(clip, 1, action)
            track.mute = True
        data.action = None
    data.action = first
    b.context.scene.frame_set(1)


# Radial bones branch at the rim. Each species uses the dimensions of its own
# shell, measured from the registered nucleus. Paired fans and hunters use a
# travelling axial wave and independently hinged mouth parts instead.
RAYS = {
    "food": 3,
    "fern_desmid": 8,
    "sieve_alga": 6,
    "spiral_alga": 5,
    "sundial_alga": 10,
    "snow_spore": 6,
    "glasswing_spore": 3,
    "sail_spore": 3,
    "moonlace": 5,
    "crown_cyst": 6,
    "bramble_cyst": 9,
    "thistle_capsule": 5,
    "cyst": 8,
    "bellwether": 10,
    "bell_bud": 8,
    "regent": 6,
    "warden": 6,
    "shellback": 8,
    "amber_nautilus": 7,
    "prism_hunter": 4,
    "amoeba": 7,
    "pond_amoeba": 7,
    "conjoined": 8,
    "lace_parasite": 5,
    "veil_parasite": 5,
    "trident_hunter": 3,
    "mother": 9,
    "cell": 3,
    "centric": 10,
    "spore": 6,
}
FLEX = {
    "drifter": 0.19,
    "grazer": 0.14,
    "parasite": 0.22,
    "twinspore": 0.23,
    "amoeba": 0.22,
    "conjoined": 0.17,
    "cyst": 0.064,
    "spore": 0.106,
    "shellback": 0.054,
    "regent": 0.044,
    "warden": 0.052,
    "bellwether": 0.15,
    "bell_bud": 0.19,
    "food": 0.074,
    "divider": 0.12,
    "cell": 0.085,
    "mother": 0.062,
    "pennate": 0.038,
    "centric": 0.051,
    "copper": 0.043,
}
PREFIX = {
    "shellback": "Scute",
    "regent": "Shield",
    "warden": "Guard",
    "cyst": "Spine",
    "spore": "Petal",
    "amoeba": "Pseudopod",
    "pond_amoeba": "Pseudopod",
    "bellwether": "Comb",
    "bell_bud": "Comb",
    "conjoined": "Lobe",
    "mother": "Villus",
    "food": "Frond",
    "drifter": "Prong",
    "parasite": "Tether",
}
SPECIAL = {
    "divider": "Divide",
    "copper": "Inflate",
    "amoeba": "Engulf",
    "pond_amoeba": "Engulf",
    "shellback": "Fracture",
    "regent": "Unseal",
    "warden": "Unseal",
    "spore": "Bloom",
    "cyst": "Flare",
    "conjoined": "Converge",
    "bellwether": "Inhale",
    "bell_bud": "Inhale",
    "mother": "Nourish",
    "cell": "Fuse",
    "food": "Bloom",
    "grazer": "Filter",
}


class Anatomy:
    def __init__(self, subject, kind, center, col):
        self.id = subject
        self.kind = kind
        self.x, self.y = center
        self.n = RAYS.get(subject, 0)
        self.prefix = PREFIX.get(kind, "Ray")
        self.flex = FLEX.get(kind, 0.15)
        self.phase = (
            (sum((i + 1) * ord(c) for i, c in enumerate(subject)) % 23) * tau / 23
        )
        self.special = SPECIAL.get(kind, "Lunge")
        shell = next(o for o in col.objects if o.name.startswith("Dorsal"))
        verts = np.empty((len(shell.data.vertices), 3), dtype="f")
        shell.data.vertices.foreach_get("co", verts.ravel())
        x, y, _ = verts.T
        x, y = x - self.x, y - self.y
        self.scale = max(np.max(np.abs(x)), np.max(np.abs(y)))
        self.radius = []
        if self.n:
            theta = np.arctan2(y, x)
            r = np.hypot(x, y)
            # Align one fan with a real protrusion, even on asymmetric forms.
            self.origin = (
                theta[r.argmax()]
                if kind not in ("regent", "warden", "shellback")
                else 0.0
            )
            for i in range(self.n):
                a = self.origin + tau * i / self.n
                sector = np.cos(theta - a) > cos(pi / self.n)
                self.radius.append(max(0.6, float(r[sector].max(initial=0.6))))
        self.front = max(0.6, float(x.max()))
        self.back = max(0.7, float(-x.min()))

    def bones(self, bone):
        x, y = self.x, self.y
        if self.n:
            for j, r in enumerate(self.radius):
                a = self.origin + tau * j / self.n

                def point(t):
                    return (x + t * r * cos(a), y + t * r * sin(a), 0)

                name = self.prefix + str(j)
                bone(name, point(0.14), point(0.63))
                bone("Tip" + str(j), point(0.63), point(1), name)
        else:
            for sign, title in [(1, "Upper"), (-1, "Lower")]:
                bone(
                    "Jaw" + title,
                    (x + 0.23 * self.front, y, 0),
                    (x + self.front, y + 0.23 * sign, 0),
                )
            rear = self.back if self.id != "copper" else 1.91
            start = x if self.id != "copper" else -1.03
            for i in range(5):
                bone(
                    "Tail" + str(i),
                    (start - rear * i / 5, y, 0),
                    (start - rear * (i + 1) / 5, y, 0),
                    "Tail" + str(i - 1) if i else "Root",
                )

    def skin(self, ob, p):
        x, y, z = p.T
        x, y = x - self.x, y - self.y
        r = np.hypot(x, y)
        if ob.name.startswith("Endoplasm") and not ob.data.uv_layers:
            # Godot derives a tangent frame for each imported morph. The inner
            # wall normally samples pigment in object space, but still needs UVs.
            uv = ob.data.uv_layers.new(name="Inner wall")
            normalized = (p - (p.min(axis=0) + p.max(axis=0)) * 0.5) / np.maximum(
                0.001, np.ptp(p, axis=0)
            )
            u = 0.5 + np.arctan2(normalized[:, 1], normalized[:, 0]) / tau
            v = 0.5 + np.arcsin(np.clip(normalized[:, 2] * 2.0, -1.0, 1.0)) / pi
            coords = np.stack([u, v], axis=1)
            loops = np.empty(len(ob.data.loops), dtype=np.int32)
            ob.data.loops.foreach_get("vertex_index", loops)
            uv.data.foreach_set("uv", coords[loops].astype("f").ravel())
        if ob.name.startswith(("Dorsal", "Cortex", "Endoplasm")):
            # Changes in volume, digestion and the cleavage furrow are blend
            # shapes. Outer appendages remain free to move during deformation.
            free = smooth((r - 0.23) / 0.78)
            q = p.copy()
            if self.special == "Divide":
                pinch = np.exp(-np.square(x / 0.43))
                q[:, 1] -= 0.66 * y * pinch
                q[:, 2] *= 1 - 0.59 * pinch
                q[:, 0] += 0.18 * np.tanh(3 * x) * free
            elif self.special in ("Fracture", "Unseal"):
                q[:, 0] += 0.09 * np.tanh(x * 5) * free
                q[:, 2] += 0.16 * np.cos(6 * np.arctan2(y, x)) * free
            elif self.special in ("Filter", "Engulf", "Lunge"):
                lip = np.exp(-np.square((x / self.front - 0.72) / 0.38)) * free
                q[:, 1] += lip * y * 0.18
                q[:, 0] += 0.2 * lip
                q[:, 2] += z * lip * 0.24
            elif self.special == "Inflate":
                q[:, 1] += y * 0.14
                q[:, 2] *= 1.31
            else:
                q[:, 2] += z * free * 0.24
                q[:, 0] += 0.041 * free * x
                q[:, 1] += 0.041 * free * y
            morph(ob, self.special, q)
            q = p.copy()
            fold = smooth((r - 0.22) / 1.26)
            q[:, 0] -= 0.12 * fold * x
            q[:, 1] -= 0.15 * fold * y
            q[:, 2] = z * (1.0 - fold * 0.33) + 0.14 * fold * np.sin(
                4 * np.arctan2(y, x)
            )
            morph(ob, "Crumple", q)
        if self.n:
            u = np.mod((np.arctan2(y, x) - self.origin) * self.n / tau, self.n)
            # The radial and angular transitions overlap with at most four
            # simultaneous influences. The nuclear material stays pinned.
            relative = r / np.interp(
                u, np.arange(self.n + 1), self.radius + self.radius[:1]
            )
            base = smooth((relative - 0.14) / 0.34) * smooth((r - 0.26) / 0.22)
            tip = smooth((relative - 0.48) / 0.39) * smooth((r - 0.48) / 0.19)
            w = {"Root": 1.0 - base}
            for j in range(self.n):
                distance = np.abs(u - j)
                influence = smooth(1.0 - np.minimum(distance, self.n - distance))
                w[self.prefix + str(j)] = base * influence * (1.0 - tip)
                w["Tip" + str(j)] = base * influence * tip
            return w
        jaw = smooth((x / self.front - 0.21) / 0.49)
        split = smooth(0.5 + y / 0.56)
        u = (-1.03 - p[:, 0]) / 1.91 if self.id == "copper" else -x / self.back
        tail = smooth((u - 0.05) / 0.32)
        w = {
            "Root": 1.0 - jaw - tail,
            "JawUpper": jaw * split,
            "JawLower": jaw * (1.0 - split),
        }
        for j in range(5):
            w["Tail" + str(j)] = tail * smooth(
                1.0 - np.abs(np.clip(u * 5 - 0.5, 0, 4) - j)
            )
        return w

    def pose(self, clip, t, pose):
        phase = t * tau
        swim = clip == "Swim"
        decay = sin(pi * t) ** 2
        meal = decay if clip == "Feed" else 0.0
        snap = sin(pi * t**0.62) ** 4 if clip == "Strike" else 0.0
        shock = sin(t * tau * 1.5) * (1.0 - t) ** 2 if clip == "Recoil" else 0.0
        lost = smooth(t) if clip in ("Capture", "Die") else 0.0
        breath = smooth(t) if clip == self.special else 0.0
        if clip == "Die":
            shock += sin(phase * 2.5) * decay * 0.65
        strength = (1.0 - lost) * (1.0 - breath) * (1.0 if swim else 0.32)
        if self.n:
            for j, r in enumerate(self.radius):
                a = self.origin + tau * j / self.n
                side = 1 if cos(a) > 0 else -1
                wave = sin(phase + a * 2 + self.phase)
                w = self.flex * strength
                roll = w * wave + 0.21 * shock + 0.18 * meal
                drift = sin(a * 3 + phase + self.phase) * w * 0.42
                reach = 0.0
                if self.kind in ("regent", "shellback", "warden"):
                    # Open like an iris, with each raised plate tipping out.
                    roll += 0.21 * breath + 0.19 * snap
                    drift += 0.13 * side * breath
                    reach = 0.16 * breath
                elif self.kind in ("amoeba", "pond_amoeba", "conjoined", "parasite"):
                    reach = (
                        w * wave
                        + 0.42 * (meal + breath) * max(0, cos(a)) ** 3
                        + 0.23 * snap
                    )
                    if self.kind == "conjoined":
                        reach = -0.28 * breath
                    drift += 0.19 * meal * sin(a)
                elif self.kind in ("bellwether", "bell_bud"):
                    roll += 0.32 * breath + 0.2 * snap
                    reach = -0.13 * breath
                elif self.kind == "cyst":
                    roll += 0.23 * breath
                    reach = 0.22 * breath + 0.12 * snap
                else:
                    roll -= 0.28 * breath + 0.18 * snap
                    reach = 0.09 * breath
                axis = (-sin(a), cos(a), 0.16)
                pose(
                    self.prefix + str(j),
                    axis,
                    roll + 0.43 * lost,
                    (cos(a) * reach, sin(a) * reach, 0),
                )
                pose(
                    "Tip" + str(j),
                    (-sin(a), cos(a), 0.6),
                    0.65 * roll
                    + drift
                    + 0.8 * w * sin(phase + a * 2 - 0.98 + self.phase)
                    + 0.54 * lost,
                )
        else:
            for sign, title in [(1, "Upper"), (-1, "Lower")]:
                bite = 0.19 * meal + 0.11 * breath - 0.16 * snap
                if self.kind == "copper":
                    bite = 0.035 * meal
                if self.kind == "divider":
                    bite = 0.044 * breath
                pose(
                    "Jaw" + title,
                    (0, 0.22, 1),
                    sign * (bite + 0.03 * strength * sin(phase) + 0.17 * lost)
                    + 0.08 * shock,
                    (0.16 * snap - 0.1 * lost, 0, 0),
                )
            for i in range(5):
                power = 0.265 if self.kind == "copper" else self.flex
                wag = sin(phase - i * 0.94 + self.phase) * power * strength
                pose(
                    "Tail" + str(i),
                    (0, 0.36 * cos(phase - i * 0.55), 1),
                    wag + 0.26 * lost - 0.097 * snap + 0.12 * shock,
                )


def save_rig(kit, subject, col, arm):
    output = kit.repo / "docs/petriverse-review/rigs"
    output.mkdir(exist_ok=True)
    scene = b.data.scenes.new(subject.replace("_", " ").title())
    kit.configure(scene)
    scene.world = kit.s.world
    scene.collection.children.link(kit.studio)
    scene.collection.children.link(col)
    scene.camera = kit.s.camera
    if subject == "phage":
        scene.camera = kit.camera("Portrait", (0, 0, 14), 10.0, col)
    scene.frame_end = 48
    for ob in col.objects:
        if ob.type != "MESH":
            continue
        for mat in ob.data.materials:
            for node in mat.node_tree.nodes:
                if (
                    node.type == "TEX_IMAGE"
                    and node.image
                    and not node.image.packed_file
                ):
                    node.image.pack()
    scene.frame_set(1)
    scene.view_layers[0].objects.active = arm
    b.data.libraries.write(
        str(output / (subject + ".blend")), {scene}, fake_user=True, compress=True
    )
    b.data.scenes.remove(scene)


def rig_model(kit, subject, kind, col, root, center=(0, 0)):
    b.ops.object.select_all(action="DESELECT")
    for ob in col.objects:
        if ob.type == "CURVE":
            ob.select_set(True)
    if b.context.selected_objects:
        b.context.view_layer.objects.active = b.context.selected_objects[0]
        b.ops.object.convert(target="MESH")
    arm = kit.add(subject + " skeleton", b.data.armatures.new(subject), col, root)
    arm.show_in_front = True
    arm.data.display_type = "STICK"
    b.context.view_layer.objects.active = arm
    b.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent="Root"):
        joint = arm.data.edit_bones.new(name)
        joint.head = head
        joint.tail = tail
        if parent:
            joint.parent = arm.data.edit_bones[parent]

    bone("Root", (0, 0, 0), (0, 0, 0.46), None)
    if subject == "phage":
        phage_bones(bone)
    else:
        animal = Anatomy(subject, kind, center, col)
        animal.bones(bone)
    b.ops.object.mode_set(mode="OBJECT")
    for ob in list(col.objects):
        if ob.type != "MESH":
            continue
        # A bead may still be in the generator's cache with just one user.
        # Never bake a pose, transforms or weights onto that template.
        if ob.data.users > 1 or ob.data in kit.cache.values():
            ob.data = ob.data.copy()
        ob.data.transform(ob.matrix_basis)
        ob.matrix_basis = Matrix.Identity(4)
        p = np.empty((len(ob.data.vertices), 3), dtype="f")
        ob.data.vertices.foreach_get("co", p.ravel())
        if subject == "phage":
            weights = phage_skin(ob, p)
        else:
            weights = animal.skin(ob, p)
        bind(ob, arm, weights)
    if subject == "phage":
        animate(
            arm,
            subject,
            dict(Idle=48, Swim=24, Dock=16, Strike=14, Recoil=12, Capture=20),
            phage_pose,
        )
    else:
        span = 24 + 2 * (sum(ord(c) for c in subject) % 6)
        animate(
            arm,
            subject,
            {
                "Idle": 48,
                "Swim": span,
                "Feed": 32,
                "Strike": 16,
                "Recoil": 12,
                "Capture": 20,
                "Die": 24,
                animal.special: 24,
            },
            animal.pose,
        )
    return arm


def export(kit, subject, kind, col, root, center=(0, 0)):
    arm = rig_model(kit, subject, kind, col, root, center)
    b.ops.object.select_all(action="DESELECT")
    for ob in col.objects:
        ob.select_set(True)
    b.ops.export_scene.gltf(
        filepath=str(kit.out / (subject + ".glb")),
        use_selection=True,
        export_format="GLB",
        export_materials="NONE",
        export_texcoords=True,
        export_normals=True,
        export_yup=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_anim_single_armature=False,
        export_merge_animation="ACTION",
        export_force_sampling=False,
        export_morph=True,
        export_morph_normal=False,
        export_frame_range=False,
        export_optimize_animation_size=True,
    )
    save_rig(kit, subject, col, arm)
    print("MOTION", subject, len(arm.data.bones), "bones", flush=True)
