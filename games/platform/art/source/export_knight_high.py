"""Build the High knight with Blender.

blender -b --factory-startup --python-exit-code 1 --python art/source/export_knight_high.py -- "<Blends folder>" "<output.glb>"
"""
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import export_knight


def subdivide(mesh, crease_for_edge):
    """Round the shell while keeping the visor cutout and material seams in place."""
    data = bmesh.new()
    data.from_mesh(mesh.data)
    creases = data.edges.layers.float.get("crease_edge") or data.edges.layers.float.new("crease_edge")
    for edge in data.edges:
        edge[creases] = crease_for_edge(edge)
    for face in data.faces:
        face.smooth = True
    data.to_mesh(mesh.data)
    data.free()
    modifier = mesh.modifiers.new("Rounded shell", "SUBSURF")
    modifier.levels = 1
    apply_before_skin(mesh, modifier)


def bevel(mesh, width):
    modifier = mesh.modifiers.new("Catchlights on exposed edges", "BEVEL")
    modifier.width = width
    modifier.segments = 1
    modifier.limit_method = "ANGLE"
    apply_before_skin(mesh, modifier)


def apply_before_skin(mesh, modifier):
    bpy.context.view_layer.objects.active = mesh
    mesh.modifiers.move(len(mesh.modifiers) - 1, 0)
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def material(name, color, roughness, metallic):
    surface = bpy.data.materials.new(name)
    surface.diffuse_color = (*color, 1)
    shader = surface.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = surface.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return surface


class ArmorDetails:
    """Collect modeled plates and fittings in one mesh, with rigid panel weights."""

    def __init__(self, rig):
        self.rig = rig
        self.vertices = []
        self.faces = []
        self.face_materials = []
        self.weights = {}
        self.materials = [
            material("Forged steel", (0.25, 0.30, 0.36), 0.57, 0.27),
            material("Steel edges", (0.36, 0.41, 0.46), 0.49, 0.32),
            material("Dark leather", (0.075, 0.047, 0.032), 0.83, 0.0),
            material("Dulled brass", (0.31, 0.20, 0.09), 0.54, 0.38),
            material("Mail links", (0.16, 0.18, 0.21), 0.63, 0.32),
        ]

    def part(self, rings, sides, bone, surface, close=False):
        start = len(self.vertices)
        self.vertices.extend(vertex for ring in rings for vertex in ring)
        self.weights.setdefault(bone, []).extend(range(start, len(self.vertices)))
        faces = []
        for row in range(len(rings) if close else len(rings) - 1):
            first = start + row * sides
            second = start + ((row + 1) % len(rings)) * sides
            for side in range(sides):
                next_side = (side + 1) % sides
                faces.append((first + side, first + next_side, second + next_side, second + side))
        if not close:
            faces.extend((tuple(reversed(range(start, start + sides))),
                          tuple(range(len(self.vertices) - sides, len(self.vertices)))))
        self.faces.extend(faces)
        self.face_materials.extend([surface] * len(faces))

    def profile(self, center, axis, radial, sections, bone, surface, sides=12, corner=0.0):
        """A bevelled elliptical or rectangular profile along a joint or fitting."""
        tangent = axis.cross(radial).normalized()
        radial = tangent.cross(axis)
        if corner:
            outline = [(-1 + corner, -1), (1 - corner, -1), (1, -1 + corner), (1, 1 - corner),
                       (1 - corner, 1), (-1 + corner, 1), (-1, 1 - corner), (-1, -1 + corner)]
        else:
            outline = [(math.cos(math.tau * i / sides), math.sin(math.tau * i / sides))
                       for i in range(sides)]
        rings = [
            [center + axis * height + radial * (x * width) + tangent * (y * depth)
             for x, y in outline]
            for height, width, depth in sections
        ]
        self.part(rings, len(outline), bone, surface)

    def link(self, center, angle, bone):
        sides, tube_sides = 10, 5
        radial = Vector((math.cos(angle), math.sin(angle), 0))
        tangent = Vector((-radial.y, radial.x, 0))
        up = Vector((0, 0, 1))
        rings = []
        for index in range(sides):
            u = math.tau * index / sides
            outline = tangent * math.cos(u) + up * math.sin(u)
            mid = center + tangent * (0.055 * math.cos(u)) + up * (0.074 * math.sin(u))
            rings.append([
                mid + 0.015 * (outline * math.cos(math.tau * step / tube_sides)
                               + radial * math.sin(math.tau * step / tube_sides))
                for step in range(tube_sides)
            ])
        self.part(rings, tube_sides, bone, 4, close=True)

    def attach(self, body):
        mesh = bpy.data.meshes.new("Knight armor fittings")
        mesh.from_pydata(self.vertices, [], self.faces)
        for surface in self.materials:
            mesh.materials.append(surface)
        for face, surface in zip(mesh.polygons, self.face_materials):
            face.material_index = surface
            face.use_smooth = True
        data = bmesh.new()
        data.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(data, faces=list(data.faces))
        data.to_mesh(mesh)
        data.free()

        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = self.rig
        for bone, vertices in self.weights.items():
            obj.vertex_groups.new(name=bone).add(vertices, 1.0, "REPLACE")
        # Use the body's existing armature modifier and vertex groups for the new pieces.
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        body.select_set(True)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.join()


