"""
Procedural Football Animation Library Generator for OpenFootball3D.
Generates 18 expressive, biomechanically accurate football animations targeting
the unified 23-bone `FootballPlayerRig` skeleton (`tools/blender/player_rig.py`)
in headless Blender 5.0.1.

Outputs:
- assets/animations/football_animations_library.glb
- assets/animations/animations_metadata.json
- assets/animations/manifest_animations.json
"""

import json
import math
import os
import struct
import sys

# Ensure Blender's bundled glTF exporter can import numpy if system Python lacks it
try:
    import numpy  # noqa: F401
except ModuleNotFoundError:
    _fallback_site = "/home/jogy/piper-umgebung/lib/python3.14/site-packages"
    if os.path.isdir(_fallback_site) and _fallback_site not in sys.path:
        sys.path.append(_fallback_site)

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
if THIS_DIR not in sys.path:
    sys.path.insert(0, THIS_DIR)

import bpy
from mathutils import Euler, Vector

import common_utils
import player_rig

FPS = 30
ANIM_DIR = os.path.join(common_utils.ASSETS_DIR, "animations")
GLB_OUT_PATH = os.path.join(ANIM_DIR, "football_animations_library.glb")
META_OUT_PATH = os.path.join(ANIM_DIR, "animations_metadata.json")
MANIFEST_OUT_PATH = os.path.join(ANIM_DIR, "manifest_animations.json")

ANIMATED_BONES = [b for b in player_rig.BONE_NAMES if b != "Root"]

# Alert athletic footballer base stance (arms cleanly lowered from A-pose to sides)
ATHLETIC_READY_POSE = {
    "Hips_loc": (0.0, -0.032, 0.0),
    "Hips": (3.0, 0.0, 0.0),
    "Spine": (3.0, 0.0, 0.0),
    "Spine1": (3.0, 0.0, 0.0),
    "Chest": (2.0, 0.0, 0.0),
    "Neck": (-2.0, 0.0, 0.0),
    "Head": (-4.0, 0.0, 0.0),
    "Shoulder_L": (0.0, 0.0, -4.0),
    "UpperArm_L": (10.0, 0.0, -56.0),
    "ForeArm_L": (28.0, 0.0, 0.0),
    "Hand_L": (0.0, 0.0, 0.0),
    "Shoulder_R": (0.0, 0.0, 4.0),
    "UpperArm_R": (10.0, 0.0, 56.0),
    "ForeArm_R": (28.0, 0.0, 0.0),
    "Hand_R": (0.0, 0.0, 0.0),
    "UpperLeg_L": (10.0, -4.0, 4.0),
    "LowerLeg_L": (-16.0, 0.0, 0.0),
    "Foot_L": (6.0, 0.0, 0.0),
    "Toe_L": (0.0, 0.0, 0.0),
    "UpperLeg_R": (10.0, 4.0, -4.0),
    "LowerLeg_R": (-16.0, 0.0, 0.0),
    "Foot_R": (6.0, 0.0, 0.0),
    "Toe_R": (0.0, 0.0, 0.0),
}


def make_pose(overrides=None, base=None):
    """Build a complete pose dict by merging overrides onto a base pose."""
    pose = {}
    src = ATHLETIC_READY_POSE if base is None else base
    pose["Hips_loc"] = tuple(src.get("Hips_loc", (0.0, 0.0, 0.0)))
    for b in ANIMATED_BONES:
        pose[b] = tuple(src.get(b, (0.0, 0.0, 0.0)))
    if overrides:
        for k, v in overrides.items():
            pose[k] = tuple(v)
    return pose


def mirror_pose(pose):
    """
    Exact left-right mirror of a pose across the character's sagittal (YZ) plane.
    Verified for FootballPlayerRig:
    - Hips_loc: (-dx, dy, dz)
    - Center bones: (rx, -ry, -rz)
    - Paired _L/_R bones: swap sides and negate (ry, rz)
    """
    out = {}
    dx, dy, dz = pose.get("Hips_loc", (0.0, 0.0, 0.0))
    out["Hips_loc"] = (-dx, dy, dz)

    for b in ANIMATED_BONES:
        if b.endswith("_L"):
            src_name = b[:-2] + "_R"
        elif b.endswith("_R"):
            src_name = b[:-2] + "_L"
        else:
            src_name = b
        rx, ry, rz = pose.get(src_name, (0.0, 0.0, 0.0))
        out[b] = (rx, -ry, -rz)
    return out


def mirror_keyframes(keyframes):
    """Mirror an entire [(frame, pose), ...] timeline left <-> right."""
    return [(f, mirror_pose(p)) for f, p in keyframes]


def reset_pose(arm_obj):
    """Zero out all pose bone transforms cleanly."""
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
        pb.scale = Vector((1.0, 1.0, 1.0))


def apply_and_keyframe_pose(arm_obj, pose, frame):
    """Apply pose values (degrees for rotation, meters for Hips_loc) and keyframe."""
    # Biomechanical invariant: human knees never bend forward (LowerLeg rot_x <= 0)
    for knee in ("LowerLeg_L", "LowerLeg_R"):
        kx, ky, kz = pose.get(knee, (0.0, 0.0, 0.0))
        if kx > 0.001:
            raise ValueError(f"Biomechanical violation on {knee} at frame {frame}: rot_x={kx} > 0")

    hx, hy, hz = pose.get("Hips_loc", (0.0, 0.0, 0.0))
    hips_pb = arm_obj.pose.bones["Hips"]
    hips_pb.location = Vector((hx, hy, hz))
    hips_pb.keyframe_insert(data_path="location", frame=frame)

    for b in ANIMATED_BONES:
        rx, ry, rz = pose.get(b, (0.0, 0.0, 0.0))
        pb = arm_obj.pose.bones[b]
        pb.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ")
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)


def set_action_smooth_bezier(action):
    """Set smooth AUTO_CLAMPED Bezier handles on all F-curves (Blender 5.0+ layered Action API)."""
    fcurves = []
    if hasattr(action, "layers"):
        for layer in action.layers:
            for strip in layer.strips:
                if hasattr(strip, "channelbags"):
                    for cb in strip.channelbags:
                        fcurves.extend(cb.fcurves)
    elif hasattr(action, "fcurves"):
        fcurves.extend(action.fcurves)

    for fc in fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"
        fc.update()


def build_cyclic_action(arm_obj, name, frame_count, pose_fn):
    """
    Create a seamlessly looping Action over frames 0..frame_count.
    Evaluates pose_fn(phase) where phase in [0, 1); frame_count reuses phase=0.0
    for exact bit-for-bit start/end closure.
    """
    reset_pose(arm_obj)
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm_obj.animation_data.action = act

    pose_0 = pose_fn(0.0)
    for f in range(frame_count + 1):
        phase = 0.0 if (f == 0 or f == frame_count) else (f / float(frame_count))
        pose = pose_0 if (f == 0 or f == frame_count) else pose_fn(phase)
        apply_and_keyframe_pose(arm_obj, pose, f)

    set_action_smooth_bezier(act)
    act.use_frame_range = True
    act.frame_start = 0.0
    act.frame_end = float(frame_count)
    return act


def build_keyframed_action(arm_obj, name, frame_count, keyframes):
    """Create a multi-beat Action from [(frame, pose), ...] over 0..frame_count."""
    reset_pose(arm_obj)
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm_obj.animation_data.action = act

    # Ensure keyframes are sorted and cover [0, frame_count]
    keyframes = sorted(keyframes, key=lambda item: item[0])
    assert keyframes[0][0] == 0, f"{name}: first keyframe must be 0, got {keyframes[0][0]}"
    assert keyframes[-1][0] == frame_count, f"{name}: last keyframe must be {frame_count}, got {keyframes[-1][0]}"

    for f, pose in keyframes:
        apply_and_keyframe_pose(arm_obj, pose, f)

    set_action_smooth_bezier(act)
    act.use_frame_range = True
    act.frame_start = 0.0
    act.frame_end = float(frame_count)
    return act


# =============================================================================
# 1-4: CYCLIC LOCOMOTION ANIMATIONS (exact periodic biomechanical waves)
# =============================================================================

def pose_idle(t):
    """1. Alert athletic footballer stance: breathing, subtle weight shift, head scan."""
    w1 = 2.0 * math.pi * t
    w2 = 4.0 * math.pi * t
    breath = math.sin(w1)
    shift = math.sin(w1)
    scan = math.sin(w1 - 0.6)
    bounce = math.sin(w2)

    return make_pose({
        "Hips_loc": (0.016 * shift, -0.036 + 0.006 * bounce, 0.0),
        "Hips": (3.0 + 0.8 * breath, 2.0 * shift, 1.8 * shift),
        "Spine": (3.0 - 0.8 * breath, -1.0 * shift, -1.2 * shift),
        "Spine1": (3.0 - 1.2 * breath, -1.0 * shift, -0.6 * shift),
        "Chest": (2.0 - 1.5 * breath, 1.5 * scan, 0.0),
        "Neck": (-2.0 + 0.8 * breath, 4.0 * scan, 0.8 * scan),
        "Head": (-4.0 + 1.0 * breath, 8.5 * scan, 1.5 * scan),
        "Shoulder_L": (1.0 * breath, 0.0, -4.0 + 2.2 * breath),
        "UpperArm_L": (10.0 + 2.5 * shift, 0.0, -56.0 + 2.0 * breath),
        "ForeArm_L": (30.0 + 3.0 * breath, 0.0, 0.0),
        "Shoulder_R": (1.0 * breath, 0.0, 4.0 - 2.2 * breath),
        "UpperArm_R": (10.0 - 2.5 * shift, 0.0, 56.0 - 2.0 * breath),
        "ForeArm_R": (30.0 + 3.0 * breath, 0.0, 0.0),
        "UpperLeg_L": (11.0 + 1.5 * shift, -4.0, 4.5 - 1.2 * shift),
        "LowerLeg_L": (-18.0 - 2.0 * bounce - 2.0 * shift, 0.0, 0.0),
        "Foot_L": (6.5 + 1.2 * bounce, 0.0, 0.0),
        "UpperLeg_R": (11.0 - 1.5 * shift, 4.0, -4.5 - 1.2 * shift),
        "LowerLeg_R": (-18.0 - 2.0 * bounce + 2.0 * shift, 0.0, 0.0),
        "Foot_R": (6.5 + 1.2 * bounce, 0.0, 0.0),
    })


