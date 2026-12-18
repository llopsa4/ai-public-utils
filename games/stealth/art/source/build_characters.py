"""Build Khai and the guerrilla from Quaternius CC0 sources (PLAN S4).

Run from games/stealth:
    blender -b --factory-startup --python-exit-code 1 --python art/source/build_characters.py -- khai
    blender -b --factory-startup --python-exit-code 1 --python art/source/build_characters.py -- guerrilla

Body: Universal Base Characters (Superhero male, dark skin, its own eyebrows) with one hairstyle;
Khai's is slimmed toward his bones.
Clips: Universal Animation Library 1 and 2. UAL1 uses Rigify names (DEF-...); its rest pose is
identical to UAL2's Unreal-style names, which the body shares, so its keys are renamed only.
Clothes are painted into a 256x256 copy of the skin texture by body region; scarf, strap, hat and
webbing are original low-poly meshes skinned from the nearest body vertex.
Writes art/models/<name>.glb and art/source/textures/<name>_skin.png.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import intersect_point_line
from mathutils.kdtree import KDTree

ROOT = Path(__file__).resolve().parents[2]
QUAT = ROOT / "art" / "quaternius"
MODELS = ROOT / "art" / "models"
TEXTURES = ROOT / "art" / "source" / "textures"
FPS = 30
TEX = 256

# ---------------------------------------------------------------------------- characters

def srgb(hex_code):
    return tuple(int(hex_code[i:i + 2], 16) / 255 for i in (1, 3, 5))


CHARACTERS = {
    "khai": {
        "hair": "Hair_SimpleParted",
        "shirt": srgb("#39332C"),      # faded black cadre shirt
        "trousers": srgb("#5B5140"),   # dark khaki, so shirt and trousers read apart
        "sleeve_x": 9.0,               # long sleeves to the wrist
        "trouser_z": 0.12,             # to the ankle
        "slim": True,                  # the user wants Khai leaner than the guerrilla (2026-12-10)
    },
    "guerrilla": {
        "hair": "Hair_Buzzed",
        "shirt": srgb("#515B40"),      # faded jungle green
        "trousers": srgb("#302D27"),
        "sleeve_x": 0.56,              # rolled to the elbow
        "trouser_z": 0.32,             # rolled to mid-calf
        "slim": False,
    },
}
SKIN_TINT = (1.22, 1.10, 0.96)         # warms the pack's dark skin toward STYLE's sun-browned tone
HAIR = srgb("#15120F")
SOLE = srgb("#2A2622")
KHAKI = srgb("#8A7A56")
CHECK_DARK, CHECK_LIGHT = srgb("#1A1A1A"), srgb("#D8D4C8")
HAT = srgb("#4A5236")

# ---------------------------------------------------------------------------- clips

UAL1 = QUAT / "ual1" / "AnimationLibrary_Godot_Standard.glb"
UAL2 = QUAT / "ual2" / "UAL2_Standard.glb"
# (game clip, library, source action, loop)
SOURCED = [
    ("idle", 1, "Idle_Loop", True),
    ("walk", 1, "Walk_Loop", True),
    ("run", 1, "Jog_Fwd_Loop", True),
    ("crouch_idle", 1, "Crouch_Idle_Loop", True),
    ("crouch", 1, "Crouch_Fwd_Loop", True),
    ("aim", 1, "Pistol_Idle_Loop", True),
    ("takedown", 1, "Punch_Cross", False),
    ("knocked_out", 2, "Hit_Knockback", False),
    ("wake_up", 2, "LayToIdle", False),
    ("death", 1, "Death01", False),
]
CRAWL_FRAMES = 40
CRAWL_STRIDE = 0.6                     # metres of ground travel per crawl cycle


def ue_name(rigify):
    """Map a UAL1 Rigify bone name to the Unreal-style name the body uses."""
    fixed = {"DEF-hips": "pelvis", "DEF-neck": "neck_01", "DEF-head": "Head"}
    if rigify in fixed:
        return fixed[rigify]
    if not rigify.startswith("DEF-"):
        return rigify
    name = rigify[4:]
    side = ""
    if name.endswith((".L", ".R")):
        side = "_" + name[-1].lower()
        name = name[:-2]
    parts = {"spine.001": "spine_01", "spine.002": "spine_02", "spine.003": "spine_03",
             "shoulder": "clavicle", "upper_arm": "upperarm", "forearm": "lowerarm",
             "hand": "hand", "thigh": "thigh", "shin": "calf", "foot": "foot", "toe": "ball"}
    if name in parts:
        return parts[name] + side
    finger, index = name.split(".")            # f_index.01 or thumb.01
    finger = finger.removeprefix("f_")
    return f"{finger}_{index}{side}"


def fcurves(action):
    return [fc for layer in action.layers for strip in layer.strips
            for bag in strip.channelbags for fc in bag.fcurves]


def import_library(path, rename):
    before = set(bpy.data.actions)
    objects = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    for obj in set(bpy.data.objects) - objects:
        bpy.data.objects.remove(obj, do_unlink=True)
    found = {}
    for action in set(bpy.data.actions) - before:
        action.use_fake_user = True
        base = action.name.split(".")[0]
        if rename:
            for fc in fcurves(action):
                if '"' in fc.data_path:
                    bone = fc.data_path.split('"')[1]
                    fc.data_path = fc.data_path.replace(f'"{bone}"', f'"{ue_name(bone)}"')
        found[base] = action
    return found


# ---------------------------------------------------------------------------- body

def import_body(spec):
    before = set(bpy.data.objects)
    base = QUAT / "base"
    bpy.ops.import_scene.gltf(filepath=str(base / "Superhero_Male_FullBody.gltf"))
    bpy.ops.import_scene.gltf(filepath=str(base / "hair" / f"{spec['hair']}.gltf"))
    new = [o for o in bpy.data.objects if o not in before]
    rigs = [o for o in new if o.type == "ARMATURE"]
    rig = next(r for r in rigs if any(c.name.startswith("SuperHero") for c in r.children))
    for obj in new:
        if obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        if obj.type == "MESH":
            world = obj.matrix_world.copy()
            obj.parent = rig
            obj.matrix_world = world
            for mod in obj.modifiers:
                if mod.type == "ARMATURE":
                    mod.object = rig
    for other in rigs:
        if other != rig:
            bpy.data.objects.remove(other, do_unlink=True)
    body = next(o for o in rig.children if o.name.startswith("SuperHero"))
    return rig, body


def linear(color):
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in color)


def flat_material(name, color):
    """color is sRGB; Blender's Base Color input is linear."""
    mat = bpy.data.materials.new(name)
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*linear(color), 1)
    bsdf.inputs["Roughness"].default_value = 1.0
    mat.diffuse_color = (*linear(color), 1)
    return mat


