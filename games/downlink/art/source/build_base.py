"""Build the five Downlink base buildings from the approved D37 concept sheet."""

import argparse
import sys
from math import atan2, cos, radians, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_ships import cube, material_for, mesh, weld_into


def box(parts, name, center, size, material):
    part = cube(name, (0, 0, 0), size, material)
    part.location = center
    parts.append(part)
    return part


def solid(name, section, rear, front, materials, bands):
    """Extrude a counterclockwise X/Z section from rear to front."""
    count = len(section)
    vertices = [(x, y, z) for y in (rear, front) for x, z in section]
    faces = [tuple(range(count)), tuple(reversed(range(count, 2 * count)))]
    faces.extend((j, i, i + count, j + count)
                 for i in range(count) for j in ((i + 1) % count,))
    return mesh(name, vertices, faces, materials, [0, 0, *bands])


def tube(parts, name, start, end, radius, material, sides=10):
    start, end = Vector(start), Vector(end)
    direction = end - start
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=direction.length,
                                        location=(start + end) / 2)
    part = bpy.context.object
    part.name = name
    part.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    part.data.materials.append(material)
    if parts is not None:
        parts.append(part)
    return part


def light(name, center, size, mat):
    part = cube("Light" + name, (0, 0, 0), size, mat["Dark lens"])
    part.location = center
    return part


def shutter(x, y, height, width, deck, mat):
    closed = []
    top = deck + height
    box(closed, "Panel", (x, y, top - height / 2), (width, .13, height), mat["Graphite"])
    slats = 8 if height > 1.2 else 5
    for i in range(slats):
        z = deck + height * (i + .5) / slats
        box(closed, "Shutter reinforcing rib", (x, y + .071, z),
            (width * .978, .04, height * .37 / slats), mat["Gunmetal"])
    door = weld_into("Shutter", closed)
    bpy.context.scene.cursor.location = (x, y, top)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = (0, 0, 0)
    return door


def bay(parts, mat, width, depth, opening, lintel, shoulder, roof, wall_inset,
        *, crown_inset=.12, side_inset=.05, vault=False):
    """Model the walls around a real doorway and a recessed, shaded interior."""
    half = width / 2
    gate = opening / 2
    rear = -depth / 2 + .08
    front = depth / 2 - .48
    deck = .14
    dark, metal, ceramic = (mat[name] for name in ("Graphite", "Gunmetal", "Ceramic"))
    box(parts, "Foundation", (0, 0, .065), (width, depth, .13), dark)
    box(parts, "Apron", (0, front + .19, .092), (opening + .50, .56, .075), ceramic)
    side_edge = half - side_inset
    roof_half = side_edge - wall_inset
    for side in (-1, 1):
        outline = [(gate, deck), (side_edge, deck), (side_edge, shoulder),
                   (roof_half, lintel), (gate, lintel)]
        if side < 0:
            outline = [(-x, z) for x, z in reversed(outline)]
        parts.append(solid("Armour side shell", outline, rear, front, [metal, dark, ceramic],
                           [1, 0, 0, 0, 1]))
        box(parts, "Door track", (side * (gate + .07), front + .06, (deck + lintel) / 2),
            (.15, .16, lintel - deck), dark)
        box(parts, "Track cap", (side * (gate + .14), front + .078, lintel - .09),
            (.15, .183, .21), ceramic)
        light("Door" + ("Left" if side < 0 else "Right"),
              (side * (gate + .068), front + .15, .62), (.042, .027, .67), mat)
    profile = [(-roof_half, lintel), (roof_half, lintel)]
    if vault:
        profile += [(roof_half * cos(radians(angle)),
                     lintel + (roof - lintel) * sin(radians(angle)))
                    for angle in range(18, 180, 18)]
    else:
        profile += [(roof_half - crown_inset, roof), (-roof_half + crown_inset, roof)]
    parts.append(solid("Roof shell", profile, rear, front + .08, [metal], [0] * len(profile)))
    box(parts, "Interior bulkhead", (0, rear + .18, (deck + lintel) / 2),
        (opening + .03, .20, lintel - deck), dark)
    box(parts, "Interior deck", (0, (rear + front) / 2, deck - .025),
        (opening, front - rear, .05), metal)
    box(parts, "Lintel guard", (0, front + .14, lintel + .025), (opening + .25, .16, .15), dark)
    light("Header", (0, front + .227, lintel + .038), (min(opening * .52, 1.1), .035, .043), mat)
    light("Bay", (0, front - .45, lintel - .03), (opening * .61, .095, .03), mat)
    shutter(0, front - .03, lintel - deck, opening, deck, mat)
    return front


