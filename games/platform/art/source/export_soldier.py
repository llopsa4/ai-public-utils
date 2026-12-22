"""Build the Platform rifleman from the shipped Quaternius rig with Blender.

blender -b --factory-startup --python-exit-code 1 --python art/source/export_soldier.py
    -- art/models/knight.glb out/p48-rifleman/soldier.glb

The extracted Quaternius Blends folder can be passed in place of knight.glb.
"""
import math
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import export_knight
from export_knight_high import ArmorDetails, bevel, subdivide

TURN = math.radians(67)
FORWARD = Vector((math.cos(TURN), -math.sin(TURN), 0))
NEAR = Vector((-math.sin(TURN), -math.cos(TURN), 0))
UP = Vector((0, 0, 1))


def material(name, color, roughness=0.82, metallic=0.0):
    surface = bpy.data.materials.new(name)
    surface.diffuse_color = (*color, 1)
    shader = surface.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return surface


def attach_mesh(obj, rig, bone_name):
    obj.parent = rig
    group = obj.vertex_groups.new(name=bone_name)
    group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    obj.modifiers.new("Rig attachment", "ARMATURE").object = rig


def build_head(rig, surface):
    origin = rig.data.bones["Head"].head_local + Vector((0, -0.08, 0.19))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8)
    obj = bpy.context.object
    obj.name = "Face"
    obj.data.transform(Matrix.Translation(origin) @ Matrix.Diagonal((0.30, 0.36, 0.41, 1)))
    obj.data.materials.append(surface)
    for face in obj.data.polygons:
        face.use_smooth = True
    attach_mesh(obj, rig, "Head")
    return obj


def fittings(rig, surfaces):
    parts = ArmorDetails(rig)
    parts.materials = surfaces
    return parts


def build_helmet(rig):
    helmet = fittings(rig, [
        material("Olive helmet shell", (0.137, 0.151, 0.086), 0.73, 0.17),
        material("Helmet webbing", (0.195, 0.155, 0.087)),
    ])
    origin = rig.data.bones["Head"].head_local
    front, across = Vector((0, -1, 0)), Vector((1, 0, 0))
    helmet.profile(origin + front * 0.025, UP, across,
                   [(0.235, 0.335, 0.392), (0.251, 0.401, 0.454),
                    (0.29, 0.413, 0.466), (0.38, 0.406, 0.448),
                    (0.57, 0.351, 0.389), (0.71, 0.244, 0.279),
                    (0.752, 0.11, 0.14)], "Head", 0, sides=18)
    for sign, length in ((-1, 0.46), (1, 0.30)):
        start = origin + Vector((sign * 0.357, 0.125, 0.29))
        end = start + Vector((-sign * 0.11, -0.14, -length))
        strap(helmet, [start, start.lerp(end, 0.53) + front * 0.06, end], 0.042, 0.014,
              "Head", 1)
    mesh = bpy.data.meshes.new("M1 helmet")
    obj = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = rig
    obj.modifiers.new("Helmet skin", "ARMATURE").object = rig
    helmet.attach(obj)
    subdivide(obj, lambda edge: 0.85 if edge.calc_face_angle(0.0) > 0.68 else 0.0)
    obj.data.validate()
    return obj


