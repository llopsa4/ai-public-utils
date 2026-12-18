"""Build the Platform hero from the CC0 Quaternius Animated Knight Pack.

Pass the pack's Blends folder and an output GLB path after Blender's --.
"""
from pathlib import Path
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector


def load_mesh(folder, filename):
    with bpy.data.libraries.load(str(folder / filename)) as (source, imported):
        imported.objects = source.objects
    mesh, = (obj for obj in imported.objects if obj.type == "MESH")
    mesh.animation_data_clear()
    bpy.context.scene.collection.objects.link(mesh)
    return mesh


def color_mesh(mesh, colors):
    for material in mesh.data.materials:
        color = colors.get(material.name)
        if color is None:
            continue
        material.diffuse_color = (*color, 1)
        material.use_nodes = True
        shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Base Color"].default_value = material.diffuse_color
        shader.inputs["Roughness"].default_value = 0.78
        if material.name == "Metal":
            shader.inputs["Emission Color"].default_value = (0.32, 0.38, 0.46, 1)
            shader.inputs["Emission Strength"].default_value = 0.38


def equip(mesh, rig, bone_name, transform):
    # Rigid weights let the visor and blade use the same exported skeleton as the armor.
    mesh.vertex_groups.clear()
    mesh.modifiers.clear()
    mesh.data.transform(transform)
    mesh.parent = rig
    weights = mesh.vertex_groups.new(name=bone_name)
    weights.add(list(range(len(mesh.data.vertices))), 1.0, "REPLACE")
    mesh.modifiers.new("Knight rig", "ARMATURE").object = rig


def trim_head(mesh):
    faces = bmesh.new()
    faces.from_mesh(mesh.data)
    skin = mesh.data.materials.find("Skin")
    bmesh.ops.delete(faces, context="FACES", geom=[
        face for face in faces.faces
        if face.material_index == skin and all(abs(v.co.x) < 0.8 for v in face.verts)
    ])
    faces.to_mesh(mesh.data)
    faces.free()


def sample(frame, keys):
    if frame <= keys[0][0]:
        return keys[0][1]
    for (start, first), (end, last) in zip(keys, keys[1:]):
        if frame <= end:
            return first + (last - first) * (frame - start) / (end - start)
    return keys[-1][1]


def rotate_branch(poses, bones, name, rotation):
    pivot = poses[name].translation
    transform = Matrix.Translation(pivot) @ rotation.to_matrix().to_4x4() @ Matrix.Translation(-pivot)
    for bone in (bones[name], *bones[name].children_recursive):
        poses[bone.name] = transform @ poses[bone.name]


def sample_clip(rig, body, sources, name, source, keys):
    scene = bpy.context.scene
    animated = rig.animation_data
    animated.action = sources[source]
    animated.action_slot = animated.action.slots[0]
    bones = rig.data.bones
    cache = []
    for frame in range(keys[-1][0] + 1):
        source_frame = sample(frame, keys)
        scene.frame_set(int(source_frame), subframe=source_frame % 1)
        poses = {bone.name: bone.matrix.copy() for bone in rig.pose.bones}
        offset = Vector((0, 0, 0))
        if name == "dodge":
            # The source rolls forward and hops. Keep the roll centered on the moving body.
            offset.y = -poses["Hips"].translation.y
            evaluated = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
            offset.z = -min(vertex.co.z for vertex in evaluated.data.vertices)
        elif name in ("jump", "fall", "attack_up", "attack_down", "wall_cling"):
            # Godot moves the body through the air. Preserve the limb pose and cancel the hop.
            offset.z = bones["Hips"].head_local.z - poses["Hips"].translation.z
        if name == "wall_cling":
            arm = poses["UpperArm.L"].to_3x3().normalized().col[1]
            brace = Vector((0.3, 0.8, 0.55)).normalized()
            rotate_branch(poses, bones, "UpperArm.L", arm.rotation_difference(brace))
        direction = {
            "attack_side": (0.0, -1.0, 0.0),
            "attack_up": (0.0, -0.15, 1.0),
            "attack_down": (0.0, -0.15, -1.0),
        }.get(name)
        if direction is not None:
            # Keep the blade pointed into the action through the active window.
            aim = min(frame / 3, 1.0, (28 - frame) / 16)
            palm = poses["Palm.R"].to_3x3().normalized().col[1]
            correction = palm.rotation_difference(Vector(direction).normalized())
            rotate_branch(poses, bones, "Palm.R", correction.slerp(Quaternion(), 1 - aim))
        for pose in poses.values():
            pose.translation += offset
        cache.append(poses)

    animated.action = None
    return cache