def _gait_leg(phase, hip_fwd, hip_back, knee_swing, knee_stance, foot_dorsi, foot_plantar, abduct_deg=2.5, side_sign=1.0):
    """
    Analytic biomechanical leg curve for walk/jog/sprint.
    phase=0.0: heel strike (leg forward), phase=0.5: toe-off (leg back), phase=0.75: mid-swing knee drive.
    """
    a = 2.0 * math.pi * phase
    c = math.cos(a)
    s = math.sin(a)

    # Thigh swing: forward at phase=0, back at phase=0.5
    thigh_x = 0.5 * (hip_fwd - hip_back) + 0.5 * (hip_fwd + hip_back) * c

    # Knee flexion (ALWAYS <= 0):
    # Main peak during swing (around phase=0.68 -> -sin(a - 0.35)), secondary loading flex during stance (around phase=0.14)
    swing_wave = max(0.0, math.sin(a - 1.15)) ** 1.35
    stance_wave = max(0.0, math.sin(a + 0.55)) ** 2.0 * (1.0 if phase < 0.45 else 0.0)
    # Use smooth periodic Fourier approximation for loading response so it's C-infinity smooth!
    stance_smooth = 0.5 * (1.0 + math.cos(a - 0.85))
    stance_smooth = (stance_smooth ** 3.0)
    knee_x = -(6.0 + knee_swing * swing_wave + knee_stance * stance_smooth)
    knee_x = min(-3.0, knee_x)

    # Foot pitch: dorsiflexed at heel strike (phase~0), plantarflexed at push-off (phase~0.48)
    foot_x = foot_dorsi * max(0.0, math.cos(a - 0.15)) - foot_plantar * max(0.0, -math.cos(a + 0.1))
    toe_x = max(0.0, -foot_x * 0.45)

    return (
        (thigh_x, -side_sign * 2.0, side_sign * abduct_deg),
        (knee_x, 0.0, 0.0),
        (foot_x, 0.0, 0.0),
        (toe_x, 0.0, 0.0),
    )


def pose_walk(t):
    """2. Natural grounded football walk stride (32 frames / 1.07s)."""
    a = 2.0 * math.pi * t
    c = math.cos(a)
    s = math.sin(a)

    ul_l, ll_l, ft_l, to_l = _gait_leg(t, hip_fwd=24.0, hip_back=17.0, knee_swing=44.0, knee_stance=10.0, foot_dorsi=14.0, foot_plantar=18.0, abduct_deg=2.2, side_sign=1.0)
    ul_r, ll_r, ft_r, to_r = _gait_leg((t + 0.5) % 1.0, hip_fwd=24.0, hip_back=17.0, knee_swing=44.0, knee_stance=10.0, foot_dorsi=14.0, foot_plantar=18.0, abduct_deg=2.2, side_sign=-1.0)

    # Double-frequency vertical bob: lowest at double support (t=0, 0.5), highest at mid-stance (t=0.25, 0.75)
    hip_y = -0.028 - 0.022 * math.cos(2.0 * a)
    hip_x = 0.018 * s

    # Pelvis rotates with forward leg (left leg fwd at t=0 -> pelvis twists right -Y; chest counter-twists left +Y)
    pelvis_twist = -6.0 * c
    chest_twist = 8.0 * c
    pelvis_tilt = 3.2 * s

    # Opposite arm swing: left arm swings BACK when left leg is FORWARD (t=0)
    arm_l_x = -20.0 * c + 4.0
    arm_r_x = 20.0 * c + 4.0
    elbow_l_x = 26.0 + 12.0 * max(0.0, -c)
    elbow_r_x = 26.0 + 12.0 * max(0.0, c)

    return make_pose({
        "Hips_loc": (hip_x, hip_y, 0.0),
        "Hips": (3.0, pelvis_twist, pelvis_tilt),
        "Spine": (2.0, -0.35 * pelvis_twist, -0.5 * pelvis_tilt),
        "Spine1": (1.5, 0.45 * chest_twist, -0.3 * pelvis_tilt),
        "Chest": (1.0, 0.55 * chest_twist, 0.0),
        "Neck": (-2.0, -0.4 * chest_twist, 0.0),
        "Head": (-3.0, -0.4 * chest_twist, 0.0),
        "Shoulder_L": (-2.0 * c, 0.0, -4.0),
        "UpperArm_L": (arm_l_x, 0.0, -58.0),
        "ForeArm_L": (elbow_l_x, 0.0, 0.0),
        "Shoulder_R": (2.0 * c, 0.0, 4.0),
        "UpperArm_R": (arm_r_x, 0.0, 58.0),
        "ForeArm_R": (elbow_r_x, 0.0, 0.0),
        "UpperLeg_L": ul_l, "LowerLeg_L": ll_l, "Foot_L": ft_l, "Toe_L": to_l,
        "UpperLeg_R": ul_r, "LowerLeg_R": ll_r, "Foot_R": ft_r, "Toe_R": to_r,
    })


def pose_jog(t):
    """3. Light rhythmic football jog: higher knee lift, 75 deg bent elbows, ~8 deg forward lean."""
    a = 2.0 * math.pi * t
    c = math.cos(a)
    s = math.sin(a)

    ul_l, ll_l, ft_l, to_l = _gait_leg(t, hip_fwd=40.0, hip_back=26.0, knee_swing=72.0, knee_stance=18.0, foot_dorsi=15.0, foot_plantar=24.0, abduct_deg=2.5, side_sign=1.0)
    ul_r, ll_r, ft_r, to_r = _gait_leg((t + 0.5) % 1.0, hip_fwd=40.0, hip_back=26.0, knee_swing=72.0, knee_stance=18.0, foot_dorsi=15.0, foot_plantar=24.0, abduct_deg=2.5, side_sign=-1.0)

    # Springy running flight/absorption bounce
    hip_y = -0.025 + 0.048 * math.sin(2.0 * a - 0.5)
    hip_x = 0.014 * s

    pelvis_twist = -9.5 * c
    chest_twist = 13.0 * c
    pelvis_tilt = 4.0 * s

    arm_l_x = -34.0 * c + 6.0
    arm_r_x = 34.0 * c + 6.0
    elbow_l_x = 74.0 + 14.0 * max(0.0, -c)
    elbow_r_x = 74.0 + 14.0 * max(0.0, c)

    return make_pose({
        "Hips_loc": (hip_x, hip_y, 0.0),
        "Hips": (5.0 + 1.5 * math.cos(2.0 * a), pelvis_twist, pelvis_tilt),
        "Spine": (3.0, -0.3 * pelvis_twist, -0.5 * pelvis_tilt),
        "Spine1": (2.5, 0.45 * chest_twist, -0.3 * pelvis_tilt),
        "Chest": (2.5, 0.55 * chest_twist, 0.0),
        "Neck": (-4.0, -0.4 * chest_twist, 0.0),
        "Head": (-6.0, -0.4 * chest_twist, 0.0),
        "Shoulder_L": (-4.0 * c, 0.0, -3.0),
        "UpperArm_L": (arm_l_x, 0.0, -56.0),
        "ForeArm_L": (elbow_l_x, 0.0, 0.0),
        "Shoulder_R": (4.0 * c, 0.0, 3.0),
        "UpperArm_R": (arm_r_x, 0.0, 56.0),
        "ForeArm_R": (elbow_r_x, 0.0, 0.0),
        "UpperLeg_L": ul_l, "LowerLeg_L": ll_l, "Foot_L": ft_l, "Toe_L": to_l,
        "UpperLeg_R": ul_r, "LowerLeg_R": ll_r, "Foot_R": ft_r, "Toe_R": to_r,
    })


def pose_sprint(t):
    """4. Explosive full-speed sprint: ~20 deg torso lean, +65 deg thigh drive, -105 deg trail knee bend."""
    a = 2.0 * math.pi * t
    c = math.cos(a)
    s = math.sin(a)

    ul_l, ll_l, ft_l, to_l = _gait_leg(t, hip_fwd=65.0, hip_back=42.0, knee_swing=98.0, knee_stance=20.0, foot_dorsi=18.0, foot_plantar=34.0, abduct_deg=2.8, side_sign=1.0)
    ul_r, ll_r, ft_r, to_r = _gait_leg((t + 0.5) % 1.0, hip_fwd=65.0, hip_back=42.0, knee_swing=98.0, knee_stance=20.0, foot_dorsi=18.0, foot_plantar=34.0, abduct_deg=2.8, side_sign=-1.0)

    # Strong dynamic vertical flight arc
    hip_y = -0.040 + 0.072 * math.sin(2.0 * a - 0.45)
    hip_x = 0.016 * s

    # Powerful counter-rotation
    pelvis_twist = -15.0 * c
    chest_twist = 20.0 * c
    pelvis_tilt = 5.5 * s

    # Aggressive fast arm pumping
    arm_l_x = -54.0 * c + 8.0
    arm_r_x = 54.0 * c + 8.0
    elbow_l_x = 84.0 + 18.0 * max(0.0, -c)
    elbow_r_x = 84.0 + 18.0 * max(0.0, c)

    return make_pose({
        "Hips_loc": (hip_x, hip_y, 0.025),
        "Hips": (10.0 + 2.5 * math.cos(2.0 * a), pelvis_twist, pelvis_tilt),
        "Spine": (6.0, -0.25 * pelvis_twist, -0.45 * pelvis_tilt),
        "Spine1": (6.0, 0.45 * chest_twist, -0.35 * pelvis_tilt),
        "Chest": (5.0, 0.55 * chest_twist, 0.0),
        "Neck": (-8.0, -0.45 * chest_twist, 0.0),
        "Head": (-14.0, -0.45 * chest_twist, 0.0),
        "Shoulder_L": (-7.0 * c, 0.0, -2.0),
        "UpperArm_L": (arm_l_x, 0.0, -52.0),
        "ForeArm_L": (elbow_l_x, 0.0, 0.0),
        "Shoulder_R": (7.0 * c, 0.0, 2.0),
        "UpperArm_R": (arm_r_x, 0.0, 52.0),
        "ForeArm_R": (elbow_r_x, 0.0, 0.0),
        "UpperLeg_L": ul_l, "LowerLeg_L": ll_l, "Foot_L": ft_l, "Toe_L": to_l,
        "UpperLeg_R": ul_r, "LowerLeg_R": ll_r, "Foot_R": ft_r, "Toe_R": to_r,
    })


# =============================================================================
# 5-6: SHARP ATHLETIC CUTS (turn_left & mirrored turn_right)
# =============================================================================

