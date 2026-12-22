"""Build the four P49 game characters on Platform's Quaternius rig.

blender -b --factory-startup --python-exit-code 1 --python art/source/build_ww2_enemies.py
    -- art/models/knight.glb out/p49-enemies/models
"""
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_knight import lowest_vertex, skin_probes
from export_knight_high import bevel, subdivide
from export_soldier import (
    FORWARD, NEAR, UP, aim_frame, build_head, dress, fittings, hand_frame, material,
    plant_hand, point_bone, strap,
)


HEIGHT_SCALE = {"rifleman": 0.365, "grenadier": 0.365, "shield_soldier": 0.384, "mg_gunner": 0.376}
FRONT = Vector((0, -1, 0))
ACROSS = Vector((1, 0, 0))
GUN_AXIS = Vector((0, -1, 0))
HAND_TO_GUN = hand_frame(Matrix.Identity(4), (0, 0.18, -0.22)).inverted()


def mesh_from_parts(name, parts, rounded=False, edge=0.0):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parts.rig
    obj.modifiers.new("Shared soldier rig", "ARMATURE").object = parts.rig
    parts.attach(obj)
    if rounded:
        subdivide(obj, lambda side: 0.8 if side.calc_face_angle(0.0) > 0.68 else 0.0)
    if edge > 0:
        bevel(obj, edge)
    obj.data.validate()
    return obj


def uniform(rig, body, kind):
    skin = dress(rig, body)
    body.name = "Field-grey tunic and wool trousers"
    palette = {
        "M1943 olive drab": (0.157, 0.177, 0.154),
        "Wool trousers": (0.138, 0.154, 0.132),
        "Khaki webbing": (0.184, 0.164, 0.117),
        "Boot leather": (0.077, 0.061, 0.047),
    }
    for surface in body.data.materials:
        if surface.name in palette:
            color = (*palette[surface.name], 1)
            surface.diffuse_color = color
            surface.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = color

    cloth = material("Field-grey wool", (0.153, 0.168, 0.145))
    canvas = material("Brown bread-bag canvas", (0.235, 0.187, 0.119))
    strap_leather = material("Dark leather Y-straps", (0.079, 0.063, 0.047))
    paint = material("Field-grey enamel", (0.118, 0.132, 0.108), 0.53, 0.25)
    trim = material("Dull iron fittings", (0.174, 0.169, 0.126), 0.60, 0.22)
    parts = fittings(rig, [cloth, canvas, strap_leather, paint, trim])
    strap(parts, [Vector(v) for v in ((0, 0.61, 2.86), (0, 0.72, 3.48), (0, 0.75, 3.75))],
          0.16, 0.038, "Torso", 2)
    for sign in (-1, 1):
        strap(parts, [Vector((sign * x, y, z)) for x, y, z in
                      ((0, 0.75, 3.68), (0.31, 0.63, 3.88), (0.50, 0.08, 4.18),
                       (0.50, -0.49, 3.75), (0.33, -0.50, 2.88))],
              0.13, 0.038, "Torso", 2)
    parts.profile(Vector((0.55, 0.39, 2.60)), -FRONT, ACROSS,
                  [(0, 0.26, 0.29), (0.13, 0.29, 0.30), (0.28, 0.235, 0.245)],
                  "Abdomen", 1, corner=0.32)
    for sign in (-1, 1):
        parts.profile(Vector((sign * 0.34, -0.48, 3.45)), FRONT, ACROSS,
                      [(0, 0.20, 0.25), (0.07, 0.19, 0.23)], "Torso", 0, corner=0.24)
        parts.profile(Vector((sign * 0.34, -0.55, 3.59)), FRONT, ACROSS,
                      [(0, 0.19, 0.055), (0.031, 0.18, 0.048)], "Torso", 0, corner=0.26)
    if kind == "rifleman":
        parts.profile(Vector((-0.63, 0.38, 2.72)), (UP + FRONT * 0.35).normalized(), ACROSS,
                      [(-0.49, 0.15, 0.15), (-0.43, 0.2, 0.2), (0.35, 0.2, 0.2),
                       (0.43, 0.21, 0.21), (0.47, 0.18, 0.18)], "Abdomen", 3)
    elif kind == "shield_soldier":
        parts.profile(Vector((-0.62, 0.38, 2.36)), UP, ACROSS,
                      [(-0.36, 0.11, 0.06), (-0.25, 0.23, 0.067), (0.03, 0.23, 0.08),
                       (0.09, 0.086, 0.08)], "Abdomen", 3, corner=0.28)
        parts.profile(Vector((-0.62, 0.38, 2.66)), UP, ACROSS,
                      [(-0.24, 0.08, 0.08), (0.38, 0.08, 0.08)], "Abdomen", 2, sides=8)
    elif kind == "mg_gunner":
        # A broad shoulder yoke and split coat skirts survive a running stride.
        parts.profile(Vector((0, 0.06, 3.54)), UP, ACROSS,
                      [(-0.53, 0.66, 0.47), (-0.22, 0.77, 0.55), (0.26, 0.90, 0.56),
                       (0.46, 0.84, 0.50), (0.58, 0.53, 0.38)], "Torso", 0, sides=14)
        for side, sign in (("L", 1), ("R", -1)):
            parts.profile(Vector((sign * 0.42, 0.11, 2.16)), UP, ACROSS,
                          [(-0.93, 0.34, 0.43), (-0.73, 0.39, 0.45), (-0.15, 0.43, 0.48),
                           (0.42, 0.44, 0.465)], f"UpperLeg.{side}", 0, sides=12)
        parts.profile(Vector((0.72, 0.45, 3.36)), (UP + ACROSS * 0.24).normalized(), FRONT,
                      [(-0.93, 0.13, 0.13), (-0.86, 0.15, 0.15), (0.90, 0.15, 0.15),
                       (0.95, 0.13, 0.13)], "Torso", 3, sides=10)
        for index in range(12):
            curve = index / 11
            point = Vector((-0.44 + curve * 0.91, -0.56, 4.08 - curve * 1.20))
            parts.profile(point, (UP + ACROSS * 0.7).normalized(), FRONT,
                          [(-0.115, 0.037, 0.035), (0.10, 0.037, 0.035),
                           (0.143, 0.020, 0.020)], "Torso", 4, sides=6)
    elif kind == "grenadier":
        for x, bone, z in ((-0.64, "Abdomen", 2.68), (-0.69, "LowerLeg.R", 0.64)):
            grenade_shape(parts, Vector((x, -0.26, z)), UP, bone, (2, 3), scale=0.70)
    parts.attach(body)
    return build_head(rig, skin)


