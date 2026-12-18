"""Build and preview four Platform enemies from the CC0 Quaternius packs."""

from pathlib import Path
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_knight import equip, load_mesh, rotate_branch, trim_head


CLIPS = {
    "hollow_soldier": {
        "idle": ("Skeleton_Idle", 0, 80), "move": ("Skeleton_Running", 0, 30),
        "telegraph": ("Skeleton_Idle", 0, 0), "attack": ("Skeleton_Attack", 5, 28),
        "hurt": ("Skeleton_Death", 0, 3), "death": ("Skeleton_Death", 0, 11),
    },
    "carrion_bat": {
        "idle": ("Bat_Flying", 0, 30), "move": ("Bat_Flying", 0, 30),
        "telegraph": ("Bat_Attack2", 0, 5), "attack": ("Bat_Attack2", 8, 26),
        "hurt": ("Bat_Hit", 0, 30), "death": ("Bat_Death", 0, 29),
    },
    "shield_sentinel": {
        "idle": ("Idle", 0, 80), "move": ("Walking", 0, 30),
        "telegraph": ("Idle", 0, 0), "attack": ("Idle", 0, 0),
        "hurt": ("Death", 0, 10), "death": ("Death", 0, 34),
    },
    "gate_warden": {
        "idle": ("Idle_swordRight", 0, 80), "move": ("Run_swordRight", 0, 20),
        "telegraph": ("Idle_swordRight", 0, 0), "attack": ("Run_swordAttack", 0, 20),
        "hurt": ("Death", 0, 8), "death": ("Death", 0, 34),
        "telegraph_lunge": ("Idle_swordRight", 0, 0), "lunge": ("Run_swordAttack", 0, 20),
        "telegraph_slam": ("Idle_swordRight", 0, 0), "slam": ("swordAttackJump", 5, 28),
    },
}
POSES = {
    "telegraph": 0.92, "telegraph_lunge": 0.94, "telegraph_slam": 0.94,
    "attack": 0.36, "lunge": 0.42, "slam": 0.47, "death": 0.94,
}


def material(name, color, glow=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = 0.84
    shader.inputs["Emission Color"].default_value = mat.diffuse_color
    shader.inputs["Emission Strength"].default_value = glow
    return mat


def recolor(obj, palette):
    for index, existing in enumerate(obj.data.materials):
        color, glow = palette[existing.name]
        obj.data.materials[index] = material(existing.name, color, glow)


def plate(name, edges, front, depth, mat, rig, bone, transform=None):
    """Extrude a flat armor or weapon profile in its local X/Z plane."""
    count = len(edges)
    vertices = [(x, y, z) for y in (front, front + depth) for x, z in edges]
    faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    faces.extend((i, (i + 1) % count, (i + 1) % count + count, i + count)
                 for i in range(count))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    normals = bmesh.new()
    normals.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(normals, faces=list(normals.faces))
    normals.to_mesh(mesh)
    normals.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mesh.materials.append(mat)
    equip(obj, rig, bone, transform if transform is not None else Matrix.Identity(4))
    return obj


def gem(name, center, size, mat, rig, bone):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1)
    obj = bpy.context.object
    obj.name = name
    transform = Matrix.Translation(center) @ Matrix.Diagonal((*size, 1))
    obj.data.materials.append(mat)
    equip(obj, rig, bone, transform)


def fit_mesh(mesh, rig):
    world = mesh.matrix_world.copy()
    mesh.parent = rig
    mesh.matrix_parent_inverse = Matrix.Identity(4)
    mesh.matrix_basis = Matrix.Identity(4)
    mesh.data.transform(rig.matrix_world.inverted() @ world)


def hollow(rig, body):
    recolor(body, {"Skeleton": ((0.29, 0.27, 0.19), 0.08)})
    cloth = material("Rotten burgundy cloth", (0.18, 0.038, 0.038))
    iron = material("Pitted iron", (0.22, 0.27, 0.26), 0.1)
    ember = material("Pale ember", (0.92, 0.24, 0.053), 1.8)
    plate("Torn surcoat", [(-.59, 1.85), (.64, 1.86), (.53, .78), (.15, .12),
                           (-.13, .52), (-.46, .06), (-.43, .83)],
          -.35, .18, cloth, rig, "Torso")
    for x in (-.22, .22):
        gem("Ember eye", (x, -.62, 3.04), (.105, .055, .074), ember, rig, "Head")
    arm = rig.data.bones["L.DownLeg.001"]
    grip = (arm.matrix_local @ Matrix.Translation((0, arm.length * 0.92, -0.02))
            @ Matrix.Rotation(-math.pi / 2, 4, "X"))
    plate("Notched footman's sword", [(-.35, -.15), (.35, -.15), (.36, .03), (.14, .03),
                                      (.15, 1.51), (.04, 1.43), (.14, 1.66), (-.06, 1.99),
                                      (-.17, 1.65), (-.17, .03), (-.36, .03)],
          -.10, .20, iron, rig, arm.name, grip)