def keyframes_turn_left():
    """5. Sharp cut to the left (+X): plant right foot, drop hips, lean left (-rot_z), twist left (+rot_y)."""
    return [
        (0, make_pose({
            "Hips_loc": (0.0, -0.04, 0.0),
            "Hips": (8.0, 0.0, 0.0),
            "Spine": (5.0, 0.0, 0.0),
            "Chest": (4.0, 0.0, 0.0),
            "Head": (-10.0, 6.0, 0.0),
            "UpperArm_L": (-20.0, 0.0, -54.0), "ForeArm_L": (65.0, 0.0, 0.0),
            "UpperArm_R": (25.0, 0.0, 54.0),   "ForeArm_R": (72.0, 0.0, 0.0),
            "UpperLeg_L": (24.0, 0.0, 4.0),    "LowerLeg_L": (-28.0, 0.0, 0.0),
            "UpperLeg_R": (-10.0, 0.0, -4.0),  "LowerLeg_R": (-38.0, 0.0, 0.0),
        })),
        # Frame 6: Hard deceleration plant on outside (right) foot, hips drop low & shift left
        (6, make_pose({
            "Hips_loc": (0.06, -0.18, 0.02),
            "Hips": (12.0, 14.0, -14.0),
            "Spine": (8.0, 8.0, -8.0),
            "Spine1": (6.0, 8.0, -6.0),
            "Chest": (5.0, 10.0, -5.0),
            "Neck": (-6.0, 10.0, 4.0),
            "Head": (-10.0, 16.0, 6.0),
            "UpperArm_L": (-18.0, 0.0, -34.0), "ForeArm_L": (62.0, 0.0, 0.0),
            "UpperArm_R": (36.0, 0.0, 42.0),   "ForeArm_R": (78.0, 0.0, 0.0),
            "UpperLeg_R": (40.0, 8.0, -24.0),  "LowerLeg_R": (-56.0, 0.0, 0.0), "Foot_R": (16.0, 0.0, 0.0),
            "UpperLeg_L": (28.0, -16.0, 16.0), "LowerLeg_L": (-48.0, 0.0, 0.0), "Foot_L": (10.0, 0.0, 0.0),
        })),
        # Frame 12: Explosive lateral push-off from right leg, leaning hard into left turn
        (12, make_pose({
            "Hips_loc": (0.14, -0.11, 0.04),
            "Hips": (14.0, 28.0, -18.0),
            "Spine": (8.0, 10.0, -8.0),
            "Spine1": (7.0, 8.0, -6.0),
            "Chest": (6.0, 10.0, -4.0),
            "Neck": (-8.0, 8.0, 6.0),
            "Head": (-12.0, 12.0, 8.0),
            "UpperArm_L": (34.0, 0.0, -44.0),  "ForeArm_L": (80.0, 0.0, 0.0),
            "UpperArm_R": (-26.0, 0.0, 38.0),  "ForeArm_R": (64.0, 0.0, 0.0),
            "UpperLeg_R": (-22.0, 10.0, -18.0), "LowerLeg_R": (-16.0, 0.0, 0.0), "Foot_R": (-26.0, 0.0, 0.0),
            "UpperLeg_L": (54.0, -14.0, 14.0),  "LowerLeg_L": (-64.0, 0.0, 0.0), "Foot_L": (14.0, 0.0, 0.0),
        })),
        # Frame 17: Driving out of the cut on left leg
        (17, make_pose({
            "Hips_loc": (0.06, -0.05, 0.02),
            "Hips": (10.0, 12.0, -7.0),
            "Spine": (5.0, 5.0, -3.0),
            "Chest": (4.0, 5.0, -2.0),
            "Head": (-8.0, 6.0, 3.0),
            "UpperArm_L": (18.0, 0.0, -52.0), "ForeArm_L": (66.0, 0.0, 0.0),
            "UpperArm_R": (-12.0, 0.0, 52.0), "ForeArm_R": (58.0, 0.0, 0.0),
            "UpperLeg_L": (26.0, -6.0, 6.0),  "LowerLeg_L": (-34.0, 0.0, 0.0),
            "UpperLeg_R": (10.0, 4.0, -6.0),  "LowerLeg_R": (-54.0, 0.0, 0.0),
        })),
        (22, make_pose()),
    ]


# =============================================================================
# 7-12: MATCH ACTION ANIMATIONS
# =============================================================================

def keyframes_pass_short():
    """7. Crisp inside-of-right-foot pass (24 frames / 0.80s)."""
    return [
        (0, make_pose()),
        # Frame 6: Plant left foot forward firmly, open right hip outward (+rot_y) & wind right leg back
        (6, make_pose({
            "Hips_loc": (0.04, -0.08, 0.04),
            "Hips": (6.0, -10.0, -5.0),
            "Spine": (5.0, -6.0, -3.0),
            "Spine1": (5.0, -4.0, -2.0),
            "Chest": (4.0, 4.0, -2.0),
            "Neck": (4.0, 6.0, 2.0),
            "Head": (12.0, 8.0, 3.0),  # Eyes down on ball
            "UpperArm_L": (14.0, 0.0, -32.0),  "ForeArm_L": (34.0, 0.0, 0.0),
            "UpperArm_R": (-16.0, 0.0, 44.0),  "ForeArm_R": (42.0, 0.0, 0.0),
            "UpperLeg_L": (28.0, -6.0, 6.0),   "LowerLeg_L": (-32.0, 0.0, 0.0), "Foot_L": (8.0, 0.0, 0.0),
            "UpperLeg_R": (-30.0, 28.0, -10.0), "LowerLeg_R": (-58.0, 0.0, 0.0), "Foot_R": (10.0, 18.0, 0.0),
        })),
        # Frame 11: Crisp inside-of-foot contact! Right hip externally rotated, ankle locked
        (11, make_pose({
            "Hips_loc": (0.05, -0.07, 0.07),
            "Hips": (5.0, 8.0, -6.0),
            "Spine": (4.0, 4.0, -3.0),
            "Spine1": (4.0, 2.0, -2.0),
            "Chest": (3.0, -8.0, -2.0),
            "Neck": (2.0, -4.0, 2.0),
            "Head": (8.0, -4.0, 2.0),
            "UpperArm_L": (-14.0, 0.0, -26.0), "ForeArm_L": (28.0, 0.0, 0.0),
            "UpperArm_R": (24.0, 0.0, 48.0),   "ForeArm_R": (46.0, 0.0, 0.0),
            "UpperLeg_L": (22.0, -6.0, 6.0),   "LowerLeg_L": (-26.0, 0.0, 0.0), "Foot_L": (6.0, 0.0, 0.0),
            "UpperLeg_R": (36.0, 40.0, -6.0),  "LowerLeg_R": (-12.0, 0.0, 0.0), "Foot_R": (14.0, 24.0, 0.0),
        })),
        # Frame 16: Smooth follow-through across body
        (16, make_pose({
            "Hips_loc": (0.03, -0.05, 0.06),
            "Hips": (3.0, 14.0, -4.0),
            "Spine": (3.0, 4.0, -2.0),
            "Chest": (2.0, -6.0, 0.0),
            "Head": (-2.0, -6.0, 0.0),
            "UpperArm_L": (-20.0, 0.0, -34.0), "ForeArm_L": (32.0, 0.0, 0.0),
            "UpperArm_R": (20.0, 0.0, 50.0),   "ForeArm_R": (40.0, 0.0, 0.0),
            "UpperLeg_L": (14.0, -4.0, 4.0),   "LowerLeg_L": (-18.0, 0.0, 0.0), "Foot_L": (4.0, 0.0, 0.0),
            "UpperLeg_R": (46.0, 26.0, 6.0),   "LowerLeg_R": (-24.0, 0.0, 0.0), "Foot_R": (6.0, 14.0, 0.0),
        })),
        (24, make_pose()),
    ]


def keyframes_shoot_power():
    """8. Explosive instep power shot (30 frames / 1.00s): deep windup (-55 thigh, -105 knee), explosive +70 whip."""
    return [
        (0, make_pose()),
        # Frame 7: Aggressive plant on left foot, deep right thigh windup & strong torso counter-twist
        (7, make_pose({
            "Hips_loc": (0.06, -0.11, 0.05),
            "Hips": (8.0, -24.0, -8.0),
            "Spine": (6.0, -10.0, -4.0),
            "Spine1": (6.0, -8.0, -4.0),
            "Chest": (6.0, -6.0, -4.0),
            "Neck": (4.0, 16.0, 4.0),
            "Head": (12.0, 20.0, 6.0),
            "Shoulder_L": (6.0, 0.0, 4.0),
            "UpperArm_L": (42.0, 0.0, -22.0),  "ForeArm_L": (48.0, 0.0, 0.0),
            "Shoulder_R": (-6.0, 0.0, 4.0),
            "UpperArm_R": (-34.0, 0.0, 38.0),  "ForeArm_R": (62.0, 0.0, 0.0),
            "UpperLeg_L": (34.0, -8.0, 8.0),   "LowerLeg_L": (-40.0, 0.0, 0.0), "Foot_L": (10.0, 0.0, 0.0),
            "UpperLeg_R": (-55.0, 10.0, -8.0), "LowerLeg_R": (-105.0, 0.0, 0.0), "Foot_R": (-32.0, 0.0, 0.0),
        })),
        # Frame 12: Hip snaps forward first (whip lag: thigh accelerates forward while knee still cocked)
        (12, make_pose({
            "Hips_loc": (0.08, -0.09, 0.10),
            "Hips": (7.0, 4.0, -11.0),
            "Spine": (6.0, 4.0, -5.0),
            "Spine1": (6.0, 4.0, -4.0),
            "Chest": (6.0, -10.0, -4.0),
            "Neck": (4.0, 4.0, 5.0),
            "Head": (14.0, 4.0, 6.0),
            "UpperArm_L": (-10.0, 0.0, -14.0), "ForeArm_L": (34.0, 0.0, 0.0),
            "UpperArm_R": (20.0, 0.0, 44.0),   "ForeArm_R": (68.0, 0.0, 0.0),
            "UpperLeg_L": (26.0, -8.0, 10.0),  "LowerLeg_L": (-30.0, 0.0, 0.0), "Foot_L": (6.0, 0.0, 0.0),
            "UpperLeg_R": (22.0, 6.0, -4.0),   "LowerLeg_R": (-78.0, 0.0, 0.0), "Foot_R": (-38.0, 0.0, 0.0),
        })),
        # Frame 16: IMPACT + EXPLOSIVE FOLLOW-THROUGH (+70 thigh, foot plantarflexed -35, left arm sweeps back)
        (16, make_pose({
            "Hips_loc": (0.06, -0.02, 0.14),
            "Hips": (-4.0, 26.0, -12.0),
            "Spine": (-3.0, 8.0, -4.0),
            "Spine1": (-2.0, 4.0, -3.0),
            "Chest": (2.0, -16.0, -2.0),
            "Neck": (2.0, -10.0, 4.0),
            "Head": (4.0, -10.0, 4.0),
            "UpperArm_L": (-48.0, 0.0, -18.0), "ForeArm_L": (26.0, 0.0, 0.0),
            "UpperArm_R": (46.0, 0.0, 42.0),   "ForeArm_R": (64.0, 0.0, 0.0),
            "UpperLeg_L": (8.0, -8.0, 10.0),   "LowerLeg_L": (-14.0, 0.0, 0.0), "Foot_L": (-12.0, 0.0, 0.0),
            "UpperLeg_R": (70.0, -8.0, 8.0),   "LowerLeg_R": (-6.0, 0.0, 0.0),  "Foot_R": (-35.0, 0.0, 0.0), "Toe_R": (-14.0, 0.0, 0.0),
        })),
        # Frame 22: High follow-through settling into landing stride
        (22, make_pose({
            "Hips_loc": (0.02, -0.06, 0.08),
            "Hips": (2.0, 18.0, -6.0),
            "Spine": (2.0, 6.0, -2.0),
            "Chest": (2.0, -8.0, 0.0),
            "Head": (-4.0, -8.0, 0.0),
            "UpperArm_L": (-28.0, 0.0, -36.0), "ForeArm_L": (32.0, 0.0, 0.0),
            "UpperArm_R": (26.0, 0.0, 48.0),   "ForeArm_R": (48.0, 0.0, 0.0),
            "UpperLeg_L": (-8.0, -4.0, 4.0),   "LowerLeg_L": (-36.0, 0.0, 0.0),
            "UpperLeg_R": (42.0, 0.0, 4.0),    "LowerLeg_R": (-38.0, 0.0, 0.0), "Foot_R": (-10.0, 0.0, 0.0),
        })),
        (30, make_pose()),
    ]


