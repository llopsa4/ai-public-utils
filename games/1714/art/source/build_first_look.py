"""Rebuild the P9 fortifications and figures with Blender 5.1."""

import argparse
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector


SOURCE = Path(__file__).resolve().parent
MODELS = SOURCE.parent / "models"
FRONT = json.loads((SOURCE.parents[1] / "data/front.json").read_text())
WALL = FRONT["wall"]
LENGTH = 30.0
STONE_REPEAT = 2.5


def material(name, color, roughness=0.85):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    return mat


def masonry_material():
    mat = material("Weathered sandstone", (0.4, 0.34, 0.28))
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    maps = {}
    for channel in ("diff", "nor_gl", "rough"):
        node = nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(
            str(SOURCE / "textures" / f"castle_wall_slates_{channel}_1k.jpg")
        )
        if channel != "diff":
            node.image.colorspace_settings.name = "Non-Color"
        maps[channel] = node
    normal = nodes.new("ShaderNodeNormalMap")
    normal.inputs["Strength"].default_value = 0.6
    links.new(maps["nor_gl"].outputs["Color"], normal.inputs["Color"])
    links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    links.new(maps["diff"].outputs["Color"], shader.inputs["Base Color"])
    links.new(maps["rough"].outputs["Color"], shader.inputs["Roughness"])
    return mat


