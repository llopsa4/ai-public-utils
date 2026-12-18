"""Build the Platform outskirts art kit in Blender. See outskirts_kit.md."""

import json
import math
from pathlib import Path
import sys

import bpy


ROOT = Path(__file__).resolve().parents[2]
LEVEL_DATA = ROOT / "data/levels/outskirts.json"
OUTPUT = ROOT / "art/models/level/outskirts_kit.glb"


def material(name, color, roughness=0.9, metal=0.0, texture=None):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    if texture:
        image = result.node_tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(texture), check_existing=True)
        result.node_tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
    return result


class MeshBuilder:
    """Low-poly meshes in Blender's X/Z side plane, facing -Y."""

    def __init__(self):
        self.verts = []
        self.faces = []
        self.materials = []
        self.face_slots = []

    def prism(self, profile, front, back, finish, top=None):
        """Extrude a counterclockwise X/Z outline along +Y."""
        start = len(self.verts)
        count = len(profile)
        self.verts.extend((x, y, z) for y in (front, back) for x, z in profile)
        self.face(range(start, start + count), finish)
        self.face(reversed(range(start + count, start + 2 * count)), finish)
        for i in range(count):
            following = (i + 1) % count
            edge_moves_left = profile[following][0] < profile[i][0]
            side = top if top and edge_moves_left else finish
            self.face(
                (start + following, start + i, start + count + i, start + count + following),
                side,
            )

    def face(self, indices, finish):
        self.faces.append(tuple(indices))
        if finish not in self.materials:
            self.materials.append(finish)
        self.face_slots.append(self.materials.index(finish))

    def box(self, x, z, width, height, front, back, finish, top=None):
        left, right = x - width / 2, x + width / 2
        outline = [(left, z), (right, z), (right, z + height), (left, z + height)]
        self.prism(outline, front, back, finish, top)

    def build(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        mesh.update()
        for finish in self.materials:
            mesh.materials.append(finish)
        uv_data = mesh.uv_layers.new(name="Stone UV").data
        for face, slot in zip(mesh.polygons, self.face_slots):
            face.material_index = slot
            normal = face.normal
            tile = 2.4 if self.materials[slot].name.endswith("Paving") else 2.0
            for corner in face.loop_indices:
                pos = mesh.vertices[mesh.loops[corner].vertex_index].co
                if abs(normal.z) > 0.75:
                    u, v = pos.x, pos.y
                elif abs(normal.x) > abs(normal.y):
                    u, v = pos.y, pos.z
                else:
                    u, v = pos.x, pos.z
                uv_data[corner].uv = (u / tile, v / tile)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        print(f"{name}: {len(mesh.loop_triangles)} triangles")
        return obj


def surfaces(level, stone, paving, coping):
    batch = MeshBuilder()
    shrine_surfaces = MeshBuilder()
    front, back = -level["depth"] / 2, level["depth"] / 2
    for box in level["boxes"]:
        name, x, center, width, height = (box[key] for key in ("name", "x", "y", "w", "h"))
        bottom = center - height / 2
        cap = name.startswith(("Floor", "RampartSlab", "Court")) or name in {
            "BrokenPillar", "RoadLedge", "FallenWall", "PitBottom",
        }
        # Keep the warm shrine light on its own section of the foreground.
        section = shrine_surfaces if name in {"FloorRoad", "RoadLedge"} else batch
        section.box(x, bottom, width, height, front, back, stone, paving if cap else None)
        if cap:
            # A lighter fascia makes the usable top edge visible at the gameplay camera angle.
            section.box(x, bottom + height - 0.19, width, 0.16, front - 0.012, front, coping)
    batch.build("LevelSurfaces")
    shrine_surfaces.build("ShrineSurfaces")


def arched_wall(batch, x, scale_x, scale_y, left, right, roof, finish):
    """Fill the spandrels behind an arch from its outer edge up to the roof."""
    front, back = -0.46, 0.62
    radius = 2.40 * scale_x
    rise = 2.40 * scale_y
    spring = 3.40 * scale_y
    for outside, inside in ((left, x - radius), (x + radius, right)):
        batch.box((outside + inside) / 2, -2.8, inside - outside, roof + 2.8, front, back, finish)
    for index in range(11):
        high, low = math.pi * (1 - index / 11), math.pi * (1 - (index + 1) / 11)
        edge_left = (x + radius * math.cos(high), spring + rise * math.sin(high))
        edge_right = (x + radius * math.cos(low), spring + rise * math.sin(low))
        batch.prism(
            [edge_left, edge_right, (edge_right[0], roof), (edge_left[0], roof)], front, back, finish,
        )


def backdrop(stone, recess, paving):
    # Each structure sits behind the play plane and extends below the ground or pit.
    west = MeshBuilder()
    west.prism(
        [(29, -5.8), (42.5, -5.8), (42.5, -0.14), (37.5, -0.14),
         (37.5, 5.0), (35.7, 5.4), (34.9, 6.05), (33.4, 5.65), (29, 6.4)],
        -0.64, 0.58, stone,
    )
    west.prism(
        [(46.1, -5.8), (54.0, -5.8), (54.0, 5.9), (52.5, 6.1), (51.3, 5.07),
         (47.5, 5.07), (47.5, 3.04), (46.1, 1.64)],
        -0.63, 0.62, stone,
    )
    west.build("BrokenMasonry").location.y = 4.05

    court = MeshBuilder()
    arched_wall(court, 77.8, 1.34, 1.40, 69.5, 84.1, 8.3, stone)
    arched_wall(court, 90.5, 1.34, 1.40, 84.1, 98.8, 8.3, stone)
    court.box(84.15, -3.55, 30, 2.10, -0.95, 0.76, stone)
    court.box(84.15, -1.47, 29.3, 1.42, -3.64, 0.75, stone, paving)
    court.build("CourtyardMasonry").location.y = 4.65

    gatehouse = MeshBuilder()
    arched_wall(gatehouse, 122.4, 1.64, 1.38, 102.0, 133.2, 10.3, stone)
    gatehouse.box(122.4, -3.45, 28, 1.92, -0.64, 1.0, stone)
    gatehouse.box(117.6, -1.59, 31.2, 1.54, -3.49, 1.0, stone, paving)
    for x in (106.6, 116.9, 130.4):
        # Shallow, dark recesses in the masonry flank the opening.
        gatehouse.prism(
            [(x - 0.28, 3.64), (x + 0.28, 3.64), (x + 0.28, 5.5),
             (x, 5.98), (x - 0.28, 5.5)],
            -0.50, -0.46, recess,
        )
    gatehouse.build("GatehouseMasonry").location.y = 4.5


def crenel(stone, coping):
    batch = MeshBuilder()
    batch.box(0, 0, 2.7, 0.3, -0.37, 0.37, stone)
    for x in (-0.91, 0.91):
        batch.box(x, 0.3, 0.88, 0.76, -0.34, 0.34, stone)
        batch.box(x, 1.06, 0.98, 0.14, -0.39, 0.39, coping)
    return batch.build("RampartCrenel")


def arch(stone, coping):
    batch = MeshBuilder()
    spring, inner, outer = 3.4, 1.8, 2.43
    for x in (-2.11, 2.11):
        batch.box(x, 0, 0.85, 0.30, -0.48, 0.48, coping)
        for row in range(5):
            batch.box(x, 0.3 + row * 0.57, 0.62, 0.55, -0.36, 0.36, stone)
        batch.box(x, 3.15, 0.84, 0.25, -0.48, 0.48, coping)
    for i in range(11):
        step = math.pi / 11
        low, high = i * step + 0.007, (i + 1) * step - 0.007
        profile = [(r * math.cos(angle), spring + r * math.sin(angle)) for r, angle in (
            (inner, low), (outer, low), (outer, high), (inner, high),
        )]
        batch.prism(profile, -0.46 if i == 5 else -0.39, 0.39, coping if i == 5 else stone)
    return batch.build("StoneArch")


def pillar(stone, coping):
    batch = MeshBuilder()
    batch.box(0, 0, 1.2, 0.24, -0.55, 0.55, coping)
    batch.box(0, 0.24, 0.98, 0.25, -0.46, 0.46, stone)
    for row in range(5):
        batch.box(0, 0.49 + row * 0.49, 0.78, 0.48, -0.39, 0.39, stone)
    batch.box(0, 2.94, 1.02, 0.22, -0.48, 0.48, coping)
    batch.box(0, 3.16, 1.23, 0.16, -0.56, 0.56, coping)
    return batch.build("Pillar")


def gate(iron, straps):
    batch = MeshBuilder()
    for i in range(9):
        x = (i - 4) * 0.36
        batch.prism(
            [(x, 0), (x + 0.057, 0.28), (x + 0.057, 3.46),
             (x - 0.057, 3.46), (x - 0.057, 0.28)],
            -0.09, 0.09, iron,
        )
    for height in (0.53, 1.46, 2.39, 3.32):
        batch.box(0, height, 3.12, 0.14, -0.12, 0.12, straps)
        for i in (-4, -2, 0, 2, 4):
            batch.box(i * 0.36, height + 0.035, 0.062, 0.065, -0.145, -0.12, iron)
    return batch.build("RaisedGate")


def banner(iron, cloth, gold):
    batch = MeshBuilder()
    batch.box(0, 4.07, 1.94, 0.105, -0.09, 0.09, iron)
    for x in (-1.0, 1.0):
        batch.box(x, 4.04, 0.14, 0.16, -0.12, 0.12, gold)
    batch.prism(
        [(-0.74, 1.14), (-0.34, 1.44), (0.09, 0.91), (0.34, 1.40),
         (0.68, 1.23), (0.74, 4.1), (-0.74, 4.1)],
        -0.035, 0.025, cloth,
    )
    for x in (-0.59, 0.59):
        batch.box(x, 1.46, 0.055, 2.6, -0.042, -0.035, gold)
    batch.prism(
        [(0, 2.04), (0.31, 2.7), (0, 3.38), (-0.31, 2.7)],
        -0.047, -0.035, gold,
    )
    batch.prism(
        [(0, 2.23), (0.19, 2.7), (0, 3.14), (-0.19, 2.7)],
        -0.05, -0.047, cloth,
    )
    return batch.build("BannerPole")


def rubble(stone, coping):
    batch = MeshBuilder()
    chunks = [
        (-0.94, 0.0, 0.63, 0.48, -0.44, 0.29),
        (-0.35, 0.03, 0.69, 0.65, -0.16, 0.51),
        (0.25, 0.04, 0.59, 0.36, -0.49, 0.21),
        (0.72, 0.0, 0.46, 0.27, -0.29, 0.43),
        (1.12, 0.04, 0.27, 0.19, -0.38, 0.17),
    ]
    for x, z, w, h, front, back in chunks:
        batch.prism(
            [(x - w / 2, z), (x + w / 2, z), (x + w * 0.40, z + h * 0.65),
             (x + w * 0.12, z + h), (x - w * 0.36, z + h * 0.81)],
            front, back, stone, coping,
        )
    return batch.build("Rubble")


def main(texture_dir, output):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    block_image = texture_dir / "medieval_blocks_03.jpg"
    paving_image = texture_dir / "cobblestone_floor_001.jpg"
    stone = material("Masonry", (0.35, 0.35, 0.35), texture=block_image)
    paving = material("Paving", (0.45, 0.45, 0.45), texture=paving_image)
    coping = material("Coping", (0.26, 0.27, 0.28), texture=block_image)
    background = material("Backwall", (0.25, 0.27, 0.29), texture=block_image)
    background_paving = material("BackPaving", (0.25, 0.27, 0.29), texture=paving_image)
    recess = material("Recess", (0.037, 0.044, 0.058))
    iron = material("Iron", (0.12, 0.13, 0.13), metal=0.55)
    straps = material("IronStraps", (0.093, 0.097, 0.093), metal=0.38)
    cloth = material("OxbloodCloth", (0.25, 0.052, 0.057))
    gold = material("TarnishedGold", (0.31, 0.22, 0.105), metal=0.20)
    surfaces(json.loads(LEVEL_DATA.read_text(encoding="utf-8")), stone, paving, coping)
    backdrop(background, recess, background_paving)
    crenel(stone, coping)
    arch(stone, coping)
    pillar(stone, coping)
    gate(iron, straps)
    banner(iron, cloth, gold)
    rubble(stone, coping)
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB", export_image_format="JPEG",
        export_jpeg_quality=87, export_yup=True, export_animations=False,
    )


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:]
    output = Path(arguments[1]).resolve() if len(arguments) > 1 else OUTPUT
    main(Path(arguments[0]).resolve(), output)
