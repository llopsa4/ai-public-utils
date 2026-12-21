"""Build the standalone D34 turret candidate from the approved R3 sheet."""

import sys
from math import cos, radians, sin, tau
from pathlib import Path

import bpy


sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_ships import OUTPUT, cube, mesh, round_part, ship_materials, weld_into


def stepped_ring(name, layers, panels, bands, sides=8):
    angles = [tau * (i + 0.5) / sides for i in range(sides)]
    vertices = [(rx * cos(angle), ry * sin(angle) + center, z)
                for rx, ry, center, z in layers for angle in angles]
    faces = [tuple(reversed(range(sides)))]
    colors = [0]
    for band, color in enumerate(bands):
        lower = band * sides
        upper = lower + sides
        for i in range(sides):
            next_i = (i + 1) % sides
            faces.append((lower + i, lower + next_i, upper + next_i, upper + i))
            colors.append(color)
    faces.append(tuple(range(len(vertices) - sides, len(vertices))))
    colors.append(bands[-1])
    return mesh(name, vertices, faces, panels, colors)


def barrel(x, materials):
    graphite, ceramic, rotor, glow = materials
    cross_sections = (
        (0.36, 0.145), (0.53, 0.145), (0.59, 0.112), (0.80, 0.112),
        (0.87, 0.125), (0.90, 0.100), (0.90, 0.066), (0.837, 0.060),
    )
    rings = 10
    z = 0.475
    vertices = [(x + radius * cos(tau * i / rings), y, z + radius * sin(tau * i / rings))
                for y, radius in cross_sections for i in range(rings)]
    faces = [tuple(range(rings))]
    colors = [0]
    for band, color in enumerate((0, 0, 0, 1, 0, 0, 2)):
        rear = band * rings
        front = rear + rings
        for i in range(rings):
            next_i = (i + 1) % rings
            faces.append((rear + i, front + i, front + next_i, rear + next_i))
            colors.append(color)
    faces.append(tuple(reversed(range(len(vertices) - rings, len(vertices)))))
    colors.append(3)
    return mesh("Barrel", vertices, faces, [graphite, ceramic, rotor, glow], colors)



def build():
    mat = ship_materials("Amber")
    olive, graphite, ceramic = (mat[name] for name in ("Olive grey", "Graphite", "Ceramic"))
    rotor, amber, glow = (mat[name] for name in ("Rotor", "Amber", "Amber glow"))
    armor = [olive, graphite, ceramic]
    base = [stepped_ring("Octagonal base", [
        (0.93, 0.93, 0, 0.025), (1.04, 1.04, 0, 0.10), (1.04, 1.04, 0, 0.17),
        (0.90, 0.90, 0, 0.29), (0.64, 0.64, 0, 0.29),
    ], armor, [1, 0, 0, 2])]
    base.append(stepped_ring("Yaw bearing", [
        (0.58, 0.58, 0, 0.28), (0.58, 0.58, 0, 0.37),
    ], [graphite], [0], sides=12))
    for angle in (45, 135, 225, 315):
        strut = stepped_ring("Anchor shoe", [
            (0.135, 0.28, 0, 0), (0.16, 0.28, 0, 0.075), (0.12, 0.23, -0.02, 0.145),
        ], armor, [1, 2], sides=4)
        rotation = radians(angle)
        strut.location = (-0.91 * sin(rotation), 0.91 * cos(rotation), 0)
        strut.rotation_euler.z = rotation
        base.append(strut)
        base.append(round_part("Anchor bolt", (-sin(rotation), cos(rotation), 0.124),
                               (0.049, 0.049, 0.030), graphite, 8, 4))

    for angle in (0, 90, 180, 270):
        rotation = radians(angle)
        rim_light = cube("Rim light", (0, 0, 0), (0.18, 0.062, 0.037), glow)
        rim_light.location = (-0.896 * sin(rotation), 0.896 * cos(rotation), 0.226)
        rim_light.rotation_euler.z = rotation
        base.append(rim_light)

    head = [stepped_ring("Armored head", [
        (0.57, 0.62, -0.06, 0.35), (0.65, 0.68, -0.04, 0.45), (0.60, 0.60, -0.06, 0.66),
        (0.43, 0.45, -0.08, 0.78), (0.33, 0.37, -0.08, 0.80),
    ], armor, [1, 0, 2, 0])]
    head.append(cube("Sensor inset", (0, 0.48, 0.625), (0.25, 0.13, 0.16), graphite))
    head.append(round_part("Amber sensor", (0, 0.559, 0.64), (0.066, 0.038, 0.057), glow, 12, 5))
    head.extend(barrel(x, (graphite, ceramic, rotor, glow)) for x in (-0.177, 0.177))
    for offset in (-0.11, 0, 0.11):
        marking = cube("Amber stripe", (0, 0, 0), (0.062, 0.155, 0.012), amber)
        marking.location = (offset + 0.13, -0.19, 0.801)
        marking.rotation_euler.z = radians(-25)
        head.append(marking)

    return [weld_into("Base", base), weld_into("Head", head)]


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT / "turret.glb"), export_format="GLB", export_animations=False,
    )