def helmet(rig):
    steel = material("Flared steel helmet", (0.090, 0.110, 0.100), 0.60, 0.24)
    lining = material("Helmet lining", (0.079, 0.070, 0.052))
    parts = fittings(rig, [steel, lining])
    head = rig.data.bones["Head"].head_local.copy()
    layers = [(0.235, 0.36, 0.44), (0.248, 0.449, 0.510), (0.285, 0.436, 0.492),
              (0.48, 0.366, 0.411), (0.66, 0.270, 0.318),
              (0.742, 0.120, 0.146)]
    rings = []
    for layer, (height, half_width, half_depth) in enumerate(layers):
        ring = []
        for side in range(16):
            angle = math.tau * side / 16
            back = math.sin(angle)
            drop = 0.17 * max(back, 0) + 0.058 * abs(math.cos(angle))
            ring.append(head + Vector((half_width * math.cos(angle), half_depth * back,
                                       height - drop * max(0, (3 - layer) / 3))))
        rings.append(ring)
    parts.part(rings, 16, "Head", 0)
    strap(parts, [head + Vector(co) for co in ((-0.32, 0.15, 0.23), (-0.28, -0.13, -0.11),
                                              (0, -0.24, -0.21), (0.28, -0.13, -0.11),
                                              (0.32, 0.15, 0.23))],
          0.045, 0.018, "Head", 1)
    return mesh_from_parts("Flared helmet", parts, rounded=True)


def grenade_shape(parts, origin, axis, bone, surfaces, scale=1.0):
    wood, steel = surfaces
    radius = [(at * scale, r * scale, r * scale) for at, r in
              ((-0.22, 0.06), (-0.17, 0.065), (0.27, 0.065), (0.32, 0.055))]
    parts.profile(origin, axis, ACROSS, radius, bone, wood, sides=8)
    cap = [(at * scale, r * scale, r * scale) for at, r in
           ((0.29, 0.102), (0.33, 0.13), (0.55, 0.13), (0.60, 0.113))]
    parts.profile(origin, axis, ACROSS, cap, bone, steel, sides=8)