def keyframes_cross_corner():
    """9. Angled run-up lofted cross/corner kick (32 frames / 1.07s): tilted torso left (-rot_z) to get under ball."""
    return [
        (0, make_pose()),
        # Frame 8: Angled plant on left foot, body opens and leans strongly left (-rot_z) to whip under the ball
        (8, make_pose({
            "Hips_loc": (0.08, -0.12, 0.04),
            "Hips": (4.0, -20.0, -18.0),
            "Spine": (2.0, -8.0, -10.0),
            "Spine1": (2.0, -6.0, -8.0),
            "Chest": (2.0, -4.0, -6.0),
            "Neck": (2.0, 12.0, 10.0),
            "Head": (10.0, 16.0, 14.0),
            "UpperArm_L": (22.0, 0.0, -14.0),  "ForeArm_L": (32.0, 0.0, 0.0),
            "UpperArm_R": (-28.0, 0.0, 32.0),  "ForeArm_R": (54.0, 0.0, 0.0),
            "UpperLeg_L": (32.0, -10.0, 16.0), "LowerLeg_L": (-40.0, 0.0, 0.0), "Foot_L": (12.0, 0.0, 0.0),
            "UpperLeg_R": (-42.0, 18.0, -18.0), "LowerLeg_R": (-88.0, 0.0, 0.0), "Foot_R": (-24.0, 12.0, 0.0),
        })),
        # Frame 15: Sweeping lofted strike across the body (strong -rot_z torso lean + curved right leg arc)
        (15, make_pose({
            "Hips_loc": (0.12, -0.08, 0.10),
            "Hips": (-4.0, 14.0, -24.0),
            "Spine": (-4.0, 6.0, -10.0),
            "Spine1": (-3.0, 4.0, -8.0),
            "Chest": (-2.0, -12.0, -6.0),
            "Neck": (2.0, -4.0, 12.0),
            "Head": (6.0, -4.0, 14.0),
            "UpperArm_L": (-28.0, 0.0, -6.0),  "ForeArm_L": (22.0, 0.0, 0.0),
            "UpperArm_R": (36.0, 0.0, 34.0),   "ForeArm_R": (50.0, 0.0, 0.0),
            "UpperLeg_L": (18.0, -12.0, 20.0), "LowerLeg_L": (-24.0, 0.0, 0.0), "Foot_L": (6.0, 0.0, 0.0),
            "UpperLeg_R": (56.0, 22.0, 18.0),  "LowerLeg_R": (-10.0, 0.0, 0.0), "Foot_R": (-26.0, 20.0, 0.0),
        })),
        # Frame 22: Sweeping extended cross-body follow-through
        (22, make_pose({
            "Hips_loc": (0.06, -0.04, 0.08),
            "Hips": (-2.0, 30.0, -12.0),
            "Spine": (0.0, 8.0, -4.0),
            "Chest": (2.0, -10.0, -2.0),
            "Head": (-4.0, -14.0, 6.0),
            "UpperArm_L": (-36.0, 0.0, -22.0), "ForeArm_L": (28.0, 0.0, 0.0),
            "UpperArm_R": (42.0, 0.0, 44.0),   "ForeArm_R": (56.0, 0.0, 0.0),
            "UpperLeg_L": (6.0, -6.0, 8.0),    "LowerLeg_L": (-16.0, 0.0, 0.0),
            "UpperLeg_R": (64.0, 10.0, 24.0),  "LowerLeg_R": (-22.0, 0.0, 0.0), "Foot_R": (-18.0, 10.0, 0.0),
        })),
        (32, make_pose()),
    ]


def keyframes_throw_in():
    """10. Legal football throw-in (36 frames / 1.20s): both feet planted, arms overhead behind head, arch back -22 -> whip +25."""
    return [
        (0, make_pose()),
        # Frame 10: Plant both feet (staggered athletic base), raise both arms overhead behind head, arch back -22 deg
        (10, make_pose({
            "Hips_loc": (0.0, -0.04, -0.03),
            "Hips": (-4.0, 0.0, 0.0),
            "Spine": (-7.0, 0.0, 0.0),
            "Spine1": (-8.0, 0.0, 0.0),
            "Chest": (-7.0, 0.0, 0.0),
            "Neck": (-4.0, 0.0, 0.0),
            "Head": (10.0, 0.0, 0.0),  # Keep eyes on target forward
            "Shoulder_L": (0.0, 0.0, 14.0),
            "UpperArm_L": (-18.0, 0.0, 94.0),  "ForeArm_L": (0.0, 0.0, 12.0),  "Hand_L": (0.0, 0.0, 8.0),
            "Shoulder_R": (0.0, 0.0, -14.0),
            "UpperArm_R": (-18.0, 0.0, -94.0), "ForeArm_R": (0.0, 0.0, -12.0), "Hand_R": (0.0, 0.0, -8.0),
            "UpperLeg_L": (18.0, -4.0, 5.0),   "LowerLeg_L": (-22.0, 0.0, 0.0), "Foot_L": (6.0, 0.0, 0.0),
            "UpperLeg_R": (-14.0, 4.0, -5.0),  "LowerLeg_R": (-14.0, 0.0, 0.0), "Foot_R": (-12.0, 0.0, 0.0),
        })),
        # Frame 15: Peak loaded back-arch right before whip
        (15, make_pose({
            "Hips_loc": (0.0, -0.05, -0.04),
            "Hips": (-5.0, 0.0, 0.0),
            "Spine": (-8.0, 0.0, 0.0),
            "Spine1": (-9.0, 0.0, 0.0),
            "Chest": (-8.0, 0.0, 0.0),
            "Neck": (-4.0, 0.0, 0.0),
            "Head": (12.0, 0.0, 0.0),
            "Shoulder_L": (-4.0, 0.0, 14.0),
            "UpperArm_L": (-24.0, 0.0, 90.0),  "ForeArm_L": (0.0, 0.0, 8.0),   "Hand_L": (0.0, 0.0, 6.0),
            "Shoulder_R": (-4.0, 0.0, -14.0),
            "UpperArm_R": (-24.0, 0.0, -90.0), "ForeArm_R": (0.0, 0.0, -8.0),  "Hand_R": (0.0, 0.0, -6.0),
            "UpperLeg_L": (20.0, -4.0, 5.0),   "LowerLeg_L": (-26.0, 0.0, 0.0), "Foot_L": (6.0, 0.0, 0.0),
            "UpperLeg_R": (-16.0, 4.0, -5.0),  "LowerLeg_R": (-16.0, 0.0, 0.0), "Foot_R": (-14.0, 0.0, 0.0),
        })),
        # Frame 21: Explosive forward torso whip (+25 deg total) and full arm release overhead-forward!
        (21, make_pose({
            "Hips_loc": (0.0, -0.06, 0.07),
            "Hips": (7.0, 0.0, 0.0),
            "Spine": (8.0, 0.0, 0.0),
            "Spine1": (9.0, 0.0, 0.0),
            "Chest": (8.0, 0.0, 0.0),
            "Neck": (-8.0, 0.0, 0.0),
            "Head": (-14.0, 0.0, 0.0),
            "Shoulder_L": (10.0, 0.0, 6.0),
            "UpperArm_L": (76.0, 0.0, 12.0),   "ForeArm_L": (10.0, 0.0, 0.0),  "Hand_L": (-10.0, 0.0, 0.0),
            "Shoulder_R": (10.0, 0.0, -6.0),
            "UpperArm_R": (76.0, 0.0, -12.0),  "ForeArm_R": (10.0, 0.0, 0.0),  "Hand_R": (-10.0, 0.0, 0.0),
            "UpperLeg_L": (26.0, -4.0, 5.0),   "LowerLeg_L": (-34.0, 0.0, 0.0), "Foot_L": (8.0, 0.0, 0.0),
            "UpperLeg_R": (-18.0, 4.0, -5.0),  "LowerLeg_R": (-12.0, 0.0, 0.0), "Foot_R": (-24.0, 0.0, 0.0),  # Trailing toe on ground (legal!)
        })),
        # Frame 27: Follow-through arms lowering smoothly
        (27, make_pose({
            "Hips_loc": (0.0, -0.05, 0.04),
            "Hips": (6.0, 0.0, 0.0),
            "Spine": (6.0, 0.0, 0.0),
            "Spine1": (5.0, 0.0, 0.0),
            "Chest": (4.0, 0.0, 0.0),
            "Head": (-10.0, 0.0, 0.0),
            "UpperArm_L": (42.0, 0.0, -34.0),  "ForeArm_L": (24.0, 0.0, 0.0),
            "UpperArm_R": (42.0, 0.0, 34.0),   "ForeArm_R": (24.0, 0.0, 0.0),
            "UpperLeg_L": (16.0, -4.0, 4.0),   "LowerLeg_L": (-24.0, 0.0, 0.0),
            "UpperLeg_R": (-6.0, 4.0, -4.0),   "LowerLeg_R": (-16.0, 0.0, 0.0),
        })),
        (36, make_pose()),
    ]


