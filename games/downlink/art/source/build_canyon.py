"""Build the visual canyon from the room's existing cover transforms and the local CC0 scans."""

import math
import random
import re
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


SOURCE = Path(__file__).parent
BAKED = SOURCE / "canyon_bakes"
POLY_HAVEN = SOURCE / "polyhaven"
ROOM = SOURCE.parent.parent / "src/level/canyon_room.tscn"
OUTPUT = SOURCE.parent / "models/canyon.glb"
ROOT_TWO = math.sqrt(2.0)
RNG = random.Random(417)


def screen_plane(u, v, height):
    return ((u + v) / ROOT_TWO, (u - v) / ROOT_TWO, height)


def image_material(name, file):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.91
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(BAKED / file), check_existing=True)
    node.interpolation = "Closest"
    material.node_tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    return material


def mesh_object(name, points, faces, uvs, material):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material)
    uv_layer = mesh.uv_layers.new()
    for loop in mesh.loops:
        uv_layer.data[loop.index].uv = uvs[loop.vertex_index]
    return obj


def strip(name, rows, material, uv_for):
    width = len(rows[0])
    coords = [point for row in rows for point in row]
    faces = [
        (i + 1, i, i + width, i + width + 1)
        for row in range(len(rows) - 1)
        for i in range(row * width, (row + 1) * width - 1)
    ]
    return mesh_object(name, [screen_plane(*point) for point in coords], faces,
                       [uv_for(*point) for point in coords], material)


def lip(u):
    return 11.28 - 0.18 * max(0, abs(u) - 8.0) + 0.17 * math.sin(u * 1.77) + 0.09 * math.cos(u * 4.1)


def terrain(floor, bank, silt, wall):
    steps = [i / 2 for i in range(-30, 31)]

    def ground_uv(u, v, _z):
        return ((u + 15.0) / 30.0, 1.0 - (v + 14.0) / 28.0)

    strip("Canyon floor", [[(u, -14.5, 0) for u in steps], [(u, lip(u), 0) for u in steps]],
          floor, ground_uv)
    strip("Dry riverbed", [[(u, 10.0, -0.94) for u in steps], [(u, 17.0, -0.94) for u in steps]],
          silt, ground_uv)
    strip("Exposed riverbank", [
        [(u, lip(u) + setback + jagged * math.sin(u * 3.5), height) for u in steps]
        for setback, height, jagged in [(0, 0, 0), (0.18, -.12, .04), (.42, -.36, .12),
                                       (.77, -.63, .18), (1.1, -.94, .17)]
    ], bank, lambda u, v, z: (u / 4.6, z / 2.8 + v * .015))

    # Foot, exposed ledges, crown and back. Adjacent modules share boundary coordinates.
    rings = [(0.51, 0), (.31, .56), (.42, 1.16), (-.18, 1.43), (-.06, 2.44),
             (-.54, 2.60), (-.52, 3.36), (-1.20, 3.95), (-3.50, 3.65)]

    def cliff_module(name, start, end, side):
        coords = []
        uvs = []
        for ring, (setback, height) in enumerate(rings):
            for step in range(7):
                along = start + (end - start) * step / 6
                fault = .20 * math.sin(along * 2.3 + ring * .9) + .13 * math.cos(along * 4 + ring)
                base = .46 * math.sin(along * .49) + .32 * math.cos(along * .93 + .25)
                height_scale = 1.0 if side == 0 else max(.13, (-along - 3.5) / 8.2)
                lean = setback + fault + base
                z = (height + .22 * math.sin(along * 1.1 + ring * .4) * min(1.0, height)) * height_scale
                if side == 0:
                    u, v = along, -11.81 + lean
                else:
                    u, v = side * (13.05 - lean), along
                coords.append(screen_plane(u, v, z))
                uvs.append((along / 5.2 + side * .14, z / 4.6 + ring * .014))
        faces = [(i, i + 1, i + 8, i + 7) for row in range(len(rings) - 1)
                 for i in range(row * 7, (row + 1) * 7 - 1)]
        if side < 0:
            faces = [tuple(reversed(face)) for face in faces]
        mesh_object(name, coords, faces, uvs, wall)

    for index in range(8):
        cliff_module(f"Far cliff {index + 1}", -15 + 3.75 * index, -15 + 3.75 * (index + 1), 0)
    for side, label in [(-1, "Left"), (1, "Right")]:
        for index, (start, end) in enumerate([(-13.4, -10.0), (-10.0, -6.6), (-6.6, -3.2)]):
            cliff_module(f"{label} cliff slope {index + 1}", start, end, side)