def gun_mesh(rig, kind):
    wood = material("Dark oiled stock", (0.162, 0.073, 0.035), 0.67)
    steel = material("Blued steel", (0.106, 0.113, 0.113), 0.49, 0.38)
    web = material("Weapon sling", (0.19, 0.147, 0.089))
    edge = material("Bayonet edge", (0.225, 0.234, 0.231), 0.41, 0.48)
    parts = fittings(rig, [wood, steel, web, edge])
    heavy = kind == "mg_gunner"
    slung = kind == "grenadier"
    bone = "Torso" if slung else "Palm.R"
    def profile(center, axis, sections, surface, sides=10, corner=0.0):
        parts.profile(Vector(center), axis, ACROSS, sections, bone, surface, sides=sides, corner=corner)
    profile((0, 0, -0.16), GUN_AXIS,
            [(-1.04, 0.12, 0.22), (-0.93, 0.155, 0.28), (-0.36, 0.11, 0.19),
             (-0.02, 0.093, 0.097), (0.39, 0.135, 0.13)], 0, corner=0.25)
    if heavy:
        profile((0, 0, 0), GUN_AXIS,
                [(-0.16, 0.15, 0.14), (-0.04, 0.23, 0.20), (0.84, 0.23, 0.19),
                 (1.01, 0.18, 0.15), (2.27, 0.145, 0.14), (2.45, 0.10, 0.09)],
                1, corner=0.25)
        for side in (-1, 1):
            foot = Vector((side * 0.33, -2.04, -0.99))
            start = Vector((side * 0.098, -1.92, -0.09))
            along = foot - start
            profile(start, along.normalized(), [(0, 0.055, 0.053), (along.length, 0.043, 0.046)], 1, sides=6)
            profile(foot, UP, [(-0.035, 0.09, 0.115), (0.04, 0.071, 0.097)], 1, corner=0.26)
        profile((0, 0, 0), GUN_AXIS, [(2.37, 0.091, 0.091), (2.73, 0.087, 0.087),
                                      (2.82, 0.112, 0.11)], 1)
        for y in (-1.24, -1.57, -1.90, -2.18):
            profile((0, y, 0), GUN_AXIS, [(-0.037, 0.157, 0.148), (0.043, 0.153, 0.145)], 1, sides=8)
    else:
        barrel = 2.72 if not slung else 2.23
        profile((0, 0, -0.06), GUN_AXIS,
                [(0.05, 0.14, 0.13), (0.31, 0.133, 0.128), (1.78, 0.091, 0.094),
                 (2.00 if not slung else 1.85, 0.072, 0.076)], 0, corner=0.25)
        profile((0, 0, 0), GUN_AXIS, [(0.20, 0.088, 0.089), (1.90, 0.058, 0.058),
                                      (barrel, 0.052, 0.052)], 1)
        profile((0, -0.33, 0.03), GUN_AXIS, [(-0.26, 0.13, 0.122), (0.27, 0.123, 0.110)],
                1, corner=0.24)
        profile((0.12, -0.21, 0.03), ACROSS, [(0.0, 0.047, 0.046), (0.19, 0.055, 0.054)], 1, sides=8)
        if not slung:
            profile((0, 0, -0.13), GUN_AXIS,
                    [(2.36, 0.061, 0.087), (2.68, 0.050, 0.073),
                     (3.31, 0.039, 0.058), (3.53, 0.008, 0.015)], 3, corner=0.27)
        strap(parts, [Vector((0, y, z)) for y, z in
                      ((0.71, -0.30), (0.20, -0.48), (-0.65, -0.56), (-1.30, -0.41), (-1.82, -0.12))],
              0.11, 0.026, bone, 2)
    profile((0, -2.34 if not slung else -1.95, 0.065), UP,
            [(0, 0.065, 0.063), (0.14, 0.052, 0.051)], 1, corner=0.20)
    model = mesh_from_parts({"rifleman": "Bayonet and rifle", "grenadier": "Slung carbine",
                             "mg_gunner": "Machine gun and bipod"}[kind], parts, edge=0.012)
    if slung:
        transform = Matrix.Translation(Vector((-0.32, 0.74, 3.01))) @ Matrix.Rotation(-1.21, 4, "X")
    else:
        transform = rig.data.bones[bone].matrix_local @ HAND_TO_GUN
    model.data.transform(transform)
    return model