def limb_offsets(points):
    """Keep the average ankle fixed while lengthening the legs below the torso."""
    arm_growth = 0.15
    leg_growth = 0.18
    sides = ("L", "R")
    rise = sum((points[f"UpperLeg.{side}"] - points[f"Foot.{side}"] for side in sides),
               Vector()) * (leg_growth / 2)
    offsets = {name: rise.copy() for name in points}
    stretches = {}
    for side in sides:
        for branch, growth in (
            ((f"UpperArm.{side}", f"LowerArm.{side}", f"Palm.{side}"), arm_growth),
            ((f"UpperLeg.{side}", f"LowerLeg.{side}", f"Foot.{side}"), leg_growth),
        ):
            upper, lower, end = branch
            upper_vector = points[lower] - points[upper]
            lower_vector = points[end] - points[lower]
            offsets[lower] += upper_vector * growth
            offsets[end] = offsets[lower] + lower_vector * growth
            stretches[upper] = (upper_vector.normalized(), growth)
            stretches[lower] = (lower_vector.normalized(), growth)
    return offsets, stretches


# Width and depth factors along the original torso, from hips to shoulders.
TORSO_WIDTH = ((1.85, 0.94), (2.40, 0.82), (3.17, 1.16), (3.67, 1.21), (4.11, 1.0))
TORSO_DEPTH = ((1.85, 0.88), (2.40, 0.80), (3.17, 1.30), (3.67, 1.19), (4.11, 1.0))
BUILD = {"UpperArm": 1.18, "LowerArm": 1.05, "UpperLeg": 0.84, "LowerLeg": 0.94}


def proportions(bones, matrices):
    points = {name: matrix.translation for name, matrix in matrices.items()}
    offsets, stretches = limb_offsets(points)
    spine_extension = (points["Neck"] - points["Hips"]) * 0.10
    for name, share in {
        "Abdomen": 0.22, "Torso": 0.60, "Neck": 1.0, "Head": 1.0,
    }.items():
        offsets[name] += spine_extension * share

    shoulder_span = points["UpperArm.L"] - points["UpperArm.R"]
    for side, sign in (("L", 1.0), ("R", -1.0)):
        shoulder = bones[f"Shoulder.{side}"]
        upper_arm = bones[f"UpperArm.{side}"]
        widen = shoulder_span * (0.105 * sign)
        offsets[shoulder.name] += spine_extension * 0.7 + widen * 0.5
        for bone in (upper_arm, *upper_arm.children_recursive):
            offsets[bone.name] += spine_extension * 0.82 + widen
        palm = bones[f"Palm.{side}"]
        for finger in palm.children_recursive:
            offsets[finger.name] = offsets[palm.name]
    return offsets, stretches


def torso_shape(vertex):
    width = sample(vertex.z, TORSO_WIDTH)
    depth = sample(vertex.z, TORSO_DEPTH)
    return Vector((vertex.x * (width - 1), (vertex.y - 0.07) * (depth - 1), 0))


