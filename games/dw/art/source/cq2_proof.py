"""CQ2 scratch proof: retarget Quaternius idle and walk onto Cass, measure, render a contact sheet.

blender --background --factory-startup --python art/source/cq2_proof.py
Writes out/comparison/cq2-walk.png and out/comparison/cq2-proof.blend; exports nothing.
"""
from math import atan2, degrees, radians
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
tiles = out / "cq2-tiles"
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
retarget_many(rig, [("idle", "quaternius_idle"), ("walk", "quaternius_walk")])
after = {kind: len(getattr(bpy.data, kind)) for kind in kinds}
leaks = {kind: after[kind] - before[kind] for kind in kinds if after[kind] != before[kind]}
print("CQ2 datablock change after retarget:", leaks, "(expected actions +2 only)")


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


def plant(action, foot, first, last, stride, contact):
    """Test-style drift (cass_rig_test.gd) plus a line fit over the flat window."""
    frames = play(action)
    start = bone_head(foot, 0.08 * frames)
    end = bone_head(foot, (contact - 0.08) * frames)
    forward = Vector((0, -stride * (contact - 0.16), 0))  # Godot +Z is Blender -Y
    drift = (end + forward - start).length
    phases = [first + (last - first) * index / 12 for index in range(13)]
    points = [bone_head(foot, phase * frames) for phase in phases]
    slope = numpy.polyfit(phases, [point.y for point in points], 1)[0]
    line = numpy.polyval(numpy.polyfit(phases, [point.y for point in points], 1), phases)
    slip = max(abs(point.y - value) for point, value in zip(points, line))
    sideways = max(point.x for point in points) - min(point.x for point in points)
    height = max(point.z for point in points) - min(point.z for point in points)
    print(f"CQ2 {action} {foot}: test drift {drift:.3f} (stride {stride}, contact {contact}); "
          f"flat {first:.2f}-{last:.2f}: ground speed {slope:+.2f} Y per cycle "
          f"({'moves +Y: walks toward -Y, Godot +Z' if slope > 0 else 'moves -Y: walks toward +Y'}), "
          f"slip {slip:.3f}, sideways {sideways:.3f}, height range {height:.3f}")
    return drift


def twist(action, names):
    """Largest twist about each bone's own axis (degrees) across the clip."""
    frames = int(play(action))
    worst = {name: 0.0 for name in names}
    for frame in range(frames + 1):
        scene.frame_set(frame)
        for name in names:
            q = rig.pose.bones[name].rotation_quaternion
            angle = degrees(2 * atan2(q.y, q.w))
            angle = (angle + 180) % 360 - 180
            worst[name] = max(worst[name], abs(angle))
    print(f"CQ2 {action} max twist:", {name: round(value, 1) for name, value in worst.items()})


plant("quaternius_walk", "LeftFoot", 0.03, 0.25, 1.47, 0.33)
plant("quaternius_walk", "LeftFoot", 0.03, 0.25, 1.47, 0.53)
plant("quaternius_walk", "RightFoot", 0.53, 0.75, 1.47, 0.33)  # sampled as a check only
plant("walk", "LeftFoot", 0.08, 0.52, 1.24, 0.60)
arms = ["LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand", "Spine", "Chest", "LeftUpperArm", "RightUpperArm"]
twist("quaternius_walk", arms)
twist("walk", arms)
twist("quaternius_idle", arms)
for name in ("quaternius_idle", "quaternius_walk", "idle"):
    frames = play(name)
    heights = [bone_head("Hips", frames * index / 10).z for index in range(11)]
    print(f"CQ2 {name}: {int(frames)} frames, hips {min(heights):.3f}-{max(heights):.3f}")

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


def shot(action, phase, view, path):
    frames = play(action)
    target = Vector((0, 0, 0.88))
    camera.location = target + VIEWS[view].normalized() * 6
    camera.rotation_mode = "QUATERNION"
    camera.rotation_quaternion = (target - camera.location).to_track_quat("-Z", "Y")
    set_label(f"{action.replace('quaternius_', 'Q ')} {phase:.2f} {view}")
    scene.frame_set(int(phase * frames), subframe=(phase * frames) % 1)
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


phases = [index / 8 for index in range(8)]
rows = [
    [("quaternius_walk", p, "side") for p in phases],
    [("quaternius_walk", p, "3/4") for p in phases],
    [("walk", p, "side") for p in phases],
    [("quaternius_idle", p, v) for p in (0, 0.5) for v in ("front", "side", "3/4")] + [("idle", 0, "front"), ("idle", 0, "3/4")],
]
width, height = scene.render.resolution_x, scene.render.resolution_y
sheet = numpy.zeros((height * len(rows), width * 8, 4), dtype=numpy.float32)
for row_index, row in enumerate(rows):
    for column, (action, phase, view) in enumerate(row):
        path = tiles / f"r{row_index}c{column}.png"
        shot(action, phase, view, path)
        image = bpy.data.images.load(str(path))
        pixels = numpy.empty(width * height * 4, dtype=numpy.float32)
        image.pixels.foreach_get(pixels)
        bpy.data.images.remove(image)
        top = (len(rows) - 1 - row_index) * height  # image rows start at the bottom
        sheet[top:top + height, column * width:(column + 1) * width] = pixels.reshape(height, width, 4)
result = bpy.data.images.new("cq2-walk", width * 8, height * len(rows), alpha=True)
result.pixels.foreach_set(sheet.ravel())
result.filepath_raw = str(out / "cq2-walk.png")
result.file_format = "PNG"
result.save()
print("CQ2 contact sheet:", out / "cq2-walk.png")

play("quaternius_walk")
scene.frame_set(0)
bpy.ops.wm.save_as_mainfile(filepath=str(out / "cq2-proof.blend"))
