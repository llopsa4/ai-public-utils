"""Rebuild art/models/slice.glb with Blender --background --python this_file."""

import json
from math import cos, pi, sin
from pathlib import Path
from random import Random

import bpy


ROOT = Path(__file__).resolve().parents[2]
LEVEL = json.loads((ROOT / "data/levels/slice.json").read_text(encoding="utf-8"))
RNG = Random(1968)


class MeshBatch:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.colors = []

    def piece(self, vertices, faces, color):
        offset = len(self.vertices)
        self.vertices.extend((x, -z, y) for x, y, z in vertices)
        self.faces.extend(tuple(offset + i for i in reversed(face)) for face in faces)
        rgb = tuple(int(color[i:i + 2], 16) / 255 for i in (0, 2, 4))
        shade = RNG.uniform(0.83, 1.07)
        self.colors.extend([(tuple(min(1.0, c * shade) ** 2.2 for c in rgb) + (1,))] * len(faces))

    def box(self, x, y, z, width, height, depth, color):
        a, b = x - width / 2, x + width / 2
        c, d = y, y + height
        e, f = z - depth / 2, z + depth / 2
        self.piece(
            [(a, c, e), (b, c, e), (b, c, f), (a, c, f),
             (a, d, e), (b, d, e), (b, d, f), (a, d, f)],
            [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
             (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], color)

    def mound(self, x, y, z, radius, height, color, sides=6, top=0.15):
        base = [(x + cos(i * 2 * pi / sides) * radius, y,
                 z + sin(i * 2 * pi / sides) * radius) for i in range(sides)]
        upper = [(x + (px - x) * top, y + height, z + (pz - z) * top)
                 for px, _, pz in base]
        faces = [(i, (i + 1) % sides, (i + 1) % sides + sides, i + sides)
                 for i in range(sides)]
        faces.append(tuple(range(sides, 2 * sides)))
        self.piece(base + upper, faces, color)

    def finish(self, name, material):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.materials.append(material)
        mesh.update()
        uv = mesh.uv_layers.new(name="Ground grain")
        colors = mesh.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="CORNER")
        for polygon, color in zip(mesh.polygons, self.colors):
            normal = polygon.normal
            facing = max(range(3), key=lambda axis: abs(normal[axis]))
            axes = [axis for axis in range(3) if axis != facing]
            for corner in polygon.loop_indices:
                vertex = mesh.vertices[mesh.loops[corner].vertex_index].co
                uv.data[corner].uv = (vertex[axes[0]] * 0.6, vertex[axes[1]] * 0.6)
                colors.data[corner].color = color
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def load_prop(name):
    source = ROOT / "art/quaternius/slice" / (name + ".glb")
    bpy.ops.import_scene.gltf(filepath=str(source))
    imported = list(bpy.context.selected_objects)
    parts = []
    for obj in imported:
        if obj.type != "MESH":
            continue
        vertices = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
        faces = [tuple(reversed(poly.vertices)) for poly in obj.data.polygons]
        parts.append((vertices, faces))
    for obj in imported:
        bpy.data.objects.remove(obj, do_unlink=True)

    vertices = [vertex for part, _ in parts for vertex in part]
    low = [min(vertex[i] for vertex in vertices) for i in range(3)]
    high = [max(vertex[i] for vertex in vertices) for i in range(3)]
    return parts, low, high


def prop(batch, model, x, y, z, width, height, depth, palette, angle=0):
    parts, low, high = model
    c, s = cos(angle), sin(angle)
    for vertices, faces in parts:
        positions = []
        for vertex in vertices:
            dx = ((vertex.x - low[0]) / (high[0] - low[0]) - 0.5) * width
            dz = ((vertex.y - low[1]) / (high[1] - low[1]) - 0.5) * depth
            dy = (vertex.z - low[2]) / (high[2] - low[2]) * height
            positions.append((x + dx * c - dz * s, y + dy, z + dx * s + dz * c))
        for face in faces:
            polygon = [positions[i] for i in face]
            fraction = sum(v[1] - y for v in polygon) / (len(face) * height)
            shade = palette[min(int(fraction * len(palette)), len(palette) - 1)]
            batch.piece(polygon, [tuple(range(len(face)))], shade)


