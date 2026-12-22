"""Petriverse collection, Blender 5.2. Run from the repo root with
blender -b --factory-startup --python-exit-code 1 -P tools/microfauna.py -- game [ids...]
Use 'studio' and 'garden' in place of 'game' for the two editable turntable books.
"""

import sys
import random
import json
import re
from math import pi, tau, cos, sin, sqrt
from pathlib import Path
import bpy as b
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import specimens as kit
import specimen_motion

root = kit.repo
game = root / "prototype"
out = kit.out
books = root / "docs/petriverse-review"
films = json.loads((game / "data/creature_films.json").read_text())
# Special forms share the original palette but have their own skeleton.
skins = dict(
    amoeba="amoeba-v2",
    bell_bud="bellwether",
    warden="glass-regent",
    conjoined="conjoined-lobe-v2",
    twinspore="twinspore-lobe-v2",
    shellback="shellback-v2",
    food="desmid",
    cyst="toxic-cyst",
    spore="pearl-spore",
    phage="silver-phage",
)
original = {"regent", "bellwether", "bacterium"}
plankton = ["pennate", "ciliate", "centric", "pond_amoeba"]
skins.update({key: "pond-brightfield-life" for key in plankton})
subjects = [k for k in films if k not in original] + ["cell", "organs"] + plankton
garden = {"spore", "food", "cyst", "grazer", "divider"}
if not kit.portable:
    # Small independent books keep editable sources within file-host limits.
    garden_book = "garden" in kit.requested
    subjects = [
        k
        for k in subjects
        if (films.get(k, {}).get("kind") in garden or k in plankton) == garden_book
    ]
requested = [k for k in kit.requested if k not in ["game", "studio", "garden"]]
if requested:
    assert set(requested) <= set(subjects), requested
    subjects = requested


def cords(label, paths, dye, width):
    if paths:
        kit.curve(label, paths, dye, width, col, rig)


def drops(label, seeds, dye):
    if seeds:
        kit.batches(label, seeds, dye, col, rig)


def ring(center, rx, ry, tilt=0, count=49):
    return [
        (
            center[0] + rx * cos(a),
            center[1] + ry * sin(a),
            center[2] + tilt * sin(2 * a),
        )
        for a in np.linspace(0, tau, count)
    ]


def transverse(y, r, phase=0):
    return [
        (r * cos(a), y + 0.016 * sin(6 * a + phase), r * sin(a))
        for a in np.linspace(0, tau, 37)
    ]


