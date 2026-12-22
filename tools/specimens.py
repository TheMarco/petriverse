"""Blender 5.2 • orthographic portrait bakes, sized for the Field Journal.
Run from the repo root with blender -b --factory-startup -P tools/specimens.py.
Pass -- regent for a plate, -- studio for an editable .blend, -- game for GLB meshes.
"""

import random
import sys
import bmesh
import bpy as b
import numpy as np
from pathlib import Path
from math import pi, cos, sin, sqrt, tau
from mathutils import Vector

random.seed(3354)
rng = random.uniform
b.ops.wm.read_factory_settings(use_empty=True)
b.context.preferences.filepaths.save_version = 0
s = b.context.scene


def configure(s):
    s.render.engine = "CYCLES"
    s.cycles.samples = 40
    s.cycles.use_denoising = False
    s.cycles.transparent_max_bounces = 14
    s.cycles.max_bounces = 4
    s.cycles.sample_clamp_indirect = 2
    s.render.resolution_x = 1400
    s.render.resolution_y = 1400
    s.render.resolution_percentage = 100
    s.render.fps = 24
    s.frame_end = 192
    s.render.film_transparent = True
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"


configure(s)
s.world = b.data.worlds.new("Abyss")
s.world.color = (0.007, 0.023, 0.033)


def coll(name):
    c = b.data.collections.new(name)
    s.collection.children.link(c)
    return c


def add(name, data, col, parent=None):
    ob = b.data.objects.new(name, data)
    col.objects.link(ob)
    ob.parent = parent
    return ob


def carrier(name, col, parent=None, at=(0, 0, 0)):
    ob = add(name, None, col, parent)
    ob.empty_display_size = 0.15
    ob.location = at
    return ob


def material(name, color, metal=0.1, rough=0.29, glow=0, edge=None, bump=None):
    m = b.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    t = m.node_tree
    n = t.nodes
    l = t.links.new
    p = n.get("Principled BSDF")
    o = n.get("Material Output")
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    p.inputs["Emission Color"].default_value = (*color, 1)
    p.inputs["Emission Strength"].default_value = glow

    def node(k, x, y):
        v = n.new("ShaderNode" + k)
        v.location = x, y
        return v

    if bump:
        noise = node("TexNoise", -900, 10)
        noise.inputs["Scale"].default_value = bump[0]
        noise.inputs["Detail"].default_value = 4
        coord = node("TexCoord", -1120, 20)
        l(coord.outputs["Object"], noise.inputs["Vector"])
        bm = node("Bump", -345, -105)
        bm.inputs["Strength"].default_value = bump[1]
        bm.inputs["Distance"].default_value = 0.055
        l(noise.outputs["Fac"], bm.inputs["Height"])
        l(bm.outputs[0], p.inputs["Normal"])
        cr = node("ValToRGB", -570, 180)
        a, z = cr.color_ramp.elements
        a.position = 0.29
        z.position = 0.68
        a.color = (*(f * 0.19 for f in color), 1)
        z.color = (*(min(f * 1.9, 1) for f in color), 1)
        l(noise.outputs["Fac"], cr.inputs[0])
        l(cr.outputs[0], p.inputs["Base Color"])
    if edge:
        f = node("LayerWeight", -215, 480)
        f.inputs["Blend"].default_value = 0.29
        r = node("ValToRGB", 0, 490)
        a, z = r.color_ramp.elements
        a.color = (edge[1],) * 3 + (1,)
        z.color = (edge[0],) * 3 + (1,)
        z.position = 0.98
        a.position = 0.45
        tr = node("BsdfTransparent", 310, 340)
        mix = node("MixShader", 555, 185)
        o.location = (765, 175)
        l(f.outputs["Facing"], r.inputs[0])
        l(r.outputs[0], mix.inputs[0])
        l(tr.outputs[0], mix.inputs[1])
        l(p.outputs[0], mix.inputs[2])
        l(mix.outputs[0], o.inputs[0])
    return m


