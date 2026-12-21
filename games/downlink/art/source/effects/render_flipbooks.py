"""Render tightly packed, transparent D15 flipbooks with Blender Cycles."""

from math import cos, exp, pi, sin, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector


OUTPUT = Path(__file__).resolve().parents[2] / "effects"
FIRE = ("#fff2c7", "#ffd684", "#f89c43", "#d65e24", "#913723")
SMOKE = ("#756662", "#594b48", "#403639", "#342c32")
AMBER = ("#fff0bf", "#ffba62", "#f27829")
TEAL = ("#b0fcff", "#44e6f4", "#12a9bd", "#187281")


def linear_color(hex_color):
    channels = [int(hex_color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(value / 12.92 if value < 0.04045 else ((value + 0.055) / 1.055) ** 2.4
                 for value in channels)


def surface(color, alpha=1.0, rounded=False):
    key = f"{color}-{round(alpha * 24)}-{rounded}"
    material = bpy.data.materials.get(key)
    if material:
        return material
    material = bpy.data.materials.new(key)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = (*linear_color(color), 1)
    if rounded:
        geometry = nodes.new("ShaderNodeNewGeometry")
        diffuse = nodes.new("ShaderNodeVectorMath")
        diffuse.operation = "DOT_PRODUCT"
        diffuse.inputs[1].default_value = (-0.48, 0.62, 0.62)
        links.new(geometry.outputs["Normal"], diffuse.inputs[0])
        light = nodes.new("ShaderNodeMapRange")
        light.inputs["From Min"].default_value = -0.5
        light.inputs["To Min"].default_value = 0.33
        light.inputs["To Max"].default_value = 1.22
        links.new(diffuse.outputs["Value"], light.inputs["Value"])
        links.new(light.outputs["Result"], emission.inputs["Strength"])
    if alpha < 1:
        mix = nodes.new("ShaderNodeMixShader")
        mix.inputs[0].default_value = round(alpha * 24) / 24
        links.new(nodes.new("ShaderNodeBsdfTransparent").outputs[0], mix.inputs[1])
        links.new(emission.outputs[0], mix.inputs[2])
        links.new(mix.outputs[0], output.inputs["Surface"])
    else:
        links.new(emission.outputs[0], output.inputs["Surface"])
    return material


def puff(center, radius, aspect, color, alpha):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=radius, location=center)
    obj = bpy.context.object
    obj.scale = aspect
    obj.data.materials.append(surface(color, alpha, rounded=True))
    for face in obj.data.polygons:
        face.use_smooth = True


def streak(origin, angle, length, width, color, alpha=1.0, tapered=True):
    direction = Vector((cos(angle), sin(angle), 0))
    normal = Vector((-sin(angle), cos(angle), 0))
    start = Vector(origin)
    end = start + length * direction
    far_width = width * (0.25 if tapered else 1.0)
    vertices = [start - width * normal, end - far_width * normal,
                end + far_width * normal, start + width * normal]
    mesh = bpy.data.meshes.new("Streak")
    mesh.from_pydata(vertices, [], [(0, 1, 2, 3)])
    obj = bpy.data.objects.new("Streak", mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(surface(color, alpha))


def explosion(x, y, t, size, seed, large):
    rng = Random(seed)
    for index in range(13 if large else 9):
        angle = rng.uniform(0, tau)
        speed = rng.uniform(0.13, 0.30) * size
        radius = rng.uniform(0.09, 0.16) * size
        delay = rng.uniform(0, 0.12)
        aspect = (rng.uniform(0.75, 1.15), rng.uniform(0.74, 1.06), 0.7)
        age = t - delay
        if age <= 0:
            continue
        distance = speed * (1 - exp(-5.4 * age))
        rise = size * age * (0.15 if large else 0.08)
        center = (x + cos(angle) * distance, y + sin(angle) * distance * 0.76 + rise, index * 0.05)
        alpha = min(age * 9, 0.87) * (1 - min(age, 1)) ** 1.7
        if alpha > 0.035:
            puff(center, radius * (0.55 + age * 1.35), aspect, SMOKE[index % len(SMOKE)], alpha)

    for index in range(11 if large else 8):
        angle = rng.uniform(0, tau)
        radius = rng.uniform(0.055, 0.13) * size
        speed = rng.uniform(0.16, 0.30) * size
        delay = rng.uniform(-0.035, 0.10)
        lifespan = rng.uniform(0.31, 0.52)
        age = (t - delay) / lifespan
        if not 0 < age < 1:
            continue
        distance = speed * (0.12 + 0.84 * age)
        heat = min(4, int(4.3 * age + index % 2 * 0.7))
        center = (x + cos(angle) * distance, y + sin(angle) * distance * 0.88, 1.0 + index * 0.09)
        puff(center, radius * (0.45 + 0.83 * sin(pi * age) ** 0.55),
             (1.0, 0.88, 0.6), FIRE[heat], min(1.0, (1 - age) * 2.8))

    if t < 0.37:
        radius = size * (0.095 + 0.073 * sin(pi * t / 0.37)) * (1 - t / 0.49)
        puff((x, y, 3), radius, (1, 0.9, 0.65), FIRE[min(3, int(t * 11))], 1)
    for index in range(13 if large else 8):
        angle = rng.uniform(0, tau)
        speed = rng.uniform(0.34, 0.52) * size
        life = rng.uniform(0.34, 0.65)
        if t < life:
            distance = speed * (0.13 + t * 1.18)
            origin = (x + cos(angle) * distance, y + sin(angle) * distance - size * t * t * 0.15, 5)
            streak(origin, angle, max(0.65, (1 - t / life) * size * 0.07),
                   0.42, AMBER[min(2, int(5 * t))], min(1, (1 - t / life) * 2))


def impact(x, y, t, size):
    rng = Random(31)
    if t < 0.34:
        puff((x, y, 1), size * (0.1 - t * 0.16), (0.91, 1.1, 0.7), AMBER[int(t * 7)], 1)
    for index in range(13):
        angle = rng.uniform(-0.45, 2.8) if index < 10 else rng.uniform(2.8, 5.7)
        length = rng.uniform(1.7, 4.1)
        speed = rng.uniform(0.23, 0.38) * size
        life = rng.uniform(0.42, 0.90)
        if index == 0:
            life = 0.98
        if t < life:
            distance = speed * t
            start = (x + cos(angle) * distance, y + sin(angle) * distance - t * t * 3, 3)
            streak(start, angle, length * (1 - t / life) + 0.5, 0.43,
                   AMBER[min(2, int(t * 4))], min(1, (1 - t / life) * 2.6))


def static(x, y, t, size, frame):
    rng = Random(79 + frame)
    fan = size * (0.19 + t * 0.26)
    intensity = (0.78, 1.0, 0.85, 0.60, 0.43, 0.71, 0.29, 0.09)[frame]
    for band in range(-8, 9):
        offset = band * 1.4
        coverage = max(0.25, 1 - abs(offset) / 13)
        if rng.random() > intensity + 0.20:
            continue
        for _ in range(rng.randint(1, 3)):
            left = rng.uniform(-fan, fan * 0.55) * coverage
            length = min(fan - left, rng.uniform(0.7, 6.7) * coverage + 0.5)
            color = TEAL[rng.choices(range(4), (2, 4, 5, 3))[0]]
            streak((x + left, y + offset, 1), 0, length, rng.uniform(0.22, 0.62),
                   color, min(1, intensity * 1.55), tapered=False)
    if frame in (1, 2, 5):
        streak((x - fan, y + 0.5, 3), 0, fan * 1.82, 0.41, TEAL[0], intensity, tapered=False)


def render(name, size, frames, draw):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    columns = 4
    rows = (frames + columns - 1) // columns
    width = size * columns
    height = size * rows
    for index in range(frames):
        x = (index % columns + 0.5) * size - width / 2
        y = height / 2 - (index // columns + 0.5) * size
        draw(x, y, (index + 0.28) / frames, size, index)
    bpy.ops.object.camera_add(location=(0, 0, 50))
    scene.camera = bpy.context.object
    scene.camera.rotation_euler = (0, 0, 0)
    scene.camera.data.type = "ORTHO"
    scene.camera.data.ortho_scale = width
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = False
    scene.cycles.transparent_max_bounces = 24
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.filter_size = 0.72
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(OUTPUT / f"{name}.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    render("missile_explosion", 32, 8, lambda x, y, t, size, _: explosion(x, y, t, size, 14, False))
    render("fighter_explosion", 48, 12, lambda x, y, t, size, _: explosion(x, y, t, size * 0.90, 47, True))
    render("bolt_impact", 24, 8, lambda x, y, t, size, _: impact(x, y, t, size))
    render("link_lost_static", 32, 8, static)