def shield_mesh(rig, hand_to_shield):
    plate = material("Dark trench shield steel", (0.165, 0.177, 0.165), 0.59, 0.30)
    border = material("Worn shield rim", (0.225, 0.224, 0.181), 0.52, 0.35)
    parts = fittings(rig, [plate, border])
    half_width = 0.43 / rig.scale.x
    half_height = 1.055 / rig.scale.x
    # Four panels surround the actual open vision slot.
    for center, width, height in (
        ((0, 0, (-half_height + 1.20) / 2), half_width, (half_height + 1.20) / 2),
        ((0, 0, (half_height + 1.55) / 2), half_width, (half_height - 1.55) / 2),
        ((-(half_width + 0.42) / 2, 0, 1.375), (half_width - 0.42) / 2, 0.175),
        (((half_width + 0.42) / 2, 0, 1.375), (half_width - 0.42) / 2, 0.175),
    ):
        parts.profile(Vector(center), FRONT, ACROSS,
                      [(-0.045, width, height), (0.105, width, height)], "Palm.L", 0, corner=0.09)
    for sign in (-1, 1):
        for z in (-half_height + 0.2, -0.7, 0.56, 2.22, half_height - 0.2):
            parts.profile(Vector((sign * (half_width - 0.10), -0.115, z)), FRONT, ACROSS,
                          [(0, 0.061, 0.061), (0.031, 0.05, 0.05)], "Palm.L", 1, sides=8)
    shield = mesh_from_parts("Full-height trench shield", parts, edge=0.018)
    shield.data.transform(rig.data.bones["Palm.L"].matrix_local @ hand_to_shield)
    return shield


def ready_grenade(rig, bundled):
    parts = fittings(rig, [material("Grenade wood", (0.23, 0.136, 0.069)),
                           material("Grenade cap", (0.11, 0.135, 0.100))])
    offsets = [(0, 0, 0)] if not bundled else [(-0.14, 0, 0), (0.13, 0, 0), (0, 0.16, 0)]
    for offset in offsets:
        grenade_shape(parts, Vector(offset), Vector((0, 1, 0)), "Palm.R", (0, 1))
    obj = mesh_from_parts("ReadyGrenade", parts)
    obj.data.transform(rig.data.bones["Palm.R"].matrix_local @ Matrix.Translation((0, 0.23, 0)))
    return obj


def mark(rig, name, bone, offset):
    joint = rig.pose.bones[bone]
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = rig
    obj.parent_type = "BONE"
    obj.parent_bone = bone
    obj.matrix_world = Matrix.Translation(rig.matrix_world @ joint.matrix @ offset)


def clamp_wrist(rig, side, target, bend):
    """Keep authored gestures within the arm's reach even on the running source."""
    shoulder = rig.pose.bones[f"UpperArm.{side}"]
    elbow = rig.data.bones[f"LowerArm.{side}"].head_local
    hand = rig.data.bones[f"Palm.{side}"].head_local
    reach = (elbow - shoulder.bone.head_local).length + (hand - elbow).length - 0.025
    delta = target.translation - shoulder.head
    if delta.length > reach:
        target.translation = shoulder.head + delta.normalized() * reach
    plant_hand(rig, side, target, bend)


def hold_rifle(rig, shape, grip=(-0.025, -1.12, -0.17)):
    clamp_wrist(rig, "R", shape @ HAND_TO_GUN.inverted(), NEAR - UP)
    clamp_wrist(rig, "L", hand_frame(shape, grip), -NEAR - UP)


def grenade_hand(rig, travel, height, depth, angle):
    hand = hand_frame(aim_frame(math.radians(angle), travel, height, depth), (0, 0, 0))
    clamp_wrist(rig, "R", hand, NEAR - UP)


def lean(rig, height, angle, reach=0.0):
    body = rig.pose.bones["Body"]
    matrix = Matrix.Rotation(math.radians(angle), 4, NEAR) @ body.matrix
    matrix.translation = body.head + UP * height + FORWARD * reach
    body.matrix = matrix
    bpy.context.view_layer.update()