def strap(parts, centers, width, thickness, bone, surface):
    rings = []
    for index, center in enumerate(centers):
        tangent = centers[min(index + 1, len(centers) - 1)] - centers[max(0, index - 1)]
        across = tangent.cross(Vector((0, 1, 0))).normalized() * (width * 0.5)
        depth = tangent.cross(across).normalized() * (thickness * 0.5)
        rings.append([center + a * across + b * depth for a, b in
                      ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    parts.part(rings, 4, bone, surface)


def sleeve_folds(body, rig):
    """Shape compressed cloth at the elbows and cuffs in the bind pose."""
    for side in ("L", "R"):
        upper = rig.data.bones["UpperArm." + side].head_local
        elbow = rig.data.bones["LowerArm." + side].head_local
        wrist = rig.data.bones["Palm." + side].head_local
        for segment, start, end, folds in (
            ("UpperArm", upper, elbow, (0.65, 0.83)),
            ("LowerArm", elbow, wrist, (0.14, 0.35, 0.76)),
        ):
            group = body.vertex_groups[segment + "." + side].index
            axis = end - start
            for vertex in body.data.vertices:
                weights = [g.weight for g in vertex.groups if g.group == group]
                if not weights:
                    continue
                offset = vertex.co - start
                at = offset.dot(axis) / axis.length_squared
                radial = (offset - axis * at).normalized()
                ridges = sum(math.exp(-((at + 0.055 * radial.z - fold) / 0.065) ** 2)
                             for fold in folds)
                vertex.co += radial * (0.035 * ridges * weights[0])


def dress(rig, body):
    olive = material("M1943 olive drab", (0.238, 0.242, 0.126))
    trousers = material("Wool trousers", (0.185, 0.175, 0.102))
    web = material("Khaki webbing", (0.32, 0.273, 0.147))
    leather = material("Boot leather", (0.104, 0.069, 0.041))
    hardware = material("Dulled buckles", (0.22, 0.203, 0.136), 0.62, 0.3)
    skin = material("Face and hands", (0.46, 0.30, 0.19))
    body.name = "Field jacket and trousers"
    body.data.materials[0] = olive
    body.data.materials[1] = skin
    body.data.materials[2] = leather
    body.data.materials.append(trousers)
    for face in body.data.polygons:
        if face.material_index == 0 and face.center.z < 2.45:
            face.material_index = 3
    # glTF splits vertices at normal and material seams. Join the shell again
    # so subdivision rounds across the cloth folds without opening cracks.
    mesh = bmesh.new()
    mesh.from_mesh(body.data)
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=0.0001)
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    mesh.to_mesh(body.data)
    mesh.free()
    subdivide(body, lambda edge: 0.42 if len({f.material_index for f in edge.link_faces}) > 1 else 0.0)
    sleeve_folds(body, rig)

    details = fittings(rig, [olive, web, leather, hardware, trousers])
    across, front = Vector((1, 0, 0)), Vector((0, -1, 0))
    details.profile(Vector((0, 0.06, 2.72)), UP, across,
                    [(-0.15, 0.65, 0.43), (-0.12, 0.70, 0.46),
                     (0.10, 0.70, 0.46), (0.13, 0.65, 0.43)], "Abdomen", 1, sides=16)
    details.profile(Vector((0, -0.436, 2.72)), front, across,
                    [(0.0, 0.17, 0.11), (0.055, 0.15, 0.095)], "Abdomen", 3, corner=0.22)
    for sign in (-1, 1):
        for offset in (0.19, 0.39, 0.57):
            x = sign * offset
            center = Vector((x, -0.44 + 0.28 * x * x, 2.68))
            details.profile(center, front, across, [(0, 0.094, 0.17), (0.12, 0.083, 0.15)],
                            "Abdomen", 1, corner=0.25)
            details.profile(center + UP * 0.09, front, across,
                            [(0.09, 0.09, 0.063), (0.146, 0.071, 0.056)],
                            "Abdomen", 3, corner=0.30)
        strap(details, [Vector((sign * x, y, z)) for x, y, z in
                        ((0.37, -0.44, 2.90), (0.45, -0.53, 3.34),
                         (0.48, -0.46, 3.83), (0.48, 0, 4.12), (0.45, 0.45, 3.84),
                         (0.36, 0.52, 3.23))], 0.13, 0.044, "Torso", 1)
        strap(details, [Vector((sign * x, y, z)) for x, y, z in
                        ((0.16, -0.29, 4.32), (0.23, -0.33, 4.16),
                         (0.34, -0.32, 4.25), (0.32, -0.10, 4.42))],
              0.17, 0.05, "Torso", 0)
        side = "R" if sign < 0 else "L"
        shin = rig.data.bones["LowerLeg." + side].head_local
        ankle = rig.data.bones["Foot." + side].head_local
        axis = (shin - ankle).normalized()
        details.profile(ankle, axis, across,
                        [(0.09, 0.17, 0.19), (0.33, 0.21, 0.205),
                         (0.66, 0.22, 0.22), (0.73, 0.207, 0.20)], "LowerLeg." + side,
                        2, sides=10)
        for level in (0.46, 0.61):
            center = ankle + axis * level
            details.profile(center, axis, across, [(-0.048, 0.225, 0.22), (0.045, 0.225, 0.22)],
                            "LowerLeg." + side, 1, sides=10)
            details.profile(center + front * 0.214, front, across,
                            [(0, 0.08, 0.045), (0.038, 0.08, 0.045)],
                            "LowerLeg." + side, 3, corner=0.20)
    details.profile(Vector((0.0, 0.50, 3.53)), -front, across,
                    [(0, 0.45, 0.49), (0.17, 0.51, 0.55), (0.47, 0.48, 0.49),
                     (0.57, 0.38, 0.42)], "Torso", 1, corner=0.27)
    details.profile(Vector((-0.57, 0.35, 2.70)), -front, across,
                    [(-0.09, 0.10, 0.18), (0.0, 0.20, 0.27), (0.17, 0.19, 0.24),
                     (0.25, 0.08, 0.15)], "Abdomen", 1, sides=12)
    details.attach(body)
    for vertex in body.data.vertices:
        weights = sorted(((g.weight, g.group) for g in vertex.groups), reverse=True)
        if len(weights) > 4:
            total = sum(weight for weight, _ in weights[:4])
            for weight, group in weights[:4]:
                body.vertex_groups[group].add([vertex.index], weight / total, "REPLACE")
            for _, group in weights[4:]:
                body.vertex_groups[group].remove([vertex.index])
    return skin


def build_prop(rig, hand_to_prop):
    """Model the rifle's visible silhouette and details for the game camera."""
    wood = material("Walnut stock", (0.244, 0.101, 0.037), 0.68)
    metal = material("Parkerized steel", (0.098, 0.104, 0.102), 0.50, 0.43)
    canvas = material("Rifle sling", (0.245, 0.191, 0.104))
    stock = [
        (-0.91, -0.51, 0.04, 0.14), (-0.79, -0.47, 0.09, 0.17),
        (-0.25, -0.31, 0.01, 0.12), (0.0, -0.24, 0.01, 0.11),
        (0.32, -0.15, 0.055, 0.14), (1.66, -0.125, 0.06, 0.105),
        (2.12, -0.10, 0.053, 0.083),
    ]
    vertices = [(x, -along, z) for along, bottom, top, half_width in stock
                for x, z in ((-half_width, bottom), (half_width, bottom),
                             (half_width, top), (-half_width, top))]
    faces = [(3, 2, 1, 0)]
    for row in range(len(stock) - 1):
        i = row * 4
        faces.extend((i + a, i + b, i + b + 4, i + a + 4)
                     for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)))
    faces.append(tuple(range(len(vertices) - 4, len(vertices))))
    mesh = bpy.data.meshes.new("Stock silhouette")
    mesh.from_pydata(vertices, [], faces)
    stock_obj = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(stock_obj)
    mesh.materials.append(wood)
    pieces = [stock_obj]
    for name, center, size in (
        ("Receiver", (0, -0.30, 0.02), (0.26, 0.58, 0.25)),
        ("Rear sight", (0, -0.15, 0.17), (0.20, 0.16, 0.09)),
        ("Fore-end band", (0, -1.91, -0.015), (0.233, 0.13, 0.23)),
        ("Bayonet lug", (0, -2.52, -0.10), (0.105, 0.19, 0.13)),
        ("Front sight", (0, -2.63, 0.08), (0.14, 0.11, 0.15)),
        ("Butt plate", (0, 0.89, -0.235), (0.27, 0.075, 0.58)),
    ):
        bpy.ops.mesh.primitive_cube_add(size=1, location=center)
        obj = bpy.context.object
        obj.name = name
        obj.dimensions = size
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=True)
        obj.data.materials.append(metal)
        pieces.append(obj)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.062, depth=2.45,
                                       location=(0, -1.60, 0), rotation=(math.pi / 2, 0, 0))
    barrel = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    barrel.data.materials.append(metal)
    pieces.append(barrel)
    sling = fittings(rig, [canvas])
    # Give the hanging sling its own modeled edge under the stock.
    rings = []
    for y, z in ((0.64, -0.46), (0.12, -0.57), (-0.65, -0.62), (-1.35, -0.47), (-1.82, -0.16)):
        rings.append([(x, y, z + dz) for x, dz in
                      ((-0.058, -0.017), (0.058, -0.017), (0.058, 0.017), (-0.058, 0.017))])
    sling.part(rings, 4, "Palm.R", 0)
    sling_mesh = bpy.data.meshes.new("Sling")
    sling_mesh.from_pydata(sling.vertices, [], sling.faces)
    sling_mesh.materials.append(canvas)
    sling_obj = bpy.data.objects.new("Sling", sling_mesh)
    bpy.context.collection.objects.link(sling_obj)
    pieces.append(sling_obj)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in pieces:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = stock_obj
    bpy.ops.object.join()
    bevel(stock_obj, 0.016)
    stock_obj.name = "Garand"
    stock_obj.data.transform(rig.data.bones["Palm.R"].matrix_local @ hand_to_prop)
    attach_mesh(stock_obj, rig, "Palm.R")
    return stock_obj


