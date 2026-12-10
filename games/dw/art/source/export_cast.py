"""Rebuild the editable cast and gameplay GLBs without touching the environment."""
from pathlib import Path
import sys

import bpy

SOURCE = Path(__file__).resolve().parent
sys.path.insert(0, str(SOURCE))
from hero_rig import Figure, bake_crowd_poses


def export(name, collection):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in collection.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(SOURCE.parent / "models" / (name + ".glb")),
        export_format="GLB",
        export_animation_mode="NLA_TRACKS",
        use_selection=True,
    )


def rebuild(role):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    cast = bpy.data.collections.new(role)
    scene.collection.children.link(cast)

    def attach(obj):
        cast.objects.link(obj)
        return obj

    figure = Figure(role)
    figure.build(attach)
    export(role.lower(), cast)
    idle = next(track for track in figure.rig.animation_data.nla_tracks if track.name == "idle")
    idle.mute = False
    scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / (role.lower() + ".blend")))

    if role == "Zombie":
        idle.mute = True
        crowd = bpy.data.collections.new("Crowd poses")
        scene.collection.children.link(crowd)

        def attach_pose(obj):
            crowd.objects.link(obj)
            return obj

        character = next(obj for obj in cast.objects if obj.type == "MESH")
        bake_crowd_poses(figure.rig, character, attach_pose)
        export("zombie_crowd", crowd)


if __name__ == "__main__":
    for role in ("Cass", "Eli", "Zombie"):
        rebuild(role)
