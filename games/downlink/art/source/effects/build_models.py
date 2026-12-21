"""Build a missile, three debris variants and a ground-seated fighter wreck."""

from math import cos, radians, sin, tau
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


SOURCE = Path(__file__).resolve().parents[1]
OUTPUT = SOURCE.parent / "models"
sys.path.insert(0, str(SOURCE))
from build_ships import fighter, ship_materials


def metal(name, color, roughness, texture=None):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = 0.23
    shader.inputs["Roughness"].default_value = roughness
    if texture:
        image = material.node_tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(SOURCE / "canyon_bakes" / texture), check_existing=True)
        image.interpolation = "Closest"
        material.node_tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
    return material


def mesh_object(name, vertices, faces, materials):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for material in materials:
        mesh.materials.append(material)
    uv = mesh.uv_layers.new(name="Panels")
    for face in mesh.polygons:
        plane = max(range(3), key=lambda axis: abs(face.normal[axis]))
        for loop_index in face.loop_indices:
            x, y, z = mesh.vertices[mesh.loops[loop_index].vertex_index].co
            u, v = ((y, z), (x, z), (x, y))[plane]
            uv.data[loop_index].uv = (0.5 + u * 1.4, 0.5 + v * 1.4)
    return obj


def missile():
    ceramic = metal("Missile ceramic", (0.40, 0.43, 0.45), 0.61, "ship_ceramic.png")
    graphite = metal("Nozzle graphite", (0.085, 0.11, 0.12), 0.72, "ship_graphite.png")
    collar = metal("Dulled teal collar", (0.035, 0.34, 0.38), 0.63)
    rings = [(-0.31, 0.047), (-0.27, 0.074), (-0.19, 0.079), (-0.12, 0.079),
             (0.12, 0.079), (0.23, 0.048), (0.30, 0.013)]
    sides = 8
    vertices = [(cos(n * tau / sides) * radius, y, sin(n * tau / sides) * radius)
                for y, radius in rings for n in range(sides)]
    faces = [tuple(range(sides))]
    for ring in range(len(rings) - 1):
        for side in range(sides):
            low = ring * sides
            high = low + sides
            neighbor = (side + 1) % sides
            faces.append((low + side, high + side, high + neighbor, low + neighbor))
    faces.append(tuple(reversed(range(len(vertices) - sides, len(vertices)))))
    body = mesh_object("Missile", vertices, faces, [ceramic, graphite, collar])
    for polygon in body.data.polygons[0:1 + 3 * sides]:
        polygon.material_index = 1 if polygon.index <= 2 * sides else 2
    for angle in (0, tau / 3, 2 * tau / 3):
        rotation = Matrix.Rotation(angle, 3, "Y")
        fin = [(0.064, -0.28, 0), (0.116, -0.25, 0), (0.075, -0.12, 0)]
        plate("Tail fin", [rotation @ Vector((x, y, z - 0.012)) for x, y, z in fin],
              rotation @ Vector((0, 0, 0.024)), graphite)