def keyframes_tackle_slide():
    """11. Dynamic slide tackle (36 frames / 1.20s): drop hips (-0.62), recline (-48), sweep right leg, tuck left knee, push up."""
    return [
        (0, make_pose()),
        # Frame 6: Low launch plunge into slide
        (6, make_pose({
            "Hips_loc": (0.03, -0.34, 0.06),
            "Hips": (-16.0, 8.0, -10.0),
            "Spine": (-6.0, 4.0, -4.0),
            "Spine1": (4.0, 0.0, 0.0),
            "Chest": (8.0, -6.0, 4.0),
            "Head": (18.0, -4.0, 6.0),
            "UpperArm_L": (-10.0, 0.0, -42.0), "ForeArm_L": (36.0, 0.0, 0.0),
            "UpperArm_R": (26.0, 0.0, 26.0),   "ForeArm_R": (42.0, 0.0, 0.0),
            "UpperLeg_L": (42.0, -14.0, 14.0), "LowerLeg_L": (-78.0, 0.0, 0.0), "Foot_L": (-16.0, 0.0, 0.0),
            "UpperLeg_R": (56.0, 6.0, -6.0),   "LowerLeg_R": (-28.0, 0.0, 0.0), "Foot_R": (14.0, 0.0, 0.0),
        })),
        # Frame 12: Full turf slide — hips at -0.62, torso reclined -48, right leg extended straight sweeping forward, left tucked -95
        (12, make_pose({
            "Hips_loc": (0.06, -0.62, 0.14),
            "Hips": (-48.0, 14.0, -18.0),
            "Spine": (4.0, 2.0, 4.0),
            "Spine1": (8.0, 0.0, 6.0),
            "Chest": (10.0, -6.0, 6.0),
            "Neck": (12.0, -4.0, 4.0),
            "Head": (24.0, -6.0, 6.0),  # Chin tucked watching ball
            # Left arm bracing near turf, right arm balancing high
            "UpperArm_L": (-28.0, 0.0, -40.0), "ForeArm_L": (18.0, 0.0, 0.0), "Hand_L": (24.0, 0.0, 0.0),
            "UpperArm_R": (24.0, 0.0, 14.0),   "ForeArm_R": (36.0, 0.0, 0.0),
            # Right leg sweeping forward (parent Hips=-48 + UpperLeg_R=+42 -> ~90 deg forward along turf!)
            "UpperLeg_R": (42.0, 8.0, -4.0),   "LowerLeg_R": (-8.0, 0.0, 0.0),  "Foot_R": (20.0, 14.0, 0.0),
            # Left leg tucked flat sideways along the turf (above ground Z > 0!)
            "UpperLeg_L": (12.0, 68.0, 56.0),  "LowerLeg_L": (-95.0, 0.0, 0.0), "Foot_L": (-18.0, 0.0, 0.0),
        })),
        # Frame 20: Holding full slide sweep across the ball
        (20, make_pose({
            "Hips_loc": (0.06, -0.62, 0.16),
            "Hips": (-44.0, 20.0, -16.0),
            "Spine": (6.0, 2.0, 4.0),
            "Spine1": (10.0, 0.0, 6.0),
            "Chest": (12.0, -8.0, 6.0),
            "Neck": (12.0, -6.0, 4.0),
            "Head": (22.0, -8.0, 6.0),
            "UpperArm_L": (-22.0, 0.0, -44.0), "ForeArm_L": (26.0, 0.0, 0.0),
            "UpperArm_R": (34.0, 0.0, 26.0),   "ForeArm_R": (46.0, 0.0, 0.0),
            "UpperLeg_R": (50.0, 14.0, 8.0),   "LowerLeg_R": (-14.0, 0.0, 0.0), "Foot_R": (16.0, 18.0, 0.0),
            "UpperLeg_L": (16.0, 68.0, 56.0),  "LowerLeg_L": (-95.0, 0.0, 0.0), "Foot_L": (-16.0, 0.0, 0.0),
        })),
        # Frame 28: Athletic push-up recovery onto bent knees/feet
        (28, make_pose({
            "Hips_loc": (0.02, -0.30, 0.05),
            "Hips": (18.0, 6.0, -4.0),
            "Spine": (10.0, 0.0, 0.0),
            "Spine1": (8.0, 0.0, 0.0),
            "Chest": (6.0, 0.0, 0.0),
            "Head": (-18.0, 0.0, 0.0),
            "UpperArm_L": (28.0, 0.0, -48.0),  "ForeArm_L": (42.0, 0.0, 0.0),
            "UpperArm_R": (18.0, 0.0, 48.0),   "ForeArm_R": (46.0, 0.0, 0.0),
            "UpperLeg_L": (56.0, -6.0, 8.0),   "LowerLeg_L": (-86.0, 0.0, 0.0), "Foot_L": (20.0, 0.0, 0.0),
            "UpperLeg_R": (42.0, 6.0, -8.0),   "LowerLeg_R": (-68.0, 0.0, 0.0), "Foot_R": (16.0, 0.0, 0.0),
        })),
        (36, make_pose()),
    ]


def keyframes_header_jump():
    """12. Explosive vertical header (32 frames / 1.07s): crouch (-0.22), leap (+0.52), cock back, violent snap (+32 torso, +35 head)."""
    return [
        (0, make_pose()),
        # Frame 6: Deep preparatory crouch (-0.22m) with arms swung back to load vertical jump
        (6, make_pose({
            "Hips_loc": (0.0, -0.22, -0.02),
            "Hips": (16.0, 0.0, 0.0),
            "Spine": (8.0, 0.0, 0.0),
            "Spine1": (6.0, 0.0, 0.0),
            "Chest": (6.0, 0.0, 0.0),
            "Neck": (-10.0, 0.0, 0.0),
            "Head": (-18.0, 0.0, 0.0),  # Eyes tracking high incoming cross
            "UpperArm_L": (-36.0, 0.0, -46.0), "ForeArm_L": (48.0, 0.0, 0.0),
            "UpperArm_R": (-36.0, 0.0, 46.0),  "ForeArm_R": (48.0, 0.0, 0.0),
            "UpperLeg_L": (48.0, -4.0, 6.0),   "LowerLeg_L": (-76.0, 0.0, 0.0), "Foot_L": (22.0, 0.0, 0.0),
            "UpperLeg_R": (48.0, 4.0, -6.0),   "LowerLeg_R": (-76.0, 0.0, 0.0), "Foot_R": (22.0, 0.0, 0.0),
        })),
        # Frame 12: Explosive takeoff climbing toward apex — torso & neck cock BACK like a bow!
        (12, make_pose({
            "Hips_loc": (0.0, 0.36, 0.02),
            "Hips": (-8.0, 0.0, 0.0),
            "Spine": (-8.0, 0.0, 0.0),
            "Spine1": (-8.0, 0.0, 0.0),
            "Chest": (-8.0, 0.0, 0.0),
            "Neck": (-8.0, 0.0, 0.0),
            "Head": (-16.0, 0.0, 0.0),
            "Shoulder_L": (0.0, 0.0, 8.0),
            "UpperArm_L": (24.0, 0.0, -10.0),  "ForeArm_L": (64.0, 0.0, 0.0),
            "Shoulder_R": (0.0, 0.0, -8.0),
            "UpperArm_R": (24.0, 0.0, 10.0),   "ForeArm_R": (64.0, 0.0, 0.0),
            "UpperLeg_L": (-16.0, 0.0, 6.0),   "LowerLeg_L": (-48.0, 0.0, 0.0), "Foot_L": (-28.0, 0.0, 0.0),
            "UpperLeg_R": (-10.0, 0.0, -6.0),  "LowerLeg_R": (-42.0, 0.0, 0.0), "Foot_R": (-28.0, 0.0, 0.0),
        })),
        # Frame 16: APEX (+0.52m) — VIOLENT FORWARD SNAP of chest & head (+32 torso, +35 head), tucked legs!
        (16, make_pose({
            "Hips_loc": (0.0, 0.52, 0.06),
            "Hips": (6.0, 0.0, 0.0),
            "Spine": (8.0, 0.0, 0.0),
            "Spine1": (10.0, 0.0, 0.0),
            "Chest": (14.0, 0.0, 0.0),
            "Neck": (12.0, 0.0, 0.0),
            "Head": (35.0, 0.0, 0.0),
            "UpperArm_L": (-28.0, 0.0, -18.0), "ForeArm_L": (54.0, 0.0, 0.0),
            "UpperArm_R": (-28.0, 0.0, 18.0),  "ForeArm_R": (54.0, 0.0, 0.0),
            "UpperLeg_L": (34.0, -4.0, 8.0),   "LowerLeg_L": (-64.0, 0.0, 0.0), "Foot_L": (-18.0, 0.0, 0.0),
            "UpperLeg_R": (26.0, 4.0, -8.0),   "LowerLeg_R": (-56.0, 0.0, 0.0), "Foot_R": (-18.0, 0.0, 0.0),
        })),
        # Frame 24: Cushioned bent-knee landing
        (24, make_pose({
            "Hips_loc": (0.0, -0.18, 0.04),
            "Hips": (12.0, 0.0, 0.0),
            "Spine": (6.0, 0.0, 0.0),
            "Spine1": (5.0, 0.0, 0.0),
            "Chest": (4.0, 0.0, 0.0),
            "Head": (-10.0, 0.0, 0.0),
            "UpperArm_L": (18.0, 0.0, -34.0),  "ForeArm_L": (42.0, 0.0, 0.0),
            "UpperArm_R": (18.0, 0.0, 34.0),   "ForeArm_R": (42.0, 0.0, 0.0),
            "UpperLeg_L": (42.0, -4.0, 6.0),   "LowerLeg_L": (-66.0, 0.0, 0.0), "Foot_L": (18.0, 0.0, 0.0),
            "UpperLeg_R": (42.0, 4.0, -6.0),   "LowerLeg_R": (-66.0, 0.0, 0.0), "Foot_R": (18.0, 0.0, 0.0),
        })),
        (32, make_pose()),
    ]


# =============================================================================
# 13-15: GOALKEEPER ANIMATIONS
# =============================================================================