def crouch(rig, amount):
    if amount <= 0.0:
        return
    lean(rig, -1.52 * amount, -19 * amount, 0.18 * amount)
    for side, step in (("L", -0.42), ("R", 0.55)):
        upper = rig.pose.bones[f"UpperLeg.{side}"]
        lower = rig.pose.bones[f"LowerLeg.{side}"]
        foot = rig.pose.bones[f"Foot.{side}"]
        ankle = foot.head + FORWARD * step * amount
        start = upper.head.copy()
        first = (lower.bone.head_local - upper.bone.head_local).length
        second = (foot.bone.head_local - lower.bone.head_local).length
        direction = (ankle - start).normalized()
        reach = min((ankle - start).length, first + second - 0.02)
        bend = (FORWARD - direction * direction.dot(FORWARD)).normalized()
        x = (first * first - second * second + reach * reach) / (2 * reach)
        knee = start + direction * x + bend * math.sqrt(max(0, first * first - x * x))
        point_bone(upper, lower.bone.head_local, knee)
        point_bone(lower, foot.bone.head_local, ankle)
        matrix = foot.matrix.copy()
        matrix.translation = ankle
        foot.matrix = matrix
        bpy.context.view_layer.update()


def bake(rig, bases, name, frames, pose, source="idle"):
    animated = rig.animation_data
    action = bpy.data.actions.new(name)
    rotations = {}
    for frame, rest_frame, value in frames:
        animated.action = bases[source]
        bpy.context.scene.frame_set(rest_frame)
        try:
            pose(value)
        except ValueError as error:
            raise ValueError(f"{name}, frame {frame}: {error}") from error
        matrices = [bone.matrix_basis.copy() for bone in rig.pose.bones]
        animated.action = action
        for bone, state in zip(rig.pose.bones, matrices):
            position, rotation, scale = state.decompose()
            if bone.name in rotations:
                rotation.make_compatible(rotations[bone.name])
            rotations[bone.name] = rotation.copy()
            bone.location = position
            bone.rotation_quaternion = rotation
            bone.scale = scale
            for property_name in ("location", "rotation_quaternion", "scale"):
                bone.keyframe_insert(property_name, frame=frame, group=bone.name)
    animated.action = None
    track = animated.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    track.mute = True


def motion(rig, bases, name, points, pose):
    bake(rig, bases, name, [(frame, 4, value) for frame, value in points], pose)


def basic_clips(rig, bases, ready, body, hurt=True):
    bake(rig, bases, "idle", [(f, f, None) for f in (0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80)], ready)
    bake(rig, bases, "move", [(f, f, None) for f in range(21)], ready, "run")
    if hurt:
        bake(rig, bases, "hurt", [(f, f, None) for f in range(0, 13, 2)], ready, "hurt")
    probes = skin_probes(body, rig.data.bones)

    def fall(angle):
        ready(None)
        bone = rig.pose.bones["Bone"]
        bone.matrix = Matrix.Rotation(math.radians(angle), 4, NEAR) @ bone.matrix
        bpy.context.view_layer.update()
        floor = lowest_vertex(probes, {bone.name: bone.matrix for bone in rig.pose.bones})
        lowered = bone.matrix.copy()
        lowered.translation.z -= floor
        bone.matrix = lowered
        bpy.context.view_layer.update()

    motion(rig, bases, "death", [(0, 0), (4, 17), (13, 67), (21, 88), (24, 85), (28, 89)], fall)