def phage():
    # A faceted, tessellated case with a suspended core, six independent
    # trusses, articulated knees and two contra-wound sliding collars.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
    for p in bm.verts:
        p.co = Vector((p.co.x * 1.17, 2.88 + p.co.y * 1.53, p.co.z * 1.17))
    frame = [[tuple(v.co) for v in e.verts] for e in bm.edges]
    joints = [(tuple(v.co), 0.069) for v in bm.verts]
    facets = []
    for f in bm.faces:
        center = f.calc_center_median()
        facets.append((center, 0.054))
        for v in f.verts:
            facets.append((v.co.lerp(center, 0.46), 0.028))
    d = b.data.meshes.new("Silica windows")
    bm.to_mesh(d)
    bm.free()
    d.materials.append(kit.veil)
    kit.add("Capsid windows", d, col, rig)
    cords("Silver cage", frame, kit.ice, 0.026)
    drops("Pearl rivets", joints + facets, kit.fiber)
    coil = []
    for k in range(3):
        coil.append(
            [
                (
                    0.92 * cos(t + k * 2.1) * sin(t / 8),
                    2.88 + 1.27 * cos(t / 8),
                    0.92 * sin(t + k * 2.1) * sin(t / 8),
                )
                for t in np.linspace(0, 8 * pi, 176)
            ]
        )
    cords("Opal core", coil, kit.silver, 0.055)
    motes = []
    for i in range(430):
        a = rng.uniform(0, tau)
        t = rng.uniform(-1, 1)
        r = sqrt(1 - t * t) * rng.uniform(0.28, 1.02)
        motes.append(
            ((r * cos(a), 2.88 + 1.32 * t, r * sin(a)), rng.uniform(0.018, 0.066))
        )
    drops("Pearl lattice", motes, kit.veil)
    cords(
        "Silver cage neck",
        [
            transverse(y, r)
            for y, r in [
                (1.41, 0.4),
                (1.32, 0.39),
                (1.22, 0.34),
                (1.14, 0.29),
                (-1.69, 0.31),
                (-1.8, 0.37),
                (-1.93, 0.29),
            ]
        ],
        kit.ice,
        0.058,
    )
    cords("Opal piston", [[(0, 1.41, 0), (0, -2.23, 0)]], kit.silver, 0.173)
    cords(
        "Pearl sheath",
        [transverse(1.06 - 0.142 * i, 0.226, 0.41 * i) for i in range(20)],
        kit.veil,
        0.048,
    )
    paths = []
    for k in range(6):
        a = k * tau / 6
        paths.append(
            [
                (0.25 * cos(a + 4.9 * t), 1.12 - 2.82 * t, 0.25 * sin(a + 4.9 * t))
                for t in np.linspace(0, 1, 65)
            ]
        )
    cords("Silver twist", paths, kit.ice, 0.021)
    legs, knees, tips, tendons = [], [], [], []
    for k in range(6):
        a = k * tau / 6 + 0.23

        def point(r, y, rot=0):
            return Vector((r * cos(a + rot), y, r * sin(a + rot)))

        base, elbow, knee, foot = (
            point(0.24, -1.79),
            point(1.24, -1.15),
            point(2.22, -2.41, 0.11),
            point(2.73, -4.03, 0.23),
        )
        for start, end in ((base, elbow), (elbow, knee), (knee, foot)):
            legs.append([(*start, 1.45), (*start.lerp(end, 0.17), 0.91), (*end, 0.66)])
            for t in [0.15, 0.31, 0.70, 0.84]:
                knees.append((start.lerp(end, t), 0.052))
        tendons.append([base, point(0.63, -2.24), point(1.18, -2.39), knee])
        knees.extend([(base, 0.125), (elbow, 0.098), (knee, 0.089), (foot, 0.096)])
        tips.append([(*foot, 1.6), (*point(2.66, -4.18, 0.23), 0.33)])
    cords("Silver struts", legs, kit.ice, 0.04)
    cords("Opal tethers", tendons, kit.veil, 0.021)
    drops("Pearl joints", knees, kit.fiber)
    cords("Pearl grips", tips, kit.fiber, 0.065)