def import_scan(name, triangles):
    bpy.ops.import_scene.gltf(filepath=str(POLY_HAVEN / name / f"{name}.gltf"))
    rock = next(obj for obj in bpy.context.selected_objects if obj.type == "MESH")
    rock.data.transform(rock.matrix_world)
    rock.parent = None
    rock.matrix_world = Matrix.Identity(4)
    low = Vector(min(vertex.co[i] for vertex in rock.data.vertices) for i in range(3))
    high = Vector(max(vertex.co[i] for vertex in rock.data.vertices) for i in range(3))
    for vertex in rock.data.vertices:
        vertex.co = Vector([(vertex.co[i] - (high[i] + low[i]) / 2.0) / (high[i] - low[i])
                            for i in range(3)])
    # glTF splits vertices along UV and normal seams. Weld their positions before collapse
    # so the decimator acts on a connected rock and preserves the per-face texture coordinates.
    welded = bmesh.new()
    welded.from_mesh(rock.data)
    bmesh.ops.remove_doubles(welded, verts=list(welded.verts), dist=0.0007)
    bmesh.ops.recalc_face_normals(welded, faces=list(welded.faces))
    welded.to_mesh(rock.data)
    welded.free()
    rock.data.update()
    bpy.context.view_layer.objects.active = rock
    decimate = rock.modifiers.new("Gameplay decimation", "DECIMATE")
    decimate.ratio = triangles / len(rock.data.polygons)
    bpy.ops.object.modifier_apply(modifier=decimate.name)
    rock.data.materials.clear()
    rock.data.materials.append(image_material(name, f"{name}.png"))
    for face in rock.data.polygons:
        face.use_smooth = True
    print(f"{name}: {len(rock.data.polygons)} faces after decimation")
    data = rock.data
    bpy.data.objects.remove(rock, do_unlink=True)
    return data


def cover_objects(tall, low):
    scene = ROOM.read_text(encoding="utf-8-sig")
    positions = re.findall(
        r'\[node name="([^"]+)" type="StaticBody3D" parent="Cover"\]\s+'
        r'position = Vector3\(([^)]+)\)\s+rotation_degrees = Vector3\(0, ([^,]+), 0\)', scene)
    if len(positions) != 5:
        raise ValueError("Expected five existing cover objects.")
    for name, position, yaw in positions:
        x, y, z = (float(value) for value in position.split(","))
        var = tall if y > .8 else low
        cover = bpy.data.objects.new(name + " scan", var)
        bpy.context.collection.objects.link(cover)
        cover.location = (x, -z, y - .025)
        cover.rotation_euler.z = math.radians(float(yaw))
        cover.scale = (2.60, 1.60, 1.79) if var == tall else (2.0, 1.40, 1.19)


def scatter(scan):
    spots = [(RNG.uniform(-12.4, 12.4), RNG.uniform(-10.9, -9.0)) for _ in range(22)]
    spots += [(-11.1, -2.2), (-10.2, -2.4), (-9.8, -2.1), (-4.2, 6.8), (-3.8, 7.1),
              (8.10, 4.51), (8.22, 4.12), (8.76, 4.65), (9.67, -4.1), (10.1, -4.4),
              (4.4, 9.0), (4.95, 9.5), (-9.1, 7.3), (-9.29, 7.6), (-9.65, 7.4)]
    for index, (u, v) in enumerate(spots):
        width = RNG.uniform(.12, .53)
        height = width * .50
        rock = bpy.data.objects.new(f"Loose stone {index + 1}", scan)
        bpy.context.collection.objects.link(rock)
        rock.location = screen_plane(u, v, height * .38)
        rock.scale = (width, width * RNG.uniform(.65, 1.11), height)
        rock.rotation_euler.z = RNG.uniform(0, math.tau)


def wreckage():
    existing = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / "kenney/craft_racer.glb"))
    imported = set(bpy.context.scene.objects) - existing
    airframe = next(obj for obj in imported if obj.type == "MESH")
    points = [airframe.matrix_world @ vertex.co for vertex in airframe.data.vertices]
    material = bpy.data.materials.new("Scorched machinery")
    material.diffuse_color = (.083, .071, .063, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Roughness"].default_value = .83
    shader.inputs["Metallic"].default_value = .26
    parts = [(lambda point: point.x < 1.95 and point.y < -1.71, -9.9, -4.4, .97, .46),
             (lambda point: point.x > 2.05 and point.y < -1.28, -10.65, -4.7, .77, 1.35),
             (lambda point: point.y > -1.15, 9.09, 5.23, .91, -.31),
             (lambda point: point.x > 2.19 and point.y < -1.78, 10.05, 5.5, .71, .77)]
    for index, (select, u, v, size, rotation) in enumerate(parts):
        faces = [tuple(face.vertices) for face in airframe.data.polygons
                 if all(select(points[i]) for i in face.vertices)]
        used = sorted({i for face in faces for i in face})
        remap = {source: local for local, source in enumerate(used)}
        low = Vector(min(points[i][axis] for i in used) for axis in range(3))
        high = Vector(max(points[i][axis] for i in used) for axis in range(3))
        center = (low + high) / 2
        coords = [((points[i].x - center.x) * size, (points[i].y - center.y) * size,
                   (points[i].z - low.z) * size * .5) for i in used]
        obj = mesh_object(f"Wreck fragment {index + 1}", coords,
                          [tuple(remap[i] for i in face) for face in faces],
                          [(0, 0)] * len(coords), material)
        obj.location = screen_plane(u, v, .016)
        obj.rotation_euler.z = rotation
    for obj in imported:
        bpy.data.objects.remove(obj, do_unlink=True)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    floor = image_material("Ochre regolith", "floor.png")
    bank = image_material("Eroded sediments", "cliff.png")
    riverbed = image_material("Dry gravel channel", "riverbed.png")
    wall = image_material("Layered canyon rock", "cliff.png")
    terrain(floor, bank, riverbed, wall)
    tall = import_scan("boulder_01", 596)
    low = import_scan("rock_09", 420)
    cover_objects(tall, low)
    scatter(low)
    wreckage()
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_animations=False)