def rifle_clips(rig, bases, body):
    height = 1.25 / rig.scale.z

    def armed(values):
        pitch, travel, lift, grip = values
        along = FORWARD * math.cos(math.radians(pitch)) + UP * math.sin(math.radians(pitch))
        weapon = aim_frame(math.radians(pitch), 0.0, height, 0.67)
        weapon.translation += along * (0.56 + travel) + UP * lift
        hold_rifle(rig, weapon, grip)

    grip = (-0.025, -1.12, -0.17)
    ready = lambda _: armed((-16, -0.07, -0.16, grip))
    basic_clips(rig, bases, ready, body)
    for name, angle in (("aim", 0), ("aim_up", 30), ("aim_down", -30)):
        motion(rig, bases, name, [(0, (0, 0, 0, grip)), (8, (angle, 0, 0, grip))], armed)
    for name, angle in (("fire", 0), ("fire_up", 30), ("fire_down", -30)):
        motion(rig, bases, name, [(0, (angle, -0.28, 0, grip)), (3, (angle, 0, 0, grip))], armed)
    motion(rig, bases, "bolt", [(0, (0, 0, 0, grip)), (5, (27, -0.10, -0.12, grip)),
                               (12, (29, -0.15, -0.12, (-0.12, -0.29, 0.22))),
                               (18, (28, -0.10, -0.12, (-0.10, -0.08, 0.31))),
                               (25, (17, -0.14, -0.10, grip)), (29, (-16, -0.07, -0.16, grip))], armed)
    motion(rig, bases, "telegraph", [(0, (-16, -0.07, -0.16, grip)), (4, (17, -0.39, -0.13, grip)),
                                    (12, (5, -0.62, -0.18, grip))], armed)
    motion(rig, bases, "attack", [(0, (5, -0.62, -0.18, grip)), (5, (0, 0.62, -0.12, grip)),
                                 (10, (0, 0.50, -0.12, grip)), (20, (-16, -0.07, -0.16, grip))], armed)
    return [gun_mesh(rig, "rifleman")]


def grenadier_clips(rig, bases, body):
    ready_values = (0.24, 2.69, 0.84, -24)
    release = (0.5 / rig.scale.x, 1.6 / rig.scale.z, 0.59, -8)

    def gesture(values):
        grenade_hand(rig, *values)
        support = hand_frame(aim_frame(math.radians(-26), 0.38, 3.02, -0.57), (0, 0, 0))
        clamp_wrist(rig, "L", support, -NEAR - UP)

    basic_clips(rig, bases, lambda _: gesture(ready_values), body)
    motion(rig, bases, "telegraph", [(0, ready_values), (7, (-0.57, 4.68, 0.91, 112)),
                                    (19, (-0.87, 5.02, 0.58, 118)), (24, release)], gesture)
    motion(rig, bases, "attack", [(0, release), (5, (1.64, 3.79, 0.66, -41)),
                                 (11, (0.80, 2.95, 0.81, -35)), (24, ready_values)], gesture)
    return [gun_mesh(rig, "grenadier"), ready_grenade(rig, False)]


