"""
Unified Football Player Skeleton ('FootballPlayerRig') for OpenFootball3D.
Single source of truth shared by all player models (outfield + goalkeeper + all LODs)
and the entire reusable animation library.

Coordinate convention (Blender Z-up -> Godot Y-up via glTF export_yup=True):
- Origin (0, 0, 0) is on the ground directly between the player's feet.
- Total character height: ~1.80 m (Z = 0.00 to Z = 1.80 in Blender -> Y = 0.00 to Y = 1.80 in Godot).
- Character faces -Y in Blender -> +Z in Godot (standard glTF character forward).
- Character's LEFT side is +X (in both Blender and Godot).
- Character's RIGHT side is -X (in both Blender and Godot).

Local bone axes (strictly aligned via align_roll for deterministic animation):
- Spine / Torso / Head bones point +Z (up), local +Z = forward (-Y world), local +X = left (+X world).
  * +rot_x = bend/lean forward (flexion)
  * +rot_y = twist left (CCW from above)
  * +rot_z = tilt right
- Leg bones (UpperLeg / LowerLeg) point -Z (down), local +Z = forward (-Y world), local +X = right (-X world).
  * -rot_x = swing thigh forward (hip flexion) / kick forward!
  * +rot_x = bend knee backward (knee flexion)!
- Foot / Toe bones point -Y (forward), local +Z = up (+Z world), local +X = left (+X world).
  * -rot_x = toes point up (dorsiflexion), +rot_x = toes point down (plantarflexion)
- Arm bones (UpperArm / ForeArm / Hand):
  * Left arm points +X (slight A-pose downward -15 deg), local +Z = forward (-Y world).
  * Right arm points -X (slight A-pose downward -15 deg), local +Z = forward (-Y world).
"""

import math
import bpy
from mathutils import Vector

RIG_NAME = "FootballPlayerRig"

# Ordered list of (name, parent, head, tail, roll_z_align)
# All measurements in meters for an athletic 1.80 m footballer.
BONE_SPECS = [
    # Root & Core
    ("Root",       None,         (0.000,  0.000, 0.000), (0.000,  0.000, 0.200), (0.0, -1.0, 0.0)),
    ("Hips",       "Root",       (0.000,  0.000, 0.940), (0.000,  0.000, 1.060), (0.0, -1.0, 0.0)),
    ("Spine",      "Hips",       (0.000,  0.000, 1.060), (0.000,  0.000, 1.210), (0.0, -1.0, 0.0)),
    ("Spine1",     "Spine",      (0.000,  0.000, 1.210), (0.000,  0.000, 1.350), (0.0, -1.0, 0.0)),
    ("Chest",      "Spine1",     (0.000,  0.000, 1.350), (0.000,  0.000, 1.500), (0.0, -1.0, 0.0)),
    ("Neck",       "Chest",      (0.000,  0.000, 1.500), (0.000,  0.000, 1.585), (0.0, -1.0, 0.0)),
    ("Head",       "Neck",       (0.000,  0.000, 1.585), (0.000,  0.000, 1.800), (0.0, -1.0, 0.0)),

    # Left Arm (+X side) - slight natural A-pose (~20 deg down) for clean shoulder deformation
    ("Shoulder_L", "Chest",      (0.045,  0.000, 1.455), (0.185,  0.000, 1.445), (0.0, -1.0, 0.0)),
    ("UpperArm_L", "Shoulder_L", (0.185,  0.000, 1.445), (0.445,  0.015, 1.345), (0.0, -1.0, 0.0)),
    ("ForeArm_L",  "UpperArm_L", (0.445,  0.015, 1.345), (0.680, -0.015, 1.255), (0.0, -1.0, 0.0)),
    ("Hand_L",     "ForeArm_L",  (0.680, -0.015, 1.255), (0.785, -0.025, 1.215), (0.0, -1.0, 0.0)),

    # Right Arm (-X side) - symmetric mirror
    ("Shoulder_R", "Chest",      (-0.045, 0.000, 1.455), (-0.185, 0.000, 1.445), (0.0, -1.0, 0.0)),
    ("UpperArm_R", "Shoulder_R", (-0.185, 0.000, 1.445), (-0.445, 0.015, 1.345), (0.0, -1.0, 0.0)),
    ("ForeArm_R",  "UpperArm_R", (-0.445, 0.015, 1.345), (-0.680,-0.015, 1.255), (0.0, -1.0, 0.0)),
    ("Hand_R",     "ForeArm_R",  (-0.680,-0.015, 1.255), (-0.785,-0.025, 1.215), (0.0, -1.0, 0.0)),

    # Left Leg (+X side)
    ("UpperLeg_L", "Hips",       (0.100,  0.000, 0.920), (0.100, -0.010, 0.500), (0.0, -1.0, 0.0)),
    ("LowerLeg_L", "UpperLeg_L", (0.100, -0.010, 0.500), (0.100,  0.015, 0.085), (0.0, -1.0, 0.0)),
    ("Foot_L",     "LowerLeg_L", (0.100,  0.015, 0.085), (0.100, -0.115, 0.035), (0.0,  0.0, 1.0)),
    ("Toe_L",      "Foot_L",     (0.100, -0.115, 0.035), (0.100, -0.205, 0.025), (0.0,  0.0, 1.0)),

    # Right Leg (-X side)
    ("UpperLeg_R", "Hips",       (-0.100, 0.000, 0.920), (-0.100,-0.010, 0.500), (0.0, -1.0, 0.0)),
    ("LowerLeg_R", "UpperLeg_R", (-0.100,-0.010, 0.500), (-0.100, 0.015, 0.085), (0.0, -1.0, 0.0)),
    ("Foot_R",     "LowerLeg_R", (-0.100, 0.015, 0.085), (-0.100,-0.115, 0.035), (0.0,  0.0, 1.0)),
    ("Toe_R",      "Foot_R",     (-0.100,-0.115, 0.035), (-0.100,-0.205, 0.025), (0.0,  0.0, 1.0)),
]