skin = material("Citrine • nacre", (0.99, 0.55, 0.19), 0.29, 0.21, 0.28, (0.87, 0.042), (37, 0.22))
veil = material("Aqua • thin film", (0.66, 0.93, 0.84), 0.38, 0.18, 0.32, (0.79, 0.016), (13, 0.07))
wax = material("Floating amber", (0.8, 0.22, 0.032), 0.29, 0.26, 0.32)
light = material("Marigold light", (1, 0.71, 0.24), 0.18, 0.24, 2.5)
fiber = material("Ivory hairs", (0.8, 0.61, 0.36), 0.29, 0.34, 0.24)
ice = material("Spun silver", (0.53, 0.9, 1), 0.26, 0.22, 1.08)
silver = material("Silver facets", (0.17, 0.39, 0.67), 0.44, 0.23, 0.34, (0.92, 0.32))


def mesh(name, vs, fs, m, col, parent, smooth=True):
    d = b.data.meshes.new(name)
    d.from_pydata(vs, [], fs)
    d.update()
    ob = add(name, d, col, parent)
    d.materials.append(m)
    if smooth:
        d.polygons.foreach_set("use_smooth", [True] * len(d.polygons))
    return ob


def curve(name, paths, m, depth, col, parent, steps=2):
    d = b.data.curves.new(name, "CURVE")
    d.dimensions = "3D"
    d.resolution_u = 2
    d.bevel_depth = depth
    d.bevel_resolution = 0 if portable else steps
    d.materials.append(m)
    for path in paths:
        sp = d.splines.new("POLY")
        sp.points.add(len(path) - 1)
        for pt, val in zip(sp.points, path):
            pt.co = (*val[:3], 1)
            pt.radius = val[3] if len(val) > 3 else 1
    return add(name, d, col, parent)


cache = {}


def bead(name, loc, r, m, col, parent, level=2):
    key = (m.name, level)
    if key not in cache:
        d = b.data.meshes.new(name)
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1.0)
        bm.to_mesh(d)
        bm.free()
        d.materials.append(m)
        cache[key] = d
        for face in d.polygons:
            face.use_smooth = level > 1
    ob = add(name, cache[key], col, parent)
    ob.location = loc
    ob.scale = (r, r, r) if isinstance(r, (float, int)) else r
    return ob


def batches(name, centers, m, col, parent):
    bm = bmesh.new()
    for at, r in centers:
        res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        bmesh.ops.translate(bm, verts=res["verts"], vec=at)
    d = b.data.meshes.new(name)
    bm.to_mesh(d)
    bm.free()
    d.materials.append(m)
    for face in d.polygons:
        face.use_smooth = True
    return add(name, d, col, parent)


studio = coll("Light table")


def area(name, loc, energy, color, size, ys):
    data = b.data.lights.new(name, "AREA")
    data.energy = energy
    data.color = color
    data.shape = "RECTANGLE"
    data.size = size
    data.size_y = ys
    ob = add(name, data, studio)
    ob.location = loc
    ob.rotation_euler = (Vector((0.4, 0, 0.1)) - ob.location).to_track_quat("-Z", "Y").to_euler()


area("Window", (-3, 4, 4), 184, (1, 0.83, 0.6), 5, 1.5)
area("Rim", (2.5, 2.5, -1.33), 345, (0.27, 0.8, 1), 6, 1)
area("Bounce", (3, -4, 2), 110, (0.53, 0.81, 1), 4, 2)


def camera(name, at, width, col=studio):
    c = b.data.cameras.new(name)
    o = add(name, c, col)
    o.location = at
    c.type = "ORTHO"
    c.ortho_scale = width
    return o


s.camera = camera("Dark field • inspection lens", (0, 0, 11), 6.9)
repo = Path(__file__).resolve().parents[1]
out = repo / "prototype/assets/specimens"
out.mkdir(exist_ok=True)
requested = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
portable = "game" in requested
subjects = [k for k in requested if k not in ["game", "studio"]]