def hinged_plates(armor, rig, side):
    front = Vector((0, -1, 0))
    for limb, sections in (
        ("UpperArm", [(-0.15, 0.28, 0.29), (-0.08, 0.40, 0.37), (0.14, 0.43, 0.39),
                      (0.35, 0.37, 0.32), (0.40, 0.32, 0.28)]),
        ("LowerArm", [(0.23, 0.21, 0.21), (0.30, 0.26, 0.25), (0.74, 0.24, 0.22),
                      (0.84, 0.16, 0.17)]),
        ("LowerLeg", [(0.17, 0.18, 0.19), (0.24, 0.24, 0.22), (0.59, 0.20, 0.18),
                      (0.68, 0.15, 0.15)]),
    ):
        bone = rig.data.bones[f"{limb}.{side}"]
        axis = (bone.tail_local - bone.head_local).normalized()
        center = bone.head_local + front * 0.045
        armor.profile(center, axis, front, sections, bone.name, 0)
        # A smaller steel lip overlaps the tapered edge of the main plate.
        end, width, depth = sections[-1]
        armor.profile(center, axis, front, [(end - 0.13, width + 0.025, depth + 0.02),
                      (end - 0.06, width + 0.045, depth + 0.035),
                      (end + 0.035, width - 0.008, depth - 0.006)], bone.name, 1)


def waist(armor):
    z_axis = Vector((0, 0, 1))
    x_axis = Vector((1, 0, 0))
    front = Vector((0, -1, 0))
    armor.profile(Vector((0, 0.05, 2.71)), z_axis, x_axis,
                  [(-0.18, 0.66, 0.40), (-0.13, 0.73, 0.45), (0.13, 0.69, 0.42),
                   (0.17, 0.64, 0.38)], "Abdomen", 2, sides=16)
    for x, z, width, height in ((0, 2.84, 0.23, 0.048), (0, 2.58, 0.23, 0.048),
                                (-0.19, 2.71, 0.049, 0.13), (0.19, 2.71, 0.049, 0.13),
                                (0, 2.71, 0.16, 0.025)):
        armor.profile(Vector((x, -0.416, z)), front, x_axis,
                      [(-0.03, width * 0.87, height * 0.87), (0.0, width, height),
                       (0.03, width * 0.86, height * 0.85)], "Abdomen", 3, corner=0.22)
    for x in (-0.41, -0.29, 0.29, 0.41):
        armor.profile(Vector((x, -0.375 + 0.12 * abs(x), 2.71)), front, x_axis,
                      [(0.0, 0.049, 0.049), (0.03, 0.042, 0.042), (0.041, 0.025, 0.025)],
                      "Abdomen", 3, sides=8)
    for row in range(2):
        for index in range(11):
            angle = -math.pi / 2 + (index - 5 + 0.5 * row) * 0.22
            armor.link(Vector((0.69 * math.cos(angle), 0.06 + 0.44 * math.sin(angle),
                               2.53 - 0.105 * row)), angle, "Abdomen")


def refine(rig, body, helmet, blade):
    def material_seam(edge):
        return 0.55 if len({face.material_index for face in edge.link_faces}) > 1 else 0.0

    def visor_edge(edge):
        if any(face.material_index == helmet.data.materials.find("DarkGrey") for face in edge.link_faces):
            return 1.0 if edge.is_boundary or edge.calc_face_angle(0.0) > 0.36 else 0.25
        return 0.0

    subdivide(body, material_seam)
    subdivide(helmet, visor_edge)
    bevel(helmet, 0.018)
    bevel(blade, 0.025)

    armor = ArmorDetails(rig)
    armor.profile(Vector((0, 0.02, 3.52)), Vector((0, 0, 1)), Vector((1, 0, 0)),
                  [(-0.39, 0.55, 0.41), (-0.22, 0.72, 0.53), (0.21, 0.89, 0.59),
                   (0.44, 0.78, 0.49), (0.55, 0.60, 0.35)], "Torso", 0, sides=16)
    armor.profile(Vector((0, 0.02, 3.13)), Vector((0, 0, 1)), Vector((1, 0, 0)),
                  [(-0.055, 0.53, 0.40), (0.015, 0.64, 0.48), (0.13, 0.69, 0.51)],
                  "Torso", 1, sides=16)
    for side in ("L", "R"):
        hinged_plates(armor, rig, side)
    waist(armor)
    armor.attach(body)


if __name__ == "__main__":
    pack, output = (Path(arg).resolve() for arg in sys.argv[sys.argv.index("--") + 1:])
    export_knight.main(pack, output, refine)