BONE_NAMES = [spec[0] for spec in BONE_SPECS]
BONE_MAP = {spec[0]: spec for spec in BONE_SPECS}


def create_player_armature(name: str = RIG_NAME, collection=None):
    """Build the unified 23-bone FootballPlayerRig armature in Blender."""
    arm_data = bpy.data.armatures.new(name)
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new(name, arm_data)
    col = collection or bpy.context.scene.collection
    col.objects.link(arm_obj)

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    edit_bones = {}
    for bname, parent_name, head, tail, roll_vec in BONE_SPECS:
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        eb.use_deform = (bname != "Root")
        eb.align_roll(Vector(roll_vec))
        edit_bones[bname] = eb

    for bname, parent_name, head, tail, _ in BONE_SPECS:
        if parent_name:
            eb = edit_bones[bname]
            parent_eb = edit_bones[parent_name]
            eb.parent = parent_eb
            # Connect continuous chain joints cleanly
            eb.use_connect = (eb.head - parent_eb.tail).length < 1e-4

    bpy.ops.object.mode_set(mode="OBJECT")

    # Initialize pose bone rotation mode to XYZ Euler for clean procedural animation
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"

    return arm_obj


def _point_segment_distance(p: Vector, a: Vector, b: Vector):
    """Return (distance, t in [0,1]) from point p to line segment a-b."""
    ab = b - a
    len_sq = ab.length_squared
    if len_sq < 1e-8:
        return (p - a).length, 0.0
    t = max(0.0, min(1.0, (p - a).dot(ab) / len_sq))
    proj = a + ab * t
    return (p - proj).length, t