def shield_clips(rig, bases, body):
    normal = (FORWARD * 0.52 + NEAR * 0.85).normalized()
    across = UP.cross(normal)
    front = Matrix((across, -normal, UP)).transposed().to_4x4()
    grip = Matrix.Translation((0.05, 0.47, 0.04)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")
    brace = Matrix.Translation((-0.41, 0.53, -0.19)) @ Matrix.Rotation(math.pi / 2, 4, "Z")

    def guard(values):
        travel, pitch = values
        prop = Matrix.Rotation(math.radians(pitch), 4, NEAR) @ front
        prop.translation = FORWARD * travel + UP * (1.055 / rig.scale.z) - NEAR * 0.10
        clamp_wrist(rig, "L", prop @ grip, -NEAR - UP)
        clamp_wrist(rig, "R", prop @ brace, NEAR - UP)

    basic_clips(rig, bases, lambda _: guard((1.04, 0)), body)
    motion(rig, bases, "telegraph", [(0, (1.04, 0)), (8, (0.81, -5)),
                                    (18, (0.56, -9))], guard)
    motion(rig, bases, "attack", [(0, (0.56, -9)), (5, (1.67, 0)), (13, (1.51, 0)),
                                 (24, (1.04, 0))], guard)
    return [shield_mesh(rig, grip.inverted())]


def gunner_clips(rig, bases, body):
    low = 0.45 / rig.scale.z

    def wield(values):
        pitch, travel, height, brace, throwing = values
        crouch(rig, brace)
        prop = aim_frame(math.radians(pitch), travel, height, 0.62)
        if throwing is None:
            hold_rifle(rig, prop, (-0.025, -1.02, -0.18))
        else:
            # He carries the gun in his right hand and throws with the left.
            clamp_wrist(rig, "R", prop @ HAND_TO_GUN.inverted(), NEAR - UP)
            x, z, depth, tilt = throwing
            target = hand_frame(aim_frame(math.radians(tilt), x, z, depth), (0, 0, 0))
            clamp_wrist(rig, "L", target, -NEAR - UP)

    ready = (-20, 0.65, 3.17, 0, None)
    brace = (0, 0.73, low, 1, None)
    charge = (4, 1.03, 3.34, 0.24, None)
    basic_clips(rig, bases, lambda _: wield(ready), body, hurt=False)
    motion(rig, bases, "telegraph_burst", [(0, ready), (8, (-13, 0.49, 2.52, 0.47, None)),
                                          (19, brace)], wield)
    motion(rig, bases, "burst", [(0, (0, 0.44, low, 1, None)), (2, brace)], wield)
    motion(rig, bases, "telegraph_charge", [(0, ready), (8, (24, 0.18, 2.90, 0.33, None)),
                                           (19, (12, 0.18, 3.24, 0.32, None))], wield)
    bake(rig, bases, "charge", [(f, f, charge) for f in range(21)], wield, "run")
    drawn = (-62, 0.15, 3.13, 0, (-0.71, 4.99, -0.48, 112))
    release = (-61, 0.20, 3.09, 0, (0.5 / rig.scale.x, 1.6 / rig.scale.z, -0.38, -7))
    motion(rig, bases, "telegraph_bundle", [(0, ready), (7, drawn), (17, drawn), (19, release)], wield)
    motion(rig, bases, "throw", [(0, release), (5, (-62, 0.19, 3.13, 0, (1.47, 3.6, -0.36, -52))),
                                (12, (-44, 0.50, 3.13, 0, (0.73, 2.83, -0.45, -35))),
                                (24, ready)], wield)
    bundle = ready_grenade(rig, True)
    # Rebind the visual bundle to the left palm.
    right = rig.data.bones["Palm.R"].matrix_local
    left = rig.data.bones["Palm.L"].matrix_local
    bundle.data.transform(left @ right.inverted())
    bundle.vertex_groups["Palm.R"].name = "Palm.L"
    return [gun_mesh(rig, "mg_gunner"), bundle]


def build(source, destination, kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    rig = bpy.data.objects["HumanArmature"]
    body = bpy.data.objects["Knight"]
    for obj in tuple(bpy.context.scene.objects):
        if obj not in (rig, body):
            bpy.data.objects.remove(obj, do_unlink=True)
    rig.scale = (HEIGHT_SCALE[kind],) * 3
    animated = rig.animation_data
    bases = {track.name: track.strips[0].action for track in animated.nla_tracks}
    for track in tuple(animated.nla_tracks):
        if track.name in ("idle", "run", "hurt"):
            track.strips[0].action.use_fake_user = True
        animated.nla_tracks.remove(track)
    head = uniform(rig, body, kind)
    lid = helmet(rig)
    author = {"rifleman": rifle_clips, "grenadier": grenadier_clips,
              "shield_soldier": shield_clips, "mg_gunner": gunner_clips}[kind]
    props = author(rig, bases, body)
    bpy.context.view_layer.update()
    if kind in ("rifleman", "mg_gunner"):
        end = 2.72 if kind == "rifleman" else 2.82
        mark(rig, "Muzzle", "Palm.R", HAND_TO_GUN @ Vector((0, -end, 0)))
        mark(rig, "BarrelBase", "Palm.R", HAND_TO_GUN @ Vector((0, -0.38, 0)))
    if kind in ("grenadier", "mg_gunner"):
        mark(rig, "ThrowHand", "Palm.L" if kind == "mg_gunner" else "Palm.R", Vector((0, 0, 0)))
    for track in animated.nla_tracks:
        track.mute = False
    destination.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(destination / (kind + ".glb")), export_format="GLB",
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True)
    meshes = [body, head, lid, *props]
    for obj in meshes:
        obj.data.calc_loop_triangles()
    print(f"{kind}: {sum(len(obj.data.loop_triangles) for obj in meshes)} triangles", flush=True)


if __name__ == "__main__":
    source_arg, destination_arg, *requested = sys.argv[sys.argv.index("--") + 1:]
    source, destination = (Path(arg).resolve() for arg in (source_arg, destination_arg))
    for kind in requested or HEIGHT_SCALE:
        build(source, destination, kind)
