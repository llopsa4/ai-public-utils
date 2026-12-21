"""Build Downlink's original VTOL ships from the approved R2 concepts."""

from math import cos, radians, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector


SOURCE = Path(__file__).resolve().parent
OUTPUT = SOURCE.parent / "models"
BAKED = SOURCE / "canyon_bakes"
PALETTE = {
    "Gunmetal": (0.32, 0.37, 0.43, 1),
    "Olive grey": (0.30, 0.31, 0.25, 1),
    "Ceramic": (0.53, 0.60, 0.65, 1),
    "Graphite": (0.085, 0.12, 0.15, 1),
    "Rotor": (0.060, 0.071, 0.081, 1),
    "Glass": (0.038, 0.071, 0.095, 1),
    "Teal": (0.020, 0.36, 0.43, 1),
    "Amber": (0.67, 0.19, 0.045, 1),
    "Teal glow": (0.035, 0.84, 0.98, 1),
    "Amber glow": (1.0, 0.30, 0.055, 1),
}


def hull_texture(name):
    texture_name = f"ship_{name.lower().replace(' ', '_')}.png"
    base = bpy.data.images.load(str(BAKED / "ship_graphite.png"), check_existing=True)
    if name not in {"Gunmetal", "Olive grey"}:
        return bpy.data.images.load(str(BAKED / texture_name), check_existing=True)
    # Keep D12's panel and grime contrast while giving each chassis its own low-saturation hue.
    texture = bpy.data.images.new(texture_name, width=base.size[0], height=base.size[1], alpha=False)
    target = PALETTE[name]
    pixels = list(base.pixels[:])
    for i in range(0, len(pixels), 4):
        intensity = pixels[i + 1] / 0.378
        pixels[i:i + 3] = [min(1.0, intensity * component) for component in target[:3]]
    texture.pixels.foreach_set(pixels)
    texture.pack()
    return texture


def material_for(name, emissive=False):
    material = bpy.data.materials.new(name)
    material.diffuse_color = PALETTE[name]
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = PALETTE[name]
    shader.inputs["Roughness"].default_value = 0.72
    if name in {"Gunmetal", "Olive grey", "Ceramic", "Graphite", "Teal", "Amber"}:
        texture = material.node_tree.nodes.new("ShaderNodeTexImage")
        texture.image = hull_texture(name)
        texture.interpolation = "Closest"
        material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Metallic"].default_value = 0.23
        shader.inputs["Roughness"].default_value = 0.63
    if emissive:
        shader.inputs["Emission Color"].default_value = PALETTE[name]
        shader.inputs["Emission Strength"].default_value = 1.35
    return material


def mesh(name, vertices, faces, materials, face_materials=()):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    for material in materials:
        data.materials.append(material)
    uv = data.uv_layers.new(name="Hull panels")
    for face, material in zip(data.polygons, face_materials):
        face.material_index = material
    for face in data.polygons:
        plane = max(range(3), key=lambda axis: abs(face.normal[axis]))
        for loop_index in face.loop_indices:
            x, y, z = data.vertices[data.loops[loop_index].vertex_index].co
            u, v = ((y, z), (x, z), (x, y))[plane]
            uv.data[loop_index].uv = (0.5 + 0.71 * u, 0.5 + 0.71 * v)
    return obj


def loft(name, stations, panels, band_materials):
    """Make an octagonal fuselage from nose-to-tail cross sections."""
    section = ((1, -0.5), (1, 0.52), (0.73, 1), (-0.73, 1),
               (-1, 0.52), (-1, -0.5), (-0.73, -1), (0.73, -1))
    vertices = [(width * x, y, center + depth * z) for y, width, center, depth in stations
                for x, z in section]
    faces = [tuple(reversed(range(8)))]
    colors = [1]
    for band, top in enumerate(band_materials):
        for i in range(8):
            low, high = band * 8, (band + 1) * 8
            j = (i + 1) % 8
            faces.append((low + i, low + j, high + j, high + i))
            colors.append(top if i in (1, 2, 3) else 1 if i in (5, 6, 7) else 0)
    faces.append(tuple(range(len(vertices) - 8, len(vertices))))
    colors.append(1)
    return mesh(name, vertices, faces, panels, colors)