def slab(batch, x0, z0, x1, z1, y, height, color):
    batch.box((x0 + x1) / 2, y, (z0 + z1) / 2, x1 - x0, height, z1 - z0, color)


def surface(solid, details, foliage, bush, palm, crate):
    # Subdivide colour patches while carving the ditch into the ground plane.
    xs = sorted({*range(-32, 33, 4), -19.7, -18.3})
    zs = sorted({*range(-50, 5, 3), -26, -4})
    for x0, x1 in zip(xs, xs[1:]):
        for z0, z1 in zip(zs, zs[1:]):
            if x0 == -19.7 and -26 <= z0 < -4:
                continue
            road = (-3 <= x0 < 5 and z1 > -34) or (z0 < -42 and 11 <= x0 < 24)
            shade = RNG.choice(["8D4C31", "935234", "8A4F32"] if road else
                               ["645537", "655737", "675537", "6D5737"])
            slab(solid, x0, z0, x1, z1, -0.3, 0.3, shade)

    for i in range(175):
        x, z = RNG.uniform(-30, 30), RNG.uniform(-48, 3)
        if -19.8 < x < -18.2 or (-2 < x < 8 and -30 < z < -18):
            continue
        details.mound(x, 0, z, RNG.uniform(0.06, 0.26), RNG.uniform(0.015, 0.075),
                      RNG.choice(["8A6C46", "64503A", "745F44"]))

    slab(solid, -19.7, -24, -18.3, -6, -1.45, 0.25, "514830")
    for start, end, low, high in [(-26, -24, 0, -1.2), (-6, -4, -1.2, 0)]:
        solid.piece([(-19.7, low, start), (-18.3, low, start),
                     (-18.3, high, end), (-19.7, high, end)],
                    [(0, 1, 2, 3)], "645136")
    for x in [-19.8, -18.2]:
        solid.box(x, -1.2, -15, 0.2, 1.2, 22, "86462C")
    for z, width in [(-14, 3), (-11, 0.95), (-20, 0.95)]:
        solid.box(-19, -0.4, z, 1.4, 0.4, width, "715130")
        for step in range(round(width / 0.19)):
            details.box(-19, 0.01, z - width / 2 + 0.1 + step * 0.19,
                        1.54, 0.04, 0.16, "B39A62")

    for a, b in [(-32, -19.7), (-18.3, -1), (3, 23), (25, 32)]:
        slab(solid, a, -14.5, b, -13.5, 0, 2, "35452B")
        for i in range(round((b - a) * 4)):
            x = a + 0.12 + i * (b - a) / round((b - a) * 4)
            details.box(x, 0, -13.42, 0.07, RNG.uniform(1.6, 2.02), 0.08, "8A7746")
        for x in range(int(a) + 1, int(b)):
            foliage.mound(x, 1.73, -14.1, 0.65, 0.5, "3F6B35")
    solid.box(-19, 0, -14, 1.4, 2, 1, "334628")
    for x in [-1, 3, 23, 25]:
        details.box(x, 0, -14, 0.19, 2.18, 0.19, "B39A62")

    for x in range(-24, 25, 4):
        for z in [-2, -6, -10]:
            if z == -10 and abs(x) > 20:
                continue  # The patrol turns with room between the ditch bridge and the trees.
            tree(solid, foliage, x, z, RNG.uniform(4.0, 5.3), 0.4)
    for x in [-31, 31]:
        for z in range(-49, 5, 3):
            tree(solid, foliage, x + RNG.uniform(-0.4, 0.4), z, RNG.uniform(4.0, 6.7), 0.45)
    for z in [-50, 4]:
        for x in range(-30, 31, 3):
            if z == 4 and abs(x) <= 3:
                continue
            tree(solid, foliage, x, z + RNG.uniform(-0.45, 0.45), RNG.uniform(4.3, 6.2), 0.45)
    for x, z, width, depth in [(-31.8, -23, 0.4, 54), (31.8, -23, 0.4, 54),
                               (0, -49.8, 64, 0.4), (0, 3.8, 64, 0.4)]:
        solid.box(x, 0, z, width, 2.2, depth, "1F3A24")

    for key in ["G1", "G2", "G3"]:
        a = LEVEL["body_hiding"][key]["min"]
        b = LEVEL["body_hiding"][key]["max"]
        for _ in range(round((b[0] - a[0]) * (b[2] - a[2]) * 2)):
            grass(foliage, RNG.uniform(a[0], b[0]), 0, RNG.uniform(a[2], b[2]))
    for x, z in [(-30, -32), (-29, -7), (29, -25), (29, -44), (-23, -48), (22, -47.5)]:
        for _ in range(13):
            grass(foliage, x + RNG.uniform(-0.9, 0.9), 0, z + RNG.uniform(-0.9, 0.9))

    for x, z, width, depth, raised in [(-16, -28, 8, 5, True), (-4, -38, 8, 5, True),
                                       (12, -24, 6, 4, False), (16, -38, 6, 6, False)]:
        hut(solid, details, x, z, width, depth, raised)
    prop(solid, crate, 4, 0, -30, 2.0, 1.2, 1.0, ["785332", "8A623C", "A97B47"])
    for i, (x, z) in enumerate([(-10, -22), (23, -30), (8, -43)]):
        solid.box(x, 0, z, 2, 1.2, 1, ["A08550", "9C8052", "58402C"][i])
        for offset in [-0.39, 0.39]:
            details.box(x, 0.05, z + offset, 2.05, 0.1, 0.26, "54402B")
            details.box(x, 1.17, z + offset, 2.04, 0.06, 0.18, "B3A674")
    hatch(details, 20, 0, -46)
    for x, z in [(18.5, -46.6), (21.8, -46.6), (21.9, -44.4), (18.7, -47.1)]:
        for _ in range(12):
            grass(foliage, x + RNG.uniform(-0.38, 0.38), 0, z + RNG.uniform(-0.4, 0.4))

    slab(solid, 38, -88, 46, -82, -0.35, 0.35, "675537")
    for x, z, width, depth in [(38, -85, 0.3, 6), (46, -85, 0.3, 6),
                                (42, -88, 8, 0.3), (42, -82, 8, 0.3)]:
        solid.box(x, 0, z, width, 2.0, depth, "1F3A24")
    for x in [38, 40, 42, 44, 46]:
        tree(solid, foliage, x, -87.7, 4.8, 0.38)
    for x in [38.1, 45.9]:
        for z in [-86, -83]:
            tree(solid, foliage, x, z, 4.0, 0.38)
    hatch(details, 42, 0, -84)
    for x, z in [(-29, -23), (-29, 1), (-27, -40), (29, -46), (30, -11),
                 (29, -22), (-8.4, -26), (-6.5, -34), (19.8, -39.4),
                 (5.5, -40.5), (21.5, -47.2), (45, -86), (39, -83)]:
        prop(foliage, bush, x, 0, z, 2.4, 0.9, 1.8, ["29492B", "3F6B35", "587F38"], RNG.uniform(0, pi))
    for x, z in [(-30, -31), (-28, -48), (28, -48), (30, -8), (45, -87)]:
        prop(foliage, palm, x, 0, z, 4.1, 5.2, 4.1, ["56422C", "765830", "365D31", "73914A"], RNG.uniform(0, pi))


