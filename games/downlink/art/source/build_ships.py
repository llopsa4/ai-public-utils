"""Rebuild the Canyon material pass on the approved ship shapes."""

from pathlib import Path

import bpy
from mathutils import Matrix, Vector


SOURCE = Path(__file__).resolve().parent
OUTPUT = SOURCE.parent / "models"
BAKED = SOURCE / "canyon_bakes"
PALETTE = {
    "Ceramic": (0.53, 0.60, 0.65, 1),
    "Graphite": (0.085, 0.12, 0.15, 1),
    "Glass": (0.038, 0.071, 0.095, 1),
    "Teal": (0.020, 0.36, 0.43, 1),
    "Amber": (0.67, 0.19, 0.045, 1),
    "Teal glow": (0.035, 0.84, 0.98, 1),
    "Amber glow": (1.0, 0.30, 0.08, 1),
}


def material_for(name, emissive=False):
    material = bpy.data.materials.new(name)
    material.diffuse_color = PALETTE[name]
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = PALETTE[name]
    shader.inputs["Roughness"].default_value = 0.72
    if name in {"Ceramic", "Graphite", "Teal", "Amber"}:
        texture = material.node_tree.nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(str(BAKED / f"ship_{name.lower()}.png"), check_existing=True)
        texture.interpolation = "Closest"
        material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Metallic"].default_value = 0.23
        shader.inputs["Roughness"].default_value = 0.63
    if emissive:
        shader.inputs["Emission Color"].default_value = PALETTE[name]
        shader.inputs["Emission Strength"].default_value = 1.35
    return material


def build_ship(source, target, span, axes, colors, port, glow):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / "kenney" / f"{source}.glb"))
    hull = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    world = hull.matrix_world.copy()
    hull.parent = None
    hull.matrix_world = Matrix.Identity(4)
    hull.name = "Airframe"

    vertices = [world @ vertex.co for vertex in hull.data.vertices]
    low = Vector(min(point[i] for point in vertices) for i in range(3))
    high = Vector(max(point[i] for point in vertices) for i in range(3))
    center = (low + high) / 2.0
    scale = span / ((high - low).x * axes[0])

    def normalize(point):
        return Vector(tuple((point[i] - center[i]) * scale * axes[i] for i in range(3)))

    for vertex, point in zip(hull.data.vertices, vertices):
        vertex.co = normalize(point)
    hull.data.update()
    for index, original in enumerate(hull.data.materials):
        hull.data.materials[index] = material_for(colors[original.name])
    ceramic = next(index for index, mat in enumerate(hull.data.materials) if mat.name == "Ceramic")
    uv = hull.data.uv_layers.active or hull.data.uv_layers.new(name="Hull panels")
    for face in hull.data.polygons:
        accent = hull.data.materials[face.material_index].name
        if accent in {"Teal", "Amber"}:
            stripe_width, rear_limit = (0.32, -0.31) if accent == "Teal" else (0.43, -0.36)
            if abs(face.center.x) > stripe_width or face.center.y < rear_limit:
                face.material_index = ceramic
        plane = max(range(3), key=lambda axis: abs(face.normal[axis]))
        for loop_index in face.loop_indices:
            x, y, z = hull.data.vertices[hull.data.loops[loop_index].vertex_index].co
            plane_uv = [(y, z), (x, z), (x, y)][plane]
            uv.data[loop_index].uv = tuple(0.5 + 0.71 * value for value in plane_uv)

    light = material_for(glow, emissive=True)
    offset, rear, height, width, port_height = port
    for side, sign in (("Left", -1), ("Right", 1)):
        position = normalize(Vector((center.x + sign * offset, rear, height)))
        bpy.ops.mesh.primitive_cube_add(size=1, location=position)
        lens = bpy.context.object
        lens.name = f"Thruster{side}"
        lens.dimensions = Vector((width * scale * axes[0], 0.035, port_height * scale * axes[2]))
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        lens.data.materials.append(light)

    for obj in bpy.context.scene.objects:
        obj.select_set(obj.type == "MESH")
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT / f"{target}.glb"), export_format="GLB",
        use_selection=True, export_animations=False,
    )


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    build_ship(
        "craft_speederD", "leader", 2.18, (1.0, 1.0, 0.72),
        {"metal": "Ceramic", "metalDark": "Graphite", "dark": "Glass", "metalRed": "Teal"},
        (0.40, -2.585, 0.40, 0.24, 0.12), "Teal glow",
    )
    build_ship(
        "craft_racer", "fighter", 1.42, (1.25, 0.88, 0.70),
        {"metal": "Graphite", "metalDark": "Ceramic", "dark": "Glass", "metalRed": "Amber"},
        (0.325, -2.47, 0.25, 0.14, 0.18), "Amber glow",
    )