def slab(name, outline, thickness, material):
    count = len(outline)
    vertices = list(outline) + [(x, y, z + thickness) for x, y, z in outline]
    faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    faces += [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    edge = Vector(outline[1]) - Vector(outline[0])
    next_edge = Vector(outline[2]) - Vector(outline[1])
    if edge.cross(next_edge).z < 0:
        faces = [tuple(reversed(face)) for face in faces]
    return mesh(name, vertices, faces, [material])


def cube(name, center, size, material):
    x, y, z = center
    sx, sy, sz = size
    return slab(name, [(x - sx / 2, y - sy / 2, z - sz / 2), (x + sx / 2, y - sy / 2, z - sz / 2),
                       (x + sx / 2, y + sy / 2, z - sz / 2), (x - sx / 2, y + sy / 2, z - sz / 2)],
                sz, material)


def round_part(name, center, scale, material, segments=12, rings=6):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    return obj


def weld_into(name, parts):
    bpy.ops.object.select_all(action="DESELECT")
    origin = bpy.context.scene.cursor.location.copy()
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = origin
    return obj


def duct(center, radius, depth, side, rim, light, rotor_material, blade_count, name, segments):
    x, y, z = center
    profile = ((1.0, -0.35), (1.0, 0.32), (0.94, 0.50), (0.80, 0.50),
               (0.76, 0.26), (0.76, -0.38), (0.82, -0.50), (0.94, -0.50))
    vertices = [(x + cos(i * tau / segments) * radius * r,
                 y + sin(i * tau / segments) * radius * r, z + level * depth)
                for r, level in profile for i in range(segments)]
    faces, indices = [], []
    for ring in range(len(profile)):
        low, high = ring * segments, ((ring + 1) % len(profile)) * segments
        for i in range(segments):
            j = (i + 1) % segments
            faces.append((low + i, low + j, high + j, high + i))
            indices.append(int(ring in (1, 2, 3)))
    shell = mesh("Duct_" + name, vertices, faces, [side, rim], indices)
    # Recessed arc segments are separate from the spinning mesh.
    arc_vertices, arc_faces = [], []
    for start in (24, 144, 264):
        offset = len(arc_vertices)
        for step in range(4):
            angle = radians(start + step * 19)
            for r, level in ((0.753, 0.10), (0.784, 0.33)):
                arc_vertices.append((x + cos(angle) * radius * r,
                                     y + sin(angle) * radius * r, z + depth * level))
        arc_faces.extend((offset + i, offset + i + 1, offset + i + 3, offset + i + 2)
                         for i in range(0, 6, 2))
    arc = mesh("DuctEmitters_" + name, arc_vertices, arc_faces, [light])

    blades = [round_part("Hub", (0, 0, 0), (radius * 0.235, radius * 0.235, depth * 0.26),
                         rotor_material, 8, 4)]
    for blade in range(blade_count):
        angle = blade * tau / blade_count
        c, s = cos(angle), sin(angle)
        profile = [(0.14, -0.11, 0.035), (0.66, -0.17, 0.010),
                   (0.73, 0.070, 0.035), (0.22, 0.12, 0.068)]
        outline = [(radius * (a * c - b * s), radius * (a * s + b * c), h - depth * 0.23)
                   for a, b, h in profile]
        blades.append(slab("Blade", outline, depth * 0.13, rotor_material))
    rotor = weld_into("Fan" + name, blades)
    rotor.location = (x, y, z - depth * 0.09)
    nav = cube("Thruster" + name, (x + radius * (0.90 if x > 0 else -0.90), y - radius * 0.27,
                                   z + depth * 0.42), (radius * 0.15, 0.067, 0.044), light)
    return [shell, arc, nav]


def leader(mat):
    gunmetal, graphite, ceramic, accent, light = (mat[name] for name in
        ("Gunmetal", "Graphite", "Ceramic", "Teal", "Teal glow"))
    body = loft("Fuselage", [
        (1.49, 0.10, -0.095, 0.067), (1.27, 0.21, -0.035, 0.102),
        (0.77, 0.34, 0.015, 0.155), (0.22, 0.39, 0.033, 0.181),
        (-0.46, 0.30, 0.026, 0.149), (-1.10, 0.22, 0.028, 0.121),
        (-1.47, 0.17, -0.012, 0.075),
    ], [gunmetal, graphite, ceramic], [2, 0, 0, 0, 0, 1])
    sensor = round_part("ChinSensor", (0, 1.34, -0.185), (0.132, 0.131, 0.126), graphite)
    lens = round_part("SensorLens", (0, 1.438, -0.198), (0.060, 0.053, 0.060), light, 8, 4)
    static = [body, sensor, lens]
    for side, sign in (("Port", -1), ("Starboard", 1)):
        outline = [(0.26, 0.54, -0.117), (0.99, 0.33, -0.075), (0.99, -0.36, -0.075),
                   (0.25, -0.38, -0.117)]
        static.append(slab("StubWing", [(x * sign, y, z) for x, y, z in outline], 0.162, gunmetal))
        stripe = [(0.38, 0.43, 0.094), (0.79, 0.34, 0.11), (0.79, 0.23, 0.11), (0.39, 0.31, 0.093)]
        static.append(slab("WingStripe", [(x * sign, y, z) for x, y, z in stripe], 0.011, accent))
        static += duct((sign * 0.86, 0.03, 0.012), 0.51, 0.245, graphite, ceramic,
                       light, mat["Rotor"], 5, side, 20)
        static.append(cube("Pylon", (sign * 0.54, 0.33, -0.148), (0.14, 0.37, 0.15), graphite))
        pod = [(0.44, 0.63, -0.296), (0.64, 0.63, -0.296), (0.69, 0.54, -0.296),
               (0.69, 0.06, -0.272), (0.42, 0.06, -0.272), (0.40, 0.51, -0.296)]
        static.append(slab("MissilePod", [(x * sign, y, z) for x, y, z in pod], 0.19, gunmetal))
        static.append(cube("PodFace", (sign * 0.54, 0.625, -0.21), (0.177, 0.04, 0.115), graphite))
        fins = [(0.15, -1.02, 0.088), (0.23, -1.00, 0.19), (0.34, -1.42, 0.36),
                (0.31, -1.49, 0.35), (0.22, -1.50, 0.11)]
        static.append(slab("TailFin", [(x * sign, y, z) for x, y, z in fins], 0.045, gunmetal))
        static.append(cube("FinTip", (sign * 0.317, -1.449, 0.369), (0.055, 0.082, 0.043), light))
    weld_into("Airframe", static)


def fighter(mat, assemble=True):
    olive, graphite, accent, light = (mat[name] for name in ("Olive grey", "Graphite", "Amber", "Amber glow"))
    body = loft("BoxHull", [
        (0.76, 0.24, -0.08, 0.105), (0.53, 0.40, -0.036, 0.178),
        (0.22, 0.50, 0.016, 0.214), (-0.46, 0.48, 0.017, 0.188),
        (-0.75, 0.30, -0.03, 0.129),
    ], [olive, graphite], [1, 0, 0, 0])
    sensor_house = cube("SensorBlister", (0, -0.18, 0.232), (0.27, 0.25, 0.155), graphite)
    sensor = round_part("Sensor", (0, -0.047, 0.249), (0.083, 0.050, 0.068), light, 8, 4)
    mount = cube("ChinPod", (0, 0.69, -0.152), (0.31, 0.32, 0.20), graphite)
    barrel = round_part("ChinGun", (0, 0.882, -0.165), (0.088, 0.147, 0.071), mat["Rotor"], 8, 4)
    static = [body, sensor_house, sensor, mount, barrel]
    for side, sign in (("Port", -1), ("Starboard", 1)):
        shield = [(0.34, -0.37, 0.116), (0.50, -0.27, 0.09), (0.49, 0.25, 0.10), (0.33, 0.37, 0.132)]
        static.append(slab("SideArmor" + side, [(x * sign, y, z) for x, y, z in shield], 0.064, olive))
        for station, fwd in (("Fore", 1), ("Aft", -1)):
            arm = [(0.33, 0.26, -0.112), (0.76, 0.51, -0.112), (0.68, 0.75, -0.112),
                   (0.34, 0.57, -0.112)]
            static.append(slab("Arm", [(x * sign, y * fwd, z) for x, y, z in arm], 0.174, olive))
            static += duct((sign * 0.73, fwd * 0.72, -0.026), 0.337, 0.214, graphite, olive,
                           light, mat["Rotor"], 4, side + station, 16)
        mark = [(0.22, 0.094, 0.233), (0.37, 0.038, 0.233), (0.37, -0.052, 0.231),
                (0.22, 0.005, 0.231)]
        static.append(slab("HazardStripe", [(x * sign, y, z) for x, y, z in mark], 0.009, accent))
    if assemble:
        weld_into("Airframe", static)
    return static


def ship_materials(accent):
    return {label: material_for(label, label.endswith(" glow")) for label in
            (accent, accent + " glow", "Graphite", "Rotor", "Ceramic", "Gunmetal", "Olive grey")}


def build_ship(name, design, accent):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    design(ship_materials(accent))
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT / f"{name}.glb"), export_format="GLB", export_animations=False,
    )


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    build_ship("leader", leader, "Teal")
    build_ship("fighter", fighter, "Amber")