def mesh_object(name, verts, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    data = bmesh.new()
    data.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(data, faces=list(data.faces))
    data.to_mesh(mesh)
    data.free()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def wall_section():
    height, depth = WALL["height"], WALL["rampart_depth"]
    crest, parapet = WALL["parapet_height"], WALL["parapet_depth"]
    # Section from the ditch edge up the battered scarp, across the parapet and
    # terreplein, and down the earth bank on the city side. +Y is cityward.
    return [
        (0.0, 0.0), (0.82, height - 0.25), (0.62, height - 0.25),
        (0.65, height), (0.85, height), (1.16, height + crest - 0.14),
        (1.26, height + crest), (parapet - 0.18, height + crest),
        (parapet, height + crest - 0.13), (parapet + 0.23, height),
        (depth - 4.1, height), (depth - 3.7, height - 0.2), (depth, 0.0),
    ]


def build_wall():
    section = wall_section()
    count = len(section)
    verts = [(x, y, z) for x in (-LENGTH / 2, LENGTH / 2) for y, z in section]
    faces = [
        (i, (i + 1) % count, (i + 1) % count + count, i + count)
        for i in range(count)
    ]
    faces.extend((tuple(range(count)), tuple(range(count, 2 * count))))
    obj = mesh_object("Curtain_30m", verts, faces)
    for mat in (
        masonry_material(),
        material("Packed earth", (0.245, 0.188, 0.128)),
        material("Dry grass on bank", (0.205, 0.196, 0.113)),
    ):
        obj.data.materials.append(mat)
    uv = obj.data.uv_layers.new(name="Metre tiling")
    for face in obj.data.polygons:
        if face.index >= 9:
            face.material_index = 1 if face.index in (9, 12, 13, 14) else 2
        vertical = abs(face.normal.z) < 0.7
        end = abs(face.normal.x) > 0.9
        for loop_index in face.loop_indices:
            p = obj.data.vertices[obj.data.loops[loop_index].vertex_index].co
            uv.data[loop_index].uv = (
                (p.y if end else p.x) / STONE_REPEAT,
                (p.z if vertical else p.y) / STONE_REPEAT,
            )
    export("curtain_wall")


def build_bastion():
    """Sweep the curtain section around the five-sided work and fill its terreplein."""
    shape = FRONT["bastion_shape"]
    gorge, flank, salient = (shape[key] for key in ("gorge_half", "flank", "salient"))
    lead = WALL["rampart_depth"]
    point = Vector((0, -salient))
    left = Vector((-gorge, -flank))
    right = Vector((gorge, -flank))
    trace = [
        Vector((-gorge - lead, 0)), Vector((-gorge, 0)), left, left.lerp(point, 0.79),
        point, right.lerp(point, 0.79), right, Vector((gorge, 0)), Vector((gorge + lead, 0)),
    ]
    section = wall_section()
    count = len(section)
    stone = material("Weathered sandstone", (0.4, 0.34, 0.28))
    earth = material("Packed earth", (0.245, 0.188, 0.128))
    grass = material("Dry grass on bank", (0.205, 0.196, 0.113))
    normals = []
    for a, b in zip(trace, trace[1:]):
        edge = (b - a).normalized()
        normals.append(Vector((-edge.y, edge.x)))
    miters = [normals[0]]
    for a, b in zip(normals, normals[1:]):
        miters.append((a + b) / (1.0 + a.dot(b)))
    miters.append(normals[-1])

    for name, breach in (("Standing", False), ("Breached", True)):
        verts, faces, materials, coords = [], [], [], []
        distance = 0.0
        for i, (p, inside) in enumerate(zip(trace, miters)):
            if i:
                distance += (p - trace[i - 1]).length
            for j, (depth, height) in enumerate(section):
                xy = p + inside * depth
                if breach and i == 4 and j < 9:
                    height *= 0.22
                verts.append((*xy, height))
                coords.append((distance, depth, height))
        for i in range(len(trace) - 1):
            for j in range(count):
                k = (j + 1) % count
                a, b = i * count, (i + 1) * count
                faces.append((a + j, a + k, b + k, b + j))
                material_index = 0 if j < 9 else (2 if j in (10, 11) else 1)
                if breach and i in (3, 4) and j in range(1, 10):
                    material_index = 1
                materials.append(material_index)
        faces.extend((tuple(range(count)), tuple(range(len(verts) - count, len(verts)))))
        materials.extend((1, 1))
        faces.append(tuple(i * count + 10 for i in range(len(trace))))
        materials.append(1)
        obj = mesh_object(name, verts, faces)
        for mat in (stone, earth, grass):
            obj.data.materials.append(mat)
        uv = obj.data.uv_layers.new(name="Metre tiling")
        for face, slot in zip(obj.data.polygons, materials, strict=True):
            face.material_index = slot
            for loop_index in face.loop_indices:
                q = obj.data.loops[loop_index].vertex_index
                along, depth, height = coords[q]
                uv.data[loop_index].uv = (along / STONE_REPEAT,
                                           (depth if abs(face.normal.z) >= 0.7 else height) / STONE_REPEAT)
    export("bastion")


class Uniform:
    """Keep the original rig proportions and bind the new mesh directly to it."""

    def __init__(self):
        self.verts = []
        self.faces = []
        self.colors = []
        self.weights = []

    def rings(self, profiles, bone, color, sides=8, axis=(0, 0, 1)):
        axis = Vector(axis).normalized()
        reference = Vector((1, 0, 0)) if abs(axis.y) > 0.9 else Vector((0, 1, 0))
        a = axis.cross(reference).normalized()
        b = axis.cross(a)
        start = len(self.verts)
        for center, r_a, r_b in profiles:
            for i in range(sides):
                angle = 2 * math.pi * i / sides
                self.verts.append(Vector(center) + a * r_a * math.cos(angle) +
                                  b * r_b * math.sin(angle))
                self.weights.append(bone)
        for row in range(len(profiles) - 1):
            low = start + row * sides
            for i in range(sides):
                j = (i + 1) % sides
                self.faces.append((low + i, low + j, low + j + sides, low + i + sides))
                self.colors.append(color)
        top = start + sides * (len(profiles) - 1)
        self.faces.extend((tuple(range(start, start + sides)), tuple(range(top, top + sides))))
        self.colors.extend((color, color))

    def ellipsoid(self, center, radii, bone, color, sides=10):
        x, y, z = center
        rx, ry, rz = radii
        self.rings([
            ((x, y, z + f * rz), rx * r, ry * r)
            for f, r in ((-1, 0.18), (-0.65, 0.76), (0, 1), (0.65, 0.76), (1, 0.18))
        ], bone, color, sides)

    def finish(self, name, rig=None):
        obj = mesh_object(name, self.verts, self.faces)
        if rig:
            obj.parent = rig
            mod = obj.modifiers.new("Quaternius deformation", "ARMATURE")
            mod.object = rig
            for bone in dict.fromkeys(self.weights):
                group = obj.vertex_groups.new(name=bone)
                group.add([i for i, weight in enumerate(self.weights) if weight == bone], 1, "REPLACE")
        mat = material("Uniform and equipment", (1, 1, 1))
        nodes = mat.node_tree.nodes
        attr = nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Palette"
        mat.node_tree.links.new(attr.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])
        obj.data.materials.append(mat)
        palette = obj.data.color_attributes.new(name="Palette", type="BYTE_COLOR", domain="CORNER")
        for face, color in zip(obj.data.polygons, self.colors, strict=True):
            face.use_smooth = len(face.vertices) == 4
            for loop_index in face.loop_indices:
                palette.data[loop_index].color_srgb = (*color, 1.0)
        return obj