def launch_pad(parts, mat):
    metal, ceramic, dark = (mat[name] for name in ("Gunmetal", "Ceramic", "Graphite"))
    tube(parts, "Landing deck", (0, 0, .02), (0, 0, .22), 2.5, dark, 32)
    tube(parts, "Plate surface", (0, 0, .20), (0, 0, .245), 2.40, metal, 32)
    for name, inner, outer, z, material in (
        ("Ceramic ring", 1.77, 1.89, .250, ceramic),
        ("Raised rim", 2.34, 2.47, .30, metal),
    ):
        vertices = [(r * cos(tau * i / 32), r * sin(tau * i / 32), h)
                    for r, h in ((outer, z), (inner, z), (inner, z - .05)) for i in range(32)]
        faces = [(32 * row + i, 32 * row + (i + 1) % 32, 32 * (row + 1) + (i + 1) % 32,
                  32 * (row + 1) + i) for row in range(2) for i in range(32)]
        ring = mesh(name, vertices, faces, [material])
        ring.data.materials[0].use_backface_culling = False
        parts.append(ring)
    for extent in ((.09, .66, .009), (.66, .09, .009)):
        box(parts, "Landing cross", (0, 0, .255), extent, ceramic)
    for i, angle in enumerate((90, 210, 330)):
        a = radians(angle)
        x, y = 2.26 * cos(a), 2.26 * sin(a)
        housing = box(parts, "Pylon housing", (x, y, .293), (.38, .31, .052), dark)
        housing.rotation_euler.z = a + radians(90)
        lamp = light(f"Pylon{i + 1}", (x, y, .334), (.22, .09, .045), mat)
        lamp.rotation_euler.z = housing.rotation_euler.z
    box(parts, "Control kiosk", (1.66, .80, .57), (.46, .38, .74), dark)
    box(parts, "Kiosk top", (1.66, .80, .955), (.53, .42, .09), metal)
    light("Kiosk", (1.66, .80, 1.003), (.33, .18, .018), mat)


def fabricator(parts, mat):
    front = bay(parts, mat, 5, 4, 2.92, 1.5, 1.33, 2.05, .13, side_inset=.21)
    for x in (-1.84, 1.84):
        box(parts, "Gantry columns", (x, front + .23, 1.01), (.20, .22, 1.76), mat["Graphite"])
        box(parts, "Column foot", (x, front + .23, .21), (.35, .29, .20), mat["Ceramic"])
    box(parts, "Forward gantry", (0, front + .27, 1.98), (3.92, .23, .25), mat["Graphite"])
    box(parts, "Gantry rail", (0, front + .27, 2.12), (3.92, .18, .066), mat["Ceramic"])
    box(parts, "Hoist arm", (-.66, front + .01, 2.03), (.29, .72, .19), mat["Graphite"])
    tube(parts, "Hoist drop", (-.66, front + .31, 1.94), (-.66, front + .31, 1.56),
         .036, mat["Graphite"], 8)
    box(parts, "Hoist claw", (-.66, front + .31, 1.51), (.26, .12, .13), mat["Ceramic"])
    tube(parts, "Vent stack", (1.17, -.88, 2.02), (1.17, -.88, 2.54), .24, mat["Graphite"], 12)
    tube(parts, "Stack rim", (1.17, -.88, 2.53), (1.17, -.88, 2.60), .28, mat["Ceramic"], 12)
    for z in (.37, .63, .89):
        tube(parts, "External conduit", (2.39, -1.60, z), (2.39, 1.10, z),
             .099, mat["Graphite"])
        for y in (-1.41, .83):
            box(parts, "Pipe supports", (2.31, y, z), (.35, .15, .12), mat["Ceramic"])
    for x in (-.94, -.26):
        box(parts, "Roof grille", (x, -.43, 2.068), (.53, 1.08, .045), mat["Graphite"])


