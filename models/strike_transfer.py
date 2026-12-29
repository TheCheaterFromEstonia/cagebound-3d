"""Run in Blender with this directory's Striker.blend. Export additive motion only."""
import bpy
import math
from mathutils import Matrix, Vector
from pathlib import Path

# One-second sections are sampled by normalized strike time in Godot.
# Frame, lateral / vertical / forward travel in cm, yaw, roll, chin tuck in degrees.
# Positive lateral points toward the rear shoulder. Neutral endpoints are deltas.
ZERO = (0, 0, 0, 0, 0, 0)
SECTIONS = [
    # Slip inside the outgoing jab and load the rear straight.
    [(0, *ZERO), (10, -2.0, -3.4, 1, -8, 5, -4),
     (21, -3.5, -2, 1, 4, 6, -2), (29, -2, -1, 0, 5, 3, 0),
     (43, 1, -1.5, 0, 2, -2, -1), (60, *ZERO)],
    # Transfer from the rear shoulder into the lead hook.
    [(0, *ZERO), (9, 2.8, -4.8, 0, 11, -6, -5),
     (18, 3.4, -3, 0, 3, -5, -2), (27, 1, -1, 0, -6, -2, 0),
     (39, -2, -2, 0, -5, 3, -2), (60, *ZERO)],
    # Short double jab. Stay over the front leg through the reload.
    [(0, *ZERO), (10, -1.6, -1.7, 2, -5, 3, -2),
     (25, -2, -1, 1, -3, 2, -1), (43, -1, -1, 0, 0, 1, 0), (60, *ZERO)],
    # Settle over the support leg, then absorb the returning foot.
    [(0, *ZERO), (13, -2, -1.5, 0, 2, 3, -2),
     (31, -1, -2.5, 0, -3, 2, -4), (47, 1, -4, 0, -5, -2, -3),
     (60, *ZERO)],
]


def export(root):
    scene = bpy.data.scenes.new("StrikeLayers")
    scene.render.fps = 60
    scene.frame_start, scene.frame_end = 0, 60 * len(SECTIONS)
    with bpy.data.libraries.load(str(root / "models/Striker.blend")) as (_, data):
        data.objects = ["Striker"]
    rig = data.objects[0]
    scene.collection.objects.link(rig)
    armature = rig.data
    action = None
    try:
        assert len(armature.bones) == 15
        hips, spine = (rig.pose.bones[name] for name in ("hips", "spine"))
        with bpy.context.temp_override(scene=scene, view_layer=scene.view_layers[0]):
            for index, keys in enumerate(SECTIONS):
                for frame, x, up, forward, yaw, roll, pitch in keys:
                    t = 60 * index + frame
                    # Godot -Z maps to Blender +Y in the exported action.
                    hips.location = hips.bone.matrix_local.to_3x3().inverted() @ Vector((x, forward, up)) / 100
                    hips.keyframe_insert("location", frame=t)
                    rot = (Matrix.Rotation(math.radians(yaw), 3, "Z") @
                           Matrix.Rotation(math.radians(-roll), 3, "Y") @
                           Matrix.Rotation(math.radians(pitch), 3, "X"))
                    rest = spine.bone.matrix_local.to_3x3()
                    spine.rotation_quaternion = (rest.inverted() @ rot @ rest).to_quaternion()
                    spine.keyframe_insert("rotation_quaternion", frame=t)
            action = rig.animation_data.action
            action.name = "StrikeTransfer"
            for t in range(0, scene.frame_end + 1):
                scene.frame_set(t)
                assert hips.location.length < .08
                assert spine.rotation_quaternion.angle < .32
            scene.frame_set(0)
            result = bpy.ops.export_scene.gltf(
                filepath=str(root / "strike_transfer.glb"), use_active_scene=True,
                export_cameras=False, export_lights=False, export_anim_single_armature=False,
                export_frame_range=True, export_animations=True, export_force_sampling=True)
            print(result, scene.frame_end, "frames")
    finally:
        bpy.data.objects.remove(rig, do_unlink=True)
        bpy.data.scenes.remove(scene)
        if not armature.users:
            bpy.data.armatures.remove(armature)
        if action and not action.users:
            bpy.data.actions.remove(action)


if __name__ == "__main__":
    export(Path(__file__).resolve().parents[1])