BLUE = (0.23, 0.32, 0.43)
RED = (0.60, 0.18, 0.20)
LEATHER = (0.15, 0.115, 0.10)
LINEN = (0.80, 0.74, 0.61)
FELT = (0.12, 0.113, 0.105)
SKIN = (0.69, 0.49, 0.36)
WOOD = (0.35, 0.22, 0.13)
IRON = (0.28, 0.29, 0.29)
BRASS = (0.56, 0.43, 0.25)


def dress(rig, name, coat, facings, legwear, cockade=False):
    m = Uniform()
    hips, waist, chest, head = "DEF-hips", "DEF-spine.001", "DEF-spine.003", "DEF-head"
    # Coat skirt and torso.
    m.rings([
        ((0, 0.04, 0.70), 0.259, 0.210), ((0, 0.025, 0.87), 0.224, 0.159),
        ((0, 0.012, 1.10), 0.158, 0.113),
    ], hips, coat, 12)
    m.rings([
        ((0, 0.012, 1.065), 0.164, 0.122), ((0, 0.01, 1.23), 0.171, 0.124),
        ((0, 0.023, 1.42), 0.218, 0.111), ((0, 0.014, 1.487), 0.116, 0.083),
    ], chest, coat, 12)
    m.rings([
        ((0, -0.105, 1.07), 0.074, 0.031), ((0, -0.106, 1.20), 0.081, 0.036),
        ((0, -0.108, 1.36), 0.082, 0.029), ((0, -0.083, 1.451), 0.059, 0.019),
    ], waist, facings)
    m.ellipsoid((0, -0.085, 1.459), (0.053, 0.028, 0.076), chest, LINEN)
    m.ellipsoid((0, -0.028, 1.626), (0.086, 0.094, 0.126), head, SKIN)
    m.ellipsoid((0, -0.117, 1.626), (0.024, 0.023, 0.037), head, SKIN, 6)
    m.ellipsoid((0, 0.045, 1.629), (0.087, 0.061, 0.124), head, WOOD)
    m.ellipsoid((0, 0.089, 1.505), (0.032, 0.035, 0.096), head, WOOD, 6)
    m.rings([
        ((0, 0.004, 1.697), 0.103, 0.11), ((0, 0.004, 1.792), 0.091, 0.10),
        ((0, 0.004, 1.805), 0.068, 0.08),
    ], head, FELT, 12)
    # Three raised edges meet at lower corners. The forward point faces -Y.
    corners = ((0, -0.212), (-0.192, 0.128), (0.192, 0.128))
    brim = []
    for first, last in zip(corners, corners[1:] + corners[:1]):
        brim.append(first)
        brim.extend((tuple(a + (b - a) * t for a, b in zip(first, last)) for t in (0.4, 0.6)))
    begin = len(m.verts)
    for row in (0, 1, 2):
        for i, (x, y) in enumerate(brim):
            lift = 0.025 if i % 3 == 0 else 0.117
            scale = (0.56, 1.0, 0.96)[row]
            m.verts.append(Vector((x * scale, y * scale, 1.687 + (0, lift, lift + 0.011)[row])))
            m.weights.append(head)
    for row, color in enumerate((FELT, LINEN)):
        for i in range(9):
            a, b = begin + 9 * row + i, begin + 9 * row + (i + 1) % 9
            m.faces.append((a, b, b + 9, a + 9))
            m.colors.append(color)
    if cockade:
        m.ellipsoid((0.113, -0.018, 1.781), (0.022, 0.028, 0.031), head, facings, 8)

    for side, sign in (("L", 1), ("R", -1)):
        upper = f"DEF-upper_arm.{side}"
        lower = f"DEF-forearm.{side}"
        hand = f"DEF-hand.{side}"
        thigh = f"DEF-thigh.{side}"
        shin = f"DEF-shin.{side}"
        m.rings([
            ((sign * x, y, 1.441), a, b)
            for x, y, a, b in ((0.161, 0.044, 0.076, 0.079), (0.255, 0.059, 0.068, 0.072),
                               (0.477, 0.07, 0.048, 0.052))
        ], upper, coat, axis=(1, 0, 0))
        m.rings([
            ((sign * x, 0.067, 1.441), r, r) for x, r in ((0.451, 0.053), (0.56, 0.049), (0.714, 0.040))
        ], lower, coat, axis=(1, 0, 0))
        m.rings([
            ((sign * x, 0.065, 1.441), r, r) for x, r in ((0.615, 0.052), (0.643, 0.065), (0.725, 0.047))
        ], lower, facings, axis=(1, 0, 0))
        m.ellipsoid((sign * 0.779, 0.060, 1.440), (0.058, 0.035, 0.032), hand, SKIN)
        x = sign * 0.096
        m.rings([
            ((x, 0.012, 0.48), 0.051, 0.057), ((x, 0.008, 0.62), 0.081, 0.087),
            ((x, 0.018, 0.93), 0.102, 0.108),
        ], thigh, legwear)
        m.rings([
            ((x, 0.033, 0.1), 0.043, 0.042), ((x, 0.039, 0.31), 0.058, 0.067),
            ((x, 0.008, 0.55), 0.056, 0.059),
        ], shin, legwear)
        foot = f"DEF-foot.{side}"
        m.ellipsoid((x, -0.060, 0.062), (0.054, 0.125, 0.054), foot, LEATHER)
        m.ellipsoid((x, -0.080, 0.109), (0.031, 0.027, 0.009), foot, BRASS, 6)

    for z in (1.07, 1.15, 1.23, 1.31, 1.39):
        m.ellipsoid((0.055, -0.130, z), (0.010, 0.006, 0.010), chest, BRASS, 6)
    m.ellipsoid((-0.165, 0.124, 1.076), (0.091, 0.051, 0.073), hips, LEATHER)
    hand = "DEF-hand.R"
    m.rings([
        ((x, 0.012, z), a, b) for x, z, a, b in (
            (-1.032, 1.407, 0.027, 0.058), (-0.785, 1.417, 0.022, 0.026),
            (-0.615, 1.441, 0.022, 0.032), (0.198, 1.441, 0.016, 0.018),
        )
    ], hand, WOOD, 6, (1, 0, 0))
    m.rings([
        ((x, 0.012, 1.465), 0.015, 0.015) for x in (-0.639, 0.292)
    ], hand, IRON, 8, (1, 0, 0))
    return m.finish(name, rig)