def armory(parts, mat):
    front = bay(parts, mat, 4.5, 4, 3.08, 1.38, .76, 2.15, .36, crown_inset=.42)
    for y in (-1.09, -.39, .31, 1.01):
        box(parts, "Roof hatch", (0, y, 2.165), (.78, .43, .07), mat["Graphite"])
    for side in (-1, 1):
        box(parts, "Blast curb", (1.94 * side, front + .18, .24),
            (.38, .48, .25), mat["Ceramic"])
        for n in range(2):
            stripe = box(parts, "Identification stripes", (1.54 * side, .39 - n * .17, 1.87),
                         (.22, .082, .018), mat["Marking"])
            stripe.rotation_euler.y = radians(61 * side)


def lounge(parts, mat):
    front = bay(parts, mat, 4, 4, .94, 1.46, 1.27, 1.98, .10)
    for x in (-1.29, 1.29):
        box(parts, "Window frame", (x, front + .026, 1.04), (1.12, .11, .38), mat["Graphite"])
        light("Window" + ("Left" if x < 0 else "Right"), (x, front + .089, 1.04),
              (.86, .024, .20), mat)
    for radius, z in ((.28, 2.08), (.21, 2.57), (.14, 3.02), (.11, 3.35)):
        box(parts, "Mast brace ring", (-.64, -.28, z), (radius * 2, radius * 2, .063), mat["Graphite"])
    for side in (-1, 1):
        for depth in (-1, 1):
            foot = (-.64 + .28 * side, -.28 + .28 * depth, 2.05)
            tip = (-.64 + .11 * side, -.28 + .11 * depth, 3.37)
            tube(parts, "Antenna tower leg", foot, tip, .043, mat["Graphite"], 6)
            tube(parts, "Antenna diagonal", foot, (-.64 + .20 * side, -.28 - .20 * depth, 2.65),
                 .028, mat["Ceramic"], 6)
    tube(parts, "Antenna cap", (-.64, -.28, 3.35), (-.64, -.28, 3.40), .14, mat["Ceramic"])
    tube(parts, "Dish support", (.89, -.54, 2.01), (.89, -.54, 2.18), .085, mat["Graphite"])
    dish = tube(parts, "Radio dish", (.89, -.54, 2.28), (.89, -.49, 2.32), .25, mat["Ceramic"], 16)
    dish.scale.z = 1.3


def garage(parts, mat):
    front = bay(parts, mat, 5.5, 4, 4.32, 1.61, 1.37, 2.4, .065, vault=True)
    for x in (-.90, .90):
        box(parts, "Maintenance rails", (x, front + .12, .147), (.07, .71, .05), mat["Graphite"])
    section = [(2.63 * cos(radians(angle)), 1.61 + .815 * sin(radians(angle)))
               for angle in range(18, 180, 18)]
    for y in (-1.62, -.88, -.14, .60, 1.33):
        box(parts, "Roof lamp seat", (0, y, 2.376), (.34, .18, .064), mat["Graphite"])
        light("Roof" + str(y), (0, y, 2.404), (.22, .073, .025), mat)
        for (x1, z1), (x2, z2) in zip(section, section[1:]):
            beam = box(parts, "Vault seam", ((x1 + x2) / 2, y + .14, (z1 + z2) / 2),
                       (Vector((x2 - x1, z2 - z1)).length + .022, .060, .032), mat["Graphite"])
            beam.rotation_euler.y = -atan2(z2 - z1, x2 - x1)
    for side in (-1, 1):
        for y in (-1.47, -.48, .55, 1.36):
            pillar = box(parts, "Arch support", (2.57 * side, y, .73),
                         (.23, .25, 1.24), mat["Ceramic"])
            pillar.rotation_euler.y = radians(-5 * side)


def materials():
    result = {name: material_for(name) for name in ("Gunmetal", "Graphite", "Ceramic")}
    for label, colour in (("Dark lens", (.025, .049, .053, 1)), ("Marking", (.03, .25, .29, 1))):
        material = bpy.data.materials.new(label)
        material.diffuse_color = colour
        material.use_nodes = True
        shader = material.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = colour
        shader.inputs["Roughness"].default_value = .7
        result[label] = material
    return result


def build(name, model, directory):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = []
    model(parts, materials())
    weld_into("Structure", parts)
    bpy.ops.export_scene.gltf(filepath=str(directory / f"base_{name}.glb"),
                             export_format="GLB", export_animations=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    args.out.mkdir(parents=True, exist_ok=True)
    for model in (launch_pad, fabricator, armory, lounge, garage):
        build(model.__name__, model, args.out)


if __name__ == "__main__":
    main()