def keyframes_gk_save_dive_left():
    """13. Heroic GK full-stretch dive left (+X): crouch -> launch (dx=+0.75, dy=+0.20, -78 tilt) -> cushioned landing (-0.65)."""
    gk_ready = make_pose({
        "Hips_loc": (0.0, -0.10, 0.0),
        "Hips": (10.0, 0.0, 0.0),
        "Spine": (6.0, 0.0, 0.0),
        "Spine1": (6.0, 0.0, 0.0),
        "Chest": (4.0, 0.0, 0.0),
        "Head": (-16.0, 0.0, 0.0),
        "UpperArm_L": (34.0, 0.0, -38.0), "ForeArm_L": (56.0, 0.0, 0.0),
        "UpperArm_R": (34.0, 0.0, 38.0),  "ForeArm_R": (56.0, 0.0, 0.0),
        "UpperLeg_L": (30.0, -8.0, 12.0), "LowerLeg_L": (-46.0, 0.0, 0.0), "Foot_L": (14.0, 0.0, 0.0),
        "UpperLeg_R": (30.0, 8.0, -12.0), "LowerLeg_R": (-46.0, 0.0, 0.0), "Foot_R": (14.0, 0.0, 0.0),
    })
    return [
        (0, gk_ready),
        # Frame 5: Explosive side-step crouch loading left leg to spring toward +X
        (5, make_pose({
            "Hips_loc": (0.18, -0.22, 0.04),
            "Hips": (12.0, 6.0, -22.0),
            "Spine": (6.0, 4.0, -8.0),
            "Spine1": (5.0, 4.0, -6.0),
            "Chest": (4.0, 4.0, -4.0),
            "Head": (-14.0, 12.0, 18.0),
            "UpperArm_L": (26.0, 0.0, 28.0),   "ForeArm_L": (38.0, 0.0, 0.0),
            "UpperArm_R": (34.0, 0.0, -18.0),  "ForeArm_R": (46.0, 0.0, 0.0),
            "UpperLeg_L": (46.0, -10.0, 18.0), "LowerLeg_L": (-74.0, 0.0, 0.0), "Foot_L": (20.0, 0.0, 0.0),
            "UpperLeg_R": (32.0, 8.0, -22.0),  "LowerLeg_R": (-52.0, 0.0, 0.0), "Foot_R": (12.0, 0.0, 0.0),
        })),
        # Frame 13: FULL HORIZONTAL STRETCH IN MID-AIR (+X corner fingertip save!)
        (13, make_pose({
            "Hips_loc": (0.75, 0.20, 0.14),
            "Hips": (6.0, 8.0, -78.0),
            "Spine": (2.0, 4.0, -4.0),
            "Spine1": (2.0, 2.0, -3.0),
            "Chest": (2.0, 2.0, -2.0),
            "Neck": (-4.0, 0.0, 6.0),
            "Head": (-10.0, 4.0, 10.0),
            # Both arms stretched overhead along torso axis -> directly toward +X!
            "Shoulder_L": (4.0, 0.0, 18.0),
            "UpperArm_L": (12.0, 0.0, 106.0),  "ForeArm_L": (8.0, 0.0, 0.0),   "Hand_L": (-6.0, 0.0, 0.0),
            "Shoulder_R": (4.0, 0.0, -18.0),
            "UpperArm_R": (12.0, 0.0, -106.0), "ForeArm_R": (8.0, 0.0, 0.0),   "Hand_R": (-6.0, 0.0, 0.0),
            # Dynamic trailing legs
            "UpperLeg_L": (-14.0, 0.0, -6.0),  "LowerLeg_L": (-24.0, 0.0, 0.0), "Foot_L": (-28.0, 0.0, 0.0),
            "UpperLeg_R": (12.0, 0.0, 10.0),   "LowerLeg_R": (-38.0, 0.0, 0.0), "Foot_R": (-28.0, 0.0, 0.0),
        })),
        # Frame 21: Cushioned side landing on turf (-0.65m), arms tucking ball securely into chest
        (21, make_pose({
            "Hips_loc": (0.92, -0.65, 0.16),
            "Hips": (10.0, 10.0, -84.0),
            "Spine": (8.0, 4.0, 4.0),
            "Spine1": (8.0, 2.0, 4.0),
            "Chest": (8.0, 0.0, 4.0),
            "Neck": (6.0, 0.0, 10.0),
            "Head": (10.0, 0.0, 14.0),
            "UpperArm_L": (46.0, 0.0, -34.0),  "ForeArm_L": (88.0, 0.0, 18.0),
            "UpperArm_R": (46.0, 0.0, 34.0),   "ForeArm_R": (88.0, 0.0, -18.0),
            "UpperLeg_L": (42.0, 0.0, 6.0),    "LowerLeg_L": (-86.0, 0.0, 0.0), "Foot_L": (-14.0, 0.0, 0.0),
            "UpperLeg_R": (54.0, 0.0, 12.0),   "LowerLeg_R": (-92.0, 0.0, 0.0), "Foot_R": (-14.0, 0.0, 0.0),
        })),
        # Frame 29: Rolling up onto knees/feet to recover
        (29, make_pose({
            "Hips_loc": (0.45, -0.34, 0.06),
            "Hips": (20.0, 4.0, -28.0),
            "Spine": (10.0, 0.0, 6.0),
            "Chest": (8.0, 0.0, 6.0),
            "Head": (-14.0, 0.0, 12.0),
            "UpperArm_L": (32.0, 0.0, -46.0),  "ForeArm_L": (62.0, 0.0, 0.0),
            "UpperArm_R": (36.0, 0.0, 46.0),   "ForeArm_R": (64.0, 0.0, 0.0),
            "UpperLeg_L": (54.0, -6.0, 12.0),  "LowerLeg_L": (-84.0, 0.0, 0.0), "Foot_L": (16.0, 0.0, 0.0),
            "UpperLeg_R": (48.0, 6.0, -12.0),  "LowerLeg_R": (-78.0, 0.0, 0.0), "Foot_R": (14.0, 0.0, 0.0),
        })),
        (36, gk_ready),
    ]


def keyframes_gk_catch_high():
    """15. Goalkeeper high claim (32 frames / 1.07s): knee dip -> jump (+0.48) with protective knee (+75) -> hug to chest."""
    return [
        (0, make_pose()),
        # Frame 6: Loaded takeoff knee dip looking up at high cross
        (6, make_pose({
            "Hips_loc": (0.0, -0.20, 0.0),
            "Hips": (12.0, 0.0, 0.0),
            "Spine": (6.0, 0.0, 0.0),
            "Spine1": (4.0, 0.0, 0.0),
            "Chest": (2.0, 0.0, 0.0),
            "Neck": (-10.0, 0.0, 0.0),
            "Head": (-22.0, 0.0, 0.0),
            "UpperArm_L": (24.0, 0.0, -34.0),  "ForeArm_L": (54.0, 0.0, 0.0),
            "UpperArm_R": (24.0, 0.0, 34.0),   "ForeArm_R": (54.0, 0.0, 0.0),
            "UpperLeg_L": (44.0, -4.0, 6.0),   "LowerLeg_L": (-70.0, 0.0, 0.0), "Foot_L": (18.0, 0.0, 0.0),
            "UpperLeg_R": (40.0, 4.0, -6.0),   "LowerLeg_R": (-64.0, 0.0, 0.0), "Foot_R": (16.0, 0.0, 0.0),
        })),
        # Frame 14: APEX (+0.48m) — both arms fully stretched overhead catching ball, right protective knee raised +75 deg!
        (14, make_pose({
            "Hips_loc": (0.0, 0.48, 0.04),
            "Hips": (-4.0, 0.0, 0.0),
            "Spine": (-3.0, 0.0, 0.0),
            "Spine1": (-3.0, 0.0, 0.0),
            "Chest": (-2.0, 0.0, 0.0),
            "Neck": (-8.0, 0.0, 0.0),
            "Head": (-20.0, 0.0, 0.0),
            "Shoulder_L": (4.0, 0.0, 16.0),
            "UpperArm_L": (18.0, 0.0, 96.0),   "ForeArm_L": (12.0, 0.0, 4.0),  "Hand_L": (8.0, 0.0, 0.0),
            "Shoulder_R": (4.0, 0.0, -16.0),
            "UpperArm_R": (18.0, 0.0, -96.0),  "ForeArm_R": (12.0, 0.0, -4.0), "Hand_R": (8.0, 0.0, 0.0),
            "UpperLeg_L": (-10.0, 0.0, 4.0),   "LowerLeg_L": (-18.0, 0.0, 0.0), "Foot_L": (-28.0, 0.0, 0.0),
            "UpperLeg_R": (75.0, 0.0, -4.0),   "LowerLeg_R": (-92.0, 0.0, 0.0), "Foot_R": (-16.0, 0.0, 0.0),
        })),
        # Frame 23: Cushioned landing pulling the ball securely into the chest
        (23, make_pose({
            "Hips_loc": (0.0, -0.16, 0.04),
            "Hips": (10.0, 0.0, 0.0),
            "Spine": (8.0, 0.0, 0.0),
            "Spine1": (6.0, 0.0, 0.0),
            "Chest": (6.0, 0.0, 0.0),
            "Neck": (-4.0, 0.0, 0.0),
            "Head": (-6.0, 0.0, 0.0),
            "Shoulder_L": (8.0, 0.0, -2.0),
            "UpperArm_L": (46.0, 0.0, -42.0),  "ForeArm_L": (94.0, 0.0, 24.0),
            "Shoulder_R": (8.0, 0.0, 2.0),
            "UpperArm_R": (46.0, 0.0, 42.0),   "ForeArm_R": (94.0, 0.0, -24.0),
            "UpperLeg_L": (38.0, -4.0, 6.0),   "LowerLeg_L": (-60.0, 0.0, 0.0), "Foot_L": (16.0, 0.0, 0.0),
            "UpperLeg_R": (38.0, 4.0, -6.0),   "LowerLeg_R": (-60.0, 0.0, 0.0), "Foot_R": (16.0, 0.0, 0.0),
        })),
        (32, make_pose({
            "Hips_loc": (0.0, -0.04, 0.0),
            "UpperArm_L": (42.0, 0.0, -44.0),  "ForeArm_L": (90.0, 0.0, 20.0),
            "UpperArm_R": (42.0, 0.0, 44.0),   "ForeArm_R": (90.0, 0.0, -20.0),
        })),
    ]


# =============================================================================
# 16-18: EMOTION & CELEBRATION ANIMATIONS
# =============================================================================