def reshape_rig(rig, meshes):
    """Warp each bind vertex through its original skin weights, then move the bind joints."""
    bones = rig.data.bones
    rest = {bone.name: bone.matrix_local.copy() for bone in bones}
    offsets, stretches = proportions(bones, rest)
    body, helmet, blade = meshes
    neck = rest["Head"].translation
    for vertex in helmet.data.vertices:
        vertex.co = neck + (vertex.co - neck) * 0.62
    torso_bones = {"Body", "Hips", "Abdomen", "Torso", "Neck", "Shoulder.L", "Shoulder.R"}
    palm_centers = {f"Palm.{side}": rest[f"Palm.{side}"].translation for side in ("L", "R")}
    hand_bones = {finger.name: palm for palm in palm_centers
                  for finger in (bones[palm], *bones[palm].children_recursive)}
    for mesh in (body, helmet, blade):
        groups = [group.name for group in mesh.vertex_groups]
        for vertex in mesh.data.vertices:
            offset = Vector()
            total_weight = 0.0
            for group in vertex.groups:
                name = groups[group.group]
                if name not in offsets:
                    continue
                shift = offsets[name]
                if name in stretches:
                    axis, growth = stretches[name]
                    from_joint = vertex.co - rest[name].translation
                    along = axis * from_joint.dot(axis)
                    across = from_joint - along
                    shift = shift + along * growth + across * (BUILD[name.split(".")[0]] - 1)
                elif mesh == body and name in torso_bones:
                    shift = shift + torso_shape(vertex.co)
                elif mesh == body and name in hand_bones:
                    shift = shift - (vertex.co - palm_centers[hand_bones[name]]) * 0.11
                offset += shift * group.weight
                total_weight += group.weight
            if total_weight > 0.0:
                vertex.co += offset / total_weight
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    bind_positions = {bone.name: (bone.head.copy(), bone.tail.copy(), bone.roll)
                      for bone in rig.data.edit_bones}
    for bone in rig.data.edit_bones:
        bone.use_connect = False
    for bone in rig.data.edit_bones:
        # Set the saved endpoints explicitly so editing a parent cannot move a child's joint.
        head, tail, roll = bind_positions[bone.name]
        shift = offsets[bone.name]
        bone.head = head + shift
        bone.tail = tail + shift
        bone.roll = roll
    bpy.ops.object.mode_set(mode="OBJECT")


def skin_probes(mesh, bones):
    """Cache the bind-space samples for grounding the tumble after changing proportions."""
    inverse_rest = {bone.name: bone.matrix_local.inverted() for bone in bones}
    groups = [group.name for group in mesh.vertex_groups]
    return [[(groups[group.group], inverse_rest[groups[group.group]] @ vertex.co, group.weight)
             for group in vertex.groups if groups[group.group] in inverse_rest and group.weight > 0]
            for vertex in mesh.data.vertices]


def lowest_vertex(probes, poses):
    return min(sum((poses[name] @ point).z * weight for name, point, weight in weights)
               / sum(weight for _, _, weight in weights) for weights in probes if weights)


def bake(rig, body_probes, name, cache):
    animated = rig.animation_data
    action = bpy.data.actions.new(name)
    animated.action = action
    previous = {}
    for frame, poses in enumerate(cache):
        offsets, _ = proportions(rig.data.bones, poses)
        for bone_name, pose in poses.items():
            pose.translation += offsets[bone_name]
        if name == "dodge":
            ground = lowest_vertex(body_probes, poses)
            for pose in poses.values():
                pose.translation.z -= ground
        for bone in rig.pose.bones:
            parent = bone.parent
            parent_args = {}
            if parent:
                parent_args = dict(parent_matrix=poses[parent.name],
                                   parent_matrix_local=parent.bone.matrix_local)
            local_pose = bone.bone.convert_local_to_pose(poses[bone.name], bone.bone.matrix_local,
                                                         invert=True, **parent_args)
            position, rotation, scale = local_pose.decompose()
            if bone.name in previous:
                rotation.make_compatible(previous[bone.name])
            previous[bone.name] = rotation.copy()
            bone.rotation_mode = "QUATERNION"
            bone.location = position
            bone.rotation_quaternion = rotation
            bone.scale = scale
            for channel in ("location", "rotation_quaternion", "scale"):
                bone.keyframe_insert(channel, frame=frame, group=bone.name)
    animated.action = None
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
    track = animated.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    track.mute = True


