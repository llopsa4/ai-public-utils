"""CQ3 scratch proof: retarget all six Quaternius clips onto Cass, measure, render a contact sheet.

blender --background --factory-startup --python art/source/cq3_proof.py
Writes out/comparison/cq3-clips.png and out/comparison/cq3-proof.blend; exports nothing.
"""
from math import atan2, degrees
from pathlib import Path
import sys

import bpy
import numpy
from mathutils import Vector

source = Path(__file__).resolve().parent
sys.path.insert(0, str(source))
from hero_rig import Figure
from quaternius_retarget import CLIPS, retarget_many

project = source.parent.parent
out = project / "out" / "comparison"
tiles = out / "cq3-tiles"
tiles.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
collection = bpy.data.collections.new("Cass")
scene.collection.children.link(collection)


def attach(obj):
    collection.objects.link(obj)
    return obj


Figure("Cass").build(attach)
rig = next(obj for obj in collection.objects if obj.type == "ARMATURE")
kinds = ("objects", "meshes", "armatures", "actions", "materials", "images", "collections", "node_groups")
before = {kind: len(getattr(bpy.data, kind)) for kind in kinds}
retarget_many(rig, [(name, "quaternius_" + name) for name in CLIPS])
after = {kind: len(getattr(bpy.data, kind)) for kind in kinds}
leaks = {kind: after[kind] - before[kind] for kind in kinds if after[kind] != before[kind]}
print("CQ3 datablock change after retarget:", leaks, "(expected actions +6 only)")
print("CQ3 actions:", sorted(action.name for action in bpy.data.actions if action.name.startswith("quaternius_")))


def play(name):
    data = rig.animation_data
    for track in data.nla_tracks:
        track.mute = True
    action = bpy.data.actions[name]
    data.action = action
    data.action_slot = action.slots[0]
    return action.frame_range[1]


def bone_head(name, frame):
    scene.frame_set(int(frame), subframe=frame % 1)
    evaluated = rig.evaluated_get(bpy.context.evaluated_depsgraph_get())
    return evaluated.matrix_world @ evaluated.pose.bones[name].head


def hips_range(name):
    frames = play(name)
    heights = [bone_head("Hips", frame).z for frame in range(int(frames) + 1)]
    return min(heights), max(heights), heights


# Hips: crouch clips against the authored idle (cass_rig_test.gd compares with idle).
_, _, idle_heights = hips_range("idle")
idle = sum(idle_heights) / len(idle_heights)
for name in ("quaternius_idle", "quaternius_walk", "quaternius_run", "quaternius_crouch_idle", "quaternius_crouch"):
    low, high, heights = hips_range(name)
    mean = sum(heights) / len(heights)
    print(f"CQ3 {name}: hips {low:.3f}-{high:.3f} mean {mean:.3f}, {mean - idle:+.3f} vs authored idle {idle:.3f}"
          f" (below idle {idle - mean:.3f}, need > 0.24 for crouch)")
low, high, heights = hips_range("quaternius_fall")
print(f"CQ3 quaternius_fall: {len(heights)} keys, hips start {heights[0]:.3f}, end {heights[-1]:.3f}, lowest {low:.3f}")
for name in ("crawl", "crouch", "crouch_idle"):
    if name in bpy.data.actions:
        low_a, high_a, heights_a = hips_range(name)
        print(f"CQ3 authored {name}: hips mean {sum(heights_a) / len(heights_a):.3f}")


def foot_track(action, foot):
    frames = int(play(action))
    return [bone_head(foot, frame) for frame in range(frames + 1)]


def plant(action, foot, first, last, stride, contact):
    """Test-style drift (cass_rig_test.gd) plus a line fit over the window first-last (phase)."""
    frames = play(action)
    start = bone_head(foot, 0.08 * frames)
    end = bone_head(foot, (contact - 0.08) * frames)
    forward = Vector((0, -stride * (contact - 0.16), 0))  # Godot +Z is Blender -Y
    drift = (end + forward - start).length
    phases = [first + (last - first) * index / 12 for index in range(13)]
    points = [bone_head(foot, phase * frames) for phase in phases]
    coefficients = numpy.polyfit(phases, [point.y for point in points], 1)
    line = numpy.polyval(coefficients, phases)
    slip = max(abs(point.y - value) for point, value in zip(points, line))
    height = max(point.z for point in points) - min(point.z for point in points)
    print(f"CQ3 {action} {foot}: test drift {drift:.3f} (stride {stride}, contact {contact}); window {first:.2f}-{last:.2f}: "
          f"ground travel {coefficients[0]:+.2f} Y per cycle, slip {slip:.3f}, height range {height:.3f}")
    return drift


# Per-frame foot height and Y so the run and crouch plants can be read off.
for action, foot in (("quaternius_run", "LeftFoot"), ("quaternius_run", "RightFoot"),
                     ("quaternius_crouch", "LeftFoot"), ("quaternius_crouch", "RightFoot")):
    track = foot_track(action, foot)
    frames = len(track) - 1
    print(f"CQ3 {action} {foot} (phase: z mm, dy mm/frame):")
    print("   " + " ".join(f"{index / frames:.2f}:{track[index].z * 1000:.0f}/{(track[index].y - track[index - 1].y) * 1000:+.0f}"
                           for index in range(1, frames + 1)))

print("CQ3 crouch left-foot plant, stride 1.46:")
for contact in (0.25, 0.33, 0.45):
    plant("quaternius_crouch", "LeftFoot", 0.04, 0.29, 1.46, contact)
print("CQ3 walk check (CQ2 values):")
plant("quaternius_walk", "LeftFoot", 0.03, 0.25, 1.47, 0.33)