# Maximum valve height, height of the central boss, attachment count and
# length of the outer filaments, number of ribs / chamber septa.
PROFILES = {
    "pennate": (0.42, 0.05, 0, 0, 0),
    "ciliate": (0.83, 0.11, 92, 0.10, 0),
    "centric": (0.45, 0.15, 0, 0, 25),
    "pond_amoeba": (0.59, 0.19, 0, 0, 0),
    "amoeba": (0.69, 0.25, 0, 0, 0),
    "amber_nautilus": (1.38, 0.34, 0, 0, 9),
    "bell_bud": (0.98, 0.35, 52, 0.27, 11),
    "bramble_cyst": (1.18, 0.26, 45, 0.2, 4),
    "cell": (1.72, 0.35, 85, 0.17, 0),
    "chalice_grazer": (0.79, 0.24, 96, 0.26, 17),
    "comet_spore": (0.64, 0.18, 16, 0.18, 0),
    "comb_grazer": (0.71, 0.27, 61, 0.22, 0),
    "conjoined": (0.69, 0.33, 6, 0.09, 6),
    "crown_cyst": (0.95, 0.27, 23, 0.13, 8),
    "crown_rotifer": (0.82, 0.21, 123, 0.18, 0),
    "cyst": (1.14, 0.29, 19, 0.12, 8),
    "divider": (0.65, 0.15, 24, 0.19, 0),
    "drifter": (0.92, 0.23, 125, 0.22, 0),
    "fern_desmid": (0.66, 0.20, 36, 0.14, 0),
    "food": (0.90, 0.17, 39, 0.07, 3),
    "glass_harp": (0.43, 0.17, 22, 0.09, 0),
    "glasswing_spore": (0.48, 0.28, 0, 0, 3),
    "glowdrift": (0.61, 0.28, 24, 0.11, 0),
    "grazer": (0.75, 0.24, 142, 0.26, 12),
    "hourglass_divider": (0.86, 0.16, 43, 0.13, 0),
    "lace_parasite": (0.46, 0.22, 61, 0.12, 0),
    "lantern_grazer": (0.89, 0.21, 93, 0.17, 0),
    "moonlace": (0.45, 0.44, 30, 0.14, 6),
    "needle_hunter": (0.50, 0.16, 102, 0.18, 0),
    "parasite": (0.69, 0.13, 124, 0.21, 0),
    "prism_hunter": (0.62, 0.22, 8, 0.16, 4),
    "ribbon_divider": (0.47, 0.17, 146, 0.20, 0),
    "ribbon_hunter": (0.55, 0.22, 151, 0.23, 0),
    "sail_spore": (0.49, 0.24, 33, 0.14, 3),
    "shellback": (1.21, 0.32, 0, 0, 8),
    "sieve_alga": (0.49, 0.18, 16, 0.06, 6),
    "snow_spore": (0.67, 0.27, 124, 0.18, 6),
    "spiral_alga": (0.61, 0.2, 65, 0.07, 0),
    "spore": (1.4, 0.31, 22, 0.22, 3),
    "sundial_alga": (0.56, 0.2, 18, 0.08, 12),
    "thistle_capsule": (0.72, 0.28, 23, 0.08, 0),
    "trident_hunter": (0.6, 0.23, 21, 0.19, 3),
    "twinspore": (0.48, 0.15, 36, 0.14, 0),
    "veil_parasite": (0.48, 0.2, 7, 0.13, 4),
    "warden": (0.74, 0.24, 0, 0, 10),
}
PIVOTS = {
    "grazer": (0.50, 0.485),
    "parasite": (0.425, 0.405),
    "divider": (0.492, 0.516),
    "food": (0.499, 0.547),
    "spore": (0.514, 0.526),
    "shellback": (0.4996, 0.5119),
    "conjoined": (0.5005, 0.506),
    "twinspore": (0.498, 0.5873),
    "cyst": (0.5, 0.51),
    "warden": (0.501, 0.505),
    "bell_bud": (0.502, 0.485),
    "amoeba": (0.534, 0.463),
}
for source in ["creature_forms", "expedition_creatures"]:
    text = (game / "scripts" / (source + ".gd")).read_text()
    for key, x, y in re.findall(
        r'"id":\s*"([^"]+)".*?"uv":\s*Vector2\(([\d.]+),\s*([\d.]+)\)', text
    ):
        PIVOTS[key] = (float(x), float(y))


def blur(a, count):
    for _ in range(count):
        a = (
            4 * a
            + np.roll(a, 1, 0)
            + np.roll(a, -1, 0)
            + np.roll(a, 1, 1)
            + np.roll(a, -1, 1)
        ) / 8
    return a