def tree(solid, foliage, x, z, height, trunk):
    solid.box(x, 0, z, trunk, height * 0.7, trunk, "4A3A2A")
    for i in range(4):
        a = i * pi / 2 + RNG.uniform(-0.4, 0.4)
        radius = RNG.uniform(1.25, 1.9)
        cx, cz = x + cos(a) * 0.9, z + sin(a) * 0.9
        base = height * (0.62 + i * 0.035)
        crown = []
        for ring, lift in [(0.64, -0.22), (1.0, 0.05), (0.57, 0.50)]:
            for j in range(7):
                angle = a + j * 2 * pi / 7
                edge = radius * ring * (0.88 + 0.22 * sin(x * 0.59 + z * 0.43 + j * 2.4))
                crown.append((cx + cos(angle) * edge,
                              base + height * 0.29 * (lift + 0.13 * sin(j * 2.5)),
                              cz + sin(angle) * edge * 0.86))
        crown.extend([(cx, base - height * 0.12, cz), (cx + 0.13, base + height * 0.24, cz)])
        faces = [(21, (j + 1) % 7, j) for j in range(7)]
        for ring in [0, 7]:
            faces.extend((ring + j, ring + (j + 1) % 7, ring + 7 + (j + 1) % 7, ring + 7 + j)
                         for j in range(7))
        faces.extend((14 + j, 14 + (j + 1) % 7, 22) for j in range(7))
        foliage.piece(crown, faces, ["254530", "335837", "42683A", "647C45"][i])