def image_material(name, image):
    mat = bpy.data.materials.new(name)
    nodes = mat.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 1.0
    return mat


def small_image(path, size, name):
    src = bpy.data.images.load(str(path))
    src.scale(size, size)
    pixels = np.array(src.pixels[:], dtype=np.float32).reshape(size, size, 4)
    bpy.data.images.remove(src)
    return pixels


def save_image(pixels, name):
    TEXTURES.mkdir(parents=True, exist_ok=True)
    h, w = pixels.shape[:2]
    image = bpy.data.images.new(name, w, h, alpha=False)
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = str(TEXTURES / f"{name}.png")
    image.file_format = "PNG"
    image.save()
    return image


def dominant_bones(obj):
    names = {g.index: g.name for g in obj.vertex_groups}
    out = []
    for v in obj.data.vertices:
        best = max(v.groups, key=lambda g: g.weight, default=None)
        out.append(names[best.group] if best else "")
    return out


def region(bone, co, spec):
    x, z = abs(co.x), co.z
    if bone.startswith(("spine_", "clavicle_", "upperarm_")):
        return "shirt"
    if bone.startswith("lowerarm_"):
        return "shirt" if x < spec["sleeve_x"] else "skin"
    if bone == "neck_01":
        return "shirt" if z < 1.50 else "skin"
    if bone == "pelvis":
        return "shirt" if z > 1.0 else "trousers"
    if bone.startswith("thigh_"):
        return "trousers"
    if bone.startswith("calf_"):
        return "trousers" if z > spec["trouser_z"] else "skin"
    if bone.startswith(("foot_", "ball_")):
        return "sole" if z < 0.03 else "skin"
    return "skin"