def field(mask):
    """Distance inside each independent branch, including holes between arms."""
    edge = mask.copy()
    edge[[0, -1], :] = False
    edge[:, [0, -1]] = False
    d = np.where(edge, 200.0, 0.0)
    for step in range(min(d.shape) // 2):
        d2 = np.minimum(
            d,
            1
            + np.minimum.reduce(
                [np.roll(d, n, axis) for n in [-1, 1] for axis in [0, 1]]
            ),
        )
        d2 = np.minimum(
            d2,
            sqrt(2)
            + np.minimum.reduce(
                [np.roll(d, (i, j), (0, 1)) for i in [-1, 1] for j in [-1, 1]]
            ),
        )
        if np.array_equal(d, d2):
            break
        d = d2
    return blur(d, 3)


def mantle(plate, d, x, y, z, lower, uv):
    """Fit a second, opaque surface just inside the valves. Wrap the side
    texture over five rounded rings along each outer AND inner boundary."""
    m, n = d.shape
    grid = np.arange(n * m).reshape(m, n)
    a = grid[:-1, :-1].ravel()
    top = np.stack([a, a + 1, a + 1 + n, a + n], 1)
    top = top[d.ravel()[top].min(axis=1) > 0.87]
    edge = set()
    for face in top.tolist():
        for j, i in zip(face[-1:] + face[:-1], face):
            if (i, j) in edge:
                edge.remove((i, j))
            else:
                edge.add((j, i))
    # Neighbour averaging removes stair steps without filling holes.
    rim = np.array(sorted(edge))
    bound, links = np.unique(rim.ravel(), return_inverse=True)
    links = links.reshape(-1, 2)
    xy = np.stack((x, y), -1).reshape(-1, 2)
    outline = xy[bound]
    for _ in range(5):
        smooth = outline * 2
        weights = np.full(len(bound), 2.0)
        for i in range(2):
            np.add.at(smooth, links[:, i], outline[links[:, 1 - i]])
            np.add.at(weights, links[:, i], 1.0)
        outline = smooth / weights[:, None]
    xy[bound] = outline
    gy, gx = np.gradient(blur(d, 3))
    normal = np.stack((gx, gy), -1).reshape(-1, 2)
    normal /= np.maximum(0.16, np.linalg.norm(normal, axis=1, keepdims=True))
    toward = normal[bound]
    layers = []
    maps = []
    keep, indices = np.unique(top.ravel(), return_inverse=True)
    first = indices.reshape(-1, 4)
    size = len(keep)
    faces = [first, first[:, ::-1] + size]
    for sign in [z, lower]:
        layers.append(np.column_stack((xy[keep], sign.ravel()[keep] * 0.91)))
        maps.append(uv[keep] + normal[keep] * 0.012)
    left = np.searchsorted(keep, bound)
    last = left
    k = 2 * size
    for t in np.linspace(0, pi, 9)[1:]:
        if t < pi:
            center = outline - 0.115 * toward * sin(t)
            hi = z.ravel()[bound]
            lo = lower.ravel()[bound]
            levels = (hi + lo + (hi - lo) * cos(t)) * 0.455
            layers.append(np.column_stack([center, levels]))
            maps.append(uv[bound] + toward * (0.012 + 0.065 * sin(t)))
            current = np.arange(k, k + len(bound))
            k += len(bound)
        else:
            current = left + size
        # The front border runs counter-clockwise. The outside wall winds back.
        faces.append(
            np.stack(
                (
                    last[links[:, 1]],
                    last[links[:, 0]],
                    current[links[:, 0]],
                    current[links[:, 1]],
                ),
                1,
            )
        )
        last = current
    vs = np.concatenate(layers)
    fs = np.concatenate(faces)
    coords = np.concatenate(maps)
    # Near concave notches, keep a sampled UV on the same side of the hole.
    # Pull transparent samples back toward the nearest point of solid tissue.
    kx = np.rint(coords[:, 0] * (n - 1)).astype(int).clip(0, n - 1)
    ky = np.rint(coords[:, 1] * (m - 1)).astype(int).clip(0, m - 1)
    for _ in range(4):
        need = d[ky, kx] < 2.0
        if not need.any():
            break
        coords[need] += normal[ky[need] * n + kx[need]] * 0.013
        kx = np.rint(coords[:, 0] * (n - 1)).astype(int).clip(0, n - 1)
        ky = np.rint(coords[:, 1] * (m - 1)).astype(int).clip(0, m - 1)
    surface = kit.shell_material(plate)
    shader = surface.node_tree.nodes.get("Principled BSDF")
    for link in list(shader.inputs["Alpha"].links):
        surface.node_tree.links.remove(link)
    shader.inputs["Alpha"].default_value = 1
    ob = kit.mesh("Cortex", vs.tolist(), fs.tolist(), surface, col, rig)
    ob.data.uv_layers.new(name="Marginal pigment").data.foreach_set(
        "uv", coords[fs.ravel()].astype("f").ravel()
    )


def sculpt(plate):
    height, bulge, n_hairs, length, ribs = PROFILES[subject]
    w, h = plate.size
    data = np.empty(w * h * 4, dtype="f")
    plate.pixels.foreach_get(data)
    rgba = data.reshape(h, w, 4)
    if subject in plankton:
        idx = plankton.index(subject)
        h, w = h // 2, w // 2
        ay, ax = 1 - idx // 2, idx % 2
        rgba = rgba[ay * h : ay * h + h, ax * w : ax * w + w]
    n = (76 if subject in plankton else 112) if kit.portable else 161
    m = round(n * h / w)
    u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, m))
    x = (u - 0.5) * 6.4
    y = (v - 0.5) * 6.4 * h / w
    px, py = PIVOTS.get(subject, (0.5, 0.5))
    cx, cy = (px - 0.5) * 6.4, (0.5 - py) * 6.4 * h / w
    theta = np.arctan2(y - cy, x - cx)
    rad = np.hypot(x - cx, y - cy)
    sample = rgba[np.rint(v * (h - 1)).astype(int), np.rint(u * (w - 1)).astype(int)]
    alpha = sample[:, :, 3]
    # Supersample the alpha channel alone to keep fine cilia in the envelope.
    soft = alpha.copy()
    for a in [-0.32, 0.32]:
        for b0 in [-0.32, 0.32]:
            soft = np.maximum(
                soft,
                rgba[
                    np.rint(np.clip(v + b0 / m, 0, 1) * (h - 1)).astype(int),
                    np.rint(np.clip(u + a / n, 0, 1) * (w - 1)).astype(int),
                    3,
                ],
            )
    d = field(blur(soft, 2) > 0.43)
    r = np.clip(d / max(4, d.max()), 0, 1)
    depth = height * blur(np.sqrt(2 * r - r * r), 3)
    dome = bulge * np.exp(-(rad**2) / 0.27)
    if ribs:
        depth *= 1 + 0.071 * np.cos(theta * ribs + 0.3 * np.sin(rad * 4)) * np.minimum(
            1, rad
        )
    if kind == "divider":
        depth *= 1 - 0.25 * np.exp(-((x / 0.25) ** 2))
    if subject == "bell_bud":
        depth += 0.25 * np.exp(-((x + 0.59) ** 2 + (y + 0.24) ** 2) / 0.18)
    if subject == "warden":
        depth += 0.16 * np.exp(-((abs(x) - 0.83) ** 2 + (y * 0.61) ** 2) / 0.14)
    if subject == "amber_nautilus":
        depth += 0.09 * np.cos(13 * rad - theta * 2) * r
    if kind == "amoeba":
        depth += 0.09 * (np.sin(3 * x) + np.cos(5 * y)) * r
    grain = blur(sample[:, :, :3].mean(axis=-1), 1)
    if subject in ("cell", "shellback", "amoeba", "spore"):
        depth = blur(depth, 6)
        dome *= 0.48
    z = 0.008 + depth + dome + 0.048 * grain
    # Dorsal and ventral surfaces have different relief and share a closed rim.
    lower = -z * (0.86 + 0.13 * np.sin(theta * 3 + 0.8) * r) - 0.04 * r
    corners = np.arange(n * m).reshape(m, n)[:-1, :-1].ravel()
    active = blur(soft, 5) > 0.0003
    idx = corners[
        (active[:-1, :-1] | active[1:, :-1] | active[:-1, 1:] | active[1:, 1:]).ravel()
    ]
    top = np.stack([idx, idx + 1, idx + n + 1, idx + n], 1)
    edges = set()
    for face in top.tolist():
        for j, i in zip(face[-1:] + face[:-1], face):
            if (i, j) in edges:
                edges.remove((i, j))
            else:
                edges.add((j, i))
    count = m * n
    sides = np.array([[j, i, i + count, j + count] for i, j in sorted(edges)])
    faces = np.concatenate([top, top[:, ::-1] + count, sides])
    vs = np.concatenate(
        [np.stack([x, y, depths], -1).reshape(-1, 3) for depths in [z, lower]]
    )
    used, remap = np.unique(faces.ravel(), return_inverse=True)
    obj = kit.mesh(
        "Dorsal folded membrane",
        vs[used].tolist(),
        remap.reshape(-1, 4).tolist(),
        kit.shell_material(plate),
        col,
        rig,
    )
    uv = np.stack([u, v], -1).reshape(-1, 2)
    obj.data.uv_layers.new(name="Original pigment").data.foreach_set(
        "uv", uv[faces.ravel() % count].astype("f").ravel()
    )
    mantle(plate, d, x, y, z, lower, uv)

    def grid(a, b0):
        return int(np.clip(round((b0 * w / h / 6.4 + 0.5) * (m - 1)), 0, m - 1)), int(
            np.clip(round((a / 6.4 + 0.5) * (n - 1)), 0, n - 1)
        )

    def roof(a, b0):
        return z[grid(a, b0)]

    def at(a, r):
        return cx + r * cos(a), cy + r * sin(a)

    def endpoint(a):
        candidates = [
            i * 0.045 for i in range(4, 68) if d[grid(*at(a, i * 0.045))] > 1.75
        ]
        return max(candidates) if candidates else 0

    # Appendages grow out of the thickened boundary and curve through depth.
    gy, gx = np.gradient(d)
    boundary = np.argwhere((d > 0.94) & (d < 2.2) & (alpha > 0.28))
    rng.shuffle(boundary)
    hairs = []
    tips = []
    for iy, ix in boundary[:n_hairs]:
        a = np.arctan2(-gy[iy, ix], -gx[iy, ix])
        strand = []
        turn = rng.uniform(0.19, 0.63) * (-1 if kind == "grazer" else 1)
        reach = length * rng.uniform(0.74, 1.38) + 0.09
        dz = rng.uniform(-0.22, 0.28)
        for t in np.linspace(0, 1, 8):
            strand.append(
                (
                    x[iy, ix] + reach * t * cos(a + turn * t),
                    y[iy, ix] + reach * t * sin(a + turn * t),
                    z[iy, ix] * 0.51 + dz * t + 0.036 * sin(pi * t),
                    1.4 - t,
                )
            )
        hairs.append(strand)
        if kind in ["cyst", "food", "spore"]:
            tips.append((strand[-1][:3], rng.uniform(0.012, 0.032)))
    cords("Swimming fringe", hairs, kit.fiber, 0.009)
    drops("Dew pearls", tips, kit.ice)
    # Raised ribs follow the actual pigment rather than crossing negative space.
    arcs = []
    if ribs:
        for j in range(ribs):
            a = tau * j / ribs + pi / 2
            path = []
            for t in np.linspace(0.32, 2.88, 46):
                p = at(a + 0.044 * sin(t * 2), t)
                if d[grid(*p)] < 1.8:
                    if len(path) > 4:
                        arcs.append(path)
                    path = []
                    continue
                path.append((*p, roof(*p) + 0.016))
            if len(path) > 4:
                arcs.append(path)
    cords("Prism sutures", arcs, kit.ice, 0.013 if kind == "shellback" else 0.008)
    # Volumetric suspended cells, including the peripheral glow of the vents.
    stars = []
    pool = np.argwhere((d > 2.4) & (alpha > 0.54))
    rng.shuffle(pool)
    for iy, ix in pool[:310]:
        stars.append(
            (
                (x[iy, ix], y[iy, ix], rng.uniform(-0.78, 0.91) * z[iy, ix]),
                rng.uniform(0.012, 0.047),
            )
        )
    drops("Internal motes", stars, kit.fiber)
    if kind not in ["food", "amoeba"]:
        heart = roof(cx, cy)
        core = 0.24 if kind == "spore" else 0.19
        kit.bead(
            "Nuclear refractor",
            (cx, cy, heart * 0.74),
            (core, core, heart * 0.27),
            kit.veil,
            col,
            rig,
            3,
        )
        cords(
            "Optical rim",
            [
                [
                    (a, b0, roof(a, b0) + 0.025)
                    for a, b0, _ in ring((cx, cy, 0), core, core)
                ]
            ],
            kit.ice,
            0.009,
        )
    special(cx, cy, at, roof, endpoint)
    if subject in plankton:
        # Keep the packed microscopy atlas shared between the four scenes.
        for item in col.objects:
            if item.type == "MESH" and item.data.uv_layers.active:
                for loop in item.data.uv_layers.active.data:
                    loop.uv = (loop.uv + Vector((ax, ay))) * 0.5