def build_gun():
    m = Uniform()
    bronze = (0.40, 0.34, 0.20)
    oak = (0.28, 0.20, 0.13)
    m.rings([
        ((0, y, z), r, r) for y, z, r in (
            (0.85, 0.81, 0.18), (0.66, 0.82, 0.23), (0.44, 0.84, 0.20),
            (-0.28, 0.89, 0.16), (-1.19, 0.96, 0.125), (-1.25, 0.96, 0.157),
            (-1.37, 0.97, 0.156),
        )
    ], "", bronze, 12, (0, 1, 0))
    for sign in (-1, 1):
        x = sign * 0.34
        m.rings([
            ((x, 1.5, 0.20), 0.16, 0.12), ((x, 0.25, 0.52), 0.205, 0.12),
            ((x, -0.53, 0.65), 0.115, 0.10),
        ], "", oak, 4, (0, 1, 0))
        x = sign * 0.67
        m.rings([((x - 0.12, -0.12, 0.60), 0.19, 0.19),
                 ((x + 0.12, -0.12, 0.60), 0.19, 0.19)], "", oak, 12, (1, 0, 0))
        start = len(m.verts)
        sides = 12
        for offset, radius in ((-0.09, 0.61), (0.09, 0.61), (0.09, 0.48), (-0.09, 0.48)):
            for i in range(sides):
                angle = math.tau * i / sides
                m.verts.append(Vector((x + offset, -0.12 + radius * math.cos(angle),
                                       0.60 + radius * math.sin(angle))))
                m.weights.append("")
        for row in range(4):
            low, high = start + sides * row, start + sides * ((row + 1) % 4)
            for i in range(sides):
                j = (i + 1) % sides
                m.faces.append((low + i, low + j, high + j, high + i))
                m.colors.append(IRON if row == 0 else oak)
        for i in range(8):
            angle = math.tau * i / 8
            axis = Vector((0, math.cos(angle), math.sin(angle)))
            hub = Vector((x, -0.12, 0.60))
            m.rings([(hub + axis * 0.12, 0.055, 0.07), (hub + axis * 0.51, 0.044, 0.06)],
                    "", oak, 4, axis)
    m.finish("BronzeGun")
    export("bronze_gun")