def assign_smooth_skin_weights(mesh_obj, arm_obj, part_hint_fn=None):
    """
    Assign anatomically clean, smooth skin weights (max 4 influences per vertex)
    using region-aware capsule distance + soft joint blending.
    Ensures zero cross-limb bleed (e.g., thigh never pulls opposite thigh or hand).
    """
    mesh = mesh_obj.data

    # Create vertex groups for all deforming bones
    for bname in BONE_NAMES:
        if bname == "Root":
            continue
        if bname not in mesh_obj.vertex_groups:
            mesh_obj.vertex_groups.new(name=bname)

    # Pre-extract bone segment geometry
    bone_segs = {}
    for bname, _, head, tail, _ in BONE_SPECS:
        if bname == "Root":
            continue
        bone_segs[bname] = (Vector(head), Vector(tail))

    # Candidate bone sets by body zone to completely prevent cross-limb weighting!
    CORE_BONES = ["Hips", "Spine", "Spine1", "Chest", "Neck", "Head"]
    ARM_L_BONES = ["Chest", "Shoulder_L", "UpperArm_L", "ForeArm_L", "Hand_L"]
    ARM_R_BONES = ["Chest", "Shoulder_R", "UpperArm_R", "ForeArm_R", "Hand_R"]
    LEG_L_BONES = ["Hips", "UpperLeg_L", "LowerLeg_L", "Foot_L", "Toe_L"]
    LEG_R_BONES = ["Hips", "UpperLeg_R", "LowerLeg_R", "Foot_R", "Toe_R"]

    # Bone influence radius / softness
    radii = {
        "Hips": 0.14, "Spine": 0.14, "Spine1": 0.14, "Chest": 0.15,
        "Neck": 0.065, "Head": 0.13,
        "Shoulder_L": 0.08, "UpperArm_L": 0.075, "ForeArm_L": 0.065, "Hand_L": 0.06,
        "Shoulder_R": 0.08, "UpperArm_R": 0.075, "ForeArm_R": 0.065, "Hand_R": 0.06,
        "UpperLeg_L": 0.10, "LowerLeg_L": 0.08, "Foot_L": 0.065, "Toe_L": 0.055,
        "UpperLeg_R": 0.10, "LowerLeg_R": 0.08, "Foot_R": 0.065, "Toe_R": 0.055,
    }

    for v in mesh.vertices:
        co = v.co
        # Determine anatomical zone
        zone = part_hint_fn(v) if part_hint_fn else None
        if zone == "head":
            candidates = ["Neck", "Head"]
        elif zone == "arm_l":
            candidates = ARM_L_BONES
        elif zone == "arm_r":
            candidates = ARM_R_BONES
        elif zone == "leg_l":
            candidates = LEG_L_BONES
        elif zone == "leg_r":
            candidates = LEG_R_BONES
        elif zone == "torso":
            candidates = CORE_BONES + ["Shoulder_L", "Shoulder_R"]
        else:
            # Geometric fallback zone classification
            if co.z > 1.54:
                candidates = ["Neck", "Head"]
            elif co.z > 1.15 and abs(co.x) > 0.21:
                candidates = ARM_L_BONES if co.x > 0 else ARM_R_BONES
            elif co.z < 0.90:
                candidates = LEG_L_BONES if co.x >= 0 else LEG_R_BONES
            else:
                candidates = CORE_BONES + (
                    ["Shoulder_L", "UpperLeg_L"] if co.x >= 0 else ["Shoulder_R", "UpperLeg_R"]
                )

        weights = []
        for bname in candidates:
            a, b = bone_segs[bname]
            d, t = _point_segment_distance(co, a, b)
            r = radii[bname]
            # Sharp Gaussian-like falloff so joints blend smoothly without mushiness
            norm_d = d / max(r, 0.01)
            w = math.exp(-3.2 * norm_d * norm_d)
            if bname == "Head" and co.z > 1.60:
                w *= 4.0
            if w > 1e-4:
                weights.append((bname, w))

        if not weights:
            # Nearest fallback
            best = min(candidates, key=lambda bn: _point_segment_distance(co, *bone_segs[bn])[0])
            weights = [(best, 1.0)]

        # Keep top 4 weights and normalize
        weights.sort(key=lambda item: item[1], reverse=True)
        weights = weights[:4]
        total = sum(w for _, w in weights)
        for bname, w in weights:
            mesh_obj.vertex_groups[bname].add([v.index], w / total, "REPLACE")

    # Parent mesh to armature with Armature modifier
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj
    mod.use_vertex_groups = True