def grass(batch, x, y, z):
    for i in range(5):
        angle = RNG.uniform(0, 2 * pi)
        dx, dz = cos(angle), sin(angle)
        h = RNG.uniform(0.38, 0.96)
        batch.piece([(x - dz * 0.06, y, z + dx * 0.06),
                     (x + dz * 0.06, y, z - dx * 0.06),
                     (x + dx * 0.23, y + h, z + dz * 0.23)],
                    [(0, 1, 2)], ["304F2B", "476B33", "688640", "778D44", "979852"][i])


def hut(solid, details, x, z, width, depth, raised):
    floor = 0.8 if raised else 0
    for dx in [-width / 2 + 0.25, width / 2 - 0.25]:
        for dz in [-depth / 2 + 0.24, depth / 2 - 0.24]:
            solid.box(x + dx, 0, z + dz, 0.2, floor + 2.18, 0.2, "5C4630")
    if raised:
        solid.box(x, floor, z, width, 0.18, depth, "947B4E")
    enclosed = raised or x == 16
    if enclosed:
        for dz in [-depth / 2, depth / 2]:
            solid.box(x, floor + 0.14, z + dz, width, 1.95, 0.16, "87714D")
            for i in range(int(width * 5)):
                details.box(x - width / 2 + 0.1 + i * 0.2, floor + 0.17, z + dz,
                            0.11, 1.85, 0.22, "9A8558")
        solid.box(x + width / 2, floor + 0.14, z, 0.16, 1.95, depth, "917D54")
        for dz in [-depth / 2, 0.62]:
            length = depth / 2 - 0.62
            solid.box(x - width / 2, floor + 0.14, z + dz + length / 2,
                      0.16, 1.95, length, "917D54")
    top = floor + 2.13
    a, b, e, f = x - width / 2 - 0.48, x + width / 2 + 0.48, z - depth / 2 - 0.5, z + depth / 2 + 0.5
    for i in range(round(width / 0.29)):
        p = a + (b - a) * i / round(width / 0.29)
        q = a + (b - a) * (i + 1) / round(width / 0.29)
        details.piece([(p, top, e), (q, top, e), (q, top + 1.16, z), (p, top + 1.16, z),
                       (p, top, f), (q, top, f)],
                      [(0, 1, 2, 3), (3, 2, 5, 4)], "B39A62")
    if x == 12:
        for i in range(7):
            a = i * 2 * pi / 7
            details.mound(x + cos(a) * 0.43, 0, z + sin(a) * 0.43, 0.17, 0.17, "625444")
        details.mound(x, 0.04, z, 0.23, 0.31, "E0A040", sides=5)
    if x == 16:
        solid.box(x + 1.1, 0.63, z - 1.0, 1.3, 0.13, 0.65, "674A31")
        details.box(x + 1.1, 0.76, z - 1.0, 0.45, 0.24, 0.3, "474A37")