def rotate_bone(bone, direction):
    head = bone.head.copy()
    current = bone.tail - head
    swing = current.rotation_difference(direction)
    matrix = swing.to_matrix().to_4x4() @ bone.matrix
    matrix.translation = head
    bone.matrix = matrix
    bpy.context.view_layer.update()


def aim_arm(rig, side, wrist, hand_direction):
    upper = rig.pose.bones[f"DEF-upper_arm.{side}"]
    forearm = rig.pose.bones[f"DEF-forearm.{side}"]
    hand = rig.pose.bones[f"DEF-hand.{side}"]
    shoulder = upper.head.copy()
    a, b = upper.length, forearm.length
    reach = wrist - shoulder
    axis = reach.normalized()
    distance = min(reach.length, a + b - 0.001)
    bend = Vector((0.55 if side == "L" else -0.55, 0, -1))
    bend = (bend - bend.dot(axis) * axis).normalized()
    along = (a * a + distance * distance - b * b) / (2 * distance)
    elbow = shoulder + axis * along + bend * math.sqrt(max(0, a * a - along * along))
    rotate_bone(upper, elbow - shoulder)
    rotate_bone(forearm, shoulder + axis * distance - elbow)
    # Preserve the grip's rest roll while aiming its long axis.
    rest = hand.bone.matrix_local
    swing = (rest.to_3x3() @ Vector((0, 1, 0))).rotation_difference(hand_direction)
    matrix = Matrix.Translation(hand.head) @ swing.to_matrix().to_4x4() @ rest.to_3x3().to_4x4()
    hand.matrix = matrix
    bpy.context.view_layer.update()


