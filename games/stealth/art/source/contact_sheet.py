"""Render a contact sheet of every clip in a character GLB (PLAN S4 review aid).

Run from games/stealth:
    blender -b --factory-startup --python-exit-code 1 --python art/source/contact_sheet.py -- khai
Writes out/comparison/s4-<name>-clips.png: one row per clip, 5 phases, three-quarter view.
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
W, H = 180, 220
PHASES = (0.0, 0.2, 0.4, 0.6, 0.8)


def main(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "art" / "models" / f"{name}.glb"))
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    anim = rig.animation_data
    for track in anim.nla_tracks:
        track.mute = True
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.render.film_transparent = False
    scene.world = bpy.data.worlds.new("w")
    scene.world.color = (0.35, 0.37, 0.34)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.3
    yaw = math.radians(-35)
    look = (-math.sin(yaw), math.cos(yaw))
    cam.location = (-6 * look[0], -6 * look[1], 0.9 + 6 * math.tan(math.radians(8)))
    cam.rotation_euler = (math.radians(82), 0, yaw)
    ground = bpy.data.meshes.new("ground")
    ground.from_pydata([(-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0)], [], [(0, 1, 2, 3)])
    scene.collection.objects.link(bpy.data.objects.new("ground", ground))

    clips = [(t.name, t.strips[0].action) for t in anim.nla_tracks]
    sheet = np.zeros((H * len(clips), W * len(PHASES), 4), dtype=np.float32)
    tmp = ROOT / "out" / "comparison" / "_frame.png"
    tmp.parent.mkdir(parents=True, exist_ok=True)
    for row, (clip, action) in enumerate(clips):
        anim.action = action
        anim.action_slot = action.slots[0]
        start, end = action.frame_range
        for col, phase in enumerate(PHASES):
            scene.frame_set(int(round(start + (end - start) * phase)))
            scene.render.filepath = str(tmp)
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(str(tmp))
            px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)
            bpy.data.images.remove(img)
            y0 = (len(clips) - 1 - row) * H
            sheet[y0:y0 + H, col * W:(col + 1) * W] = px
        print("ROW", row, clip)
    out = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0])
    out.pixels.foreach_set(sheet.ravel())
    out.filepath_raw = str(ROOT / "out" / "comparison" / f"s4-{name}-clips.png")
    out.file_format = "PNG"
    out.save()
    tmp.unlink()


if __name__ == "__main__":
    for character in sys.argv[sys.argv.index("--") + 1:]:
        main(character)
