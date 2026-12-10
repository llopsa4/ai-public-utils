"""Retarget CC0 Quaternius clips onto a Figure rig.

Notes and measurements: quaternius-cass.md. The library is imported into a temporary
collection and removed again, with every datablock it created, so nothing leaks into
an export.

Method, per baked frame:
- each target bone copies the world orientation of its source bone, times a constant
  offset taken from a reference pose (the source rest pose with its T-pose arm chains
  swung down onto the target's resting arm directions; legs, spine and feet use the rest as is);
- the hips head follows the midpoint of the source hip joints, scaled by the leg ratio;
- each leg is solved as two bones so the ankle lands where the source ankle is,
  measured from its own hip and scaled by the leg ratio, with the knee bending the
  way the source knee bends.
"""
from pathlib import Path
from typing import NamedTuple

import bpy
from mathutils import Matrix, Quaternion, Vector

QUATERNIUS = Path(__file__).resolve().parent.parent / "quaternius"
LIBRARY = QUATERNIUS / "ual1" / "AnimationLibrary_Godot_Standard.glb"
ZOMBIE_LIBRARY = QUATERNIUS / "ual2" / "UAL2_Standard.glb"
FPS = 30
Y = Vector((0, 1, 0))

# Cass bone <- Quaternius bone. Cass's Left* bones sit at -X, which is Quaternius .R.
BONES = {"Hips": "DEF-hips", "Spine": "DEF-spine.002", "Chest": "DEF-spine.003",
         "Neck": "DEF-neck", "Head": "DEF-head"}
for _cass, _source in (("Left", "R"), ("Right", "L")):
    for _part, _bone in (("Shoulder", "shoulder"), ("UpperArm", "upper_arm"), ("LowerArm", "forearm"),
                         ("Hand", "hand"), ("UpperLeg", "thigh"), ("LowerLeg", "shin"),
                         ("Foot", "foot"), ("Toes", "toe")):
        BONES[_cass + _part] = f"DEF-{_bone}.{_source}"

ZOMBIE_BONES = {"Hips": "pelvis", "Spine": "spine_02", "Chest": "spine_03",
                "Neck": "neck_01", "Head": "Head"}
for _target, _source in (("Left", "r"), ("Right", "l")):
    for _part, _bone in (("Shoulder", "clavicle"), ("UpperArm", "upperarm"),
                         ("LowerArm", "lowerarm"), ("Hand", "hand"), ("UpperLeg", "thigh"),
                         ("LowerLeg", "calf"), ("Foot", "foot"), ("Toes", "ball")):
        ZOMBIE_BONES[_target + _part] = f"{_bone}_{_source}"

# Live name: (Quaternius action, phase shift or None for a one-shot clip). Walk and crouch
# start half a cycle in so Cass's LeftFoot plant begins near phase 0 (quaternius-cass.md).
CLIPS = {
    "idle": ("Idle_Loop", 0.0),
    "walk": ("Walk_Loop", 0.5),
    "run": ("Sprint_Loop", 0.0),
    "crouch_idle": ("Crouch_Idle_Loop", 0.0),
    "crouch": ("Crouch_Fwd_Loop", 0.5),
    "fall": ("Death01", None),
    "hit": ("Hit_Chest", None),
}


class MotionProfile(NamedTuple):
    leg_ratio: float
    clips: dict
    library: Path = LIBRARY
    bones: dict = BONES


# Both figures share local bone lengths. Eli's height scale is on the rig object.
PROFILES = {
    "Cass": MotionProfile(1.03, CLIPS),
    "Eli": MotionProfile(1.03, CLIPS),
    "Zombie": MotionProfile(1.03, {
        "idle": ("Zombie_Idle_Loop", 0.0),
        "shamble": ("Zombie_Walk_Fwd_Loop", 0.5),
        "scratch": ("Zombie_Scratch", None),
    }, ZOMBIE_LIBRARY, ZOMBIE_BONES),
}