def musket_clip(rig, idle, recoil):
    animation = rig.animation_data
    scene = bpy.context.scene
    bones = list(rig.pose.bones)
    animation.action = recoil
    animation.action_slot = recoil.slots[0]
    recoil_path = []
    for frame in range(int(recoil.frame_range.y) + 1):
        scene.frame_set(frame)
        recoil_path.append(rig.pose.bones["DEF-hand.R"].head.y)
    scene.frame_set(0)
    animation.action = idle
    animation.action_slot = idle.slots[0]
    scene.frame_set(8)
    idle_pose = {bone.name: bone.matrix_basis.copy() for bone in bones}
    action = bpy.data.actions.new("Musket_Fire")
    animation.action = action
    for frame in range(37):
        scene.frame_set(frame)
        for bone in bones:
            bone.matrix_basis = idle_pose[bone.name]
        bpy.context.view_layer.update()
        blend = min(1.0, frame / 10.0, (36 - frame) / 11.0)
        if blend > 0.0:
            recoil_index = min(len(recoil_path) - 1, max(0, frame - 10))
            lift = min(0.055, abs(recoil_path[recoil_index] - recoil_path[0]) * 0.35)
            aim_arm(rig, "R", Vector((-0.15, -0.235 + lift, 1.355)), Vector((-0.03, 1, -0.04 - lift)))
            aim_arm(rig, "L", Vector((-0.095, -0.385 + lift, 1.33)), Vector((-0.16, -1, 0.42)))
        for bone in bones:
            bone.matrix_basis = idle_pose[bone.name].lerp(bone.matrix_basis, blend)
            bone.keyframe_insert("location", frame=frame, group=bone.name)
            bone.keyframe_insert("rotation_quaternion", frame=frame, group=bone.name)
    animation.action = None
    return action


def soldiers(rig_path):
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=str(rig_path))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    for obj in tuple(bpy.context.scene.objects):
        if obj != rig:
            bpy.data.objects.remove(obj, do_unlink=True)
    rig.name = "CoronelaRig"
    rig.animation_data_clear()
    animation = rig.animation_data_create()
    idle = bpy.data.actions["Idle_Loop"]
    walk = bpy.data.actions["Walk_Formal_Loop"]
    fire = musket_clip(rig, idle, bpy.data.actions["Pistol_Shoot"])
    actions = (("idle", idle), ("walk", walk), ("fire", fire))
    for name, action in actions:
        track = animation.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.action_slot = action.slots[0]
        track.mute = True
    uniforms = [
        ("coronela", BLUE, RED, RED, True),
        ("regular", (0.21, 0.31, 0.48), (0.73, 0.57, 0.22), LINEN, False),
        ("besieger", (0.67, 0.64, 0.59), (0.43, 0.21, 0.19), (0.64, 0.61, 0.54), False),
    ]
    poses = []
    for name, coat, facings, legwear, cockade in uniforms:
        for bone in rig.pose.bones:
            bone.matrix_basis = Matrix.Identity(4)
        figure = dress(rig, name.title(), coat, facings, legwear, cockade)
        bpy.context.scene.frame_set(0)
        export(name)
        animation.action = idle
        animation.action_slot = idle.slots[0]
        bpy.context.scene.frame_set(8)
        baked = bpy.data.meshes.new_from_object(figure.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        poses.append(bpy.data.objects.new(name, baked))
        animation.action = None
        bpy.data.objects.remove(figure, do_unlink=True)
    bpy.data.objects.remove(rig, do_unlink=True)
    for pose in poses:
        bpy.context.collection.objects.link(pose)
    export("infantry_poses")


def export(name):
    bpy.ops.export_scene.gltf(
        filepath=str(MODELS / f"{name}.glb"), export_format="GLB",
        export_animation_mode="NLA_TRACKS", export_vertex_color="ACTIVE",
    )
    triangles = 0
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            triangles += len(obj.data.loop_triangles)
    print(f"{name}: {triangles} triangles")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rig", type=Path, required=True, help="Quaternius Godot Standard GLB")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    MODELS.mkdir(exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_wall()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_bastion()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_gun()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    soldiers(args.rig.resolve())