def build_rifle_markers(rig, hand_to_prop):
    palm = rig.pose.bones["Palm.R"]
    bpy.context.view_layer.update()
    prop_to_world = rig.matrix_world @ palm.matrix @ hand_to_prop
    for name, point in (("BarrelBase", (0, -0.38, 0)), ("Muzzle", (0, -2.825, 0))):
        marker = bpy.data.objects.new(name, None)
        bpy.context.collection.objects.link(marker)
        marker.parent = rig
        marker.parent_type = "BONE"
        marker.parent_bone = palm.name
        marker.matrix_world = Matrix.Translation(prop_to_world @ Vector(point))


def build_reload_clip(rig):
    hand = rig.data.bones["Palm.L"].matrix_local
    bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    obj.name = "ReloadClip"
    obj.data.transform(hand @ Matrix.Translation((0, 0.26, 0.03))
                       @ Matrix.Diagonal((0.16, 0.24, 0.15, 1)))
    obj.data.materials.append(material("Reload clip", (0.32, 0.245, 0.12), 0.63, 0.35))
    bevel(obj, 0.012)
    attach_mesh(obj, rig, "Palm.L")
    return obj


def aim_frame(angle, travel, height, depth):
    along = FORWARD * math.cos(angle) + UP * math.sin(angle)
    normal = NEAR.cross(along).normalized()
    frame = Matrix((-NEAR, -along, normal)).transposed().to_4x4()
    frame.translation = FORWARD * travel + UP * height + NEAR * depth
    return frame