class Library:
    """The Quaternius library, imported once; use as a context manager."""

    KINDS = ("objects", "meshes", "armatures", "actions", "materials", "images", "textures",
             "node_groups", "collections", "cameras", "lights")

    def __init__(self, path=LIBRARY, bones=BONES):
        self.path = path
        self.bones = bones

    def __enter__(self):
        context = bpy.context
        scene = context.scene
        self._kept = (scene.render.fps, scene.frame_start, scene.frame_end, scene.frame_current,
                      context.view_layer.objects.active, context.view_layer.active_layer_collection)
        before = {kind: set(getattr(bpy.data, kind)) for kind in self.KINDS}
        self.collection = bpy.data.collections.new("QuaterniusTemporary")
        scene.collection.children.link(self.collection)
        context.view_layer.active_layer_collection = context.view_layer.layer_collection.children[self.collection.name]
        scene.render.fps = FPS  # the importer converts clip seconds to frames at this rate
        bpy.ops.import_scene.gltf(filepath=str(self.path))
        # Only what the import created is removed on exit; baked actions stay.
        self._imported = [item for kind in self.KINDS for item in getattr(bpy.data, kind)
                          if item not in before[kind]]
        self.rig = next(obj for obj in self.collection.objects if obj.type == "ARMATURE")
        for track in self.rig.animation_data.nla_tracks:
            track.mute = True
        return self

    def __exit__(self, *_):
        context = bpy.context
        scene = context.scene
        fps, start, end, current, active, layer = self._kept
        bpy.data.batch_remove(self._imported)
        scene.render.fps, scene.frame_start, scene.frame_end = fps, start, end
        context.view_layer.active_layer_collection = layer
        context.view_layer.objects.active = active
        scene.frame_set(current)

    def play(self, action_name):
        action = bpy.data.actions[action_name]
        data = self.rig.animation_data
        data.action = action
        if data.action_slot is None:
            data.action_slot = action.slots[0]
        start, end = action.frame_range
        return start, end

    def sample(self, frame):
        """World rotations and heads of the source bones at a (fractional) frame."""
        bpy.context.scene.frame_set(int(frame), subframe=frame % 1)
        evaluated = self.rig.evaluated_get(bpy.context.evaluated_depsgraph_get())
        world = evaluated.matrix_world
        rotation = world.to_quaternion()
        pose = {}
        for name in set(self.bones.values()):
            bone = evaluated.pose.bones[name]
            pose[name] = (rotation @ bone.matrix.to_quaternion(), world @ bone.head, world @ bone.tail)
        return pose

    def rest(self):
        world = self.rig.matrix_world
        rotation = world.to_quaternion()
        return {name: (rotation @ self.rig.data.bones[name].matrix_local.to_quaternion(),
                       world @ self.rig.data.bones[name].head_local,
                       world @ self.rig.data.bones[name].tail_local)
                for name in set(self.bones.values())}


def _offsets(rig, source_rest, bone_map):
    """Constant per-bone offsets from the source reference pose to the target rest."""
    bones = rig.data.bones
    reference = {name: value[0] for name, value in source_rest.items()}

    def direction(name):
        return (source_rest[name][2] - source_rest[name][1]).normalized()

    for side in ("Left", "Right"):
        # Swing the T-pose arm chain down onto the resting arm, then the forearm.
        upper, lower, hand = (bone_map[side + part] for part in ("UpperArm", "LowerArm", "Hand"))
        cass_upper = (bones[side + "UpperArm"].tail_local - bones[side + "UpperArm"].head_local).normalized()
        cass_lower = (bones[side + "LowerArm"].tail_local - bones[side + "LowerArm"].head_local).normalized()
        swing = direction(upper).rotation_difference(cass_upper)
        reference[upper] = swing @ reference[upper]
        swing = (swing @ direction(lower)).rotation_difference(cass_lower) @ swing
        reference[lower] = swing @ reference[lower]
        reference[hand] = swing @ reference[hand]
    return {cass: reference[source].inverted() @ bones[cass].matrix_local.to_quaternion()
            for cass, source in bone_map.items()}


def _leg(hip, ankle, pole, thigh, shin):
    """Knee position for a two-bone leg from hip to ankle, bending toward pole."""
    reach = ankle - hip
    length = max(abs(thigh - shin) + 1e-4, min(reach.length, thigh + shin - 1e-4))
    axis = reach.normalized()
    bend = pole - axis * pole.dot(axis)
    if bend.length < 1e-6:
        bend = Vector((0, -1, 0)) - axis * axis.y
    along = (thigh * thigh - shin * shin + length * length) / (2 * length)
    return hip + axis * along + bend.normalized() * max(0.0, thigh * thigh - along * along) ** .5