def bat(rig, body):
    recolor(body, {
        "Main": ((0.10, 0.065, 0.09), 0.17), "Black": ((0.32, 0.11, 0.15), 0.12),
        "Belly": ((0.26, 0.16, 0.18), 0.10), "Nose": ((0.29, 0.11, 0.13), 0.10),
    })
    eyes = bpy.data.objects["Eyes"]
    transform = rig.matrix_world.inverted() @ eyes.matrix_world
    recolor(eyes, {"Main": ((0.10, 0.065, 0.09), 0.02), "Eyes": ((1, .32, .06), 2.4)})
    equip(eyes, rig, "Face", transform)
    eyes.matrix_parent_inverse = Matrix.Identity(4)
    eyes.matrix_basis = Matrix.Identity(4)
    bpy.data.objects.remove(bpy.data.objects["EyeArmature"], do_unlink=True)


def knight(rig, body, folder, warden):
    trim_head(body)
    main = (0.12, 0.15, 0.20) if warden else (0.19, 0.25, 0.23)
    trim = (0.44, 0.26, 0.14) if warden else (0.33, 0.39, 0.32)
    recolor(body, {"Armor": (main, .13), "Skin": ((.12, .09, .07), 0),
                   "Boots": ((.088, .067, .055), .05)})
    helmet = load_mesh(folder, "Helmet3.blend" if warden else "Helmet2.blend")
    palette = {"Grey": (main, .18), "Golden": (trim, .14), "Black": ((.03, .025, .02), 0)}
    recolor(helmet, palette)
    equip(helmet, rig, "Head", Matrix.Translation((0, .05, 4.77)) @ Matrix.Scale(.78, 4))
    iron = material("Plate trim", trim, .15)
    eye = material("Visor slit", (1.0, .20, .04) if warden else (.46, .72, .59), 1.5)
    visor_z = 4.77 if warden else 4.72
    plate("Visor slit", [(-.32, visor_z + .038), (.32, visor_z + .038),
                         (.24, visor_z - .03), (-.24, visor_z - .03)], -.60, .07, eye, rig, "Head")

    if warden:
        gorget = material("Dark padded gorget", (.11, .13, .15), .12)
        gem("Gorget", (0, .06, 4.12), (.39, .39, .42), gorget, rig, "Neck")
        for sign, side in ((1, "L"), (-1, "R")):
            plate("Flared pauldron", [(sign * x, z) for x, z in
                                     ((.43, 3.87), (1.08, 4.16), (1.49, 3.76), (1.19, 3.39), (.54, 3.53))],
                  -.43, 1.03, iron, rig, f"UpperArm.{side}")
        cloth = material("Oxide tabard", (.25, .055, .035), .08)
        plate("Split tabard", [(-.55, 3.31), (.55, 3.31), (.48, 1.20), (.02, 1.56), (-.42, 1.18)],
              -.55, .17, cloth, rig, "Torso")
        sword = load_mesh(folder, "Sword.blend")
        recolor(sword, {"Metal": ((.48, .48, .42), .19), "Red": ((.17, .035, .022), 0),
                        "Gold": (trim, .16), "Brown": ((.085, .06, .04), 0)})
        palm = rig.data.bones["Palm.R"].matrix_local
        grip = Matrix.Translation((0, .25, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "X")
        equip(sword, rig, "Palm.R", palm @ grip @ Matrix.Diagonal((1.06, 1.16, 1, 1)))
    else:
        palm = rig.data.bones["Palm.L"].matrix_local
        # The shield is held like a vertical door in the raised guard.
        grip = palm @ Matrix.Rotation(math.pi / 2, 4, "Z")
        profile = [(-.91, 1.34), (.91, 1.34), (1.02, .94), (.91, -1.02),
                   (.59, -1.48), (-.59, -1.48), (-.91, -1.02), (-1.02, .94)]
        plate("Tower shield rim", profile, -.52, .33, iron, rig, "Palm.L", grip)
        face = material("Weathered green shield", (.17, .28, .23), .22)
        plate("Tower shield face", [(x * .81, z * .86) for x, z in profile],
              -.64, .15, face, rig, "Palm.L", grip)
        plate("Shield spine", [(-.14, 1.13), (.14, 1.13), (.12, -.98), (0, -1.13), (-.12, -.98)],
              -.73, .10, iron, rig, "Palm.L", grip)


def aim(poses, bones, name, direction, weight, child=None):
    axis = (poses[child].translation - poses[name].translation if child
            else poses[name].to_3x3().normalized().col[1])
    correction = axis.rotation_difference(Vector(direction))
    identity = correction.copy()
    identity.identity()
    rotate_branch(poses, bones, name, identity.slerp(correction, weight))


def directed_pose(key, clip, u, poses, bones):
    if key == "hollow_soldier" and clip in ("telegraph", "attack"):
        direction = (0, -.2, 1) if clip == "telegraph" else (0, -1, -.36)
        weight = min(1, u * 4) if clip == "telegraph" else min(1, (1 - u) * 2)
        aim(poses, bones, "L.UpperLeg.001", direction, weight * .6, "L.DownLeg.001")
        aim(poses, bones, "L.DownLeg.001", direction, weight)
    if key == "carrion_bat" and clip == "move":
        rotate_branch(poses, bones, "Body", Quaternion((1, 0, 0), math.radians(24)))
    if key == "shield_sentinel" and clip != "death":
        pull = (-.78 + 1.04 * u) if clip == "telegraph" else -.78
        if clip == "attack":
            pull = .26 - 1.62 * math.sin(math.pi * u)
            rotate_branch(poses, bones, "Torso", Quaternion((1, 0, 0), .22 * math.sin(math.pi * u)))
        aim(poses, bones, "UpperArm.L", (.33, pull * .72, -.93), .97, "LowerArm.L")
        aim(poses, bones, "LowerArm.L", (.0, pull - .39, .23), .98, "Palm.L")
        # Set the complete shield orientation while leaving the source wrist position intact.
        hand = poses["Palm.L"]
        rest = bones["Palm.L"].matrix_local
        wanted = Matrix.Rotation(-math.pi / 2, 4, "Z") @ rest
        correction = wanted.to_quaternion() @ hand.to_quaternion().inverted()
        rotate_branch(poses, bones, "Palm.L", correction)
    if key == "gate_warden":
        directions = {"telegraph": (-.56, .74, .11), "attack": (0, -1, -.23),
                      "telegraph_lunge": (0, -.8, .03), "lunge": (0, -1, .01),
                      "telegraph_slam": (0, -.17, 1), "slam": (0, -.74, -1)}
        if clip in directions:
            weight = min(1, u * 3) if clip.startswith("telegraph") else min(1, (1 - u) * 2.5)
            direction = directions[clip]
            arm = (-.35, .76, -.6) if clip == "telegraph_lunge" else direction
            aim(poses, bones, "UpperArm.R", arm, weight * .68, "LowerArm.R")
            aim(poses, bones, "LowerArm.R", direction, weight * .85, "Palm.R")
            aim(poses, bones, "Palm.R", direction, weight)


def poses_for(key, rig, source, clip, start, end):
    scene = bpy.context.scene
    animated = rig.animation_data
    animated.action = source
    animated.action_slot = source.slots[0]
    bones = rig.data.bones
    body_name = {"hollow_soldier": "Hips", "carrion_bat": "BodyRoot"}.get(key, "Body")
    count = max(18 if clip.startswith("telegraph") else 8, end - start)
    poses = []
    baseline = None
    for frame in range(count + 1):
        progress = frame / count
        at = start + (end - start) * progress
        scene.frame_set(int(at), subframe=at % 1)
        pose = {bone.name: bone.matrix.copy() for bone in rig.pose.bones}
        center = pose[body_name].translation.copy()
        if baseline is None:
            baseline = center
        shift = baseline - center
        shift.z = shift.z if key == "carrion_bat" or clip == "slam" else 0
        directed_pose(key, clip, progress, pose, bones)
        for transform in pose.values():
            transform.translation += shift
        poses.append(pose)
    return poses


def bake(rig, name, frames):
    animated = rig.animation_data
    action = bpy.data.actions.new(name)
    animated.action = action
    previous = {}
    for frame, poses in enumerate(frames):
        for bone in rig.pose.bones:
            parent = bone.parent
            parent_args = (dict(parent_matrix=poses[parent.name], parent_matrix_local=parent.bone.matrix_local)
                           if parent else {})
            local = bone.bone.convert_local_to_pose(poses[bone.name], bone.bone.matrix_local,
                                                   invert=True, **parent_args)
            position, rotation, scale = local.decompose()
            if bone.name in previous:
                rotation.make_compatible(previous[bone.name])
            previous[bone.name] = rotation.copy()
            bone.location = position
            bone.rotation_quaternion = rotation
            bone.scale = scale
            for channel in ("location", "rotation_quaternion", "scale"):
                bone.keyframe_insert(channel, frame=frame, group=bone.name)
    animated.action = None
    return action


def put_pose(rig, action, frame):
    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()


def text_object(label, size, point, mat, centered=False):
    data = bpy.data.curves.new(label, "FONT")
    data.body = label
    data.size = size
    data.align_x = "CENTER" if centered else "LEFT"
    data.materials.append(mat)
    obj = bpy.data.objects.new(label, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = point
    obj.rotation_euler.x = math.pi / 2


def preview(key, rig, meshes, actions, destination):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 12
    scene.view_settings.view_transform = "AgX"
    scene.world = bpy.data.worlds.new("Outskirts dusk")
    scene.world.use_nodes = True
    sky = scene.world.node_tree.nodes["Background"]
    sky.inputs["Color"].default_value = (.025, .04, .065, 1)
    sky.inputs["Strength"].default_value = .45
    camera = bpy.data.objects.new("Review camera", bpy.data.cameras.new("Review lens"))
    scene.collection.objects.link(camera)
    camera.data.type = "ORTHO"
    scene.camera = camera

    turntable = [("Front", "idle", .50, 0), ("Play side", "idle", .50, 68),
                 ("Back", "idle", .50, 165)]
    labels = {"telegraph_lunge": "Lunge windup", "telegraph_slam": "Slam windup"}
    samples = turntable + [(labels.get(clip, clip.capitalize()), clip, POSES.get(clip, .32), 68)
                          for clip in actions if clip != "idle" or key != "gate_warden"]
    if key == "gate_warden":
        samples[1] = ("Side / Idle", "idle", .50, 68)
    columns = 3
    rows = math.ceil(len(samples) / columns)
    tile_width, tile_height = 4.3, 3.25
    width, height = columns * tile_width, rows * tile_height + 1.15
    camera.location = (0, -30, height / 2)
    camera.rotation_euler.x = math.pi / 2
    camera.data.ortho_scale = max(width, height)
    scene.render.resolution_x = 1440
    scene.render.resolution_y = round(1440 * height / width)
    scene.render.resolution_percentage = 100

    pale = material("Review type", (.45, .60, .75), .85)
    white = material("Review heading", (.82, .88, .91), .85)
    charcoal = material("Review ground", (.019, .026, .035), .12)
    text_object(key.replace("_", " ").upper(), .42, (-width / 2 + .47, 0, height - .58), white)
    suffix = "CLEAVE / LUNGE / SLAM" if key == "gate_warden" else "TURNTABLE / ANIMATION POSES"
    text_object(suffix, .16, (-width / 2 + .50, 0, height - .9), pale)

    for index, (label, clip, fraction, angle) in enumerate(samples):
        row, column = divmod(index, columns)
        x = (column - 1) * tile_width
        z = height - 1.42 - (row + 1) * tile_height
        text_object(label, .235, (x, -2.05, z + .55), pale, centered=True)
        action = actions[clip]
        put_pose(rig, action, round(action.frame_range[1] * fraction))
        target_height = 1.82 if key != "carrion_bat" else 1.65
        preview_scale = target_height / (rig.scale.z * (5.5 if key != "carrion_bat" else 3.3))
        turn = Matrix.Rotation(math.radians(angle), 4, "Z")
        geometries = []
        depsgraph = bpy.context.evaluated_depsgraph_get()
        for mesh in meshes:
            evaluated = mesh.evaluated_get(depsgraph)
            geometry = bpy.data.meshes.new_from_object(evaluated)
            geometry.transform(turn @ mesh.matrix_world)
            geometries.append((mesh.name, geometry))
        points = [vertex.co for _, geometry in geometries for vertex in geometry.vertices]
        left, right = min(p.x for p in points), max(p.x for p in points)
        bottom, top = min(p.z for p in points), max(p.z for p in points)
        fit = min(preview_scale, (tile_width - .44) / max(.1, right - left),
                  (tile_height - .83) / max(.1, top - bottom))
        center = Vector(((left + right) / 2, 0, (bottom + top) / 2))
        display = Matrix.Translation(Vector((x, 0, z + 1.91)) - center * fit) @ Matrix.Scale(fit, 4)
        for name, geometry in geometries:
            geometry.transform(display)
            copy = bpy.data.objects.new(name, geometry)
            scene.collection.objects.link(copy)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, 2.5, z + 1.91))
        panel = bpy.context.object
        panel.scale = (tile_width - .13, .05, tile_height - .13)
        panel.data.materials.append(charcoal)

    for mesh in meshes:
        mesh.hide_render = True
    for obj in list(scene.objects):
        if obj.type in {"LIGHT", "CAMERA"} and obj != camera:
            bpy.data.objects.remove(obj, do_unlink=True)
    for name, direction, color, strength in (
        ("Cool key", (-3, -6, 6), (.67, .79, 1), 2.5),
        ("Warm edge", (4, 3, 5), (1, .53, .28), 2.0),
    ):
        data = bpy.data.lights.new(name, "SUN")
        data.color = color
        data.energy = strength
        data.use_shadow = False
        lamp = bpy.data.objects.new(name, data)
        lamp.rotation_euler = (-Vector(direction)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(lamp)

    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(destination)
    bpy.ops.render.render(write_still=True)


def build(key, monsters, knights, output, review):
    sources = {
        "hollow_soldier": (monsters / "Skeleton.blend", "SkeletonArmature", "Cylinder.001", 2.0 / 5.1),
        "carrion_bat": (monsters / "Bat.blend", "BatArmature", "Bat", .29),
        "shield_sentinel": (knights / "KnightCharacter.blend", "HumanArmature", "Knight", 2.2 / 5.5),
        "gate_warden": (knights / "KnightCharacter.blend", "HumanArmature", "Knight", 2.6 / 5.82),
    }
    source, rig_name, body_name, scale = sources[key]
    bpy.ops.wm.open_mainfile(filepath=str(source))
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.render.fps_base = 1.0
    rig, body = bpy.data.objects[rig_name], bpy.data.objects[body_name]
    fit_mesh(body, rig)
    if key == "hollow_soldier":
        hollow(rig, body)
    elif key == "carrion_bat":
        bat(rig, body)
    else:
        knight(rig, body, knights, key == "gate_warden")

    animated = rig.animation_data
    source_actions = dict(bpy.data.actions.items())
    animated.use_nla = False
    for track in list(animated.nla_tracks):
        animated.nla_tracks.remove(track)
    samples = {clip: poses_for(key, rig, source_actions[action], clip, first, last)
               for clip, (action, first, last) in CLIPS[key].items()}
    animated.action = None
    for bone in rig.pose.bones:
        for constraint in list(bone.constraints):
            bone.constraints.remove(constraint)
        bone.rotation_mode = "QUATERNION"
        bone.matrix_basis = Matrix.Identity(4)
    for action in source_actions.values():
        bpy.data.actions.remove(action)

    origin = rig.location.copy()
    rig.location = (0, 0, origin.z * scale if key == "hollow_soldier" else 0)
    if key == "carrion_bat":
        rig.location.z = -2.45 * scale
    rig.scale = (scale,) * 3

    baked = {clip: bake(rig, clip, frames) for clip, frames in samples.items()}
    for clip, action in baked.items():
        track = animated.nla_tracks.new()
        track.name = clip
        track.strips.new(clip, 0, action)
    animated.use_nla = True
    meshes = [mesh for mesh in rig.children if mesh.type == "MESH"]
    for mesh in meshes:
        mesh.data.validate(clean_customdata=False)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in (rig, *meshes):
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(output / (key + ".glb")), export_format="GLB",
                              use_selection=True, export_animation_mode="NLA_TRACKS",
                              export_force_sampling=True)
    for mesh in meshes:
        mesh.data.calc_loop_triangles()
    print(f"{key}: {sum(len(mesh.data.loop_triangles) for mesh in meshes)} triangles", flush=True)
    animated.use_nla = False
    preview(key, rig, meshes, baked, review / (key + ".png"))


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:]
    monster_pack, knight_pack, glbs, previews = (Path(value).resolve() for value in arguments[:4])
    glbs.mkdir(parents=True, exist_ok=True)
    previews.mkdir(parents=True, exist_ok=True)
    for enemy in arguments[4:] or CLIPS:
        build(enemy, monster_pack, knight_pack, glbs, previews)