def special(cx, cy, at, roof, endpoint):
    if kind in ["shellback", "warden", "bell_bud"]:
        n = {"shellback": 8, "warden": 6, "bell_bud": 11}[kind]
        rails = []
        for j in range(n):
            a0 = j * tau / n
            for t in [0.69, 0.76]:
                path = []
                for a in np.linspace(a0 + 0.03, a0 + tau / n - 0.03, 17):
                    r = endpoint(a) * t
                    if r < 0.5:
                        continue
                    x, y = at(a, r)
                    path.append((x, y, roof(x, y) + 0.037))
                if len(path) > 3:
                    rails.append(path)
        cords("Valve armor", rails, kit.fiber, 0.024)
    if subject == "warden":
        cords(
            "Shield collars",
            [
                ring((0, 0, level), 1.78 + level * 0.13, 2.13, 0.11, 97)
                for level in [-0.29, 0, 0.29]
            ],
            kit.ice,
            0.042,
        )
        drops(
            "Pearl bracing",
            [
                ((1.78 * cos(a), 2.13 * sin(a), 0.05), 0.129)
                for a in np.linspace(0, tau, 12, endpoint=False)
            ],
            kit.fiber,
        )
    if subject == "amber_nautilus":
        cords(
            "Coiled keel",
            [
                [
                    (
                        cx + t * cos(a),
                        cy + t * sin(a),
                        roof(cx + t * cos(a), cy + t * sin(a)) + 0.04,
                    )
                    for a in np.linspace(0, 3.4 * pi, 128)
                    for t in [0.19 + 0.132 * a]
                ]
            ],
            kit.ice,
            0.021,
        )
    if subject == "bell_bud":
        kit.bead(
            "Bud lens", (-0.56, -0.29, 0.73), (0.44, 0.39, 0.58), kit.veil, col, rig, 3
        )
    if kind == "divider":
        bands = []
        for r in [0.23, 0.29, 0.36]:
            bands.append(
                [
                    (cx + 0.017 * sin(a * 3), cy + r * cos(a), r * sin(a))
                    for a in np.linspace(0, tau, 49)
                ]
            )
        cords("Separation rings", bands, kit.ice, 0.013)
    if kind == "amoeba":
        spheres = []
        for x, y, r in [
            (-1.18, 0.02, 0.29),
            (0.71, -0.39, 0.24),
            (1.64, 0.61, 0.19),
            (-0.64, -0.43, 0.10),
            (0.2, 0.67, 0.12),
        ]:
            p = (x, y, roof(x, y) * 0.74)
            kit.bead("Contractile vacuole", p, r, kit.veil, col, rig, 3)
            spheres.append((p, r * 0.55))
        drops("Suspended pearls", spheres, kit.ice)
    if kind in ["grazer", "drifter", "twinspore", "parasite"]:
        tails = []
        for j in range(3 if kind == "parasite" else 2):
            a = pi + 0.13 * (j - 1)
            r = endpoint(a)
            if r < 0.42:
                continue
            x, y = at(a, r)
            tails.append(
                [
                    (
                        x - 0.51 * t,
                        y + 0.092 * sin(5 * t + j) + 0.07 * t * j,
                        0.17 * sin(t * 5 + j),
                        1.42 - t,
                    )
                    for t in np.linspace(0, 1, 18)
                ]
            )
        cords("Motile pennants", tails, kit.fiber, 0.012)
    if kind in ["spore", "food", "cyst", "cell"]:
        beads = []
        ridges = []
        count = {"food": 3, "spore": 5, "cell": 4, "cyst": 8}[kind]
        for j in range(count):
            a = tau * j / count + pi * 0.5
            r = endpoint(a) * 0.58
            if r < 0.36:
                continue
            x, y = at(a, r)
            high = roof(x, y)
            if high < 0.23:
                continue
            beads.append(((x, y, high * 0.8), 0.12))
            ridges.append(
                [
                    (p, q, roof(p, q) + 0.01)
                    for p, q, _ in ring((x, y, 0), 0.13, 0.13, count=25)
                ]
            )
        drops("Chromatophores", beads, kit.veil)
        cords("Stomata", ridges, kit.fiber, 0.009)