def twist(action, names):
    frames = int(play(action))
    worst = {name: 0.0 for name in names}
    for frame in range(frames + 1):
        scene.frame_set(frame)
        for name in names:
            q = rig.pose.bones[name].rotation_quaternion
            angle = (degrees(2 * atan2(q.y, q.w)) + 180) % 360 - 180
            worst[name] = max(worst[name], abs(angle))
    print(f"CQ3 {action} max twist:", {name: round(value, 1) for name, value in worst.items()})


arms = ["LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand", "Spine", "Chest", "LeftUpperArm", "RightUpperArm"]
for name in ("quaternius_run", "quaternius_crouch_idle", "quaternius_crouch", "quaternius_fall"):
    twist(name, arms)

# Contact sheet: Workbench, vertex colours, a checker floor, ortho cameras.
try:
    scene.render.engine = "BLENDER_WORKBENCH"
except TypeError as error:
    print(error)
shading = scene.display.shading
shading.light = "STUDIO"
shading.color_type = "VERTEX"
shading.show_shadows = True
shading.background_type = "VIEWPORT"
shading.background_color = (0.62, 0.64, 0.66)
scene.render.resolution_x, scene.render.resolution_y = 280, 360
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"


def coloured_mesh(name, mesh, colour_of_face):
    attribute = mesh.color_attributes.new(name="Patina", type="FLOAT_COLOR", domain="CORNER")
    for polygon in mesh.polygons:
        colour = colour_of_face(polygon)
        for loop in polygon.loop_indices:
            attribute.data[loop].color = colour
    return attach(bpy.data.objects.new(name, mesh))


floor = bpy.data.meshes.new("Floor")
cells, size = 16, 0.25
floor.from_pydata([((x - cells / 2) * size, (y - cells / 2) * size, 0) for y in range(cells + 1) for x in range(cells + 1)], [],
                  [(y * (cells + 1) + x, y * (cells + 1) + x + 1, (y + 1) * (cells + 1) + x + 1, (y + 1) * (cells + 1) + x)
                   for y in range(cells) for x in range(cells)])
coloured_mesh("Floor", floor, lambda p: (0.42, 0.44, 0.40, 1) if (p.index + p.index // cells) % 2 else (0.52, 0.54, 0.50, 1))

camera = attach(bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera")))
camera.data.type = "ORTHO"
camera.data.ortho_scale = 2.25
scene.camera = camera
label_curve = bpy.data.curves.new("Label", "FONT")
label_curve.size = 0.11
label = attach(bpy.data.objects.new("Label", label_curve))
label.parent = camera
label.location = (-0.82, 1.0, -3)
label_mesh = None


def set_label(text):
    global label_mesh
    label_curve.body = text
    label.hide_render = True
    if label_mesh:
        bpy.data.objects.remove(label_mesh)
    graph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(label.evaluated_get(graph), depsgraph=graph)
    label_mesh = coloured_mesh("LabelMesh", mesh, lambda p: (0.02, 0.02, 0.02, 1))
    label_mesh.parent = camera
    label_mesh.location = label.location


VIEWS = {"side": Vector((1, 0, 0.12)), "front": Vector((0, -1, 0.12)), "3/4": Vector((0.75, -0.75, 0.16))}


def shot(action, phase, view, path, height=0.88):
    frames = play(action)
    target = Vector((0, 0, height))
    camera.location = target + VIEWS[view].normalized() * 6
    camera.rotation_mode = "QUATERNION"
    camera.rotation_quaternion = (target - camera.location).to_track_quat("-Z", "Y")
    set_label(f"{action.replace('quaternius_', 'Q ')} {phase:.2f} {view}")
    scene.frame_set(int(phase * frames), subframe=(phase * frames) % 1)
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


phases = [index / 8 for index in range(8)]
rows = [
    [("quaternius_run", p, "side") for p in phases],
    [("quaternius_crouch", p, "side") for p in phases],
    [("quaternius_crouch", p, "3/4") for p in phases],
    [("quaternius_crouch_idle", p, v) for p in (0, 0.5) for v in ("front", "side", "3/4")] + [("crouch", 0, "front"), ("crouch", 0, "3/4")],
    [("quaternius_fall", p, "side") for p in (0, 0.1, 0.2, 0.3, 0.4, 0.6, 0.8, 1.0)],
]
width, height = scene.render.resolution_x, scene.render.resolution_y
sheet = numpy.zeros((height * len(rows), width * 8, 4), dtype=numpy.float32)
for row_index, row in enumerate(rows):
    for column, (action, phase, view) in enumerate(row):
        path = tiles / f"r{row_index}c{column}.png"
        shot(action, phase, view, path, 0.7 if "crouch" in action or "fall" in action else 0.88)
        image = bpy.data.images.load(str(path))
        pixels = numpy.empty(width * height * 4, dtype=numpy.float32)
        image.pixels.foreach_get(pixels)
        bpy.data.images.remove(image)
        top = (len(rows) - 1 - row_index) * height  # image rows start at the bottom
        sheet[top:top + height, column * width:(column + 1) * width] = pixels.reshape(height, width, 4)
result = bpy.data.images.new("cq3-clips", width * 8, height * len(rows), alpha=True)
result.pixels.foreach_set(sheet.ravel())
result.filepath_raw = str(out / "cq3-clips.png")
result.file_format = "PNG"
result.save()
print("CQ3 contact sheet:", out / "cq3-clips.png")

play("quaternius_crouch")
scene.frame_set(0)
bpy.ops.wm.save_as_mainfile(filepath=str(out / "cq3-proof.blend"))