def _frame(rig, offsets, source, profile):
    """Target rotations and Hips head for one source pose in rig armature space."""
    bones = rig.data.bones
    inverse = rig.matrix_world.inverted()
    inverse_rotation = inverse.to_quaternion()
    bone_map = profile.bones
    world = {name: inverse_rotation @ source[src][0] @ offsets[name] for name, src in bone_map.items()}

    def source_head(name):
        return inverse @ source[bone_map[name]][1]

    hips_head = (source_head("RightUpperLeg") + source_head("LeftUpperLeg")) / 2 * profile.leg_ratio
    rest_hips = bones["Hips"]
    hips = Matrix.Translation(hips_head) @ world["Hips"].to_matrix().to_4x4()
    for side in ("Left", "Right"):
        upper, lower = bones[side + "UpperLeg"], bones[side + "LowerLeg"]
        hip = hips @ rest_hips.matrix_local.inverted() @ upper.head_local
        source_hip_point = source_head(side + "UpperLeg")
        source_knee = source_head(side + "LowerLeg")
        source_ankle = source_head(side + "Foot")
        ankle = hip + (source_ankle - source_hip_point) * profile.leg_ratio
        knee = _leg(hip, ankle, source_knee - source_hip_point, upper.length, lower.length)
        for name, start, end in ((side + "UpperLeg", hip, knee), (side + "LowerLeg", knee, ankle)):
            aim = world[name] @ Y
            world[name] = aim.rotation_difference(end - start) @ world[name]
    return world, hips_head


def _basis(rig, world, hips_head):
    """Pose-bone rotations (and the Hips location) that produce the given world rotations."""
    rotations = {}
    for bone in rig.data.bones:
        rest = bone.matrix_local.to_quaternion()
        if bone.parent is None:
            rotations[bone.name] = rest.inverted() @ world[bone.name]
        else:
            parent_rest = bone.parent.matrix_local.to_quaternion()
            rotations[bone.name] = (rest.inverted() @ parent_rest @ world[bone.parent.name].inverted()
                                    @ world[bone.name])
    hips = rig.data.bones["Hips"]
    location = hips.matrix_local.to_quaternion().inverted() @ (hips_head - hips.head_local)
    return rotations, location


def _bake(rig, library, offsets, clip_name, new_name, shift, profile):
    start, end = library.play(clip_name)
    frames = round(end - start)
    action = bpy.data.actions.new(new_name)
    data = rig.animation_data or rig.animation_data_create()
    kept = data.action
    data.action = action
    previous = {}
    for frame in range(frames + 1):
        if shift is None:
            source_frame = start + frame
        else:
            source_frame = start + ((frame / frames + shift) % 1.0) * frames
        world, hips_head = _frame(rig, offsets, library.sample(source_frame), profile)
        rotations, location = _basis(rig, world, hips_head)
        for joint in rig.pose.bones:
            joint.rotation_mode = "QUATERNION"
            rotation = rotations[joint.name]
            if joint.name in previous and previous[joint.name].dot(rotation) < 0:
                rotation = -rotation  # keep neighbouring keys on the same hemisphere
            previous[joint.name] = rotation
            joint.rotation_quaternion = rotation
            joint.location = location if joint.name == "Hips" else Vector()
            joint.keyframe_insert("rotation_quaternion", frame=frame, group=joint.name)
        rig.pose.bones["Hips"].keyframe_insert("location", frame=frame, group="Hips")
    slot = data.action_slot
    data.action = kept
    track = data.nla_tracks.new()
    track.name = new_name
    strip = track.strips.new(new_name, 0, action)
    strip.action_slot = slot
    track.mute = True
    for joint in rig.pose.bones:
        joint.location = (0, 0, 0)
        joint.rotation_quaternion = Quaternion()
    return action


def retarget_many(rig, pairs, profile=PROFILES["Cass"]):
    """Bake several clips with one library import. pairs: [(clip_name, new_name)].

    clip_name is a live name from CLIPS (which supplies the Quaternius action and phase
    shift) or a Quaternius action name (baked unshifted, as a loop)."""
    actions = []
    with Library(profile.library, profile.bones) as library:
        offsets = _offsets(rig, library.rest(), profile.bones)
        for clip_name, new_name in pairs:
            source, shift = profile.clips.get(clip_name, (clip_name, 0.0))
            actions.append(_bake(rig, library, offsets, source, new_name, shift, profile))
    return actions


def retarget(rig, clip_name, new_name):
    """Bake one Quaternius clip onto rig at 30 fps as action and muted NLA track new_name."""
    return retarget_many(rig, [(clip_name, new_name)])[0]