def organs():
    # A removable, three-dimensional layer for every mutation. Z follows
    # Mother's live shell. The first three also change the outer contour.
    for idx, label in enumerate(
        [
            "fission",
            "elastic",
            "symbiosis",
            "enzyme",
            "lure",
            "filter",
            "feast",
            "grazer",
            "catalyst",
            "nursery",
            "frenzy",
            "residual",
        ]
    ):
        prefix = "Trait " + label + " "
        rays = []
        seeds = []
        for i in range([6, 3, 9, 5, 24, 13, 4, 18, 12, 5, 7, 15][idx]):
            angle = 2.4 * i + idx * 0.67

            def polar(a, r, z=0):
                return (
                    r * cos(a),
                    r * sin(a),
                    z + 1.36 * sqrt(max(0.03, 1 - (r / 2.74) ** 2)),
                )

            if label in ["elastic", "filter"]:
                r = 2.46 + 0.086 * i if label == "elastic" else 1.9 + 0.052 * i
                rays.append(
                    [
                        polar(a, r + 0.06 * sin(7 * a + i), 0.13 * sin(a * 4 + i))
                        for a in np.linspace(0, tau, 97)
                    ]
                )
            elif label in ["lure", "grazer", "residual"]:
                r = 3.04 if label == "lure" else 2.85
                for j in range(4 if label == "grazer" else 1):
                    rays.append(
                        [
                            (
                                *polar(
                                    angle
                                    + j * 0.019
                                    + t * (0.32 if label == "residual" else 0.07),
                                    2.26 + t * (r - 2.26),
                                    sin(4 * t) * 0.21,
                                ),
                                1.43 - t,
                            )
                            for t in np.linspace(0, 1, 17)
                        ]
                    )
                    if label == "lure":
                        seeds.append((rays[-1][-1][:3], 0.046))
            elif label in ["symbiosis", "fission", "frenzy"]:
                for sign in [-1, 1]:
                    rays.append(
                        [
                            polar(
                                angle
                                + sign * 0.13 * sin(pi * t)
                                + (0.81 * t if label == "frenzy" else 0),
                                0.5 + t * 1.93,
                                0.065,
                            )
                            for t in np.linspace(0, 1, 33)
                        ]
                    )
                seeds.append(
                    (polar(angle, 2.37, 0.08), 0.16 if label == "fission" else 0.078)
                )
            else:
                r = [1.26, 1.94, 1.65][i % 3]
                rad = {
                    "catalyst": 0.058,
                    "feast": 0.32,
                    "nursery": 0.22,
                    "enzyme": 0.154,
                }[label]
                p = polar(angle, r, 0.05)
                seeds.append((p, rad))
                rays.append(ring(p, rad * 1.37, rad * 1.21, 0.088, 33))
                if label == "catalyst":
                    for j in range(9):
                        seeds.append(
                            (
                                polar(angle + 0.13 * sin(j), r + 0.18 * cos(j), 0.11),
                                0.032,
                            )
                        )
        cords(prefix + "tubes", rays, kit.ice, 0.009 if label == "filter" else 0.022)
        drops(prefix + "organ", seeds, kit.fiber)