def keyframes_celebrate_knee_slide():
    """16. Iconic goal celebration knee slide (48 frames / 1.60s): run-in -> drop onto knees (-0.45, -115) -> arch & spread arms -> fist punch."""
    return [
        # Frame 0: Joyful run-in
        (0, make_pose({
            "Hips_loc": (0.0, -0.02, 0.0),
            "Hips": (10.0, -8.0, 0.0),
            "Spine": (6.0, 4.0, 0.0),
            "Chest": (4.0, 6.0, 0.0),
            "Head": (-12.0, 0.0, 0.0),
            "UpperArm_L": (-24.0, 0.0, -26.0), "ForeArm_L": (54.0, 0.0, 0.0),
            "UpperArm_R": (32.0, 0.0, 26.0),   "ForeArm_R": (60.0, 0.0, 0.0),
            "UpperLeg_L": (44.0, 0.0, 4.0),    "LowerLeg_L": (-52.0, 0.0, 0.0),
            "UpperLeg_R": (-24.0, 0.0, -4.0),  "LowerLeg_R": (-56.0, 0.0, 0.0),
        })),
        # Frame 8: Airborne launch dropping knees down toward grass
        (8, make_pose({
            "Hips_loc": (0.0, -0.22, 0.06),
            "Hips": (4.0, 0.0, 0.0),
            "Spine": (-2.0, 0.0, 0.0),
            "Chest": (-4.0, 0.0, 0.0),
            "Head": (-10.0, 0.0, 0.0),
            "UpperArm_L": (-14.0, 0.0, -10.0), "ForeArm_L": (28.0, 0.0, 0.0),
            "UpperArm_R": (-14.0, 0.0, 10.0),  "ForeArm_R": (28.0, 0.0, 0.0),
            "UpperLeg_L": (22.0, -4.0, 6.0),   "LowerLeg_L": (-96.0, 0.0, 0.0), "Foot_L": (-34.0, 0.0, 0.0),
            "UpperLeg_R": (22.0, 4.0, -6.0),   "LowerLeg_R": (-96.0, 0.0, 0.0), "Foot_R": (-34.0, 0.0, 0.0),
        })),
        # Frame 16: Sliding on BOTH knees (-0.45m, knees -115 deg), chest proudly arched (-18), arms flung wide!
        (16, make_pose({
            "Hips_loc": (0.0, -0.45, 0.14),
            "Hips": (-4.0, 0.0, 0.0),
            "Spine": (-6.0, 0.0, 0.0),
            "Spine1": (-6.0, 0.0, 0.0),
            "Chest": (-8.0, 0.0, 0.0),
            "Neck": (-6.0, 0.0, 0.0),
            "Head": (-16.0, 0.0, 0.0),
            "Shoulder_L": (-8.0, 0.0, 10.0),
            "UpperArm_L": (-24.0, 0.0, 36.0),  "ForeArm_L": (16.0, 0.0, 0.0),
            "Shoulder_R": (-8.0, 0.0, -10.0),
            "UpperArm_R": (-24.0, 0.0, -36.0), "ForeArm_R": (16.0, 0.0, 0.0),
            "UpperLeg_L": (14.0, -4.0, 8.0),   "LowerLeg_L": (-115.0, 0.0, 0.0), "Foot_L": (-40.0, 0.0, 0.0),
            "UpperLeg_R": (14.0, 4.0, -8.0),   "LowerLeg_R": (-115.0, 0.0, 0.0), "Foot_R": (-40.0, 0.0, 0.0),
        })),
        # Frame 28: Riding the slide — arms raised high in triumph roaring toward crowd
        (28, make_pose({
            "Hips_loc": (0.0, -0.45, 0.16),
            "Hips": (-6.0, 0.0, 0.0),
            "Spine": (-7.0, 0.0, 0.0),
            "Spine1": (-7.0, 0.0, 0.0),
            "Chest": (-8.0, 0.0, 0.0),
            "Neck": (-8.0, 0.0, 0.0),
            "Head": (-22.0, 0.0, 0.0),
            "Shoulder_L": (-6.0, 0.0, 16.0),
            "UpperArm_L": (-12.0, 0.0, 74.0),  "ForeArm_L": (24.0, 0.0, 0.0),
            "Shoulder_R": (-6.0, 0.0, -16.0),
            "UpperArm_R": (-12.0, 0.0, -74.0), "ForeArm_R": (24.0, 0.0, 0.0),
            "UpperLeg_L": (16.0, -4.0, 8.0),   "LowerLeg_L": (-115.0, 0.0, 0.0), "Foot_L": (-40.0, 0.0, 0.0),
            "UpperLeg_R": (16.0, 4.0, -8.0),   "LowerLeg_R": (-115.0, 0.0, 0.0), "Foot_R": (-40.0, 0.0, 0.0),
        })),
        # Frame 36: Double passionate fist punch pull-down!
        (36, make_pose({
            "Hips_loc": (0.0, -0.45, 0.14),
            "Hips": (4.0, 0.0, 0.0),
            "Spine": (5.0, 0.0, 0.0),
            "Spine1": (5.0, 0.0, 0.0),
            "Chest": (6.0, 0.0, 0.0),
            "Neck": (-4.0, 0.0, 0.0),
            "Head": (-6.0, 0.0, 0.0),
            "Shoulder_L": (8.0, 0.0, 2.0),
            "UpperArm_L": (36.0, 0.0, -24.0),  "ForeArm_L": (96.0, 0.0, 0.0),
            "Shoulder_R": (8.0, 0.0, -2.0),
            "UpperArm_R": (36.0, 0.0, 24.0),   "ForeArm_R": (96.0, 0.0, 0.0),
            "UpperLeg_L": (10.0, -4.0, 8.0),   "LowerLeg_L": (-114.0, 0.0, 0.0), "Foot_L": (-38.0, 0.0, 0.0),
            "UpperLeg_R": (10.0, 4.0, -8.0),   "LowerLeg_R": (-114.0, 0.0, 0.0), "Foot_R": (-38.0, 0.0, 0.0),
        })),
        # Frame 43: Second fist pump burst upward!
        (43, make_pose({
            "Hips_loc": (0.0, -0.44, 0.12),
            "Hips": (-4.0, 0.0, 0.0),
            "Spine": (-5.0, 0.0, 0.0),
            "Chest": (-6.0, 0.0, 0.0),
            "Head": (-18.0, 0.0, 0.0),
            "Shoulder_L": (0.0, 0.0, 14.0),
            "UpperArm_L": (10.0, 0.0, 82.0),   "ForeArm_L": (42.0, 0.0, 0.0),
            "Shoulder_R": (0.0, 0.0, -14.0),
            "UpperArm_R": (10.0, 0.0, -82.0),  "ForeArm_R": (42.0, 0.0, 0.0),
            "UpperLeg_L": (14.0, -4.0, 8.0),   "LowerLeg_L": (-114.0, 0.0, 0.0), "Foot_L": (-38.0, 0.0, 0.0),
            "UpperLeg_R": (14.0, 4.0, -8.0),   "LowerLeg_R": (-114.0, 0.0, 0.0), "Foot_R": (-38.0, 0.0, 0.0),
        })),
        # Frame 48: Hold triumphant finish
        (48, make_pose({
            "Hips_loc": (0.0, -0.44, 0.12),
            "Hips": (-2.0, 0.0, 0.0),
            "Spine": (-3.0, 0.0, 0.0),
            "Chest": (-4.0, 0.0, 0.0),
            "Head": (-14.0, 0.0, 0.0),
            "UpperArm_L": (6.0, 0.0, 70.0),    "ForeArm_L": (34.0, 0.0, 0.0),
            "UpperArm_R": (6.0, 0.0, -70.0),   "ForeArm_R": (34.0, 0.0, 0.0),
            "UpperLeg_L": (14.0, -4.0, 8.0),   "LowerLeg_L": (-114.0, 0.0, 0.0), "Foot_L": (-38.0, 0.0, 0.0),
            "UpperLeg_R": (14.0, 4.0, -8.0),   "LowerLeg_R": (-114.0, 0.0, 0.0), "Foot_R": (-38.0, 0.0, 0.0),
        })),
    ]


def keyframes_celebrate_fist_pump():
    """17. Passionate goal celebration (45 frames / 1.50s): joyful leap (+0.32) with right uppercut fist pump, land & raise both arms!"""
    return [
        (0, make_pose()),
        # Frame 7: Quick springy crouch coiling for joyful jump
        (7, make_pose({
            "Hips_loc": (0.0, -0.18, 0.0),
            "Hips": (12.0, -10.0, 0.0),
            "Spine": (6.0, -6.0, 0.0),
            "Chest": (6.0, -6.0, 0.0),
            "Head": (-10.0, 12.0, 0.0),
            "UpperArm_L": (-24.0, 0.0, -42.0), "ForeArm_L": (64.0, 0.0, 0.0),
            "UpperArm_R": (-18.0, 0.0, 42.0),  "ForeArm_R": (84.0, 0.0, 0.0),
            "UpperLeg_L": (40.0, -4.0, 6.0),   "LowerLeg_L": (-64.0, 0.0, 0.0), "Foot_L": (16.0, 0.0, 0.0),
            "UpperLeg_R": (40.0, 4.0, -6.0),   "LowerLeg_R": (-64.0, 0.0, 0.0), "Foot_R": (16.0, 0.0, 0.0),
        })),
        # Frame 15: JOYFUL LEAP (+0.32m) — explosive right arm uppercut fist pump straight overhead!
        (15, make_pose({
            "Hips_loc": (0.0, 0.32, 0.02),
            "Hips": (-4.0, 10.0, -6.0),
            "Spine": (-4.0, 6.0, -4.0),
            "Spine1": (-4.0, 6.0, -4.0),
            "Chest": (-6.0, 8.0, -4.0),
            "Neck": (-6.0, -6.0, 4.0),
            "Head": (-18.0, -10.0, 6.0),
            "Shoulder_L": (-4.0, 0.0, -6.0),
            "UpperArm_L": (-26.0, 0.0, -34.0), "ForeArm_L": (76.0, 0.0, 0.0),
            "Shoulder_R": (4.0, 0.0, -20.0),
            "UpperArm_R": (16.0, 0.0, -110.0), "ForeArm_R": (26.0, 0.0, 0.0),
            "UpperLeg_L": (36.0, -4.0, 6.0),   "LowerLeg_L": (-74.0, 0.0, 0.0), "Foot_L": (-22.0, 0.0, 0.0),
            "UpperLeg_R": (-12.0, 4.0, -6.0),  "LowerLeg_R": (-38.0, 0.0, 0.0), "Foot_R": (-28.0, 0.0, 0.0),
        })),
        # Frame 23: Cushioned landing with triumphant pull-down
        (23, make_pose({
            "Hips_loc": (0.0, -0.12, 0.02),
            "Hips": (8.0, 4.0, 0.0),
            "Spine": (4.0, 0.0, 0.0),
            "Chest": (4.0, 0.0, 0.0),
            "Head": (-10.0, 0.0, 0.0),
            "UpperArm_L": (14.0, 0.0, -32.0),  "ForeArm_L": (72.0, 0.0, 0.0),
            "UpperArm_R": (28.0, 0.0, 22.0),   "ForeArm_R": (88.0, 0.0, 0.0),
            "UpperLeg_L": (32.0, -4.0, 6.0),   "LowerLeg_L": (-52.0, 0.0, 0.0), "Foot_L": (14.0, 0.0, 0.0),
            "UpperLeg_R": (32.0, 4.0, -6.0),   "LowerLeg_R": (-52.0, 0.0, 0.0), "Foot_R": (14.0, 0.0, 0.0),
        })),
        # Frame 33: Raise BOTH arms high overhead cheering toward the stands!
        (33, make_pose({
            "Hips_loc": (0.0, 0.01, 0.0),
            "Hips": (-3.0, 0.0, 0.0),
            "Spine": (-4.0, 0.0, 0.0),
            "Spine1": (-5.0, 0.0, 0.0),
            "Chest": (-6.0, 0.0, 0.0),
            "Neck": (-6.0, 0.0, 0.0),
            "Head": (-20.0, 8.0, 0.0),
            "Shoulder_L": (0.0, 0.0, 18.0),
            "UpperArm_L": (6.0, 0.0, 96.0),    "ForeArm_L": (16.0, 0.0, 0.0),
            "Shoulder_R": (0.0, 0.0, -18.0),
            "UpperArm_R": (6.0, 0.0, -96.0),   "ForeArm_R": (16.0, 0.0, 0.0),
            "UpperLeg_L": (6.0, -4.0, 5.0),    "LowerLeg_L": (-10.0, 0.0, 0.0), "Foot_L": (4.0, 0.0, 0.0),
            "UpperLeg_R": (6.0, 4.0, -5.0),    "LowerLeg_R": (-10.0, 0.0, 0.0), "Foot_R": (4.0, 0.0, 0.0),
        })),
        (45, make_pose()),
    ]


