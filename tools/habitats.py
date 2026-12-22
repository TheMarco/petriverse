"""Render the submerged, non-interactive rim of each dish in Blender 5.2.

From the project root run blender -b --factory-startup -P tools/habitats.py
or pass -- glassgarden to render a single habitat.
"""

import random
import sys
from math import cos, pi, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector


def studio():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 8
    scene.cycles.use_denoising = False
    scene.render.resolution_x = scene.render.resolution_y = 1152
    scene.render.resolution_percentage = 100
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    bpy.ops.object.camera_add(location=(0, 0, 14))
    scene.camera = bpy.context.object
    scene.camera.data.type = "ORTHO"
    scene.camera.data.ortho_scale = 11.2  # playable disk radius 5
    scene.world = bpy.data.worlds.new("Aqueous")
    scene.world.color = (0.015, 0.03, 0.045)
    for x, y, power, color in [
        (-6, 3, 710, (0.72, 0.88, 1)),
        (5, -2, 490, (1, 0.83, 0.52)),
        (3, 5, 320, (0.45, 1, 0.87)),
    ]:
        bpy.ops.object.light_add(type="AREA", location=(x, y, 2))
        light = bpy.context.object
        light.rotation_euler = (-light.location).to_track_quat("-Z", "Y").to_euler()
        light.data.energy = power
        light.data.color = color
        light.data.size = 4
    return scene


def pigment(rgb):
    material = bpy.data.materials.new("Silicate")
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Metallic"].default_value = 0.25
    shader.inputs["Roughness"].default_value = 0.34
    shader.inputs["Coat Weight"].default_value = 0.4
    return material


def spindle(a, b, radius, dye=0, ribs=8, waist=1.0):
    # Closed fluted hull along an arbitrary three-dimensional axis.
    axis = b - a
    side = axis.normalized().cross(Vector((0, 0, 1))).normalized()
    up = side.cross(axis.normalized())
    for i in range(13):
        t = i / 12
        center = a + axis * t
        width = radius * max(0.001, sin(pi * t)) ** waist
        for j in range(ribs):
            angle = tau * j / ribs
            k = len(vertices)
            vertices.append(center + (side * cos(angle) + up * sin(angle)) * width)
            nxt = k + 1 if j < ribs - 1 else k - ribs + 1
            if i:
                faces.append((k - ribs, k, nxt, nxt - ribs))
                colors.append(dye)
        if i in (0, 12):
            cap = tuple(range(len(vertices) - ribs, len(vertices)))
            faces.append(cap if i == 0 else cap[::-1])
            colors.append(dye)


def radial(angle):
    return Vector((cos(angle), sin(angle), 0))


def stillwater():
    # Broad, open centre. Small fragments settle in horizontal drifts.
    for theta in (0.5, 1.24, 2.4, 3.58, 4.63, 5.91):
        bank = radial(theta) * 4.43
        for _ in range(44):
            p = bank + Vector((random.gauss(0, 0.64), random.gauss(0, 0.22), uniform(-0.3, 0.3)))
            if not 3.45 < p.length < 5.1:
                continue
            size = uniform(0.018, 0.085)
            direction = Vector((uniform(1, 4), uniform(-0.42, 0.42), 0)) * size
            spindle(p - direction, p + direction, size * uniform(0.25, 0.77), random.choice((0, 0, 1, 2)))


def glassgarden():
    # Fans of striped pennate diatoms rooted beyond the edge of the objective.
    for theta in (0.16, 0.89, 2.31, 2.95, 3.97, 4.39, 5.54):
        root = radial(theta) * 5.18
        for i in range(11):
            axis = -radial(theta + (i - 5) * 0.114 + uniform(-0.04, 0.04))
            axis.z = uniform(-0.34, 0.34)
            tip = root + axis * uniform(0.54, 2.04)
            start = root.lerp(tip, uniform(0.06, 0.37))
            width = uniform(0.052, 0.135)
            spindle(root, tip, 0.014, 1)
            spindle(start, tip, width, i % 3, 10, 0.76)
            cross = axis.cross(Vector((0, 0, 1))).normalized()
            for j in range(1, 17):
                t = j / 17
                mid = start.lerp(tip, t)
                r = width * sin(t * pi) ** 0.76
                mid.z += r * 0.86
                spindle(mid - cross * r * 0.76, mid + cross * r * 0.76, 0.011, 1, 5)


def blue_deep():
    # Suspended colonies curve out of the focal plane. Each link has a
    # separate translucent-looking collar and a narrow attachment point.
    for x in (-4.55, -3.71, -2.9, 1.27, 3.58, 4.28):
        wave = uniform(0, tau)
        radius = uniform(0.063, 0.151)
        y = -5.2
        while y < 5.2:
            bend = y * 1.3 + wave
            p = Vector((x + 0.37 * sin(bend), y, 0.3 * cos(bend)))
            y += radius * 2.3
            if not 3.0 < p.length < 5.35:
                continue
            axis = Vector((0.48 * cos(bend), 1, -0.39 * sin(bend))).normalized()
            r = radius * uniform(0.78, 1.06)
            spindle(p - axis * radius * 1.37, p + axis * radius * 1.37, r * 0.19, 1)
            spindle(p - axis * r, p + axis * r, r, 0, 14, 0.45)
            spindle(p - axis * r * 0.13, p + axis * r * 0.13, r * 1.09, 1, 14, 0.22)
    for theta in (0.85, 2.05, 4.23, 5.37):
        p = radial(theta) * 4.29
        axis = radial(theta + 1.28)
        spindle(p - axis * 0.79, p + axis * 0.6, 0.32, 0, 18, 0.68)
        for sign in (-1, 1):
            spindle(p - axis * 0.42, p - axis * 1.18 + radial(theta) * sign * 0.23, 0.046)


out = Path(__file__).resolve().parents[1] / "prototype/assets/specimens"
requested = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
for build in (stillwater, glassgarden, blue_deep):
    name = build.__name__
    if requested and name not in requested:
        continue
    random.seed(name)
    uniform = random.uniform
    scene = studio()
    vertices, faces, colors = [], [], []
    build()
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    for rgb in ((0.068, 0.23, 0.28), (0.56, 0.83, 0.82), (0.30, 0.28, 0.11)):
        mesh.materials.append(pigment(rgb))
    mesh.polygons.foreach_set("material_index", colors)
    mesh.update()
    scene.collection.objects.link(bpy.data.objects.new(name, mesh))
    scene.render.filepath = str(out / (name + ".png"))
    bpy.ops.render.render(write_still=True)