# Original high-frequency color and transmission are mapped onto both halves
# of a closed, inflated carapace. Its ridges, cavities and lenses catch light
# separately as we swing the objective off axis.
def shell_material(plate):
    m = material("Frustule • pigmented relief", (0.32, 0.42, 0.5), 0.25, 0.37)
    t = m.node_tree
    p = t.nodes.get("Principled BSDF")
    tex = t.nodes.new("ShaderNodeTexImage")
    tex.image = plate
    tex.location = (-930, 400)
    link = t.links.new
    for field in ["Base Color", "Emission Color"]:
        link(tex.outputs["Color"], p.inputs[field])
    p.inputs["Emission Strength"].default_value = 0.63
    geom = t.nodes.new("ShaderNodeNewGeometry")
    geom.location = (-915, -160)
    fade = t.nodes.new("ShaderNodeMath")
    fade.operation = "MULTIPLY_ADD"
    fade.location = (-725, -170)
    fade.inputs[1].default_value = -0.89
    fade.inputs[2].default_value = 1
    link(geom.outputs["Backfacing"], fade.inputs[0])
    mask = t.nodes.new("ShaderNodeMath")
    mask.operation = "MULTIPLY"
    mask.location = (-515, -120)
    link(tex.outputs["Alpha"], mask.inputs[0])
    link(fade.outputs[0], mask.inputs[1])
    link(mask.outputs[0], p.inputs["Alpha"])
    bump = t.nodes.new("ShaderNodeBump")
    bump.location = (-515, 180)
    bump.inputs["Distance"].default_value = 0.052
    bump.inputs["Strength"].default_value = 0.39
    link(tex.outputs["Color"], bump.inputs["Height"])
    link(bump.outputs[0], p.inputs["Normal"])
    return m


def shell(plate, kind):
    w, h = plate.size
    a = np.empty(w * h * 4, dtype="f")
    plate.pixels.foreach_get(a)
    a = a.reshape(h, w, 4)
    aspect = h / w
    nx = 126 if portable else 424
    ny = round(nx * aspect)
    u, v = np.meshgrid(np.linspace(0, 1, nx), np.linspace(0, 1, ny))
    x = (u - 0.5) * 6.4
    y = (v - 0.5) * 6.4 * aspect
    sample = a[np.rint(v * (h - 1)).astype(int), np.rint(u * (w - 1)).astype(int)]
    alpha = sample[:, :, 3]
    shape = alpha.copy()
    for k in range(3 if portable else 22):
        shape = (
            4 * shape
            + np.roll(shape, 1, 0)
            + np.roll(shape, -1, 0)
            + np.roll(shape, 1, 1)
            + np.roll(shape, -1, 1)
        ) / 8
    ink = sample[:, :, :3].mean(axis=-1)

    def ell(x, y, rx, ry):
        return np.maximum(0, 1 - (x / rx) ** 2 - (y / ry) ** 2) ** 0.63

    if kind == "copper":
        z = ell(x - np.clip(x, -0.94, 2.56), y, 0.45, 0.44) * 0.4
    elif kind == "regent":
        z = 0.51 * ell(x, y, 1.74, 2.42) + 0.4 * ell(x, y, 0.45, 0.45)
        z += 0.27 * ell(abs(x) - 0.92, y, 0.38, 0.86) + 0.18 * ell(x, abs(y) - 1.1, 0.24, 0.72)
    elif kind == "mother":
        z = 1.27 * ell(x, y, 2.63, 2.61) + 0.38 * ell(x, y, 0.82, 0.83)
    else:
        z = 0.83 * ell(x, y - 0.16, 1.96, 1.55) + 0.34 * ell(x, y, 0.46, 0.49)
    depth = z + 0.013 + 0.077 * shape + 0.042 * np.sqrt(ink)
    # Share the silhouette seam. Thin hairs below the sampling pitch survive
    # on the original transmission map, while the interior has real depth.
    points = np.stack((x, y, depth), -1).reshape(-1, 3)
    uv = np.stack((u, v), -1).reshape(-1, 2)
    n = nx * ny
    q = np.arange(n).reshape(ny, nx)[:-1, :-1].ravel()
    active = (
        np.maximum.reduce([shape[:-1, :-1], shape[1:, :-1], shape[:-1, 1:], shape[1:, 1:]]).ravel()
        > 0.00001
    )
    q = q[active]
    faces = np.stack((q, q + 1, q + 1 + nx, q + nx), 1)
    edge = {}
    for f in faces.tolist():
        for i in range(4):
            e = f[i - 1], f[i]
            if e[::-1] in edge:
                del edge[e[::-1]]
            else:
                edge[e] = 1
    rim = np.array([[j, i, i + n, j + n] for i, j in edge])
    fs = np.concatenate([faces, faces[:, ::-1] + n, rim])
    used, remap = np.unique(fs.ravel(), return_inverse=True)
    both = np.concatenate((points, points * [1, 1, -0.86]))
    obj = mesh(
        "Dorsal & ventral valves",
        both[used].tolist(),
        remap.reshape(-1, 4).tolist(),
        shell_material(plate),
        col,
        parent,
    )
    layer = obj.data.uv_layers.new(name="Photomicrograph")
    layer.data.foreach_set("uv", uv[fs.ravel() % n].astype("f").ravel())