def hand_frame(prop, contact):
    matrix = prop.to_3x3() @ Matrix.Rotation(math.pi, 3, "Z")
    matrix = matrix.to_4x4()
    matrix.translation = prop @ Vector(contact)
    return matrix


def point_bone(bone, child_rest, destination):
    rest_offset = bone.bone.matrix_local.inverted() @ child_rest
    current = bone.matrix.to_3x3() @ rest_offset
    rotation = current.rotation_difference(destination - bone.head)
    matrix = rotation.to_matrix().to_4x4() @ bone.matrix
    matrix.translation = bone.head
    bone.matrix = matrix
    bpy.context.view_layer.update()


def plant_hand(rig, side, target, pole):
    """Solve the shoulder, elbow and wrist with the rig's original segment lengths."""
    upper, lower, palm = (rig.pose.bones[f"{name}.{side}"] for name in
                          ("UpperArm", "LowerArm", "Palm"))
    shoulder = upper.head.copy()
    elbow_rest = lower.bone.head_local
    wrist_rest = palm.bone.head_local
    upper_length = (elbow_rest - upper.bone.head_local).length
    lower_length = (wrist_rest - elbow_rest).length
    reach = target.translation - shoulder
    direction = reach.normalized()
    bend = (pole - direction * direction.dot(pole)).normalized()
    distance = min(reach.length, upper_length + lower_length - 0.018)
    if reach.length - distance > 0.025:
        raise ValueError(f"{side} grip {tuple(target.translation)} from {tuple(shoulder)} "
                         f"is {reach.length - distance:.3f} rig units out of reach")
    center = (upper_length ** 2 - lower_length ** 2 + distance ** 2) / (2 * distance)
    depth = math.sqrt(max(0.0, upper_length ** 2 - center ** 2))
    elbow = shoulder + center * direction + depth * bend
    point_bone(upper, elbow_rest, elbow)
    point_bone(lower, wrist_rest, shoulder + distance * direction)
    rotation_at_wrist = target.copy()
    rotation_at_wrist.translation = palm.head
    palm.matrix = rotation_at_wrist
    bpy.context.view_layer.update()