def hatch(details, x, y, z):
    for i in range(6):
        details.box(x, y + 0.01, z - 0.53 + 0.19 * i, 1.3, 0.07, 0.175, "987849")
    for dx in [-0.49, 0.49]:
        details.box(x + dx, y + 0.09, z, 0.095, 0.05, 1.15, "544430")


def rice_sack(batch, x, y, z, angle):
    profile = [(-0.34, -0.35), (0.32, -0.35), (0.45, -0.22), (0.45, 0.22),
               (0.32, 0.35), (-0.34, 0.35), (-0.46, 0.19), (-0.46, -0.19)]
    rings = [(0.01, 0.78), (0.10, 1.00), (0.23, 0.93), (0.31, 0.64)]
    c, s = cos(angle), sin(angle)
    vertices = [(x + (a * c - b * s) * scale, y + dy, z + (a * s + b * c) * scale)
                for dy, scale in rings for a, b in profile]
    faces = [(i + row, (i + 1) % 8 + row, (i + 1) % 8 + row + 8, i + row + 8)
             for row in [0, 8, 16] for i in range(8)]
    faces.append(tuple(range(24, 32)))
    batch.piece(vertices, faces, "B9A47C")
    batch.box(x + 0.22, y + 0.287, z, 0.18, 0.047, 0.095, "E1C798")


def tunnel(solid, details):
    rectangles = list(LEVEL["tunnel_footprints"].values())
    # Partition the union into cells. At a shared boundary the shorter roof gets
    # an upper wall only, so chamber mouths and low ducts stay open.
    xs = sorted({x for a, _, b, _, _ in rectangles for x in (a, b)})
    zs = sorted({z for _, a, _, b, _ in rectangles for z in (a, b)})
    cells = {}
    for i, (a, b) in enumerate(zip(xs, xs[1:])):
        for j, (c, d) in enumerate(zip(zs, zs[1:])):
            height = max((h for x0, z0, x1, z1, h in rectangles
                          if x0 <= a and b <= x1 and z0 <= c and d <= z1), default=0)
            if height:
                cells[i, j] = height
    for (i, j), height in cells.items():
        a, b, c, d = xs[i], xs[i + 1], zs[j], zs[j + 1]
        slab(solid, a, c, b, d, -4.18, 0.18, "49342D")
        slab(solid, a, c, b, d, -4 + height, 0.18, "562B20")
        for di, dj, x, z, width, depth in [
                (-1, 0, a - 0.07, (c + d) / 2, 0.14, d - c),
                (1, 0, b + 0.07, (c + d) / 2, 0.14, d - c),
                (0, -1, (a + b) / 2, c - 0.07, b - a, 0.14),
                (0, 1, (a + b) / 2, d + 0.07, b - a, 0.14)]:
            neighbor = cells.get((i + di, j + dj), 0)
            if height > neighbor:
                solid.box(x, -4 + neighbor, z, width, height - neighbor, depth,
                          RNG.choice(["783D2B", "8A452D", "763628", "85412B"]))

    for x, z, width, height in [(20, -50.1, 1.2, 1.9), (20, -55.15, 1.2, 1.9),
                                 (8, -67, 1.2, 1.9), (20, -72.9, 1.2, 1.9)]:
        for dx in [-width / 2 + 0.065, width / 2 - 0.065]:
            details.box(x + dx, -4, z, 0.13, height, 0.17, "685039")
        details.box(x, -4 + height - 0.14, z, width, 0.14, 0.18, "806243")
    for x, z in [(20, -46.25), (42, -84.55)]:
        for dx in [-0.36, 0.36]:
            details.box(x + dx, -3.92, z, 0.09, 1.85, 0.14, "957550")
        for i in range(6):
            details.box(x, -3.8 + i * 0.27, z, 0.72, 0.07, 0.17, "A08054")
    for z in [-82.28, -80, -79.2, -78.35]:
        for x in [34.95, 35.52]:
            for tier in range(3 if x > 35 else 2):
                rice_sack(solid, x, -4 + 0.275 * tier, z, RNG.uniform(-0.13, 0.13))
    for z in [-64.7, -63.8]:
        details.box(6.08, -3.48, z, 0.93, 0.08, 0.57, "917954")
    for x, z in [(5.65, -65.8), (6.05, -65.5), (31.8, -78.0), (22.5, -64.3)]:
        details.mound(x, -4, z, 0.24, 0.49, "86654C", 7, 0.72)
    for x, z in [(21.5, -47), (6.5, -62.1), (32.6, -78.2), (41.7, -83.7)]:
        details.box(x, -3.1, z, 0.25, 0.075, 0.23, "765235")
        details.mound(x, -3.02, z, 0.07, 0.15, "F4D58A", 5)