# How far each bone's flesh is pulled toward the bone, for a lean body (1 keeps it).
SLIM = {"spine_01": 0.86, "spine_02": 0.8, "spine_03": 0.78, "clavicle_l": 0.8, "clavicle_r": 0.8,
        "upperarm_l": 0.72, "upperarm_r": 0.72, "lowerarm_l": 0.8, "lowerarm_r": 0.8,
        "neck_01": 0.8, "pelvis": 0.92, "thigh_l": 0.85, "thigh_r": 0.85, "calf_l": 0.88,
        "calf_r": 0.88}


def slim(rig, body):
    """Pull each vertex toward its bones in the rest pose, weighted like its skinning."""
    bones = rig.data.bones
    names = {g.index: g.name for g in body.vertex_groups}
    for v in body.data.vertices:
        total, centre, factor = 0.0, Vector(), 0.0
        for g in v.groups:
            name = names[g.group]
            if name not in bones or g.weight <= 0:
                continue
            bone = bones[name]
            _, t = intersect_point_line(v.co, bone.head_local, bone.tail_local)
            point = bone.head_local.lerp(bone.tail_local, max(0.0, min(1.0, t)))
            centre += point * g.weight
            factor += SLIM.get(name, 1.0) * g.weight
            total += g.weight
        if total:
            centre /= total
            v.co = centre + (v.co - centre) * (factor / total)


def paint_body(body, spec, name):
    """Downsize the skin to 256x256, warm it, and paint clothes over it by body region."""
    skin = small_image(QUAT / "base" / "T_Superhero_Male_Dark.png", TEX, "skin")
    skin[..., :3] = np.clip(skin[..., :3] * np.array(SKIN_TINT, dtype=np.float32), 0, 1)
    luminance = skin[..., :3] @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
    shade = np.clip(1.0 + 0.22 * (luminance / max(luminance.mean(), 1e-4) - 1.0), 0.6, 1.3)
    colors = {"shirt": spec["shirt"], "trousers": spec["trousers"], "sole": SOLE}
    painted = skin.copy()
    mesh = body.data
    bones = dominant_bones(body)
    world = body.matrix_world
    uv = mesh.uv_layers.active.data
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        kinds = [region(bones[v], world @ mesh.vertices[v].co, spec) for v in tri.vertices]
        kind = max(set(kinds), key=kinds.count)
        if kind == "skin":
            continue
        pts = np.array([uv[i].uv[:] for i in tri.loops]) * TEX
        # Grow the triangle by about a texel so seams never show skin through the clothes.
        centre = pts.mean(axis=0)
        reach = max(np.linalg.norm(pts - centre, axis=1).min(), 0.5)
        pts = centre + (pts - centre) * (1 + 1.2 / reach)
        lo = np.floor(pts.min(axis=0)).astype(int).clip(0, TEX - 1)
        hi = np.ceil(pts.max(axis=0)).astype(int).clip(0, TEX - 1)
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1) + 0.5, np.arange(lo[1], hi[1] + 1) + 0.5)
        a, b, c = pts
        det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(det) < 1e-9:
            continue
        l1 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / det
        l2 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / det
        inside = (l1 >= -0.02) & (l2 >= -0.02) & (1 - l1 - l2 >= -0.02)
        px = (xs[inside] - 0.5).astype(int)
        py = (ys[inside] - 0.5).astype(int)
        col = np.array(colors[kind], dtype=np.float32)
        fold = shade[py, px]
        if kind in {"shirt", "trousers"}:
            points = np.array([tuple(world @ mesh.vertices[v].co) for v in tri.vertices])
            samples = (l1[inside, None] * points[0] + l2[inside, None] * points[1]
                       + (1 - l1[inside, None] - l2[inside, None]) * points[2])
            x, y, z = samples.T
            weave = 0.032 * np.sin(px * 2.37 + py * 1.42)
            creases = 0.105 * np.sin(z * 64 + 2.3 * np.sin(x * 13 + y * 17))
            weather = 0.075 * np.sin(x * 14 + z * 11) * np.cos(z * 21 - y * 13)
            if kind == "shirt":
                seam = (np.abs(x) < 0.013) & (y < 0) & (z > 1.13) & (z < 1.48)
                hem = np.abs(z - 1.025 + 0.025 * np.cos(x * 12)) < 0.012
            else:
                seam = (np.abs(y - 0.015) < 0.012) & (np.abs(x) > 0.08)
                hem = np.abs(z - (spec["trouser_z"] + 0.027)) < 0.012
            fold = np.clip(fold + weave + creases + weather + 0.17 * seam + 0.14 * hem, 0.65, 1.44)
        painted[py, px, :3] = np.clip(col * fold[:, None], 0, 1)
    image = save_image(painted, f"{name}_skin")
    mesh.materials.clear()
    mesh.materials.append(image_material(f"{name}_skin", image))