def pose(rig, prop, hand_to_prop, support, anchor, tolerance):
    poles = anchor.to_3x3()
    right = prop @ hand_to_prop.inverted()
    left = hand_frame(prop, support)
    plant_hand(rig, "R", right, poles @ (NEAR - UP))
    plant_hand(rig, "L", left, poles @ (-NEAR - UP))
    for name, curl in (("MiddleHand.L", 0.64), ("Fingers.L", 0.42)):
        finger = rig.pose.bones[name]
        finger.rotation_quaternion = finger.rotation_quaternion @ Quaternion((1, 0, 0), curl)
    actual_prop = rig.pose.bones["Palm.R"].matrix @ hand_to_prop
    drift = (actual_prop.translation - prop.translation).length
    if drift > tolerance:
        raise ValueError(f"Rifle grip drifted {drift:.3f} rig units off its target")
    if (rig.pose.bones["Palm.L"].head - left.translation).length > tolerance:
        raise ValueError("Support hand drifted off its target")


def bake_pose_clip(rig, name, base, frames, hand_to_prop, upper_only, follow_torso=False):
    animation = rig.animation_data
    action = bpy.data.actions.new(name)
    for track in animation.nla_tracks:
        track.mute = True
    spine = rig.pose.bones["Abdomen"]
    keyed_bones = [spine, *spine.children_recursive] if upper_only else list(rig.pose.bones)
    previous_rotations = {}
    for frame, base_frame, prop, support in frames:
        animation.action = base.strips[0].action
        bpy.context.scene.frame_set(base_frame)
        # Keep the source movement on the legs. Solve the arms in armature space so the
        # grip stays on the same line whether the source clip stands or falls.
        anchor = Matrix.Identity(4)
        if follow_torso:
            torso = rig.pose.bones["Torso"]
            anchor = torso.matrix @ torso.bone.matrix_local.inverted()
        try:
            # The imported full-body strike source has small scale changes
            # during the jump. Reserve the tight aim tolerance for weapon poses.
            pose(rig, anchor @ prop, hand_to_prop, support, anchor, 0.03 if upper_only else 0.10)
        except ValueError as error:
            raise ValueError(f"{name}, frame {frame}: {error}") from error
        values = {bone.name: bone.matrix_basis.copy() for bone in keyed_bones}
        if upper_only:
            # The weapon pose is anchored to the play plane. Encode the spine relative
            # to the hips in rest so the view can undo locomotion's hip tilt just here.
            parent_rest = spine.parent.bone.matrix_local
            values[spine.name] = spine.bone.convert_local_to_pose(
                spine.matrix, spine.bone.matrix_local, invert=True,
                parent_matrix=parent_rest, parent_matrix_local=parent_rest)
        animation.action = action
        for bone in keyed_bones:
            position, rotation, scale = values[bone.name].decompose()
            if bone.name in previous_rotations:
                rotation.make_compatible(previous_rotations[bone.name])
            previous_rotations[bone.name] = rotation.copy()
            bone.location = position
            bone.rotation_quaternion = rotation
            bone.scale = scale
            for channel in ("location", "rotation_quaternion", "scale"):
                bone.keyframe_insert(channel, frame=frame, group=bone.name)
    animation.action = None
    track = animation.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    track.mute = True