def keyframes_disappointment():
    """18. Conceded-goal reaction (50 frames / 1.67s): slump (+18), head drop (+28), hands on head, frustrated head shake."""
    hands_on_head_base = {
        "Hips_loc": (0.0, -0.05, -0.01),
        "Hips": (4.0, 0.0, 0.0),
        "Spine": (6.0, 0.0, 0.0),
        "Spine1": (6.0, 0.0, 0.0),
        "Chest": (6.0, 0.0, 0.0),
        "Neck": (10.0, 0.0, 0.0),
        "Head": (28.0, 0.0, 0.0),
        "Shoulder_L": (8.0, 0.0, 4.0),
        "UpperArm_L": (24.0, 0.0, 52.0),   "ForeArm_L": (14.0, 0.0, 74.0),  "Hand_L": (8.0, 0.0, 10.0),
        "Shoulder_R": (8.0, 0.0, -4.0),
        "UpperArm_R": (24.0, 0.0, -52.0),  "ForeArm_R": (14.0, 0.0, -74.0), "Hand_R": (8.0, 0.0, -10.0),
        "UpperLeg_L": (14.0, -4.0, 5.0),   "LowerLeg_L": (-22.0, 0.0, 0.0), "Foot_L": (8.0, 0.0, 0.0),
        "UpperLeg_R": (14.0, 4.0, -5.0),   "LowerLeg_R": (-22.0, 0.0, 0.0), "Foot_R": (8.0, 0.0, 0.0),
    }
    return [
        (0, make_pose()),
        # Frame 12: Heavy exhale, shoulders slump forward (+18 total), head drops (+28), hands rise onto head
        (12, make_pose(hands_on_head_base)),
        # Frame 20: Head shake LEFT in disbelief
        (20, make_pose({
            **hands_on_head_base,
            "Neck": (10.0, 8.0, -3.0),
            "Head": (30.0, 18.0, -5.0),
            "Chest": (7.0, 3.0, 0.0),
        })),
        # Frame 28: Head shake RIGHT in disbelief
        (28, make_pose({
            **hands_on_head_base,
            "Neck": (10.0, -8.0, 3.0),
            "Head": (30.0, -18.0, 5.0),
            "Chest": (7.0, -3.0, 0.0),
        })),
        # Frame 36: Smaller shake back left, shoulders drop heavily
        (36, make_pose({
            **hands_on_head_base,
            "Hips_loc": (0.0, -0.06, -0.01),
            "Neck": (11.0, 5.0, -2.0),
            "Head": (28.0, 10.0, -3.0),
            "Shoulder_L": (10.0, 0.0, -6.0),
            "UpperArm_L": (22.0, 0.0, 44.0),  "ForeArm_L": (28.0, 0.0, 88.0),
            "Shoulder_R": (10.0, 0.0, 6.0),
            "UpperArm_R": (22.0, 0.0, -44.0), "ForeArm_R": (28.0, 0.0, -88.0),
        })),
        # Frame 43: Arms drop heavily toward sides in dejection
        (43, make_pose({
            "Hips_loc": (0.0, -0.05, 0.0),
            "Hips": (4.0, 0.0, 0.0),
            "Spine": (5.0, 0.0, 0.0),
            "Spine1": (5.0, 0.0, 0.0),
            "Chest": (5.0, 0.0, 0.0),
            "Neck": (6.0, 0.0, 0.0),
            "Head": (18.0, 0.0, 0.0),
            "Shoulder_L": (6.0, 0.0, -8.0),
            "UpperArm_L": (12.0, 0.0, -56.0),  "ForeArm_L": (22.0, 0.0, 0.0),
            "Shoulder_R": (6.0, 0.0, 8.0),
            "UpperArm_R": (12.0, 0.0, 56.0),   "ForeArm_R": (22.0, 0.0, 0.0),
        })),
        (50, make_pose()),
    ]


# Master registry of all 18 required animations
ANIMATION_SPECS = [
    # Locomotion
    ("idle",                 60, True,  "locomotion",   "cyclic",    pose_idle),
    ("walk",                 32, True,  "locomotion",   "cyclic",    pose_walk),
    ("jog",                  24, True,  "locomotion",   "cyclic",    pose_jog),
    ("sprint",               18, True,  "locomotion",   "cyclic",    pose_sprint),
    ("turn_left",            22, False, "locomotion",   "keyframed", keyframes_turn_left),
    ("turn_right",           22, False, "locomotion",   "keyframed", lambda: mirror_keyframes(keyframes_turn_left())),
    # Match actions
    ("pass_short",           24, False, "match_action", "keyframed", keyframes_pass_short),
    ("shoot_power",          30, False, "match_action", "keyframed", keyframes_shoot_power),
    ("cross_corner",         32, False, "match_action", "keyframed", keyframes_cross_corner),
    ("throw_in",             36, False, "match_action", "keyframed", keyframes_throw_in),
    ("tackle_slide",         36, False, "match_action", "keyframed", keyframes_tackle_slide),
    ("header_jump",          32, False, "match_action", "keyframed", keyframes_header_jump),
    # Goalkeeper
    ("gk_save_dive_left",    36, False, "goalkeeper",   "keyframed", keyframes_gk_save_dive_left),
    ("gk_save_dive_right",   36, False, "goalkeeper",   "keyframed", lambda: mirror_keyframes(keyframes_gk_save_dive_left())),
    ("gk_catch_high",        32, False, "goalkeeper",   "keyframed", keyframes_gk_catch_high),
    # Emotion / celebration
    ("celebrate_knee_slide", 48, False, "emotion",      "keyframed", keyframes_celebrate_knee_slide),
    ("celebrate_fist_pump",  45, False, "emotion",      "keyframed", keyframes_celebrate_fist_pump),
    ("disappointment",       50, False, "emotion",      "keyframed", keyframes_disappointment),
]


def verify_glb_library(glb_path, expected_specs):
    """
    Parse the exported GLB binary JSON chunk directly and verify:
    1. All 23 FootballPlayerRig bone names exist in GLB nodes.
    2. All 18 exact animation names exist in GLB animations.
    3. Every animation has > 0 channels, > 0 samplers, and valid non-zero duration.
    """
    assert os.path.exists(glb_path), f"GLB file missing: {glb_path}"
    with open(glb_path, "rb") as f:
        magic, version, total_len = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF", f"Invalid GLB magic: {magic}"
        assert version == 2, f"Unsupported glTF version: {version}"
        chunk_len, chunk_type = struct.unpack("<II", f.read(8))
        assert chunk_type == 0x4E4F534A, f"Expected JSON chunk, got {hex(chunk_type)}"
        gltf = json.loads(f.read(chunk_len).decode("utf-8"))

    # Verify all 23 rig bones exist as GLB nodes
    node_names = {n.get("name") for n in gltf.get("nodes", []) if n.get("name")}
    missing_bones = [b for b in player_rig.BONE_NAMES if b not in node_names]
    assert not missing_bones, f"Missing FootballPlayerRig bones in GLB: {missing_bones}"

    # Verify all 18 animations exist with valid channels, samplers, and durations
    accessors = gltf.get("accessors", [])
    anims_by_name = {a["name"]: a for a in gltf.get("animations", [])}
    expected_names = [s[0] for s in expected_specs]
    missing_anims = [n for n in expected_names if n not in anims_by_name]
    assert not missing_anims, f"Missing animations in GLB: {missing_anims}"

    report = {}
    for name, frames, loop, category, _, _ in expected_specs:
        anim = anims_by_name[name]
        channels = anim.get("channels", [])
        samplers = anim.get("samplers", [])
        assert len(channels) > 0, f"Animation '{name}' has 0 channels!"
        assert len(samplers) > 0, f"Animation '{name}' has 0 samplers!"

        max_time = 0.0
        for samp in samplers:
            acc = accessors[samp["input"]]
            if "max" in acc and acc["max"]:
                max_time = max(max_time, float(acc["max"][0]))
        expected_dur = frames / float(FPS)
        assert max_time > 0.1, f"Animation '{name}' has near-zero duration: {max_time}"
        assert abs(max_time - expected_dur) <= 0.05, (
            f"Animation '{name}' duration mismatch: glb={max_time:.3f}s vs expected={expected_dur:.3f}s"
        )
        report[name] = {
            "channels": len(channels),
            "samplers": len(samplers),
            "glb_duration_sec": round(max_time, 3),
        }

    print(f"[VERIFY OK] {os.path.basename(glb_path)}: {len(player_rig.BONE_NAMES)}/23 bones, "
          f"{len(expected_specs)}/18 animations verified!")
    return report


def main():
    common_utils.reset_scene()
    bpy.context.scene.render.fps = FPS
    common_utils.ensure_dir(ANIM_DIR)

    arm_obj = player_rig.create_player_armature(player_rig.RIG_NAME)
    arm_obj.animation_data_create()

    metadata_list = []
    for name, frames, loop, category, mode, builder in ANIMATION_SPECS:
        if mode == "cyclic":
            build_cyclic_action(arm_obj, name, frames, builder)
        else:
            build_keyframed_action(arm_obj, name, frames, builder())
        dur = round(frames / float(FPS), 2)
        metadata_list.append({
            "name": name,
            "frames": frames,
            "fps": FPS,
            "duration_sec": dur,
            "loop": loop,
            "category": category,
        })
        print(f"  [BUILD] {name:22s} | {frames:2d} frames ({dur:4.2f}s) | loop={str(loop):5s} | {category}")

    # Leave pose cleanly reset before export
    reset_pose(arm_obj)
    arm_obj.animation_data.action = bpy.data.actions["idle"]
    bpy.context.scene.frame_start = 0
    bpy.context.scene.frame_end = 60

    # Export single master GLB with all 18 actions + FootballPlayerRig
    common_utils.export_glb(
        filepath=GLB_OUT_PATH,
        use_selection=False,
        export_apply=False,
        export_animations=True,
        export_skins=True,
        animation_mode="ACTIONS",
        record_stats=True,
        category="animations",
        lod="shared",
        extra_meta={
            "rig_name": player_rig.RIG_NAME,
            "bone_count": len(player_rig.BONE_NAMES),
            "fps": FPS,
            "animation_count": len(ANIMATION_SPECS),
            "animations": [s[0] for s in ANIMATION_SPECS],
        },
        manifest_path=MANIFEST_OUT_PATH,
    )

    # Verify exported GLB JSON & accessors directly
    glb_report = verify_glb_library(GLB_OUT_PATH, ANIMATION_SPECS)

    # Write Godot-friendly animations_metadata.json
    meta_doc = {
        "rig_name": player_rig.RIG_NAME,
        "bone_count": len(player_rig.BONE_NAMES),
        "bones": list(player_rig.BONE_NAMES),
        "fps": FPS,
        "glb_file": os.path.basename(GLB_OUT_PATH),
        "animation_count": len(metadata_list),
        "animations": [
            {
                **entry,
                "glb_duration_sec": glb_report[entry["name"]]["glb_duration_sec"],
                "channels": glb_report[entry["name"]]["channels"],
            }
            for entry in metadata_list
        ],
    }
    with open(META_OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(meta_doc, f, indent=2)
    print(f"[META] Wrote {os.path.relpath(META_OUT_PATH, common_utils.PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