def restyle(rig, body, name):
    eyes = small_image(QUAT / "base" / "T_Eye_Brown.png", 64, "eyes")
    eye_image = save_image(eyes, f"{name}_eyes")
    hair = flat_material(f"{name}_hair", HAIR)
    for obj in rig.children:
        if obj == body or obj.type != "MESH":
            continue
        mats = [m.name for m in obj.data.materials if m]
        obj.data.materials.clear()
        if any("Eye" in m and "brow" not in m.lower() for m in mats) and obj.name.startswith("Eyes"):
            obj.data.materials.append(image_material(f"{name}_eyes", eye_image))
        else:
            obj.data.materials.append(hair)


# ---------------------------------------------------------------------------- accessories

class Parts:
    """Low-poly flat-coloured parts, skinned like the nearest body vertex."""

    def __init__(self):
        self.verts, self.faces, self.colors = [], [], []

    def rings(self, profiles, colors, sides=12, cap=True):
        start = len(self.verts)
        for ring in profiles:
            self.verts.extend(ring)
        for row in range(len(profiles) - 1):
            low = start + row * sides
            for i in range(sides):
                j = (i + 1) % sides
                self.faces.append((low + i, low + j, low + j + sides, low + i + sides))
                self.colors.append(colors(row, i))
        if cap:
            top = start + sides * (len(profiles) - 1)
            self.faces.append(tuple(reversed(range(start, start + sides))))
            self.faces.append(tuple(range(top, top + sides)))
            self.colors.extend((colors(0, 0), colors(len(profiles) - 2, 0)))

    def ellipsoid(self, center, radii, color, sides=8):
        cx, cy, cz = center
        rx, ry, rz = radii
        profiles = []
        for f, r in ((-1, 0.2), (-0.6, 0.8), (0, 1), (0.6, 0.8), (1, 0.2)):
            profiles.append([Vector((cx + rx * r * math.cos(2 * math.pi * i / sides),
                                     cy + ry * r * math.sin(2 * math.pi * i / sides), cz + f * rz))
                             for i in range(sides)])
        self.rings(profiles, lambda row, i: color, sides)

    def finish(self, name, rig, body, head_only=False):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        work = bmesh.new()
        work.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(work, faces=work.faces)
        work.to_mesh(mesh)
        work.free()
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = rig
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = rig
        if head_only:
            obj.vertex_groups.new(name="Head").add(list(range(len(self.verts))), 1.0, "REPLACE")
        else:
            copy_weights(body, obj)
        # One texel per colour: Godot's Compatibility renderer shows vertex colours too dark.
        colors = list(dict.fromkeys(self.colors))
        side = 8
        pixels = np.zeros((side, side, 4), dtype=np.float32)
        pixels[..., 3] = 1.0
        for index, color in enumerate(colors):
            pixels[index // side, index % side, :3] = color
        uv = mesh.uv_layers.new(name="UVMap").data
        for face, color in zip(mesh.polygons, self.colors, strict=True):
            index = colors.index(color)
            texel = ((index % side + 0.5) / side, (index // side + 0.5) / side)
            for loop in face.loop_indices:
                uv[loop].uv = texel
        mesh.materials.append(image_material(f"{name}_palette", save_image(pixels, f"{name}_palette")))
        return obj


def copy_weights(body, obj):
    world = body.matrix_world
    tree = KDTree(len(body.data.vertices))
    for v in body.data.vertices:
        tree.insert(world @ v.co, v.index)
    tree.balance()
    names = {g.index: g.name for g in body.vertex_groups}
    groups = {}
    for v in obj.data.vertices:
        _, index, _ = tree.find(v.co)
        for g in body.data.vertices[index].groups:
            name = names[g.group]
            if name not in groups:
                groups[name] = obj.vertex_groups.new(name=name)
            groups[name].add([v.index], g.weight, "REPLACE")


class Sections:
    """Cross-sections of the body's torso and head in the rest pose."""

    def __init__(self, body):
        world = body.matrix_world
        self.points = np.array([tuple(world @ v.co) for v in body.data.vertices])

    def at(self, z, half_width=0.24, band=0.012):
        p = self.points
        near = p[(np.abs(p[:, 2] - z) < band) & (np.abs(p[:, 0]) < half_width)]
        lo, hi = near.min(axis=0), near.max(axis=0)
        return (lo + hi) / 2, (hi - lo) / 2

    def ring(self, z, pad, sides=12, half_width=0.24, z_of=None):
        center, radius = self.at(z, half_width)
        ring = []
        for i in range(sides):
            a = 2 * math.pi * i / sides
            ring.append(Vector((center[0] + (radius[0] + pad) * math.cos(a),
                                center[1] + (radius[1] + pad) * math.sin(a),
                                z if z_of is None else z_of(a))))
        return ring


def dress(name, rig, body):
    sec = Sections(body)
    parts = Parts()
    if name == "khai":
        # Checked scarf, loosely knotted at the neck.
        parts.rings([sec.ring(1.48, 0.03, half_width=0.12), sec.ring(1.53, 0.022, half_width=0.1),
                     sec.ring(1.57, 0.018, half_width=0.1)],
                    lambda row, i: CHECK_DARK if (row + i) % 2 else CHECK_LIGHT, cap=False)
        center, radius = sec.at(1.45, 0.12)
        front = center[1] - radius[1] - 0.03
        parts.ellipsoid((0.0, front, 1.45), (0.035, 0.025, 0.03), CHECK_LIGHT, 6)
        parts.ellipsoid((0.02, front - 0.005, 1.37), (0.025, 0.012, 0.07), CHECK_DARK, 6)
        # Canvas strap from the right shoulder to the left hip.
        slope = 0.85
        band = []
        for dz in (-0.024, 0.024):
            band.append(sec.ring(1.20, 0.014, 16, z_of=lambda a, dz=dz: 1.20 + dz - slope * 0.17 * math.cos(a)))
        parts.rings(band, lambda row, i: KHAKI, 16, cap=False)
    else:
        # Jungle hat: crown and soft brim.
        hz = 1.70
        center, radius = sec.at(hz + 0.02, 0.2)
        def head_ring(z, pad_x, pad_y, sides=14):
            return [Vector((center[0] + (radius[0] + pad_x) * math.cos(2 * math.pi * i / sides),
                            center[1] + (radius[1] + pad_y) * math.sin(2 * math.pi * i / sides), z))
                    for i in range(sides)]
        parts.rings([head_ring(hz, 0.025, 0.025), head_ring(hz + 0.08, 0.03, 0.03),
                     head_ring(hz + 0.15, 0.015, 0.02)], lambda row, i: HAT, 14)
        parts.rings([head_ring(hz + 0.01, 0.02, 0.02), head_ring(hz - 0.02, 0.085, 0.085),
                     head_ring(hz - 0.03, 0.085, 0.085), head_ring(hz - 0.0, 0.02, 0.02)],
                    lambda row, i: HAT, 14, cap=False)
        hat = parts.finish("guerrilla_hat", rig, body, head_only=True)
        parts = Parts()
        # Chest pouches and belt.
        parts.rings([sec.ring(1.15, 0.012, 16), sec.ring(1.21, 0.012, 16)],
                    lambda row, i: KHAKI, 16, cap=False)
        center, radius = sec.at(1.18)
        for x in (-0.11, 0.0, 0.11):
            parts.ellipsoid((x, center[1] - radius[1] - 0.025, 1.17), (0.045, 0.03, 0.05), KHAKI, 6)
        parts.rings([sec.ring(0.98, 0.012, 16, half_width=0.22), sec.ring(1.02, 0.012, 16, half_width=0.22)],
                    lambda row, i: SOLE, 16, cap=False)
    parts.finish(f"{name}_gear", rig, body)


# ---------------------------------------------------------------------------- authored clips

def bone_world_rotate(rig, bone, rotation):
    pb = rig.pose.bones[bone]
    head = pb.head.copy()
    pb.matrix = Matrix.Translation(head) @ rotation.to_4x4() @ Matrix.Translation(-head) @ pb.matrix
    bpy.context.view_layer.update()


def aim_bone(pb, direction):
    head = pb.head.copy()
    swing = (pb.tail - head).rotation_difference(direction)
    matrix = swing.to_matrix().to_4x4() @ pb.matrix
    matrix.translation = head
    pb.matrix = matrix
    bpy.context.view_layer.update()


def two_bone(rig, upper, lower, end, target, pole, end_direction=None):
    a_bone, b_bone = rig.pose.bones[upper], rig.pose.bones[lower]
    root = a_bone.head.copy()
    a, b = a_bone.length, b_bone.length
    reach = target - root
    axis = reach.normalized()
    distance = min(reach.length, a + b - 0.002)
    bend = (pole - pole.dot(axis) * axis).normalized()
    along = (a * a + distance * distance - b * b) / (2 * distance)
    joint = root + axis * along + bend * math.sqrt(max(0.0, a * a - along * along))
    aim_bone(a_bone, joint - root)
    aim_bone(b_bone, root + axis * distance - joint)
    if end_direction is not None:
        aim_bone(rig.pose.bones[end], end_direction)


def sample(rig, action, frames):
    anim = rig.animation_data
    anim.action = action
    anim.action_slot = action.slots[0]
    poses = []
    for f in frames:
        bpy.context.scene.frame_set(f)
        poses.append({pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones})
    anim.action = None
    return poses


def record(rig, name, count, pose_at):
    """Key every bone for count frames; pose_at(frame) poses the rig."""
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    anim = rig.animation_data
    anim.action = action
    for f in range(count):
        bpy.context.scene.frame_set(f)
        pose_at(f)
        for pb in rig.pose.bones:
            pb.keyframe_insert("location", frame=f, group=pb.name)
            pb.keyframe_insert("rotation_quaternion", frame=f, group=pb.name)
    anim.action = None
    return action


def apply_pose(rig, pose):
    for pb in rig.pose.bones:
        pb.matrix_basis = pose[pb.name]
    bpy.context.view_layer.update()


def quiet_walk(rig, walk):
    frames = range(int(walk.frame_range[0]), int(walk.frame_range[1]) + 1)
    poses = sample(rig, walk, frames)

    def pose_at(f):
        apply_pose(rig, poses[f])
        bone_world_rotate(rig, "spine_01", Matrix.Rotation(math.radians(9), 3, "X"))
        bone_world_rotate(rig, "spine_03", Matrix.Rotation(math.radians(5), 3, "X"))
        for side in ("l", "r"):
            bone_world_rotate(rig, f"lowerarm_{side}", Matrix.Rotation(math.radians(-45), 3, "X"))
    return record(rig, "quiet_walk", len(poses), pose_at)


def wall_press(rig, idle):
    frames = range(int(idle.frame_range[0]), int(idle.frame_range[1]) + 1)
    poses = sample(rig, idle, frames)

    def pose_at(f):
        apply_pose(rig, poses[f])
        bone_world_rotate(rig, "spine_01", Matrix.Rotation(math.radians(-5), 3, "X"))
        for side, sign in (("l", 1), ("r", -1)):
            two_bone(rig, f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}",
                     Vector((sign * 0.46, 0.2, 0.98)), Vector((sign, 0.6, 0.1)),
                     Vector((sign * 0.25, 0.25, -1)))
    return record(rig, "wall_press", len(poses), pose_at)


def crawl_poses(rig, swim):
    base = sample(rig, swim, [0])[0]
    apply_pose(rig, base)
    pelvis = rig.pose.bones["pelvis"]
    drop = pelvis.head.z - 0.17
    matrix = pelvis.matrix.copy()
    matrix.translation.z -= drop
    pelvis.matrix = matrix
    bpy.context.view_layer.update()
    for pb in rig.pose.bones:
        base[pb.name] = pb.matrix_basis.copy()
    return base


def crawl(rig, swim, count, still=False):
    """Prone crawl in the manner of dw's authored crawl: the hips sway and lift, the chest twists
    with each pull, the hands pull back at travel speed then reach forward, and each knee draws up
    and out to the side as that leg pushes."""
    base = crawl_poses(rig, swim)
    contact = 0.64
    span = CRAWL_STRIDE * contact

    def smooth(t):
        return t * t * (3 - 2 * t)

    def pose_at(f):
        ratio = f / count
        phase = 2 * math.pi * ratio
        apply_pose(rig, base)
        # Body: side sway, a small lift with each pull, roll and yaw into the reaching arm.
        sway = 0.035 * math.sin(phase) if not still else 0.0
        lift = 0.012 * (1 - math.cos(2 * phase)) if not still else 0.004 * math.sin(phase)
        pelvis = rig.pose.bones["pelvis"]
        matrix = pelvis.matrix.copy()
        matrix.translation += Vector((sway, 0.0, lift))
        pelvis.matrix = matrix
        bpy.context.view_layer.update()
        if not still:
            bone_world_rotate(rig, "pelvis", Matrix.Rotation(0.09 * math.sin(phase), 3, "Y")
                              @ Matrix.Rotation(0.07 * math.sin(phase), 3, "Z"))
            bone_world_rotate(rig, "spine_03", Matrix.Rotation(-0.16 * math.sin(phase), 3, "Y"))
            bone_world_rotate(rig, "Head", Matrix.Rotation(0.08 * math.sin(phase), 3, "Y"))
        hip_y = (rig.pose.bones["thigh_l"].head.y + rig.pose.bones["thigh_r"].head.y) / 2
        for index, (side, sign) in enumerate((("l", 1), ("r", -1))):
            cycle = (ratio + 0.5 * index) % 1.0
            reach, wrist_lift = 0.04 * sign, 0.0
            if not still and cycle < contact:
                reach = cycle * CRAWL_STRIDE - span * 0.5
            elif not still:
                t = (cycle - contact) / (1 - contact)
                reach = (0.5 - smooth(t)) * span
                wrist_lift = 0.09 * math.sin(math.pi * t) ** 2
            two_bone(rig, f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}",
                     Vector((sign * 0.2, -0.66 + reach, 0.045 + wrist_lift)),
                     Vector((sign * 0.5, 0.2, -1)), Vector((-sign * 0.25, -1, -0.15)))
            # The leg on the same side as the reaching arm draws its knee up and out.
            push = 0.5 - 0.5 * math.cos(2 * math.pi * (cycle + 0.13)) if not still else 0.28 + 0.15 * index
            ankle = Vector((sign * (0.16 + 0.12 * push), hip_y + 0.80 - 0.30 * push, 0.13 + 0.04 * push))
            two_bone(rig, f"thigh_{side}", f"calf_{side}", f"foot_{side}", ankle,
                     Vector((sign, 0, -0.25)), Vector((sign * 0.15, 0.9, -1)))
    return record(rig, "crawl_idle" if still else "crawl", count, pose_at)


def steady_run(rig, jog):
    """The jog with most of its bounce and arm swing taken out and a slight forward lean. The feet
    keep the jog's world positions, so the stride and natural speed are unchanged."""
    frames = range(int(jog.frame_range[0]), int(jog.frame_range[1]) + 1)
    poses = sample(rig, jog, frames)
    feet, heights = [], []
    for pose in poses:
        apply_pose(rig, pose)
        bones = rig.pose.bones
        heights.append(bones["pelvis"].head.z)
        feet.append({side: (bones[f"foot_{side}"].matrix.copy(), bones[f"calf_{side}"].head.copy())
                     for side in ("l", "r")})
    mean = sum(heights) / len(heights)
    arms = [f"{part}_{side}" for part in ("upperarm", "lowerarm") for side in ("l", "r")]
    calm = {}
    for bone in arms:
        quats = [pose[bone].to_quaternion() for pose in poses]
        total = quats[0].copy()
        for i, q in enumerate(quats[1:], 2):
            total = total.slerp(q, 1 / i)
        calm[bone] = total

    def pose_at(f):
        apply_pose(rig, poses[f])
        bones = rig.pose.bones
        for bone in arms:
            pb = bones[bone]
            location = pb.matrix_basis.to_translation()
            rotation = pb.matrix_basis.to_quaternion().slerp(calm[bone], 0.45)
            pb.matrix_basis = Matrix.Translation(location) @ rotation.to_matrix().to_4x4()
        bpy.context.view_layer.update()
        pelvis = bones["pelvis"]
        matrix = pelvis.matrix.copy()
        matrix.translation.z = mean - 0.02 + (heights[f] - mean) * 0.3
        pelvis.matrix = matrix
        bpy.context.view_layer.update()
        bone_world_rotate(rig, "spine_01", Matrix.Rotation(math.radians(6), 3, "X"))
        for side in ("l", "r"):
            foot, knee = feet[f][side]
            hip = bones[f"thigh_{side}"].head
            pole = knee - (hip + foot.translation) / 2
            two_bone(rig, f"thigh_{side}", f"calf_{side}", f"foot_{side}", foot.translation, pole)
            bones[f"foot_{side}"].matrix = foot
            bpy.context.view_layer.update()
    return record(rig, "run", len(poses), pose_at)


# ---------------------------------------------------------------------------- measurement

def natural_speed(rig, action):
    """Median backward speed of whichever ball of the foot is lowest, frame to frame."""
    frames = list(range(int(action.frame_range[0]), int(action.frame_range[1]) + 1))
    anim = rig.animation_data
    anim.action = action
    anim.action_slot = action.slots[0]
    balls = []
    for f in frames:
        bpy.context.scene.frame_set(f)
        balls.append([rig.matrix_world @ rig.pose.bones[f"ball_{s}"].head for s in ("l", "r")])
    anim.action = None
    speeds = []
    for now, after in zip(balls, balls[1:]):
        side = 0 if now[0].z < now[1].z else 1
        speeds.append(abs(after[side].y - now[side].y) * FPS)
    return sorted(speeds)[len(speeds) // 2]


# ---------------------------------------------------------------------------- build

def build(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    spec = CHARACTERS[name]
    lib1 = import_library(UAL1, rename=True)
    lib2 = import_library(UAL2, rename=False)
    rig, body = import_body(spec)
    rig.name = f"{name}_rig"
    if spec["slim"]:
        slim(rig, body)
    paint_body(body, spec, name)
    restyle(rig, body, name)
    dress(name, rig, body)
    anim = rig.animation_data_create()

    clips = []
    for clip, lib, source, loop in SOURCED:
        clips.append((clip, (lib1 if lib == 1 else lib2)[source], loop))
    lookup = {c: a for c, a, _ in clips}
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    clips = [(c, steady_run(rig, a) if c == "run" else a, loop) for c, a, loop in clips]
    clips.append(("quiet_walk", quiet_walk(rig, lookup["walk"]), True))
    clips.append(("wall_press", wall_press(rig, lookup["idle"]), True))
    clips.append(("crawl", crawl(rig, lib1["Swim_Fwd_Loop"], CRAWL_FRAMES), True))
    clips.append(("crawl_idle", crawl(rig, lib1["Swim_Fwd_Loop"], 2, still=True), True))

    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    for clip, action, _ in clips:
        if clip in ("walk", "run", "crouch", "quiet_walk"):
            print(f"SPEED {clip} {natural_speed(rig, action):.3f}")
    print(f"SPEED crawl {CRAWL_STRIDE * FPS / CRAWL_FRAMES:.3f}")
    for clip, action, _ in clips:
        track = anim.nla_tracks.new()
        track.name = clip
        strip = track.strips.new(clip, int(action.frame_range[0]), action)
        strip.action_slot = action.slots[0]
        track.mute = True
        print(f"CLIP {clip} {action.name} {action.frame_range[1] - action.frame_range[0] + 1:.0f} frames")
    scene.frame_set(0)

    MODELS.mkdir(parents=True, exist_ok=True)
    triangles = 0
    for obj in rig.children:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            triangles += len(obj.data.loop_triangles)
    bpy.ops.export_scene.gltf(
        filepath=str(MODELS / f"{name}.glb"), export_format="GLB",
        export_animation_mode="NLA_TRACKS", export_vertex_color="NONE",
        export_force_sampling=True, export_frame_step=1,
    )
    print(f"BUILT {name}: {triangles} triangles, {len(clips)} clips")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for character in args or list(CHARACTERS):
        build(character)
