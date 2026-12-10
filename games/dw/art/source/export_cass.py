"""Rebuild the Cass rig proof without exporting the environment or other characters."""
from pathlib import Path
import sys

import bpy

source = Path(__file__).resolve().parent
sys.path.insert(0, str(source))
from hero_rig import Figure

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
collection = bpy.data.collections.new("Cass")
scene.collection.children.link(collection)


def attach(obj):
    collection.objects.link(obj)
    return obj


Figure("Cass").build(attach)
bpy.ops.export_scene.gltf(
    filepath=str(source.parent / "models" / "cass.glb"),
    export_format="GLB",
    export_animation_mode="NLA_TRACKS",
)

# Open the editable source with its clips attached, for scrubbing in Blender.
rig = next(obj for obj in collection.objects if obj.type == "ARMATURE")
idle = next(track for track in rig.animation_data.nla_tracks if track.name == "idle")
idle.mute = False
scene.frame_set(0)
bpy.ops.wm.save_as_mainfile(filepath=str(source / "cass.blend"))
