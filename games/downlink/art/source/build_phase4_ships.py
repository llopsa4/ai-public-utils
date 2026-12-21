"""Export the interceptor and heavy gunship from the approved D33 concepts."""

import sys
from math import radians
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_ships import OUTPUT, build_ship, cube, duct, loft, round_part, slab, weld_into


def wing(name, points, side, height, thickness, material):
    outline = [(x * side, y, height) for x, y in points]
    return slab(name, outline, thickness, material)


def interceptor(mat):
    olive, graphite, ceramic, rotor, amber, glow = (mat[name] for name in
        ("Olive grey", "Graphite", "Ceramic", "Rotor", "Amber", "Amber glow"))
    panels = [olive, graphite, ceramic]
    parts = [loft("Nose", [
        (0.87, 0.035, -0.035, 0.026), (0.67, 0.15, -0.019, 0.07),
        (0.37, 0.23, -0.009, 0.09), (0.15, 0.25, -0.013, 0.077),
    ], panels, [2, 0, 0])]
    parts.append(round_part("Nose sensor", (0, 0.81, -0.035), (0.044, 0.074, 0.038), rotor))
    parts += duct((0, -0.06, 0.018), 0.24, 0.17, olive, graphite, glow, rotor, 4, "Lift", 14)

    pusher_center = Vector((0, -0.61, 0.045))
    pusher_parts = duct(tuple(pusher_center), 0.162, 0.135, graphite, olive, glow,
                        rotor, 4, "Pusher", 12)
    pusher = weld_into("Tail duct", pusher_parts)
    bpy.context.scene.cursor.location = pusher_center
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = (0, 0, 0)
    pusher.rotation_euler.x = radians(64)
    fan = bpy.data.objects["FanPusher"]
    fan.location = pusher_center + pusher.rotation_euler.to_matrix() @ Vector((0, 0, -0.012))
    fan.rotation_euler.x = pusher.rotation_euler.x
    parts.append(pusher)

    for side in (-1, 1):
        parts.append(wing("Swept wing", [(0.20, 0.27), (0.53, -0.16),
                          (0.34, -0.32), (0.19, -0.25)], side, -0.045, 0.060, olive))
        parts.append(wing("Lighter wing panel", [(0.29, 0.095), (0.48, -0.15),
                          (0.35, -0.235)], side, 0.015, 0.008, ceramic))
        parts.append(wing("Tail frame", [(0.16, -0.19), (0.074, -0.61),
                          (0.15, -0.64), (0.23, -0.22)], side, -0.040, 0.074, graphite))
        parts.append(cube("Wing-root housing", (side * 0.24, 0.15, -0.044),
                          (0.085, 0.23, 0.075), graphite))
        parts.append(round_part("Wing-root barrel", (side * 0.24, 0.28, -0.045),
                                (0.035, 0.11, 0.032), rotor, 8, 4))
        parts.append(cube("Wingtip light", (side * 0.489, -0.155, 0.015),
                          (0.062, 0.032, 0.03), glow))
        parts.append(cube("Wing warning", (side * 0.33, -0.129, 0.015),
                          (0.071, 0.033, 0.012), amber))
    weld_into("Airframe", parts)


def gunship(mat):
    olive, graphite, ceramic, rotor, amber, glow = (mat[name] for name in
        ("Olive grey", "Graphite", "Ceramic", "Rotor", "Amber", "Amber glow"))
    panels = [olive, graphite, ceramic]
    main = [loft("Armored spine", [
        (0.55, 0.43, -0.012, 0.16), (0.37, 0.54, 0.017, 0.22),
        (-0.38, 0.54, 0.017, 0.22), (-0.55, 0.43, -0.012, 0.16),
    ], panels, [0, 2, 0])]
    for station, y in [("Nose", 0.9), ("Tail", -0.9)]:
        main += duct((0, y, 0.017), 0.47, 0.38, olive, graphite, glow, rotor, 5, station, 16)
        main.append(cube("End light", (0, y * 1.45, 0.035), (0.13, 0.05, 0.055), glow))
    main.append(round_part("Chin sensor", (0, 1.28, -0.153), (0.14, 0.10, 0.082), graphite))
    main.append(round_part("Sensor lens", (0, 1.36, -0.15), (0.05, 0.038, 0.035), glow))
    for side, label in [(-1, "Left"), (1, "Right")]:
        main.append(wing("Side armor", [(0.39, 0.66), (0.62, 0.42), (0.62, -0.42),
                         (0.37, -0.66)], side, -0.14, 0.29, olive))
        main.append(wing("Slab trim", [(0.45, 0.45), (0.55, 0.31), (0.55, -0.32),
                         (0.45, -0.43)], side, 0.15, 0.029, ceramic))
        for y in [0.29, 0.17]:
            main.append(cube("Warning stripe", (side * 0.51, y, 0.183), (0.087, 0.04, 0.009), amber))
        sponson = wing("Sponson" + label, [(0.51, 0.40), (0.82, 0.29), (0.88, 0.01),
                       (0.76, -0.42), (0.54, -0.34)], side, -0.16, 0.27, graphite)
        cluster = []
        for index in range(5):
            y = -0.27 + index * 0.141
            tube = round_part("Spread barrel", (side * 0.835, y, -0.018),
                              (0.171, 0.046, 0.049), rotor, 8, 4)
            tube.rotation_euler.z = side * radians((index - 2) * 13 + 19)
            cluster.append(tube)
        guns = weld_into("Guns" + label, cluster)
        bpy.context.scene.cursor.location = (side * 0.70, 0.0, -0.018)
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
        bpy.context.scene.cursor.location = (0, 0, 0)
        transform = guns.matrix_world.copy()
        guns.parent = sponson
        guns.matrix_world = transform
    weld_into("Airframe", main)


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    build_ship("interceptor", interceptor, "Amber")
    build_ship("gunship", gunship, "Amber")