def export_model():
    if subject != "organs":
        px, py = PIVOTS.get(subject, (0.5, 0.5))
        ratio = plate.size[1] / plate.size[0] if subject != "phage" else 1.0
        center = ((px - 0.5) * 6.4, (0.5 - py) * 6.4 * ratio)
        return specimen_motion.export(kit, subject, kind, col, rig, center)
    b.ops.object.select_all(action="DESELECT")
    for obj in col.objects:
        if obj.type == "CURVE":
            obj.select_set(True)
    if b.context.selected_objects:
        b.context.view_layer.objects.active = b.context.selected_objects[0]
        b.ops.object.convert(target="MESH")
    for obj in col.objects:
        obj.select_set(True)
    b.ops.export_scene.gltf(
        filepath=str(out / (subject + ".glb")),
        export_format="GLB",
        use_selection=True,
        export_materials="NONE",
        export_animations=False,
        export_texcoords=True,
        export_normals=True,
        export_yup=True,
    )


def save_studio():
    for index, (key, collection, parent) in enumerate(studies):
        scene = kit.s if index == 0 else b.data.scenes.new(key)
        if index:
            kit.configure(scene)
            scene.world = kit.s.world
            scene.collection.children.link(kit.studio)
            scene.collection.children.link(collection)
            kit.s.collection.children.unlink(collection)
            scene.camera = kit.s.camera
        if key == "phage":
            scene.camera = kit.camera(
                "Portrait, full sheath", (0, 0, 14), 9.8, collection
            )
        scene.name = key.replace("_", " ").title()
        scene.render.filepath = "//turntables/" + key + "-"
        for frame in range(1, 194, 24):
            parent.rotation_euler = (0.20, -0.4 + tau * (frame - 1) / 192, 0)
            parent.keyframe_insert(data_path="rotation_euler", frame=frame)
        for layer in parent.animation_data.action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve in bag.fcurves:
                        for pt in curve.keyframe_points:
                            pt.interpolation = "LINEAR"
        scene.frame_set(1)
    b.ops.file.pack_all()
    for area in b.context.screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_perspective = "CAMERA"
            area.spaces.active.overlay.show_overlays = False
            area.spaces.active.shading.color_type = "TEXTURE"
    b.ops.wm.save_as_mainfile(
        filepath=str(
            books / ("Garden-life.blend" if garden_book else "Microfauna.blend")
        ),
        compress=True,
    )


studies = []
for subject in subjects:
    col = kit.coll(subject)
    rig = kit.carrier("Anatomy " + subject, col)
    kind = films.get(subject, {}).get("kind", subject)
    rng = random.Random(subject)
    if subject == "phage":
        phage()
    elif subject == "organs":
        organs()
    else:
        plate = b.data.images.load(
            str(game / "assets/organisms" / (skins.get(subject, subject) + ".png"))
        )
        sculpt(plate)
    if kit.portable:
        export_model()
    else:
        studies.append((subject, col, rig))
if not kit.portable:
    save_studio()