def main(folder, output, refine=None):
    bpy.ops.wm.open_mainfile(filepath=str(folder / "KnightCharacter.blend"))
    rig = bpy.data.objects["HumanArmature"]
    body = bpy.data.objects["Knight"]
    trim_head(body)
    color_mesh(body, {"Armor": (0.19, 0.23, 0.29), "Skin": (0.13, 0.10, 0.08),
                      "Boots": (0.12, 0.11, 0.10)})
    helmet = load_mesh(folder, "Helmet1.blend")
    color_mesh(helmet, {"Grey": (0.28, 0.33, 0.39), "DarkGrey": (0.035, 0.045, 0.06)})
    equip(helmet, rig, "Head", Matrix.Translation((0, 0.06, 4.77)))
    blade = load_mesh(folder, "Sword.blend")
    color_mesh(blade, {"Metal": (0.54, 0.61, 0.69), "Red": (0.21, 0.09, 0.06),
                       "Gold": (0.36, 0.23, 0.11), "Brown": (0.12, 0.08, 0.055)})
    blade.data.transform(Matrix.Diagonal((1.13, 1.7, 1.0, 1.0)))
    for mesh in (body, helmet, blade):
        mesh.data.validate(clean_customdata=False)
    palm = rig.data.bones["Palm.R"].matrix_local
    grip = (Matrix.Translation((0, 0.25, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "X")
            @ Matrix.Scale(0.82, 4))
    equip(blade, rig, "Palm.R", palm @ grip)

    animated = rig.animation_data
    sources = {action.name: action for action in bpy.data.actions}
    for track in list(animated.nla_tracks):
        animated.nla_tracks.remove(track)
    animated.use_nla = False
    # Attack frames 3 and 12 align with the start of the active and recovery stages.
    clips = {
        "idle": ("Idle_swordRight", [(0, 0), (80, 80)]),
        "run": ("Run_swordRight", [(0, 0), (20, 20)]),
        "jump": ("Jump", [(0, 12), (10, 17)]),
        "fall": ("Jump", [(0, 17), (8, 22)]),
        "dodge": ("Roll_sword", [(0, 1), (12, 29)]),
        "attack_side": ("Run_swordAttack", [(0, 0), (3, 2), (12, 6), (28, 20)]),
        "attack_up": ("swordAttackJump", [(0, 14), (3, 12), (12, 8), (28, 1)]),
        "attack_down": ("swordAttackJump", [(0, 10), (3, 14), (12, 18), (28, 26)]),
        "hurt": ("Death", [(0, 1), (5, 6), (12, 11)]),
        "wall_cling": ("Run_swordRight", [(0, 7), (10, 8), (20, 7)]),
    }
    # Sample the original IK and wrist corrections before modifying the bind pose.
    clips = {name: sample_clip(rig, body, sources, name, source, keys)
             for name, (source, keys) in clips.items()}
    for bone in rig.pose.bones:
        for constraint in list(bone.constraints):
            bone.constraints.remove(constraint)
        bone.rotation_mode = "QUATERNION"
        bone.matrix_basis = Matrix.Identity(4)
    reshape_rig(rig, (body, helmet, blade))
    body_probes = skin_probes(body, rig.data.bones)
    for name, cache in clips.items():
        bake(rig, body_probes, name, cache)
    for action in sources.values():
        bpy.data.actions.remove(action)
    animated.use_nla = True
    for track in animated.nla_tracks:
        track.mute = False
    rig.scale = (1.8 / 5.61,) * 3

    if refine is not None:
        refine(rig, body, helmet, blade)

    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True)
    for mesh in (body, helmet, blade):
        mesh.data.calc_loop_triangles()
    print("Triangle count:", sum(len(obj.data.loop_triangles) for obj in (body, helmet, blade)))


if __name__ == "__main__":
    pack, glb = map(lambda value: Path(value).resolve(), sys.argv[sys.argv.index("--") + 1:])
    main(pack, glb)