def main(source, output):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    rig = bpy.data.objects["HumanArmature"]
    body = bpy.data.objects["Knight"]
    for obj in tuple(bpy.context.scene.objects):
        if obj not in (rig, body):
            bpy.data.objects.remove(obj, do_unlink=True)
    animation = rig.animation_data
    bases = {track.name: track for track in animation.nla_tracks}
    neutral = aim_frame(0.0, 0.58, 1.15 / rig.scale.z, 0.66)
    hand_to_prop = hand_frame(Matrix.Identity(4), (0.0, 0.18, -0.22)).inverted()
    hold = (-0.025, -1.18, -0.16)
    angles = (
        ("aim_side", "fire", "attack_side", "idle", neutral, hold),
        ("aim_up", "fire_up", "attack_up", "idle", aim_frame(math.pi / 2, 0.0, 3.55, 1.01), hold),
        ("aim_down", "fire_down", "attack_down", "fall", aim_frame(-math.pi / 2, 0.0, 3.15, 0.65),
         (-0.025, -0.76, -0.16)),
    )
    for aim, fire, strike, base, prop, support in angles:
        along = -prop.col[1].xyz
        bake_pose_clip(rig, aim, bases[base], [(f, 4, prop, support) for f in (0, 8)], hand_to_prop, True)
        bake_pose_clip(rig, fire, bases[base],
                       [(f, 4, Matrix.Translation(along * shift) @ prop, support)
                        for f, shift in ((0, -0.34), (1, -0.22), (3, 0.0))], hand_to_prop, True)
        original_strike = bases[strike]
        original_strike.name = "old_" + strike
        # Turn the stock into the blow, with the butt leading during the active
        # frames, then return to the same two-handed ready pose.
        swing_sign = -1 if aim == "aim_down" else 1
        strike_frames = []
        for frame, swing, shift in ((0, 0, -0.22), (3, 125, 0.28), (8, 151, 0.47),
                                    (12, 132, 0.29), (20, 66, 0.04), (28, 0, 0.0)):
            strike_prop = Matrix.Rotation(math.radians(swing * swing_sign), 4, NEAR) @ prop
            stride = shift if aim == "aim_side" else shift * 0.60
            strike_prop.translation = prop.translation + along * stride
            strike_frames.append((frame, frame, strike_prop, (-0.025, -0.51, -0.16)))
        bake_pose_clip(rig, strike, original_strike,
                       strike_frames, hand_to_prop, False)
        animation.nla_tracks.remove(original_strike)
    reload = [
        (0, 0, 0.58, 3.58, hold),
        (7, 27, 0.43, 3.28, hold),
        (12, 36, 0.37, 3.20, (-0.25, -0.43, 0.24)),
        (16, 36, 0.37, 3.20, (0.02, 0.52, -0.59)),
        (20, 36, 0.37, 3.20, (-0.12, -0.32, 0.46)),
        (23, 36, 0.37, 3.20, (0.0, -0.31, 0.19)),
        (30, 24, 0.43, 3.28, hold),
        (39, 0, 0.58, 3.58, hold),
    ]
    bake_pose_clip(rig, "reload", bases["idle"],
                   [(round(f * 31 / 39), 4, aim_frame(math.radians(a), x, z, 0.66), support)
                    for f, a, x, z, support in reload], hand_to_prop, True)
    bake_pose_clip(rig, "carry", bases["idle"],
                   [(f, 4, aim_frame(math.radians(-18), 0.53, 3.44, 0.73), hold)
                    for f in (0, 8)], hand_to_prop, True)
    dodge = bases["dodge"]
    dodge.name = "old_dodge"
    across = Vector((0.94, -0.342, 0)).normalized()
    tuck = Matrix((UP.cross(across), -across, UP)).transposed().to_4x4()
    tuck.translation = Vector((-0.57, -0.54, 3.55))
    bake_pose_clip(rig, "dodge", dodge,
                   [(f, f, tuck, (-0.025, -1.02, -0.18)) for f in range(13)],
                   hand_to_prop, False, follow_torso=True)
    animation.nla_tracks.remove(dodge)

    skin = dress(rig, body)
    head = build_head(rig, skin)
    helmet = build_helmet(rig)
    rifle = build_prop(rig, hand_to_prop)
    reload_clip = build_reload_clip(rig)
    build_rifle_markers(rig, hand_to_prop)
    for track in animation.nla_tracks:
        track.mute = False
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True)
    for obj in (body, head, helmet, rifle, reload_clip):
        obj.data.calc_loop_triangles()
        print(f"{obj.name}: {len(obj.data.loop_triangles)} triangles")


if __name__ == "__main__":
    source, output = (Path(arg).resolve() for arg in sys.argv[sys.argv.index("--") + 1:])
    if source.is_dir():
        with TemporaryDirectory(prefix="platform-rifleman-") as work:
            baked_rig = Path(work) / "knight.glb"
            export_knight.main(source, baked_rig)
            main(baked_rig, output)
    else:
        main(source, output)