def polar(a, r, z):
    return (r * cos(a), r * sin(a), z)


def trace(name, paths, mat, radius):
    return curve(name, paths, mat, radius, col, parent)


def spherical_shell(at, rad):
    bead("Vitreous capsule", at, (rad, rad, rad * 0.83), veil, col, parent, 3 if portable else 5)
    motes = []
    for j in range(124 if portable else 375):
        z = rng(-1, 1)
        p = Vector(polar(rng(0, tau), sqrt(1 - z * z), 0.8 * z))
        motes.append((Vector(at) + p * rad * rng(0.84, 1), rad * rng(0.004, 0.013)))
    batches("Nuclear dust", motes, light, col, parent)


def cytoplasm(radii, center, heart):
    # The end-on silhouette is formed by the inner wall, nucleus and suspended
    # vesicles. These stay visible through openings between the two valves.
    wall = bead("Endoplasm", center, radii, silver, col, parent, 5)
    if kind == "copper":
        # Round ends with a constant cross-section along the shaft.
        wall.data = wall.data.copy()
        for v in wall.data.vertices:
            v.co.x = 0.18 * v.co.x + 0.86 * np.tanh(15 * v.co.x)
        wall.data.update()
        wall.data.materials[0] = skin
    bead("Amber heart", center, heart, wax, col, parent, 4)
    motes = []
    for j in range(520 if portable else 1700):
        z = rng(-1, 1)
        ray = Vector(polar(rng(0, tau), sqrt(1 - z * z), z))
        p = Vector(center) + Vector(radii) * ray * rng(0.62, 0.99)
        motes.append((p, rng(0.005, 0.021)))
    batches("Suspended vesicles", motes, fiber, col, parent)