def plate(name, outline, thickness, material):
    count = len(outline)
    vertices = [Vector(point) for point in outline]
    vertices += [point + Vector(thickness) for point in vertices]
    faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    faces += [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    return mesh_object(name, vertices, faces, [material])


def fragment(name, outline, depth, material):
    return plate(name, [(x, y, -depth / 2) for x, y in outline], (0, 0, depth), material)


def with_cut(obj, point, normal, clear_outer, material=None):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    result = bmesh.ops.bisect_plane(
        bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), dist=0.0001,
        plane_co=point, plane_no=normal, clear_outer=clear_outer, clear_inner=not clear_outer,
    )
    cut_edges = [edge for edge in result["geom_cut"]
                 if isinstance(edge, bmesh.types.BMEdge) and edge.is_valid and edge.is_boundary]
    if material is not None and cut_edges:
        cap = bmesh.ops.holes_fill(bm, edges=cut_edges, sides=0)
        for face in cap["faces"]:
            face.material_index = material
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def wreck():
    bpy.ops.import_scene.gltf(filepath=str(OUTPUT / "fighter.glb"))
    hull = bpy.data.objects["Airframe"]
    rotors = [obj for obj in bpy.context.scene.objects if obj.name.startswith("Fan")]
    for obj in list(bpy.context.scene.objects):
        if obj != hull and obj not in rotors:
            bpy.data.objects.remove(obj, do_unlink=True)

    char = metal("Carbonized fracture", (0.039, 0.026, 0.022), 0.95)
    frame = metal("Exposed dark steel", (0.14, 0.105, 0.078), 0.81)
    hull.data.materials.append(char)
    char_index = len(hull.data.materials) - 1
    hull.data.materials.append(frame)
    frame_index = len(hull.data.materials) - 1
    burned_trim = metal("Heat-darkened amber", (0.27, 0.095, 0.044), 0.86)
    hull.data.materials.append(burned_trim)
    trim_index = len(hull.data.materials) - 1
    for face in hull.data.polygons:
        x, y, z = face.center
        original = hull.data.materials[face.material_index].name
        if "glow" in original:
            face.material_index = char_index
        elif (x - 0.53 * y < -0.28 and z > -0.1) or (y > 0.46 and abs(x) < 0.31):
            face.material_index = char_index if z > 0 else frame_index
        elif original == "Amber":
            face.material_index = trim_index
        elif original == "Olive grey" and x < -0.18:
            face.material_index = frame_index

    loose_wing = hull.copy()
    loose_wing.data = hull.data.copy()
    bpy.context.collection.objects.link(loose_wing)
    fault, normal = (-0.53, 0.26, 0), (-1, 0.53, 0.14)
    with_cut(hull, fault, normal, clear_outer=True, material=char_index)
    with_cut(loose_wing, fault, normal, clear_outer=False, material=char_index)

    # Keep the attachment at floor height. Bake transforms so each part has a stable origin.
    for obj, attachments, angles, displacement in (
        (hull, [rotor for rotor in rotors if rotor.name != "FanPortFore"],
         (8, -12, 4), (0.02, 0.04, 0)),
        (loose_wing, [rotor for rotor in rotors if rotor.name == "FanPortFore"],
         (-11, 15, -20), (-0.30, 0.22, 0)),
    ):
        rotation = Euler(tuple(radians(angle) for angle in angles)).to_matrix()
        positions = [rotation @ vertex.co + Vector(displacement) for vertex in obj.data.vertices]
        floor = min(position.z for position in positions)
        transform = Matrix.Translation((0, 0, 0.022 - floor)) @ Matrix.Translation(displacement)
        transform @= rotation.to_4x4()
        obj.data.transform(transform)
        for attached in attachments:
            attached.matrix_world = transform @ attached.matrix_world
    hull.name = "Burned airframe"
    loose_wing.name = "Separated port wing"
    exposed = [(-0.71, 0.16), (-0.54, 0.18), (-0.50, 0.43), (-0.65, 0.46)]
    rib = fragment("Bent spar", exposed, 0.048, frame)
    rib.location.z = 0.095
    rib.rotation_euler.y = radians(-13)


def build_debris(name, component, length, cuts=()):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = fighter(ship_materials("Amber"), assemble=False)
    part = next(obj for obj in parts if obj.name == component)
    for obj in list(bpy.context.scene.objects):
        if obj != part:
            bpy.data.objects.remove(obj, do_unlink=True)
    if cuts:
        part.data.materials.append(metal("Broken edge", (0.08, 0.074, 0.069), 0.89))
        wall = len(part.data.materials) - 1
        for point, normal in cuts:
            with_cut(part, point, normal, clear_outer=True, material=wall)
    vertices = part.data.vertices
    bounds = [(min(v.co[i] for v in vertices), max(v.co[i] for v in vertices)) for i in range(3)]
    center = Vector([(low + high) / 2 for low, high in bounds])
    scale = length / max(high - low for low, high in bounds)
    for vertex in vertices:
        vertex.co = (vertex.co - center) * scale
    part.name = name
    part.data.name = name
    part.data.update()
    export(name)


def export(name):
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            # The generated prisms and missile rings share this final normal correction.
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
            bm.to_mesh(obj.data)
            bm.free()
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT / f"{name}.glb"), export_format="GLB",
        export_animations=False,
    )


if __name__ == "__main__":
    if "--ships-only" not in sys.argv:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        missile()
        export("missile")

    build_debris("debris_plate", "SideArmorPort", 0.44, [((-0.41, -0.27, 0.12), (-0.4, -1, 0.12))])
    build_debris("debris_shard", "Duct_PortFore", 0.35,
                 [((-0.88, 0.81, 0), (1, -0.33, 0.1)), ((-0.98, 0.55, 0), (0.24, -1, 0))])
    build_debris("debris_trim", "HazardStripe", 0.24)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    wreck()
    export("fighter_wreck")