def material_grain(name, kind):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 1
    grain = bpy.data.images.new(name, width=64, height=64, alpha=False)
    pixels = []
    grains = Random(752)
    for y in range(64):
        for x in range(64):
            noise = grains.uniform(-0.055, 0.075)
            patches = sin(x * pi / 16 + 1.5 * sin(y * pi / 16)) * cos(y * pi / 16)
            if kind == "clay":
                band = sin(y * pi / 5 + 2.0 * sin(x * pi / 16) + 1.5 * cos(y * pi / 16))
                shade = 0.81 + 0.10 * patches + 0.075 * band + noise
            elif kind == "fibre":
                fibre = 0.06 if (x + (y // 8) * 2) % 7 > 1 else -0.12
                shade = 0.85 + 0.075 * patches + fibre + noise
            else:
                shade = 0.88 + 0.08 * patches + noise
            pixels.extend((shade, shade, shade, 1))
    grain.pixels.foreach_set(pixels)
    grain.pack()
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = grain
    texture.interpolation = "Closest"
    material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    return material


def dress_sample(camp, tunnel_props, foliage):
    # Independent random stream keeps the original walkable and sight-blocking geometry fixed.
    scatter = Random(1970)
    for z in range(-39, -18):
        x = 5.4 + 0.65 * sin(z * 0.34)
        for _ in range(3):
            px = x + scatter.uniform(-1.6, 1.6)
            pz = z + scatter.uniform(-0.35, 0.35)
            w, d = scatter.uniform(0.23, 0.75), scatter.uniform(0.30, 0.7)
            camp.piece([(px-w, 0.005, pz), (px, 0.005, pz-d), (px+w, 0.005, pz-0.14),
                        (px+w*0.52, 0.005, pz+d), (px-w*0.6, 0.005, pz+d*0.71)],
                       [(0, 1, 2, 3, 4)], scatter.choice(["6F4A33", "755038", "7A5037"]))
    for x, z in [(13.5, -35.1), (12.8, -35.5), (18.7, -34.9), (15.0, -40.8),
                 (9.6, -23.3), (10.3, -23.8), (2.8, -30.2)]:
        camp.mound(x, 0, z, 0.24, scatter.uniform(0.32, 0.56), "8C674E", 7, 0.71)
        camp.mound(x, 0.29, z, 0.19, 0.09, "AD8262", 7, 0.88)
    for x, z in [(12.5, -36), (20.2, -35), (9.8, -34.8), (10.2, -40.4), (5.0, -36.2),
                 (19.9, -39.8), (9.0, -30.2), (-2.0, -40.4)]:
        for i in range(10):
            a = i * pi / 5 + scatter.uniform(-0.24, 0.24)
            dx, dz = cos(a), sin(a)
            length = scatter.uniform(0.42, 0.86)
            foliage.piece([(x, 0.07, z),
                           (x + dx * length * 0.50 - dz * 0.11, 0.38, z + dz * length * 0.50 + dx * 0.11),
                           (x + dx * length, 0.25, z + dz * length),
                           (x + dx * length * 0.50 + dz * 0.11, 0.42, z + dz * length * 0.50 - dx * 0.11)],
                           [(0, 1, 2, 3)], scatter.choice(["365E37", "507744", "687D47"]))
    for x0, x1, z, height in [(28.1, 35.8, -82.95, 2.45), (29, 35.8, -77.06, 2.45),
                              (17.1, 22.9, -64.94, 2.28)]:
        for x in [x0, x1]:
            tunnel_props.box(x, -4, z, 0.19, height, 0.18, "604B35")
        tunnel_props.box((x0 + x1) / 2, -4 + height - 0.12, z,
                         x1 - x0 + 0.2, 0.2, 0.2, "876641")
    for x, z in [(33.5, -82.45), (34.08, -82.45), (31.7, -82.5), (22.65, -60.05)]:
        tunnel_props.box(x, -4, z, 0.5, 0.33, 0.58, "74583D")
        tunnel_props.box(x, -3.70, z, 0.51, 0.045, 0.59, "9A7850")


def shade_terrain(obj):
    """Blend the vegetation line and worn paths through shared floor corners."""
    mesh = obj.data
    colors = mesh.color_attributes["Color"]
    earth, trail = (0.32, 0.29, 0.17), (0.56, 0.31, 0.19)
    for polygon in mesh.polygons:
        if polygon.normal.z < 0.75 or -19.65 < polygon.center.x < -18.35 or not all(
                abs(mesh.vertices[index].co.z) < 0.001 for index in polygon.vertices):
            continue
        for loop in polygon.loop_indices:
            x, north, _ = mesh.vertices[mesh.loops[loop].vertex_index].co
            road = 2.8 + 1.8 * sin(north * 0.19)
            gate = max(0, 1 - abs(x - road) / 5.0)
            cross = max(0, 1 - abs(north - 29 - 0.09 * x) / 3.5) if -8 < x < 23 else 0
            blend = max(gate, cross * 0.81)
            shade = 0.96 + 0.09 * sin(x * 0.42 + north * 0.28) + 0.05 * cos(north * 0.88)
            color = tuple(((a + (b - a) * blend) * shade) ** 2.2 for a, b in zip(earth, trail))
            colors.data[loop].color = color + (1,)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    earth = material_grain("Laterite and foliage", "earth")
    fibre = material_grain("Bamboo, timber and fibre", "fibre")
    clay = material_grain("Stratified red clay", "clay")

    surface_solid, surface_details, foliage = MeshBatch(), MeshBatch(), MeshBatch()
    tunnel_solid, tunnel_details = MeshBatch(), MeshBatch()
    surface(surface_solid, surface_details, foliage,
            load_prop("Bush_1"), load_prop("PalmTree_1"), load_prop("Crate"))
    tunnel(tunnel_solid, tunnel_details)
    dress_sample(surface_details, tunnel_details, foliage)
    shade_terrain(surface_solid.finish("Camp-col", earth))
    surface_details.finish("Camp details", fibre)
    foliage.finish("Canopy and grass", earth)
    tunnel_solid.finish("Tunnels-col", clay)
    tunnel_details.finish("Tunnel details", fibre)
    bpy.ops.export_scene.gltf(
        filepath=str(ROOT / "art/models/slice.glb"), export_format="GLB",
        export_vertex_color="ACTIVE",
    )


if __name__ == "__main__":
    main()