studies = []
for kind in (["regent", "bellwether", "mother", "copper"] if __name__ == "__main__" else []):
    if subjects and kind not in subjects:
        continue
    random.seed(91)
    src = {"copper": "copper-bacterium", "regent": "glass-regent"}.get(kind, kind)
    plate = b.data.images.load(str(repo / "prototype/assets/organisms" / f"{src}.png"))
    col = coll(kind.title())
    parent = carrier("Specimen • " + kind, col)
    shell(plate, kind)
    if kind == "regent":
        # A third transparent girdle joins the valves in profile. Its
        # irregular hoops follow the pointed ends of the silica case.
        seams = []
        crossbars = []
        for j in range(11):
            t = j / 10
            a = 1.52 - 0.34 * abs(2 * t - 1) ** 1.4
            seams.append(
                [
                    (
                        a * cos(q) * (1 - 0.22 * abs(sin(q))),
                        2.41 * sin(q),
                        (0.45 * t - 0.218) * (1 - 0.5 * sin(q) ** 2),
                        0.8 + 0.28 * sin(q * 29 + j),
                    )
                    for q in np.linspace(0, tau, 137)
                ]
            )
        for q in np.linspace(0, tau, 108):
            crossbars.append(
                [
                    (
                        (1.5 - 0.33 * abs(2 * t - 1) ** 1.4) * cos(q) * (1 - 0.22 * abs(sin(q))),
                        2.41 * sin(q),
                        (0.46 * t - 0.223) * (1 - 0.5 * sin(q) ** 2),
                    )
                    for t in np.linspace(0, 1, 8)
                ]
            )
        trace("Girdle hoops", seams, veil, 0.012)
        trace("Girdle bars", crossbars, skin, 0.013)
        cytoplasm((1.36, 2.19, 0.59), (0, 0, 0), (0.41, 0.41, 0.68))
        spherical_shell((0, 0.005, 0.745), 0.49)
        for side in [-1, 1]:
            ribs = []
            for j in range(64):
                t = j / 63
                y = t * 3.31 - 1.655
                xx = side * (1.664 - 0.204 * abs(y) ** 1.75)
                ribs.append(
                    [
                        (
                            xx - side * (0.11 + 0.16 * abs(y)) * f,
                            y * (1 - 0.13 * f),
                            0.17 + 0.24 * sin(f * pi) + 0.23 * f,
                            0.65 + 0.46 * sin(f * pi),
                        )
                        for f in np.linspace(0, 1, 14)
                    ]
                )
            trace("Hollow glass flutes", ribs, veil, 0.014)
            for i in [-1, 1]:
                rays = []
                for j in range(12):
                    a = 0.58 + j * 0.074
                    rays.append(
                        [
                            (
                                side * (0.27 + cos(a) * t * 1.05),
                                i * (0.14 + sin(a) * t * 1.52),
                                0.68 + 0.08 * sin(t * 7 + a) - t * t * 0.25,
                                1.2 - 0.98 * t,
                            )
                            for t in np.linspace(0, 1, 28)
                        ]
                    )
                trace("Gilded fibrils", rays, skin, 0.009)
    if kind == "bellwether":
        cytoplasm((1.87, 1.52, 0.82), (0, 0.15, 0), (0.43, 0.42, 0.66))
        spherical_shell((0, 0.026, 0.95), 0.48)
        # The combs bend towards the back at their free ends.
        for side in [-1, 1]:
            combs = []
            for i in range(6):
                a = 1.34 - 0.303 * i
                for j in range(5):
                    q = a + 0.036 * (j - 2)
                    combs.append(
                        [
                            (
                                side * (cos(q) * (1.85 + 0.64 * t) + 0.27 * sin(q) * sin(pi * t)),
                                0.14 + sin(q) * (1.84 + 0.64 * t) - 0.28 * cos(q) * sin(pi * t),
                                0.12 - 0.63 * t * t + 0.14 * sin(pi * t + j * 0.26),
                                1.5 - t * 1.28,
                            )
                            for t in np.linspace(0, 1, 20)
                        ]
                    )
            trace("Gilded combs", combs, skin, 0.014)
        for i in range(16):
            a = (i + 0.5) * tau / 16
            paths = []
            for j in range(8):
                paths.append(
                    [
                        (
                            cos(a + 0.06 * sin(t * 3 + 0.4 * j)) * (0.36 + 1.32 * t),
                            0.1 + sin(a + 0.06 * sin(t * 3 + 0.4 * j)) * (0.35 + 1.04 * t),
                            0.85 - 0.31 * t * t,
                            rng(0.4, 1.4),
                        )
                        for t in np.linspace(0, 1, 24)
                    ]
                )
            trace("Radial canals", paths, veil, 0.009)
    if kind == "mother":
        cytoplasm((2.54, 2.54, 1.27), (0, 0, 0), (0.78, 0.78, 1.02))
        for i in range(6):
            at = polar(i * tau / 6 + 0.25, 1.57, 0.24 * (-1) ** i)
            bead("Sister cell", at, (0.34, 0.34, 0.37), skin, col, parent, 3)
        spherical_shell((-0.035, 0.02, 1.25), 0.825)
        cilia = []
        tips = []
        for i in range(275):
            a = i * tau / 275
            reach = rng(0.16, 0.53)
            fold = rng(-0.042, 0.042)
            z = rng(-0.25, 0.33)
            hair = [
                (*polar(a + fold * t**1.7, 2.45 + reach * t, z + 0.08 * sin(t * pi)), 1.12 - t * 0.78)
                for t in np.linspace(0, 1, 17)
            ]
            cilia.append(hair)
            tips.append((hair[-1][:3], rng(0.008, 0.021)))
        trace("Sensory cilia", cilia, veil, 0.009)
        batches("Cilia tips", tips, ice, col, parent)
    if kind == "copper":
        if "studio" not in requested:
            s.render.resolution_y = 656
        cytoplasm((2.1, 0.413, 0.423), (0.8, 0, 0), (0.8, 0.19, 0.19))
        trace(
            "Amber coil",
            [
                [
                    (x, 0.24 * cos(x * 11), 0.24 * sin(x * 11), 0.85 + 0.2 * sin(38 * x))
                    for x in np.linspace(-0.87, 2.47, 240)
                ]
            ],
            wax,
            0.029,
        )
        tails = []
        for i in [-1, 1]:
            tails.append(
                [
                    (
                        -1.03 - 1.91 * t,
                        i * (0.08 + 0.22 * t + 0.086 * sin(3 * pi * t)),
                        i * 0.21 * sin(8 * t) + 0.12 * t,
                        1.5 - t,
                    )
                    for t in np.linspace(0, 1, 78)
                ]
            )
        trace("Flagella", tails, skin, 0.013)
        for i in [-1, 1]:
            paths = []
            for j in range(72):
                x = rng(-0.99, 2.53)
                bend = rng(-0.11, 0.09)
                reach = rng(0.06, 0.26)
                paths.append(
                    [
                        (x + t * bend, i * (0.36 + t * reach), 0.16 + 0.1 * sin(pi * t + j), 1.24 - t)
                        for t in np.linspace(0, 1, 13)
                    ]
                )
            trace("Fimbriae", paths, skin, 0.008)
        spherical_shell((0.87, 0, 0.365), 0.195)
    parent.rotation_euler = (0.23, -0.42, -0.18) if kind != "copper" else (0.29, -0.12, 0.14)
    if portable:
        # Use the game's existing texture atlas. Export just the mesh and UV
        # attributes with the optical layers kept separate for the live lens.
        parent.rotation_euler = (0, 0, 0)
        sys.path.insert(0,str(repo/"tools"))
        import specimen_motion
        center={"copper":(.87,0),"bellwether":(.013,.096),"regent":(.006,-.032)}.get(kind,(0,0))
        specimen_motion.export(sys.modules[__name__],kind,kind,col,parent,center)
    elif "studio" in requested:
        # One revolution over eight seconds. Roll the rod on its long axis.
        studies.append((kind, col))
        turn = parent.rotation_euler.copy()
        axis = 0 if kind == "copper" else 1
        for frame in range(1, 194, 24):
            parent.rotation_euler[axis] = turn[axis] + tau * (frame - 1) / 192
            parent.keyframe_insert(data_path="rotation_euler", frame=frame)
        action = parent.animation_data.action
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve_data in bag.fcurves:
                        for keyframe in curve_data.keyframe_points:
                            keyframe.interpolation = "LINEAR"
    else:
        s.render.filepath = str(out / (kind + ".png"))
        b.ops.render.render(write_still=True)
        col.hide_render = True

if __name__ == "__main__" and "studio" in requested:
    # The scene selector isolates a specimen for rendering and editing.
    for index, (kind, col) in enumerate(studies):
        if index == 0:
            scene = s
        else:
            scene = b.data.scenes.new(kind.title())
            configure(scene)
            scene.world = s.world
            scene.collection.children.link(studio)
            scene.collection.children.link(col)
            s.collection.children.unlink(col)
            scene.camera = s.camera
        scene.name = f"{index + 1:02d}  {kind.title()}"
        scene.render.filepath = f"//turntables/{kind}-"
        scene.frame_set(1)
    s.frame_set(1)
    b.ops.file.pack_all()
    for area in b.context.screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_perspective = "CAMERA"
            area.spaces.active.overlay.show_overlays = False
            area.spaces.active.shading.color_type = "TEXTURE"
    b.ops.wm.save_as_mainfile(
        filepath=str(repo / "docs/petriverse-review/Specimen-studio.blend"), compress=True
    )
