"""
Procedural Football Player Asset Generator for OpenFootball3D.
Generates 21 original PIL textures and 18 fully rigged GLB player models
(6 distinct players x 3 LOD tiers: low, medium, high) sharing the exact
23-bone unified skeleton 'FootballPlayerRig'.

Run headless via:
  /usr/bin/blender -b --python tools/blender/generate_player_assets.py
"""

import math
import os
import random
import sys

# Ensure Blender's bundled glTF exporter can import numpy if system Python lacks it
try:
    import numpy  # noqa: F401
except ModuleNotFoundError:
    _fallback_site = "/home/jogy/piper-umgebung/lib/python3.14/site-packages"
    if os.path.isdir(_fallback_site) and _fallback_site not in sys.path:
        sys.path.append(_fallback_site)

import bpy
import bmesh
from mathutils import Vector, Matrix
from PIL import Image, ImageDraw, ImageFilter

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import common_utils as cu
import player_rig as pr

PLAYERS_DIR = os.path.join(cu.ASSETS_DIR, "players")
TEX_PLAYERS_DIR = os.path.join(cu.TEXTURES_DIR, "players")
MANIFEST_PLAYERS_PATH = os.path.join(PLAYERS_DIR, "manifest_players.json")

# Vertex skinning zone IDs
ZONE_TORSO = 0
ZONE_HEAD = 1
ZONE_HEAD_LOCKED = 2  # Hair, ears -> 100% locked to Head
ZONE_ARM_L = 3
ZONE_ARM_R = 4
ZONE_HAND_L = 5
ZONE_HAND_R = 6
ZONE_LEG_L = 7
ZONE_LEG_R = 8
ZONE_BOOT_L = 9
ZONE_BOOT_R = 10

ZONE_TO_HINT = {
    ZONE_TORSO: "torso",
    ZONE_HEAD: "head",
    ZONE_HEAD_LOCKED: "head",
    ZONE_ARM_L: "arm_l",
    ZONE_ARM_R: "arm_r",
    ZONE_HAND_L: "arm_l",
    ZONE_HAND_R: "arm_r",
    ZONE_LEG_L: "leg_l",
    ZONE_LEG_R: "leg_r",
    ZONE_BOOT_L: "leg_l",
    ZONE_BOOT_R: "leg_r",
}

# Material slot indices (strictly consistent across all players for Godot runtime swapping)
MAT_SKIN = 0
MAT_HAIR = 1
MAT_JERSEY = 2
MAT_SHORTS = 3
MAT_SOCKS = 4
MAT_BOOTS = 5
MAT_GK_GLOVES = 6

# LOD mesh tessellation and texture resolution settings
LOD_CONFIGS = {
    "low": {
        "head_c": 12, "head_r": 9,
        "neck_c": 10, "neck_r": 2,
        "torso_c": 12, "torso_r": 7,
        "shorts_pelvis_c": 12, "shorts_pelvis_r": 3,
        "shorts_leg_c": 10, "shorts_leg_r": 3,
        "arm_c": 8, "arm_seg_div": 2,
        "leg_c": 8, "thigh_r": 3, "sock_r": 5,
        "boot_c": 8, "boot_r": 5, "boot_studs": 0, "stud_c": 0,
        "hair_detail": 0,
        "ear_detail": 0,
        "tex_major": 256, "tex_minor": 256,
    },
    "medium": {
        "head_c": 20, "head_r": 14,
        "neck_c": 14, "neck_r": 4,
        "torso_c": 18, "torso_r": 11,
        "shorts_pelvis_c": 16, "shorts_pelvis_r": 5,
        "shorts_leg_c": 14, "shorts_leg_r": 5,
        "arm_c": 12, "arm_seg_div": 3,
        "leg_c": 12, "thigh_r": 4, "sock_r": 9,
        "boot_c": 12, "boot_r": 8, "boot_studs": 8, "stud_c": 6,
        "hair_detail": 1,
        "ear_detail": 1,
        "tex_major": 512, "tex_minor": 512,
    },
    "high": {
        "head_c": 28, "head_r": 20,
        "neck_c": 20, "neck_r": 6,
        "torso_c": 26, "torso_r": 16,
        "shorts_pelvis_c": 24, "shorts_pelvis_r": 7,
        "shorts_leg_c": 20, "shorts_leg_r": 7,
        "arm_c": 18, "arm_seg_div": 5,
        "leg_c": 18, "thigh_r": 6, "sock_r": 13,
        "boot_c": 16, "boot_r": 11, "boot_studs": 10, "stud_c": 8,
        "hair_detail": 2,
        "ear_detail": 2,
        "tex_major": 1024, "tex_minor": 512,
    },
}

PLAYER_SPECS = [
    {
        "id": "player_base",
        "number": "7",
        "jersey_tex": "kit_home_7.png",
        "shorts_tex": "kit_shorts_home.png",
        "socks_tex": "kit_socks_home.png",
        "skin_tex": "skin_medium.png",
        "hair_style": "short_fade",
        "hair_color": (0.10, 0.075, 0.055, 1.0),
        "is_gk": False,
        "team": "home",
        "role": "outfield_base",
    },
    {
        "id": "player_home_striker",
        "number": "9",
        "jersey_tex": "kit_home_9.png",
        "shorts_tex": "kit_shorts_home.png",
        "socks_tex": "kit_socks_home.png",
        "skin_tex": "skin_light.png",
        "hair_style": "medium_swept",
        "hair_color": (0.25, 0.15, 0.085, 1.0),
        "is_gk": False,
        "team": "home",
        "role": "striker",
    },
    {
        "id": "player_home_midfielder",
        "number": "10",
        "jersey_tex": "kit_home_10.png",
        "shorts_tex": "kit_shorts_home.png",
        "socks_tex": "kit_socks_home.png",
        "skin_tex": "skin_dark.png",
        "hair_style": "curly_afro",
        "hair_color": (0.04, 0.035, 0.035, 1.0),
        "is_gk": False,
        "team": "home",
        "role": "midfielder",
    },
    {
        "id": "player_away_defender",
        "number": "4",
        "jersey_tex": "kit_away_4.png",
        "shorts_tex": "kit_shorts_away.png",
        "socks_tex": "kit_socks_away.png",
        "skin_tex": "skin_tan.png",
        "hair_style": "buzz_cut",
        "hair_color": (0.09, 0.065, 0.048, 1.0),
        "is_gk": False,
        "team": "away",
        "role": "defender",
    },
    {
        "id": "player_away_winger",
        "number": "11",
        "jersey_tex": "kit_away_11.png",
        "shorts_tex": "kit_shorts_away.png",
        "socks_tex": "kit_socks_away.png",
        "skin_tex": "skin_medium.png",
        "hair_style": "top_knot",
        "hair_color": (0.50, 0.37, 0.19, 1.0),
        "is_gk": False,
        "team": "away",
        "role": "winger",
    },
    {
        "id": "player_goalkeeper",
        "number": "1",
        "jersey_tex": "kit_gk_1.png",
        "shorts_tex": "kit_shorts_gk.png",
        "socks_tex": "kit_socks_gk.png",
        "skin_tex": "skin_light.png",
        "hair_style": "short_fade",
        "hair_color": (0.18, 0.12, 0.075, 1.0),
        "is_gk": True,
        "team": "gk",
        "role": "goalkeeper",
    },
]


# =============================================================================
# 1. PIL PROCEDURAL TEXTURE GENERATION
# =============================================================================

def _clamp_byte(val):
    return max(0, min(255, int(round(val))))


def _blend_rgb(c1, c2, t):
    return (
        _clamp_byte(c1[0] * (1.0 - t) + c2[0] * t),
        _clamp_byte(c1[1] * (1.0 - t) + c2[1] * t),
        _clamp_byte(c1[2] * (1.0 - t) + c2[2] * t),
    )


def _mul_rgb(c, f):
    return (_clamp_byte(c[0] * f), _clamp_byte(c[1] * f), _clamp_byte(c[2] * f))


def _uv_to_px(u, v, w, h):
    """Convert Blender UV (u in [0,1], v=1 top, v=0 bottom) to PIL pixel coords."""
    return (int(round(u * w)), int(round((1.0 - v) * h)))


def _draw_soft_ellipse(base_img, cx, cy, rx, ry, color_rgba, blur_radius=6):
    overlay = Image.new("RGBA", base_img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=color_rgba)
    if blur_radius > 0:
        overlay = overlay.filter(ImageFilter.GaussianBlur(blur_radius))
    return Image.alpha_composite(base_img, overlay)


def generate_skin_texture(filepath, base_rgb, shadow_rgb, blush_rgb, lip_rgb, iris_rgb, brow_rgb, facial_hair="none", size=1024):
    """
    Generate a realistic athletic footballer skin + face atlas (1024x1024).
    - Top 75% (V in [0.25, 1.00]): Head cylindrical wrap, front face centered at U=0.50.
      * Eyebrows: V=0.719, Eyes: V=0.657 at U=0.50 +/- 0.056
      * Nose tip/nostrils: V=0.530, Lips: V=0.426, Chin: V=0.320
      * Ears: U=0.25 and U=0.75, V=0.56
    - Bottom 25% (V in [0.00, 0.25]): Clean body skin tone (neck, arms, hands, knees).
    """
    w = h = size
    img = Image.new("RGBA", (w, h), (*base_rgb, 255))
    draw = ImageDraw.Draw(img)

    # Subtle vertical shading on face (forehead slightly warmer/brighter, under-chin darker)
    head_bottom_y = int(h * 0.75)
    for y in range(head_bottom_y):
        v = 1.0 - y / float(h)
        # Mild ambient occlusion near chin & neck transition (V < 0.34)
        if v < 0.35:
            t = max(0.0, min(1.0, (0.35 - v) / 0.10))
            col = _blend_rgb(base_rgb, shadow_rgb, t * 0.45)
        elif v > 0.78:
            t = max(0.0, min(1.0, (v - 0.78) / 0.20))
            col = _blend_rgb(base_rgb, _mul_rgb(base_rgb, 1.05), t * 0.4)
        else:
            col = base_rgb
        draw.line([(0, y), (w, y)], fill=(*col, 255))

    # Body skin region (bottom 25%, V in [0.00, 0.25]) with gentle athletic tone
    for y in range(head_bottom_y, h):
        t = (y - head_bottom_y) / float(max(1, h - head_bottom_y))
        # Subtle mid-band highlight for natural muscle sheen
        f = 0.96 + 0.06 * math.sin(t * math.pi)
        col = _mul_rgb(base_rgb, f)
        draw.line([(0, y), (w, y)], fill=(*col, 255))

    # Soft anatomical cheek warmth & facial contouring
    s = size / 1024.0
    for side in (-1, 1):
        cx, cy = _uv_to_px(0.50 + side * 0.088, 0.575, w, h)
        img = _draw_soft_ellipse(img, cx, cy, int(44 * s), int(34 * s), (*blush_rgb, 48), blur_radius=int(22 * s))
        # Subtle temple/jaw contour shadow
        jx, jy = _uv_to_px(0.50 + side * 0.145, 0.460, w, h)
        img = _draw_soft_ellipse(img, jx, jy, int(52 * s), int(80 * s), (*shadow_rgb, 42), blur_radius=int(28 * s))
        # Ear shading at U=0.25 / 0.75
        ex, ey = _uv_to_px(0.50 + side * 0.25, 0.565, w, h)
        img = _draw_soft_ellipse(img, ex, ey, int(24 * s), int(40 * s), (*shadow_rgb, 70), blur_radius=int(12 * s))
        img = _draw_soft_ellipse(img, ex, ey, int(12 * s), int(22 * s), (*shadow_rgb, 95), blur_radius=int(6 * s))

    # Forehead highlight & nose bridge highlight
    fx, fy = _uv_to_px(0.50, 0.785, w, h)
    hi_rgb = _blend_rgb(base_rgb, (255, 248, 240), 0.18)
    img = _draw_soft_ellipse(img, fx, fy, int(85 * s), int(38 * s), (*hi_rgb, 55), blur_radius=int(26 * s))
    nx, ny = _uv_to_px(0.50, 0.595, w, h)
    img = _draw_soft_ellipse(img, nx, ny, int(11 * s), int(48 * s), (*hi_rgb, 65), blur_radius=int(10 * s))

    # Soft eye socket shadows
    for side in (-1, 1):
        sx, sy = _uv_to_px(0.50 + side * 0.056, 0.665, w, h)
        img = _draw_soft_ellipse(img, sx, sy, int(34 * s), int(22 * s), (*shadow_rgb, 65), blur_radius=int(14 * s))

    # Nose sides shadow & subtle nostrils (V = 0.528)
    for side in (-1, 1):
        nsx, nsy = _uv_to_px(0.50 + side * 0.022, 0.580, w, h)
        img = _draw_soft_ellipse(img, nsx, nsy, int(10 * s), int(42 * s), (*shadow_rgb, 55), blur_radius=int(8 * s))
        nox, noy = _uv_to_px(0.50 + side * 0.014, 0.516, w, h)
        img = _draw_soft_ellipse(img, nox, noy, int(7 * s), int(4 * s), (*_mul_rgb(shadow_rgb, 0.55), 145), blur_radius=int(2 * s))
    # Under-nose shadow
    unx, uny = _uv_to_px(0.50, 0.506, w, h)
    img = _draw_soft_ellipse(img, unx, uny, int(20 * s), int(7 * s), (*shadow_rgb, 80), blur_radius=int(5 * s))

    # Facial hair (stubble or trimmed beard) BEFORE lips so lips sit cleanly over beard!
    if facial_hair in ("stubble", "beard"):
        beard_ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        bd = ImageDraw.Draw(beard_ov)
        b_alpha = 165 if facial_hair == "beard" else 68
        b_col = (*_mul_rgb(brow_rgb, 0.92), b_alpha)
        # Natural sculpted athletic beard wrapping jaw, sideburns & chin cleanly
        jaw_pts = [
            _uv_to_px(0.320, 0.62, w, h),
            _uv_to_px(0.365, 0.50, w, h),
            _uv_to_px(0.415, 0.455, w, h),
            _uv_to_px(0.455, 0.435, w, h),
            _uv_to_px(0.500, 0.432, w, h),
            _uv_to_px(0.545, 0.435, w, h),
            _uv_to_px(0.585, 0.455, w, h),
            _uv_to_px(0.635, 0.50, w, h),
            _uv_to_px(0.680, 0.62, w, h),
            _uv_to_px(0.665, 0.36, w, h),
            _uv_to_px(0.585, 0.28, w, h),
            _uv_to_px(0.500, 0.265, w, h),
            _uv_to_px(0.415, 0.28, w, h),
            _uv_to_px(0.335, 0.36, w, h),
        ]
        bd.polygon(jaw_pts, fill=b_col)
        # Mustache arch above lips
        m_pts = [
            _uv_to_px(0.442, 0.435, w, h),
            _uv_to_px(0.474, 0.464, w, h),
            _uv_to_px(0.500, 0.458, w, h),
            _uv_to_px(0.526, 0.464, w, h),
            _uv_to_px(0.558, 0.435, w, h),
            _uv_to_px(0.540, 0.425, w, h),
            _uv_to_px(0.500, 0.436, w, h),
            _uv_to_px(0.460, 0.425, w, h),
        ]
        bd.polygon(m_pts, fill=(*_mul_rgb(brow_rgb, 0.90), min(195, b_alpha + 15)))

        # Crisp texture speckles for realistic hair grain
        rng = random.Random(42 if facial_hair == "beard" else 17)
        x0, y0 = _uv_to_px(0.32, 0.62, w, h)
        x1, y1 = _uv_to_px(0.68, 0.27, w, h)
        dot_count = int(5200 * s * s) if facial_hair == "beard" else int(2600 * s * s)
        for _ in range(dot_count):
            px = rng.randint(x0, x1)
            py = rng.randint(y0, y1)
            if beard_ov.getpixel((px, py))[3] > 20:
                sc = _mul_rgb(brow_rgb, rng.uniform(0.65, 1.15))
                bd.point((px, py), fill=(*sc, min(215, b_alpha + 30)))

        beard_ov = beard_ov.filter(ImageFilter.GaussianBlur(int(8 * s) if facial_hair == "beard" else int(9 * s)))
        img = Image.alpha_composite(img, beard_ov)

    # Lips (V = 0.426)
    lip_ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lip_ov)
    upper_lip_col = (*_mul_rgb(lip_rgb, 0.88), 210)
    lower_lip_col = (*lip_rgb, 195)
    # Upper lip bow
    u_pts = [
        _uv_to_px(0.456, 0.426, w, h),
        _uv_to_px(0.482, 0.438, w, h),
        _uv_to_px(0.500, 0.433, w, h),
        _uv_to_px(0.518, 0.438, w, h),
        _uv_to_px(0.544, 0.426, w, h),
        _uv_to_px(0.500, 0.423, w, h),
    ]
    ld.polygon(u_pts, fill=upper_lip_col)
    # Lower lip fullness
    l_pts = [
        _uv_to_px(0.460, 0.425, w, h),
        _uv_to_px(0.500, 0.423, w, h),
        _uv_to_px(0.540, 0.425, w, h),
        _uv_to_px(0.522, 0.408, w, h),
        _uv_to_px(0.500, 0.405, w, h),
        _uv_to_px(0.478, 0.408, w, h),
    ]
    ld.polygon(l_pts, fill=lower_lip_col)
    lip_ov = lip_ov.filter(ImageFilter.GaussianBlur(max(1, int(2.5 * s))))
    img = Image.alpha_composite(img, lip_ov)

    # Crisp mouth parting line
    draw = ImageDraw.Draw(img)
    ml0 = _uv_to_px(0.458, 0.425, w, h)
    mlm = _uv_to_px(0.500, 0.423, w, h)
    ml1 = _uv_to_px(0.542, 0.425, w, h)
    draw.line([ml0, mlm, ml1], fill=(*_mul_rgb(shadow_rgb, 0.48), 210), width=max(1, int(2.5 * s)))

    # Crisp Eyes (U = 0.50 +/- 0.058, V = 0.654)
    for side in (-1, 1):
        ecx, ecy = _uv_to_px(0.50 + side * 0.058, 0.654, w, h)
        erx = max(10, int(27 * s))
        ery = max(5, int(12.5 * s))

        # Almond sclera polygon
        eye_ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ed = ImageDraw.Draw(eye_ov)
        pts = [
            (ecx - erx, ecy + int(1 * s)),
            (ecx - int(erx * 0.45), ecy - ery),
            (ecx + int(erx * 0.45), ecy - ery),
            (ecx + erx, ecy + int(1 * s)),
            (ecx + int(erx * 0.45), ecy + int(ery * 0.85)),
            (ecx - int(erx * 0.45), ecy + int(ery * 0.85)),
        ]
        ed.polygon(pts, fill=(242, 239, 236, 255))

        # Iris + limbal ring + pupil (clipped naturally inside eye height)
        ir_r = max(4, int(10.5 * s))
        ed.ellipse([ecx - ir_r, ecy - ir_r, ecx + ir_r, ecy + ir_r], fill=(*_mul_rgb(iris_rgb, 0.55), 255))
        ir_in = max(3, int(8.5 * s))
        ed.ellipse([ecx - ir_in, ecy - ir_in, ecx + ir_in, ecy + ir_in], fill=(*iris_rgb, 255))
        pu_r = max(2, int(4.6 * s))
        ed.ellipse([ecx - pu_r, ecy - pu_r, ecx + pu_r, ecy + pu_r], fill=(16, 16, 18, 255))
        # Tiny bright catchlight
        hl_r = max(1, int(2.2 * s))
        ed.ellipse(
            [ecx - int(3 * s) - hl_r, ecy - int(3 * s) - hl_r, ecx - int(3 * s) + hl_r, ecy - int(3 * s) + hl_r],
            fill=(255, 255, 255, 235),
        )

        # Clip iris/sclera to almond mask so upper lid covers top of iris naturally!
        mask = Image.new("L", (w, h), 0)
        md = ImageDraw.Draw(mask)
        md.polygon(pts, fill=255)
        mask = mask.filter(ImageFilter.GaussianBlur(max(1, int(1.2 * s))))
        eye_clipped = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        eye_clipped.paste(eye_ov, (0, 0), mask)
        img = Image.alpha_composite(img, eye_clipped)

        # Upper lash line & eyelid crease
        draw = ImageDraw.Draw(img)
        lash_col = (*_mul_rgb(brow_rgb, 0.45), 240)
        draw.line(pts[:4], fill=lash_col, width=max(2, int(3.2 * s)))
        crease_pts = [(px, py - int(7 * s)) for (px, py) in pts[:4]]
        draw.line(crease_pts, fill=(*_mul_rgb(shadow_rgb, 0.72), 140), width=max(1, int(2.0 * s)))
        # Subtle lower lid line
        draw.line([pts[0], pts[5], pts[4], pts[3]], fill=(*_mul_rgb(shadow_rgb, 0.8), 115), width=max(1, int(1.5 * s)))

        # Eyebrows (V = 0.718)
        brow_ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        brd = ImageDraw.Draw(brow_ov)
        if side < 0:
            b_pts = [
                _uv_to_px(0.478, 0.713, w, h),
                _uv_to_px(0.450, 0.724, w, h),
                _uv_to_px(0.412, 0.711, w, h),
                _uv_to_px(0.418, 0.703, w, h),
                _uv_to_px(0.452, 0.711, w, h),
                _uv_to_px(0.480, 0.702, w, h),
            ]
        else:
            b_pts = [
                _uv_to_px(0.522, 0.713, w, h),
                _uv_to_px(0.550, 0.724, w, h),
                _uv_to_px(0.588, 0.711, w, h),
                _uv_to_px(0.582, 0.703, w, h),
                _uv_to_px(0.548, 0.711, w, h),
                _uv_to_px(0.520, 0.702, w, h),
            ]
        brd.polygon(b_pts, fill=(*brow_rgb, 230))
        brow_ov = brow_ov.filter(ImageFilter.GaussianBlur(max(1, int(1.8 * s))))
        img = Image.alpha_composite(img, brow_ov)

    # Subtle micro skin grain across whole atlas
    img = img.convert("RGB")
    img.save(filepath, "PNG")


def _draw_club_crest(draw, cx, cy, r, primary, accent, text_col, crest_type="nordstern"):
    """Draw a crisp fictional club shield crest on the left chest."""
    # Shield polygon
    pts = [
        (cx - r, cy - int(r * 0.9)),
        (cx + r, cy - int(r * 0.9)),
        (cx + r, cy + int(r * 0.15)),
        (cx + int(r * 0.55), cy + int(r * 0.78)),
        (cx, cy + int(r * 1.12)),
        (cx - int(r * 0.55), cy + int(r * 0.78)),
        (cx - r, cy + int(r * 0.15)),
    ]
    draw.polygon(pts, fill=primary, outline=accent)
    # Thick shield border
    draw.line(pts + [pts[0]], fill=accent, width=max(2, r // 8))

    if crest_type == "nordstern":
        # Diagonal white sash + 4-point star ("FC NORDSTERN")
        draw.line([(cx - int(r * 0.72), cy + int(r * 0.45)), (cx + int(r * 0.72), cy - int(r * 0.65))],
                  fill=accent, width=max(3, r // 4))
        sr = int(r * 0.48)
        star = [
            (cx, cy - sr),
            (cx + sr // 4, cy - sr // 4),
            (cx + sr, cy),
            (cx + sr // 4, cy + sr // 4),
            (cx, cy + sr),
            (cx - sr // 4, cy + sr // 4),
            (cx - sr, cy),
            (cx - sr // 4, cy - sr // 4),
        ]
        draw.polygon(star, fill=text_col)
    else:
        # Crown / mountain peak emblem ("SV KRONBERG")
        crown = [
            (cx - int(r * 0.62), cy + int(r * 0.35)),
            (cx - int(r * 0.58), cy - int(r * 0.35)),
            (cx - int(r * 0.22), cy + int(r * 0.02)),
            (cx, cy - int(r * 0.55)),
            (cx + int(r * 0.22), cy + int(r * 0.02)),
            (cx + int(r * 0.58), cy - int(r * 0.35)),
            (cx + int(r * 0.62), cy + int(r * 0.35)),
        ]
        draw.polygon(crown, fill=accent)
        draw.rectangle([cx - int(r * 0.60), cy + int(r * 0.42), cx + int(r * 0.60), cy + int(r * 0.60)], fill=text_col)


def _draw_outlined_text(draw, xy, text, font, fill, outline, stroke_w=4):
    cx, cy = xy
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    x = cx - tw // 2 - bbox[0]
    y = cy - th // 2 - bbox[1]
    if stroke_w > 0 and outline is not None:
        for ox in range(-stroke_w, stroke_w + 1):
            for oy in range(-stroke_w, stroke_w + 1):
                if ox * ox + oy * oy <= stroke_w * stroke_w:
                    draw.text((x + ox, y + oy), text, font=font, fill=outline)
    draw.text((x, y), text, font=font, fill=fill)


def generate_jersey_texture(
    filepath,
    kit_style: str,  # "home", "away", "gk", "blank"
    number: str = "",
    size: int = 1024,
):
    """
    Generate a clean 1024x1024 swappable football jersey texture.
    UV Layout:
      - Front torso: U in [0.00, 0.50], V in [0.18, 1.00] (PIL x in [0, 512], y in [0, 840])
      - Back torso:  U in [0.50, 1.00], V in [0.18, 1.00] (PIL x in [512, 1024], y in [0, 840])
      - Sleeves:     U in [0.00, 0.70], V in [0.00, 0.18] (PIL x in [0, 716], y in [840, 1024])
      - Collar trim: U in [0.70, 1.00], V in [0.00, 0.18] (PIL x in [716, 1024], y in [840, 1024])
    """
    w = h = size
    s = size / 1024.0
    half_x = w // 2
    sleeve_y = int(h * 0.82)  # V = 0.18

    if kit_style == "home":
        base_col = (198, 24, 38)       # Vibrant Crimson Red
        dark_col = (152, 16, 28)       # Deep Crimson accent
        trim_col = (246, 247, 250)     # Crisp White
        num_col = (250, 250, 252)
        num_outline = (75, 10, 18)
        crest_type = "nordstern"
        club_word = "FC NORDSTERN"
    elif kit_style == "away":
        base_col = (18, 36, 76)        # Royal Navy Blue
        dark_col = (12, 24, 54)        # Deep Navy
        trim_col = (232, 186, 56)      # Athletic Gold
        num_col = (238, 194, 64)
        num_outline = (8, 14, 34)
        crest_type = "kronberg"
        club_word = "SV KRONBERG"
    elif kit_style == "gk":
        base_col = (156, 232, 30)      # High-visibility Electric Lime
        dark_col = (26, 30, 36)        # Carbon Black
        trim_col = (24, 28, 34)        # Carbon Black trim
        num_col = (20, 24, 30)
        num_outline = (245, 250, 240)
        crest_type = "nordstern"
        club_word = "OPENFOOTBALL"
    else:  # blank template
        base_col = (232, 235, 240)
        dark_col = (212, 217, 224)
        trim_col = (180, 188, 200)
        num_col = (60, 66, 76)
        num_outline = None
        crest_type = None
        club_word = ""

    img = Image.new("RGB", (w, h), base_col)
    draw = ImageDraw.Draw(img)

    # Subtle modern athletic jersey patterns on FRONT (left half) and BACK (right half)
    if kit_style == "home":
        # Modern tonal crimson vertical stripes + dynamic chevron across front chest
        stripe_w = max(8, int(36 * s))
        for x in range(0, half_x, stripe_w * 2):
            draw.rectangle([x, 0, min(half_x - 1, x + stripe_w), sleeve_y], fill=dark_col)
        # Subtle white athletic side panels near seams (edges of front & back)
        side_w = max(6, int(24 * s))
        draw.rectangle([0, int(h * 0.28), side_w, sleeve_y], fill=trim_col)
        draw.rectangle([half_x - side_w, int(h * 0.28), half_x, sleeve_y], fill=trim_col)
        draw.rectangle([half_x, int(h * 0.28), half_x + side_w, sleeve_y], fill=trim_col)
        draw.rectangle([w - side_w, int(h * 0.28), w, sleeve_y], fill=trim_col)
        # Subtle shoulder chevron on front
        chev = [
            (int(40 * s), int(160 * s)),
            (int(256 * s), int(275 * s)),
            (int(472 * s), int(160 * s)),
            (int(472 * s), int(215 * s)),
            (int(256 * s), int(330 * s)),
            (int(40 * s), int(215 * s)),
        ]
        draw.polygon(chev, fill=_blend_rgb(base_col, dark_col, 0.65))
        # Subtle vertical pinstripes on back (kept clean behind back number!)
        for x in range(half_x + side_w + int(16 * s), w - side_w, int(44 * s)):
            draw.rectangle([x, 0, x + max(2, int(8 * s)), sleeve_y], fill=_blend_rgb(base_col, dark_col, 0.35))
        # Crisp white hem trim
        draw.rectangle([0, sleeve_y - int(18 * s), w, sleeve_y], fill=trim_col)

    elif kit_style == "away":
        # Elegant navy tonal pinstripes + gold athletic trim
        for x in range(0, w, max(6, int(28 * s))):
            draw.rectangle([x, 0, x + max(2, int(6 * s)), sleeve_y], fill=dark_col)
        # Gold side piping
        side_w = max(5, int(18 * s))
        for sx in (0, half_x - side_w, half_x, w - side_w):
            draw.rectangle([sx, int(h * 0.25), sx + side_w, sleeve_y], fill=trim_col)
        # Sleek gold chest band
        draw.rectangle([side_w, int(355 * s), half_x - side_w, int(372 * s)], fill=trim_col)
        draw.rectangle([side_w, int(372 * s), half_x - side_w, int(435 * s)], fill=dark_col)
        draw.rectangle([side_w, int(435 * s), half_x - side_w, int(448 * s)], fill=trim_col)
        # Gold hem piping
        draw.rectangle([0, sleeve_y - int(14 * s), w, sleeve_y], fill=trim_col)

    elif kit_style == "gk":
        # Bold modern angular carbon-black geometric pattern on electric lime
        poly1 = [(0, int(240 * s)), (int(220 * s), int(140 * s)), (int(310 * s), int(210 * s)), (0, int(340 * s))]
        poly2 = [(half_x, int(310 * s)), (int(260 * s), int(440 * s)), (int(350 * s), int(510 * s)), (half_x, int(410 * s))]
        poly3 = [(0, int(520 * s)), (int(200 * s), int(630 * s)), (int(120 * s), int(710 * s)), (0, int(610 * s))]
        for p in (poly1, poly2, poly3):
            draw.polygon(p, fill=(32, 38, 44))
        # Accent dark lime shadow stripes
        for i in range(6):
            y0 = int((120 + i * 115) * s)
            draw.polygon([
                (half_x, y0), (w, y0 + int(55 * s)), (w, y0 + int(85 * s)), (half_x, y0 + int(30 * s))
            ], fill=(134, 206, 22))
        # Black side panels
        side_w = max(6, int(24 * s))
        for sx in (0, half_x - side_w, half_x, w - side_w):
            draw.rectangle([sx, int(h * 0.24), sx + side_w, sleeve_y], fill=dark_col)
        # Hem trim
        draw.rectangle([0, sleeve_y - int(18 * s), w, sleeve_y], fill=dark_col)

    else:  # blank template
        # Subtle panel seam guides so developers can see UV boundaries cleanly
        draw.line([(half_x, 0), (half_x, sleeve_y)], fill=trim_col, width=max(2, int(4 * s)))
        draw.line([(0, sleeve_y), (w, sleeve_y)], fill=trim_col, width=max(2, int(4 * s)))
        # Very subtle jersey fold gradient
        for y in range(0, sleeve_y, 2):
            v = 1.0 - y / float(h)
            if v < 0.30:
                c = _blend_rgb(base_col, dark_col, (0.30 - v) * 2.5)
                draw.line([(0, y), (w, y)], fill=c)

    # Front Chest details (Club Crest on player's left chest = viewer's right = U ~ 0.34, V ~ 0.77)
    if crest_type is not None:
        crest_cx, crest_cy = _uv_to_px(0.335, 0.775, w, h)
        if kit_style == "home":
            _draw_club_crest(draw, crest_cx, crest_cy, int(34 * s), (140, 14, 26), (245, 245, 250), (240, 200, 60), "nordstern")
        elif kit_style == "away":
            _draw_club_crest(draw, crest_cx, crest_cy, int(34 * s), (14, 28, 62), (232, 186, 56), (248, 248, 252), "kronberg")
        else:
            _draw_club_crest(draw, crest_cx, crest_cy, int(34 * s), (22, 26, 32), (156, 232, 30), (245, 248, 245), "nordstern")

        # Small athletic maker emblem on right chest (U ~ 0.165, V ~ 0.775)
        mx, my = _uv_to_px(0.165, 0.775, w, h)
        m_col = trim_col if kit_style != "gk" else dark_col
        draw.polygon([
            (mx - int(22 * s), my + int(10 * s)),
            (mx - int(4 * s), my - int(12 * s)),
            (mx + int(6 * s), my - int(12 * s)),
            (mx - int(12 * s), my + int(10 * s)),
        ], fill=m_col)
        draw.polygon([
            (mx + int(2 * s), my + int(10 * s)),
            (mx + int(18 * s), my - int(12 * s)),
            (mx + int(26 * s), my - int(12 * s)),
            (mx + int(10 * s), my + int(10 * s)),
        ], fill=m_col)

        # Clean chest wordmark / sponsor graphic (U = 0.25, V = 0.605)
        font_word = cu.load_font(max(12, int(34 * s)))
        wx, wy = _uv_to_px(0.25, 0.605, w, h)
        word_col = trim_col if kit_style != "gk" else (245, 250, 240)
        word_out = dark_col if kit_style != "away" else None
        _draw_outlined_text(draw, (wx, wy), club_word, font_word, word_col, word_out, stroke_w=max(1, int(3 * s)))

        # Small front chest number below crest/center (U = 0.25, V = 0.70)
        if number:
            font_small = cu.load_font(max(14, int(52 * s)))
            snx, sny = _uv_to_px(0.25, 0.705, w, h)
            _draw_outlined_text(draw, (snx, sny), number, font_small, num_col, num_outline, stroke_w=max(1, int(3 * s)))

    # Large crisp BACK NUMBER centered on right half (U = 0.75, V = 0.59)
    if number:
        # Clean squad stripe bar across upper back (V = 0.805)
        bx0, by0 = _uv_to_px(0.61, 0.825, w, h)
        bx1, by1 = _uv_to_px(0.89, 0.795, w, h)
        draw.rectangle([bx0, by0, bx1, by1], fill=trim_col)

        # Large bold back number!
        font_sz = int(260 * s) if len(number) == 1 else int(228 * s)
        font_big = cu.load_font(max(24, font_sz))
        bnx, bny = _uv_to_px(0.75, 0.585, w, h)
        _draw_outlined_text(draw, (bnx, bny), number, font_big, num_col, num_outline, stroke_w=max(2, int(7 * s)))

        # Small bottom back hem accent bar
        hx0, hy0 = _uv_to_px(0.66, 0.345, w, h)
        hx1, hy1 = _uv_to_px(0.84, 0.328, w, h)
        draw.rectangle([hx0, hy0, hx1, hy1], fill=trim_col)

    # Bottom strip: Sleeves (x in [0, 70%]) & Collar (x in [70%, 100%])
    collar_x = int(w * 0.70)
    draw.rectangle([0, sleeve_y, collar_x, h], fill=base_col)
    # Sleeve cuff trim at very bottom (V in [0.00, 0.045])
    cuff_y = int(h * 0.955)
    draw.rectangle([0, cuff_y, collar_x, h], fill=trim_col)
    draw.rectangle([0, cuff_y - int(10 * s), collar_x, cuff_y], fill=dark_col)
    # Shoulder stripe near top of sleeve strip
    draw.rectangle([0, sleeve_y, collar_x, sleeve_y + int(18 * s)], fill=dark_col)

    # Collar region (solid crisp trim color with subtle ribbed lines)
    draw.rectangle([collar_x, sleeve_y, w, h], fill=trim_col)
    for ry in range(sleeve_y, h, max(4, int(10 * s))):
        draw.line([(collar_x, ry), (w, ry)], fill=_mul_rgb(trim_col, 0.90), width=max(1, int(2 * s)))

    img.save(filepath, "PNG")


def generate_shorts_texture(filepath, base_col, stripe_col, trim_col, size=512):
    """Generate clean athletic football shorts texture (side stripes at U=0.25 & U=0.75)."""
    w = h = size
    s = size / 512.0
    img = Image.new("RGB", (w, h), base_col)
    draw = ImageDraw.Draw(img)

    # Subtle horizontal fabric weave gradient
    for y in range(h):
        f = 0.96 + 0.05 * math.sin((y / float(h)) * math.pi)
        draw.line([(0, y), (w, y)], fill=_mul_rgb(base_col, f))

    # Elastic waistband at top (V in [0.88, 1.00] -> y in [0, 0.12*h])
    wb_h = int(h * 0.12)
    draw.rectangle([0, 0, w, wb_h], fill=_mul_rgb(base_col, 0.88))
    for y in range(int(8 * s), wb_h, max(4, int(12 * s))):
        draw.line([(0, y), (w, y)], fill=_mul_rgb(base_col, 0.78), width=max(1, int(2 * s)))

    # Outer leg side stripes at U=0.25 and U=0.75
    sw = max(6, int(22 * s))
    for u_center in (0.25, 0.75):
        cx = int(w * u_center)
        draw.rectangle([cx - sw, wb_h, cx + sw, h], fill=stripe_col)
        draw.rectangle([cx - sw - int(5 * s), wb_h, cx - sw, h], fill=trim_col)
        draw.rectangle([cx + sw, wb_h, cx + sw + int(5 * s), h], fill=trim_col)

    # Bottom hem trim (V in [0.00, 0.07] -> y in [0.93*h, h])
    hem_y = int(h * 0.93)
    draw.rectangle([0, hem_y, w, h], fill=trim_col)

    img.save(filepath, "PNG")


def generate_socks_texture(filepath, base_col, stripe_col, accent_col, size=512):
    """Generate knee-high football sock texture with double turnover stripes & knit ribs."""
    w = h = size
    s = size / 512.0
    img = Image.new("RGB", (w, h), base_col)
    draw = ImageDraw.Draw(img)

    # Vertical ribbed athletic knit lines
    step = max(4, int(8 * s))
    for x in range(0, w, step):
        draw.rectangle([x, 0, x + max(1, step // 3), h], fill=_mul_rgb(base_col, 0.92))

    # Top turnover cuff with classic double horizontal athletic stripes (V in [0.76, 0.96])
    draw.rectangle([0, int(h * 0.04), w, int(h * 0.11)], fill=stripe_col)
    draw.rectangle([0, int(h * 0.14), w, int(h * 0.19)], fill=stripe_col)
    draw.rectangle([0, int(h * 0.21), w, int(h * 0.23)], fill=accent_col)

    # Subtle ankle compression band (V in [0.06, 0.16])
    draw.rectangle([0, int(h * 0.84), w, int(h * 0.93)], fill=_mul_rgb(base_col, 0.86))

    img.save(filepath, "PNG")


def generate_boots_texture(filepath, size=512):
    """Generate modern black & electric-orange pro football boots texture."""
    w = h = size
    s = size / 512.0
    dark_upper = (24, 26, 32)
    carbon_sole = (14, 15, 18)
    orange = (255, 92, 18)
    orange_bright = (255, 148, 38)
    silver = (210, 215, 224)

    img = Image.new("RGB", (w, h), dark_upper)
    draw = ImageDraw.Draw(img)

    # Subtle textured synthetic leather grid on upper
    for y in range(0, int(h * 0.82), max(4, int(12 * s))):
        for x in range(0, w, max(4, int(12 * s))):
            if ((x + y) // max(4, int(12 * s))) % 2 == 0:
                draw.rectangle([x, y, x + max(2, int(6 * s)), y + max(2, int(6 * s))], fill=(30, 33, 40))

    # Soleplate strip at bottom (V in [0.00, 0.18] -> y in [0.82*h, h])
    sole_y = int(h * 0.82)
    draw.rectangle([0, sole_y, w, h], fill=carbon_sole)
    draw.rectangle([0, sole_y, w, sole_y + int(12 * s)], fill=orange)

    # Dynamic electric-orange side chevrons/swooshes on both sides of boot (U ~ 0.22 and U ~ 0.78)
    for side_x in (int(w * 0.20), int(w * 0.80)):
        dir_x = 1 if side_x < w // 2 else -1
        for k in range(3):
            off = k * int(34 * s) * dir_x
            poly = [
                (side_x + off - int(36 * s) * dir_x, int(h * 0.74)),
                (side_x + off + int(18 * s) * dir_x, int(h * 0.36)),
                (side_x + off + int(36 * s) * dir_x, int(h * 0.36)),
                (side_x + off - int(18 * s) * dir_x, int(h * 0.74)),
            ]
            draw.polygon(poly, fill=orange if k < 2 else orange_bright)

    # Ankle collar accent at top (V in [0.90, 1.00] -> y in [0, 0.10*h])
    draw.rectangle([0, 0, w, int(h * 0.08)], fill=(38, 40, 48))
    draw.rectangle([0, int(h * 0.08), w, int(h * 0.105)], fill=orange)

    # Top vamp laces centered at U=0.50, y in [0.14*h, 0.54*h]
    lx = w // 2
    draw.rectangle([lx - int(34 * s), int(h * 0.14), lx + int(34 * s), int(h * 0.54)], fill=(18, 20, 24))
    for i in range(6):
        ly = int(h * (0.18 + i * 0.058))
        draw.line([(lx - int(26 * s), ly), (lx + int(26 * s), ly + int(14 * s))], fill=orange_bright, width=max(2, int(6 * s)))
        draw.line([(lx + int(26 * s), ly), (lx - int(26 * s), ly + int(14 * s))], fill=silver, width=max(2, int(5 * s)))
        draw.ellipse([lx - int(30 * s), ly - int(4 * s), lx - int(22 * s), ly + int(4 * s)], fill=silver)
        draw.ellipse([lx + int(22 * s), ly - int(4 * s), lx + int(30 * s), ly + int(4 * s)], fill=silver)

    img.save(filepath, "PNG")


def generate_gk_gloves_texture(filepath, size=512):
    """Generate padded white/lime/black pro goalkeeper glove texture."""
    w = h = size
    s = size / 512.0
    lime = (156, 232, 30)
    black = (24, 28, 34)
    white_latex = (244, 246, 242)

    img = Image.new("RGB", (w, h), white_latex)
    draw = ImageDraw.Draw(img)

    # Backhand (top half: V in [0.50, 1.00] -> y in [0, h//2])
    draw.rectangle([0, 0, w, h // 2], fill=black)
    # Padded lime geometric armor zones on knuckles/fingers
    for x0 in range(int(24 * s), w - int(24 * s), int(84 * s)):
        draw.rounded_rectangle(
            [x0, int(24 * s), x0 + int(64 * s), int(125 * s)],
            radius=int(12 * s),
            fill=lime,
            outline=(240, 248, 230),
            width=max(1, int(3 * s)),
        )
    # Bold diagonal stripe across backhand
    draw.polygon([
        (0, int(145 * s)), (w, int(185 * s)), (w, int(230 * s)), (0, int(190 * s))
    ], fill=lime)

    # Latex palm (V in [0.18, 0.50] -> y in [h//2, 0.82*h]) with subtle grip dimples
    wrist_y = int(h * 0.82)
    draw.rectangle([0, h // 2, w, wrist_y], fill=white_latex)
    for y in range(h // 2 + int(10 * s), wrist_y - int(8 * s), max(6, int(14 * s))):
        for x in range(int(10 * s), w - int(10 * s), max(6, int(14 * s))):
            draw.ellipse([x, y, x + max(2, int(4 * s)), y + max(2, int(4 * s))], fill=(224, 228, 222))
    # Flex crease lines on palm
    draw.line([(0, int(h * 0.64)), (w, int(h * 0.68))], fill=(205, 210, 205), width=max(2, int(4 * s)))

    # Velcro wrist cuff (V in [0.00, 0.18] -> y in [0.82*h, h])
    draw.rectangle([0, wrist_y, w, h], fill=black)
    draw.rectangle([int(40 * s), wrist_y + int(18 * s), w - int(40 * s), h - int(18 * s)], fill=lime)
    draw.rectangle([int(64 * s), wrist_y + int(32 * s), w - int(64 * s), h - int(32 * s)], fill=black)

    img.save(filepath, "PNG")


def generate_fabric_normal_texture(filepath, size=512):
    """Generate subtle athletic jersey micro-mesh tangent-space normal map."""
    w = h = size
    height_img = Image.new("L", (w, h), 128)
    pix = height_img.load()
    # Procedural breathable athletic diamond/hex knit micro-mesh
    period = 8.0
    two_pi = 2.0 * math.pi
    for y in range(h):
        sy = math.sin(two_pi * y / period)
        cy = math.cos(two_pi * y / period)
        for x in range(w):
            sx = math.sin(two_pi * x / period)
            d1 = math.sin(two_pi * (x + y) / period)
            d2 = math.sin(two_pi * (x - y) / period)
            val = 128.0 + 36.0 * (sx * cy) + 22.0 * (d1 * d2) + 14.0 * sy
            pix[x, y] = _clamp_byte(val)
    normal_img = cu.height_to_normal_image(height_img, strength=1.8)
    normal_img.save(filepath, "PNG")


def generate_all_textures():
    """Generate all 21 canonical player textures plus downscaled LOD caches."""
    cu.ensure_dir(TEX_PLAYERS_DIR)
    print("[TEXTURES] Generating 21 original player textures...")

    # 1. Four distinct skin/face textures (1024x1024)
    generate_skin_texture(
        os.path.join(TEX_PLAYERS_DIR, "skin_light.png"),
        base_rgb=(214, 166, 134),
        shadow_rgb=(156, 108, 82),
        blush_rgb=(204, 120, 108),
        lip_rgb=(176, 106, 98),
        iris_rgb=(58, 108, 136),
        brow_rgb=(74, 50, 34),
        facial_hair="none",
        size=1024,
    )
    generate_skin_texture(
        os.path.join(TEX_PLAYERS_DIR, "skin_medium.png"),
        base_rgb=(190, 138, 104),
        shadow_rgb=(134, 88, 60),
        blush_rgb=(182, 102, 86),
        lip_rgb=(156, 92, 82),
        iris_rgb=(82, 58, 34),
        brow_rgb=(44, 30, 22),
        facial_hair="stubble",
        size=1024,
    )
    generate_skin_texture(
        os.path.join(TEX_PLAYERS_DIR, "skin_tan.png"),
        base_rgb=(176, 124, 88),
        shadow_rgb=(120, 76, 48),
        blush_rgb=(164, 92, 74),
        lip_rgb=(142, 82, 72),
        iris_rgb=(66, 44, 28),
        brow_rgb=(36, 26, 20),
        facial_hair="beard",
        size=1024,
    )
    generate_skin_texture(
        os.path.join(TEX_PLAYERS_DIR, "skin_dark.png"),
        base_rgb=(108, 68, 46),
        shadow_rgb=(66, 38, 24),
        blush_rgb=(116, 62, 50),
        lip_rgb=(92, 52, 46),
        iris_rgb=(42, 26, 18),
        brow_rgb=(22, 18, 16),
        facial_hair="none",
        size=1024,
    )

    # 2. Swappable jersey textures (1024x1024)
    for num in ("7", "9", "10"):
        generate_jersey_texture(os.path.join(TEX_PLAYERS_DIR, f"kit_home_{num}.png"), "home", num, size=1024)
    for num in ("4", "8", "11"):
        generate_jersey_texture(os.path.join(TEX_PLAYERS_DIR, f"kit_away_{num}.png"), "away", num, size=1024)
    generate_jersey_texture(os.path.join(TEX_PLAYERS_DIR, "kit_gk_1.png"), "gk", "1", size=1024)
    generate_jersey_texture(os.path.join(TEX_PLAYERS_DIR, "kit_template_blank.png"), "blank", "", size=1024)

    # 3. Shorts textures (512x512)
    generate_shorts_texture(
        os.path.join(TEX_PLAYERS_DIR, "kit_shorts_home.png"),
        base_col=(244, 246, 250), stripe_col=(198, 24, 38), trim_col=(152, 16, 28), size=512,
    )
    generate_shorts_texture(
        os.path.join(TEX_PLAYERS_DIR, "kit_shorts_away.png"),
        base_col=(18, 36, 76), stripe_col=(232, 186, 56), trim_col=(12, 24, 54), size=512,
    )
    generate_shorts_texture(
        os.path.join(TEX_PLAYERS_DIR, "kit_shorts_gk.png"),
        base_col=(24, 28, 34), stripe_col=(156, 232, 30), trim_col=(156, 232, 30), size=512,
    )

    # 4. Socks textures (512x512)
    generate_socks_texture(
        os.path.join(TEX_PLAYERS_DIR, "kit_socks_home.png"),
        base_col=(196, 24, 38), stripe_col=(246, 247, 250), accent_col=(145, 14, 24), size=512,
    )
    generate_socks_texture(
        os.path.join(TEX_PLAYERS_DIR, "kit_socks_away.png"),
        base_col=(18, 36, 76), stripe_col=(232, 186, 56), accent_col=(246, 247, 250), size=512,
    )
    generate_socks_texture(
        os.path.join(TEX_PLAYERS_DIR, "kit_socks_gk.png"),
        base_col=(152, 228, 30), stripe_col=(24, 28, 34), accent_col=(245, 248, 242), size=512,
    )

    # 5. Boots, GK Gloves & Fabric Normal Map (512x512)
    generate_boots_texture(os.path.join(TEX_PLAYERS_DIR, "boots_pro.png"), size=512)
    generate_gk_gloves_texture(os.path.join(TEX_PLAYERS_DIR, "gk_gloves.png"), size=512)
    generate_fabric_normal_texture(os.path.join(TEX_PLAYERS_DIR, "fabric_normal.png"), size=512)

    print("[TEXTURES] All 21 canonical textures generated in assets/textures/players/.")


def get_lod_texture_path(filename: str, target_size: int) -> str:
    """Return path to texture at target_size (using cached downscaled variant if smaller than canonical)."""
    canonical = os.path.join(TEX_PLAYERS_DIR, filename)
    with Image.open(canonical) as im:
        if im.width <= target_size:
            return canonical
        cache_dir = cu.ensure_dir(os.path.join(TEX_PLAYERS_DIR, f"_lod_{target_size}"))
        cached = os.path.join(cache_dir, filename)
        if not os.path.exists(cached) or os.path.getmtime(canonical) > os.path.getmtime(cached):
            resized = im.resize((target_size, target_size), Image.Resampling.LANCZOS)
            resized.save(cached, "PNG")
        return cached


# =============================================================================
# 2. BMESH ANATOMICAL LOFTING & SCULPTING BUILDERS
# =============================================================================

def _make_bm_helpers(bm):
    uv_layer = bm.loops.layers.uv.verify()
    zone_layer = bm.verts.layers.int.get("skin_zone")
    if zone_layer is None:
        zone_layer = bm.verts.layers.int.new("skin_zone")
    return uv_layer, zone_layer


def add_lofted_tube(
    bm,
    rings_pts,
    mat_index: int,
    zone_id: int,
    ring_uvs=None,
    cap_start: bool = False,
    cap_end: bool = False,
    closed_u: bool = True,
    flip_normals: bool = False,
):
    """
    Create a smooth lofted tubular surface from rings_pts: list of rings, each a list of Vector(x,y,z).
    If closed_u=True, each ring wraps around modulo N.
    If ring_uvs is provided:
      - rings_uvs[r][c] gives (u, v) for vertex (r, c), with optional extra seam uv rings_uvs[r][N] for closed wrap!
    Returns list of created BMVerts and BMFaces.
    """
    uv_layer, zone_layer = _make_bm_helpers(bm)
    n_rings = len(rings_pts)
    n_cols = len(rings_pts[0])

    vert_grid = []
    for r in range(n_rings):
        row = []
        for c in range(n_cols):
            v = bm.verts.new(rings_pts[r][c])
            v[zone_layer] = zone_id
            row.append(v)
        vert_grid.append(row)

    faces = []
    c_limit = n_cols if closed_u else (n_cols - 1)
    for r in range(n_rings - 1):
        for c in range(c_limit):
            c_next = (c + 1) % n_cols
            v00 = vert_grid[r][c]
            v01 = vert_grid[r][c_next]
            v11 = vert_grid[r + 1][c_next]
            v10 = vert_grid[r + 1][c]
            quad = (v00, v10, v11, v01) if flip_normals else (v00, v01, v11, v10)
            try:
                f = bm.faces.new(quad)
            except ValueError:
                continue
            f.material_index = mat_index
            faces.append(f)

            if ring_uvs is not None:
                c_uv_next = c + 1 if (closed_u and len(ring_uvs[r]) > n_cols) else c_next
                uv00 = ring_uvs[r][c]
                uv01 = ring_uvs[r][c_uv_next]
                uv11 = ring_uvs[r + 1][c_uv_next]
                uv10 = ring_uvs[r + 1][c]
                uv_quad = (uv00, uv10, uv11, uv01) if flip_normals else (uv00, uv01, uv11, uv10)
                for loop, uv in zip(f.loops, uv_quad):
                    loop[uv_layer].uv = uv

    def _add_cap(ring_idx, invert):
        row = vert_grid[ring_idx]
        center_co = sum((v.co for v in row), Vector((0.0, 0.0, 0.0))) / float(len(row))
        vc = bm.verts.new(center_co)
        vc[zone_layer] = zone_id
        for c in range(n_cols):
            c_next = (c + 1) % n_cols
            tri = (vc, row[c_next], row[c]) if invert else (vc, row[c], row[c_next])
            try:
                f = bm.faces.new(tri)
            except ValueError:
                continue
            f.material_index = mat_index
            faces.append(f)
            if ring_uvs is not None:
                c_uv_next = c + 1 if len(ring_uvs[ring_idx]) > n_cols else c_next
                uv_a = ring_uvs[ring_idx][c]
                uv_b = ring_uvs[ring_idx][c_uv_next]
                uv_c = ((uv_a[0] + uv_b[0]) * 0.5, uv_a[1])
                uv_tri = (uv_c, uv_b, uv_a) if invert else (uv_c, uv_a, uv_b)
                for loop, uv in zip(f.loops, uv_tri):
                    loop[uv_layer].uv = uv

    if cap_start:
        _add_cap(0, invert=not flip_normals)
    if cap_end:
        _add_cap(n_rings - 1, invert=flip_normals)

    return vert_grid, faces


def _assign_body_skin_uvs(faces, bm, u_range=(0.1, 0.9), v_range=(0.04, 0.21)):
    """Map faces cleanly into the bottom 25% body skin region of skin_*.png."""
    uv_layer = bm.loops.layers.uv.verify()
    u0, u1 = u_range
    v0, v1 = v_range
    um = 0.5 * (u0 + u1)
    vm = 0.5 * (v0 + v1)
    for f in faces:
        for loop in f.loops:
            co = loop.vert.co
            u = um + math.sin(co.x * 4.0 + co.y * 4.0) * (u1 - u0) * 0.35
            v = vm + math.cos(co.z * 3.0) * (v1 - v0) * 0.35
            loop[uv_layer].uv = (u, v)


def _limb_frame(p0: Vector, p1: Vector, ref_forward=Vector((0.0, -1.0, 0.0))):
    """Return orthonormal frame (tangent, right_axis, forward_axis) along segment p0->p1."""
    t = (p1 - p0).normalized()
    # Project ref_forward orthogonal to t
    f = ref_forward - t * ref_forward.dot(t)
    if f.length < 1e-4:
        f = Vector((0.0, 0.0, 1.0)) - t * t.z
    f.normalize()
    r = f.cross(t).normalized()
    return t, r, f


# -----------------------------------------------------------------------------
# HEAD, FACE, EARS & NECK
# -----------------------------------------------------------------------------

def _head_surface_point(tz: float, theta: float) -> Vector:
    """
    Evaluate a realistic athletic human head point at normalized height tz in [0, 1]
    (Z from 1.574 chin to 1.800 crown) and azimuth theta in [-pi, pi]
    (theta=0 is front face -Y, theta=+pi/2 is left +X, theta=-pi/2 is right -X, +/-pi is back +Y).
    Uses a true rounded spherical cranium on the upper half and natural tapered athletic jawline below.
    """
    z_bot = 1.574
    z_top = 1.800
    z = z_bot + tz * (z_top - z_bot)

    # Full spherical cranium dome on upper half (tz >= 0.45), natural human jaw taper below
    if tz >= 0.45:
        u = (tz - 0.45) / 0.55  # 0 at eye/cheek level -> 1 at crown apex
        # True circular arc sqrt(1 - u^2) stays broad across forehead/temples/parietal bones!
        dome = math.sqrt(max(0.015, 1.0 - (u ** 2.05)))
        rx_base = 0.082 * dome
        ry_front = 0.098 * dome
        ry_back = 0.108 * dome
    else:
        jaw_t = max(0.0, tz / 0.45)  # 0 at chin -> 1 at cheekbones
        # Smooth anatomical jaw taper (not a sharp V or flat box)
        curve = math.sin(jaw_t * math.pi * 0.5)
        rx_base = 0.032 + 0.050 * (curve ** 0.78)
        ry_front = 0.052 + 0.046 * (curve ** 0.72)
        ry_back = 0.044 + 0.064 * (curve ** 0.85)

    ct = math.cos(theta)  # +1 at front (-Y), -1 at back (+Y)
    st = math.sin(theta)  # +1 at left (+X), -1 at right (-X)

    ry = ry_front if ct >= 0.0 else ry_back
    x = rx_base * st
    y = -ry * ct

    # Natural occipital roundness toward back on upper cranium
    if tz > 0.45:
        y += 0.009 * math.sin(((tz - 0.45) / 0.55) * math.pi)

    # --- Sculpted Anatomical Facial Landmarks (front face, ct > 0) ---
    if ct > 0.0:
        # 1. Brow ridge (tz ~ 0.61)
        brow_z = math.exp(-((tz - 0.61) / 0.065) ** 2)
        brow_a = math.exp(-(theta / 0.62) ** 2)
        y -= 0.006 * brow_z * brow_a

        # 2. Subtle eye socket recess (tz ~ 0.52, theta ~ +/-0.36)
        eye_z = math.exp(-((tz - 0.52) / 0.055) ** 2)
        eye_a = math.exp(-((abs(theta) - 0.36) / 0.18) ** 2)
        y += 0.005 * eye_z * eye_a

        # 3. Sculpted Nose Bridge & Tip (tz ~ 0.34..0.56, |theta| < 0.22)
        nose_a = math.exp(-(theta / 0.14) ** 2)
        nose_tip = math.exp(-((tz - 0.365) / 0.060) ** 2)
        nose_bridge = math.exp(-((tz - 0.46) / 0.090) ** 2)
        y -= (0.0165 * nose_tip + 0.009 * nose_bridge) * nose_a

        # 4. Subtle cheekbones (tz ~ 0.42, theta ~ +/-0.72)
        cheek_z = math.exp(-((tz - 0.42) / 0.09) ** 2)
        cheek_a = math.exp(-((abs(theta) - 0.72) / 0.28) ** 2)
        x += (1.0 if st >= 0 else -1.0) * 0.004 * cheek_z * cheek_a
        y -= 0.003 * cheek_z * cheek_a

        # 5. Subtle lips & rounded chin prominence
        lip_z = math.exp(-((tz - 0.22) / 0.048) ** 2)
        lip_a = math.exp(-(theta / 0.24) ** 2)
        y -= 0.005 * lip_z * lip_a

        chin_z = math.exp(-((tz - 0.09) / 0.065) ** 2)
        chin_a = math.exp(-(theta / 0.36) ** 2)
        y -= 0.007 * chin_z * chin_a

    # Athletic jaw angle definition on sides (tz ~ 0.24, theta ~ +/-1.12)
    jaw_z = math.exp(-((tz - 0.25) / 0.10) ** 2)
    jaw_a = math.exp(-((abs(theta) - 1.12) / 0.34) ** 2)
    x += (1.0 if st >= 0 else -1.0) * 0.0045 * jaw_z * jaw_a

    return Vector((x, y, z))


def build_head_and_neck(bm, cfg):
    """Build sculpted athletic head, natural tucked ears, and muscular neck transition."""
    # --- 1. Sculpted Head ---
    n_c = cfg["head_c"]
    n_r = cfg["head_r"]
    rings_pts = []
    ring_uvs = []

    tz_list = [0.015 + 0.975 * (i / float(n_r)) for i in range(n_r + 1)]

    for tz in tz_list:
        row_pts = []
        row_uvs = []
        z_est = 1.574 + tz * (1.800 - 1.574)
        v_coord = 0.28 + 0.70 * ((z_est - 1.574) / (1.800 - 1.574))
        v_coord = max(0.26, min(0.99, v_coord))

        for c in range(n_c):
            frac = c / float(n_c)
            theta = -math.pi + frac * 2.0 * math.pi
            pt = _head_surface_point(tz, theta)
            row_pts.append(pt)
            row_uvs.append((frac, v_coord))
        row_uvs.append((1.0, v_coord))
        rings_pts.append(row_pts)
        ring_uvs.append(row_uvs)

    add_lofted_tube(
        bm, rings_pts, mat_index=MAT_SKIN, zone_id=ZONE_HEAD,
        ring_uvs=ring_uvs, cap_start=True, cap_end=True, closed_u=True, flip_normals=False,
    )

    # --- 2. Natural Tucked Ears (both sides at X = +/-0.077..0.089, Z = 1.652..1.706) ---
    ear_c = 6 if cfg["ear_detail"] == 0 else (8 if cfg["ear_detail"] == 1 else 10)
    ear_r = 2 if cfg["ear_detail"] == 0 else (3 if cfg["ear_detail"] == 1 else 4)
    for side in (-1.0, 1.0):
        e_rings = []
        e_uvs = []
        u_ear = 0.75 if side > 0 else 0.25
        for r in range(ear_r + 1):
            t = r / float(ear_r)  # 0 = tucked into skull, 1 = rounded outer rim
            x_out = side * (0.075 + 0.012 * math.sin(t * math.pi * 0.65))
            # Rounded smooth ear thickness tapering gently at edge
            scale_rad = 1.0 - 0.35 * (t ** 2)
            ry_e = 0.014 * scale_rad
            rz_e = 0.024 * scale_rad
            row = []
            uv_row = []
            for c in range(ear_c):
                ang = (c / float(ear_c)) * 2.0 * math.pi
                ey = 0.010 + ry_e * math.cos(ang) + 0.004 * t
                ez = 1.678 + rz_e * math.sin(ang)
                row.append(Vector((x_out, ey, ez)))
                uv_row.append((u_ear + 0.008 * math.cos(ang), 0.56 + 0.015 * math.sin(ang)))
            uv_row.append(uv_row[0])
            e_rings.append(row)
            e_uvs.append(uv_row)
        add_lofted_tube(
            bm, e_rings, mat_index=MAT_SKIN, zone_id=ZONE_HEAD_LOCKED,
            ring_uvs=e_uvs, cap_start=False, cap_end=True, closed_u=True,
            flip_normals=(side < 0),
        )

    # --- 3. Muscular Athletic Neck (Z = 1.480..1.605) ---
    n_nc = cfg["neck_c"]
    n_nr = cfg["neck_r"]
    neck_rings = []
    for r in range(n_nr + 1):
        t = r / float(n_nr)
        z = 1.480 + t * (1.605 - 1.480)
        # Broader athletic trapezius base smoothly rising into skull
        rx = 0.070 - 0.014 * (t ** 0.75)
        ry = 0.068 - 0.012 * (t ** 0.75)
        y_off = 0.012 - 0.008 * t
        row = []
        for c in range(n_nc):
            theta = -math.pi + (c / float(n_nc)) * 2.0 * math.pi
            row.append(Vector((rx * math.sin(theta), y_off - ry * math.cos(theta), z)))
        neck_rings.append(row)

    _, neck_faces = add_lofted_tube(
        bm, neck_rings, mat_index=MAT_SKIN, zone_id=ZONE_HEAD,
        cap_start=False, cap_end=False, closed_u=True,
    )
    _assign_body_skin_uvs(neck_faces, bm)


# -----------------------------------------------------------------------------
# 5 DISTINCT HAIRSTYLES (skinned 100% to Head via ZONE_HEAD_LOCKED)
# -----------------------------------------------------------------------------

def build_hair(bm, style: str, cfg):
    """Build distinct anatomical footballer hairstyle hugging the full cranium naturally."""
    detail = cfg["hair_detail"]

    n_c = 12 if detail == 0 else (20 if detail == 1 else 28)
    n_r = 6 if detail == 0 else (10 if detail == 1 else 14)

    rings_pts = []
    ring_uvs = []

    for r in range(n_r + 1):
        u_v = r / float(n_r)  # 0 = lower hairline edge, 1 = crown apex
        row_pts = []
        row_uvs = []
        for c in range(n_c):
            frac = c / float(n_c)
            theta = -math.pi + frac * 2.0 * math.pi
            ct = math.cos(theta)  # +1 front forehead, 0 temples/ears, -1 back nape

            # Realistic anatomical hairline around the head:
            # Forehead (ct=+1): tz ~ 0.71, Temples (ct=0): tz ~ 0.56, Nape (ct=-1): tz ~ 0.36
            fore_w = max(0.0, ct)
            back_w = max(0.0, -ct)
            side_w = 1.0 - abs(ct)

            if style == "medium_swept":
                tz_low = 0.69 * fore_w + 0.49 * side_w + 0.32 * back_w
            elif style == "buzz_cut":
                tz_low = 0.72 * fore_w + 0.57 * side_w + 0.42 * back_w
            elif style == "curly_afro":
                tz_low = 0.70 * fore_w + 0.56 * side_w + 0.40 * back_w
            elif style == "top_knot":
                tz_low = 0.71 * fore_w + 0.56 * side_w + 0.38 * back_w
            else:  # short_fade
                tz_low = 0.71 * fore_w + 0.55 * side_w + 0.38 * back_w

            tz = tz_low + u_v * (0.992 - tz_low)
            base_pt = _head_surface_point(tz, theta)
            head_center = Vector((0.0, 0.008, 1.690))
            normal_dir = (base_pt - head_center).normalized()

            # Smooth fade taper from hairline edge into full volume
            fade_edge = math.sin(min(1.0, u_v * 2.5) * math.pi * 0.5)
            # Broad crown mask (active across whole upper dome tz > 0.66!)
            top_mask = max(0.0, min(1.0, (tz - 0.64) / 0.28))
            top_smooth = top_mask * top_mask * (3.0 - 2.0 * top_mask)

            if style == "buzz_cut":
                # Tight clean athletic buzz cut hugging entire upper cranium
                thick = 0.0035 + 0.005 * fade_edge
            elif style == "short_fade":
                # Clean faded sides/back + athletic full textured quiff across entire top
                side_thick = 0.0045 * fade_edge
                quiff = (0.017 + 0.008 * fore_w) * top_smooth
                ridge = 0.0022 * math.sin(theta * 6.0 + u_v * 4.0) * top_smooth
                thick = side_thick + quiff + ridge
            elif style == "curly_afro":
                # Full rounded athletic afro-fade crown (broad spherical silhouette, NOT pointy!)
                side_thick = 0.005 * fade_edge
                # Keep crown thick across sides of top (tz 0.68..0.92) and slightly flatter at very top
                crown_shape = (top_smooth ** 0.75) * (1.0 - 0.18 * max(0.0, tz - 0.90) / 0.10)
                crown_vol = 0.032 * crown_shape
                curl = (
                    0.0045 * math.sin(theta * 10.0 + u_v * 12.0)
                    + 0.0035 * math.cos(theta * 14.0 - u_v * 9.0)
                ) * (0.25 + 0.75 * top_smooth)
                thick = side_thick + crown_vol + curl
            elif style == "medium_swept":
                # Fuller swept-back athletic volume covering temples, sides & forehead wave
                vol = 0.009 * fade_edge + 0.019 * (0.35 + 0.65 * top_smooth)
                sweep = 0.004 * math.sin(theta * 7.0 - u_v * 5.0) * fade_edge
                fringe = 0.008 * fore_w * math.exp(-((u_v - 0.22) / 0.20) ** 2)
                thick = vol + sweep + fringe
            elif style == "top_knot":
                # Slicked tight sides & pulled-back top converging to bun
                thick = 0.0045 + 0.008 * fade_edge + 0.0018 * math.sin(theta * 8.0) * fade_edge
            else:
                thick = 0.009

            pt = base_pt + normal_dir * thick
            if style == "medium_swept":
                pt.y += 0.010 * top_smooth * fade_edge
            elif style == "short_fade":
                pt.z += 0.005 * top_smooth * fore_w

            row_pts.append(pt)
            row_uvs.append((frac, u_v))
        row_uvs.append((1.0, u_v))
        rings_pts.append(row_pts)
        ring_uvs.append(row_uvs)

    add_lofted_tube(
        bm, rings_pts, mat_index=MAT_HAIR, zone_id=ZONE_HEAD_LOCKED,
        ring_uvs=ring_uvs, cap_start=False, cap_end=True, closed_u=True,
    )

    # Extra sculpted athletic bun / top-knot at upper back crown for 'top_knot'
    if style == "top_knot":
        bn_c = 8 if detail == 0 else (12 if detail == 1 else 16)
        knot_base = Vector((0.0, 0.094, 1.770))
        knot_dir = Vector((0.0, 0.76, 0.65)).normalized()
        t_ax, r_ax, f_ax = _limb_frame(knot_base, knot_base + knot_dir, Vector((0.0, 0.0, 1.0)))
        bun_prof = [
            (0.000, 0.016),
            (0.010, 0.013),
            (0.022, 0.026),
            (0.040, 0.030),
            (0.056, 0.024),
            (0.068, 0.010),
        ]
        if detail == 0:
            bun_prof = [bun_prof[0], bun_prof[1], bun_prof[3], bun_prof[5]]
        b_rings = []
        b_uvs = []
        for idx, (dist, rad) in enumerate(bun_prof):
            v_uv = idx / float(len(bun_prof) - 1)
            c_pos = knot_base + t_ax * dist
            row = []
            uv_row = []
            for c in range(bn_c):
                ang = (c / float(bn_c)) * 2.0 * math.pi
                rad_mod = rad * (1.0 + 0.08 * math.sin(ang * 3.0 + dist * 40.0))
                pt = c_pos + (r_ax * math.cos(ang) + f_ax * math.sin(ang)) * rad_mod
                row.append(pt)
                uv_row.append((c / float(bn_c), v_uv))
            uv_row.append((1.0, v_uv))
            b_rings.append(row)
            b_uvs.append(uv_row)
        add_lofted_tube(
            bm, b_rings, mat_index=MAT_HAIR, zone_id=ZONE_HEAD_LOCKED,
            ring_uvs=b_uvs, cap_start=False, cap_end=True, closed_u=True,
        )


# -----------------------------------------------------------------------------
# ATHLETIC TORSO / JERSEY & COLLAR (Exact Non-Mirrored Front & Back UVs!)
# -----------------------------------------------------------------------------

def build_torso_and_collar(bm, cfg):
    """
    Build sculpted V-taper athletic footballer torso/jersey (Z = 0.915..1.500)
    with exact split FRONT (U in [0, 0.5]) and BACK (U in [0.5, 1.0]) planar UVs
    so front crest & back number are crisp and NEVER mirrored!
    """
    uv_layer, zone_layer = _make_bm_helpers(bm)
    # Ensure even circumferential segments so left (+X) and right (-X) side seams align cleanly!
    n_c = cfg["torso_c"]
    if n_c % 2 != 0:
        n_c += 1
    n_r = cfg["torso_r"]

    # Anatomical torso profile keyframes: (z, rx, ry_front, ry_back, y_center)
    profile = [
        (0.910, 0.175, 0.118, 0.122, 0.002),  # Jersey hem cleanly draping OVER shorts
        (0.985, 0.160, 0.110, 0.113, 0.002),  # Lower waist
        (1.070, 0.152, 0.105, 0.107, 0.001),  # Athletic tapered waist
        (1.175, 0.168, 0.114, 0.112, 0.000),  # Lower ribcage / lats
        (1.285, 0.188, 0.126, 0.120, -0.002), # Mid-chest
        (1.365, 0.204, 0.132, 0.122, -0.003), # Pectorals / upper back
        (1.435, 0.214, 0.116, 0.114, -0.001), # Broad athletic shoulders
        (1.480, 0.155, 0.092, 0.092, 0.002),  # Full muscular trapezius slope
        (1.508, 0.084, 0.076, 0.076, 0.006),  # Collar opening
    ]

    def _interp_profile(z_val):
        if z_val <= profile[0][0]:
            return profile[0][1:]
        if z_val >= profile[-1][0]:
            return profile[-1][1:]
        for i in range(len(profile) - 1):
            z0 = profile[i][0]
            z1 = profile[i + 1][0]
            if z0 <= z_val <= z1:
                t = (z_val - z0) / (z1 - z0)
                # Smoothstep blend
                ts = t * t * (3.0 - 2.0 * t)
                return tuple(profile[i][k] * (1.0 - ts) + profile[i + 1][k] * ts for k in range(1, 5))
        return profile[-1][1:]

    z_samples = [0.910 + (i / float(n_r)) * (1.508 - 0.910) for i in range(n_r + 1)]
    rings_pts = []
    for z in z_samples:
        rx, ry_f, ry_b, yc = _interp_profile(z)
        row = []
        for c in range(n_c):
            # Place c=0 at -X (right seam, theta=-pi/2) and c=n_c//2 at +X (left seam, theta=+pi/2)
            # So c in [0..n_c//2] sweeps FRONT (-Y), and c in [n_c//2..n_c] sweeps BACK (+Y)!
            theta = -0.5 * math.pi + (c / float(n_c)) * 2.0 * math.pi
            st = math.sin(theta)  # -1 at right (-X), +1 at left (+X)
            ct = math.cos(theta)  # +1 at front (-Y), -1 at back (+Y)

            # Athletic superellipse squaring on chest/back so torso isn't a round sausage
            sq = 0.92
            sx = (1.0 if st >= 0 else -1.0) * (abs(st) ** sq)
            cy_s = (1.0 if ct >= 0 else -1.0) * (abs(ct) ** sq)
            ry = ry_f if ct >= 0 else ry_b

            x = rx * sx
            y = yc - ry * cy_s

            # Subtle pectoral shelf on front chest (z ~ 1.35)
            if ct > 0.25 and 1.24 < z < 1.43:
                pec = math.exp(-((z - 1.34) / 0.055) ** 2) * math.exp(-((abs(st) - 0.42) / 0.32) ** 2)
                y -= 0.008 * pec
            # Subtle spine furrow on center back (z ~ 1.15..1.42)
            if ct < -0.5 and 1.05 < z < 1.44:
                furrow = math.exp(-(st / 0.20) ** 2)
                y -= 0.006 * furrow  # indents slightly inward toward -Y

            row.append(Vector((x, y, z)))
        rings_pts.append(row)

    _, torso_faces = add_lofted_tube(
        bm, rings_pts, mat_index=MAT_JERSEY, zone_id=ZONE_TORSO,
        cap_start=True, cap_end=False, closed_u=True,
    )

    # Assign EXACT non-mirrored Front & Back planar UVs per face!
    # Front faces (center y <= 0.002): U in [0.02, 0.48], increasing with +X (viewer's right from -Y)
    # Back faces  (center y >  0.002): U in [0.52, 0.98], DECREASING with +X (viewer's left from +Y)!
    half_width = 0.215
    for f in torso_faces:
        fc = f.calc_center_median()
        is_front = (fc.y <= 0.002)
        for loop in f.loops:
            co = loop.vert.co
            v = 0.20 + ((co.z - 0.915) / (1.500 - 0.915)) * 0.77
            v = max(0.19, min(0.98, v))
            nx = max(-1.0, min(1.0, co.x / half_width))
            if is_front:
                u = 0.25 + nx * 0.22
            else:
                # Mirrored X -> U mapping so back number reads LEFT-TO-RIGHT from behind (+Y)!
                u = 0.75 - nx * 0.22
            loop[uv_layer].uv = (u, v)

    # --- Sculpted Ribbed Athletic Collar (Z = 1.496..1.526) ---
    col_c = n_c
    col_rings = []
    col_uvs = []
    col_prof = [
        (1.496, 0.088, 0.082),
        (1.512, 0.090, 0.084),
        (1.524, 0.078, 0.074),
        (1.510, 0.068, 0.066),
    ]
    for r_i, (cz, crx, cry) in enumerate(col_prof):
        v_uv = 0.02 + (r_i / float(len(col_prof) - 1)) * 0.14
        row = []
        uv_row = []
        for c in range(col_c):
            theta = -0.5 * math.pi + (c / float(col_c)) * 2.0 * math.pi
            # Subtle V-neck dip at front center (theta ~ 0)
            v_dip = 0.018 * (max(0.0, math.cos(theta)) ** 3.0)
            pt = Vector((crx * math.sin(theta), 0.004 - cry * math.cos(theta), cz - v_dip))
            row.append(pt)
            u_uv = 0.72 + (c / float(col_c)) * 0.26
            uv_row.append((u_uv, v_uv))
        uv_row.append((0.98, v_uv))
        col_rings.append(row)
        col_uvs.append(uv_row)

    add_lofted_tube(
        bm, col_rings, mat_index=MAT_JERSEY, zone_id=ZONE_TORSO,
        ring_uvs=col_uvs, cap_start=False, cap_end=False, closed_u=True,
    )


# -----------------------------------------------------------------------------
# ATHLETIC FOOTBALL SHORTS (Zero Crotch Webbing!)
# -----------------------------------------------------------------------------

def build_shorts(bm, cfg):
    """Build pelvis waistband tucked cleanly under jersey hem + seamless left/right shorts legs."""
    # 1. Pelvis / Hip block (Z = 0.865..0.960)
    p_c = cfg["shorts_pelvis_c"]
    p_r = cfg["shorts_pelvis_r"]
    p_rings = []
    p_uvs = []
    for r in range(p_r + 1):
        t = r / float(p_r)
        z = 0.865 + t * (0.960 - 0.865)
        # Wider at hips (bottom t=0 -> 0.168), tucked cleanly inside jersey hem at waist (t=1 -> 0.148)
        rx = 0.168 - 0.020 * (t ** 1.1)
        ry_f = 0.104 - 0.008 * t
        ry_b = 0.112 - 0.009 * t
        v_uv = 0.62 + 0.36 * t
        row = []
        uv_row = []
        for c in range(p_c):
            frac = c / float(p_c)
            theta = -math.pi + frac * 2.0 * math.pi
            ct = math.cos(theta)
            st = math.sin(theta)
            ry = ry_f if ct >= 0 else ry_b
            row.append(Vector((rx * st, -ry * ct, z)))
            uv_row.append((frac, v_uv))
        uv_row.append((1.0, v_uv))
        p_rings.append(row)
        p_uvs.append(uv_row)

    add_lofted_tube(
        bm, p_rings, mat_index=MAT_SHORTS, zone_id=ZONE_TORSO,
        ring_uvs=p_uvs, cap_start=True, cap_end=True, closed_u=True,
    )

    # 2. Separate Left & Right Shorts Legs (Z = 0.725..0.900) flowing seamlessly from hip width
    l_c = cfg["shorts_leg_c"]
    l_r = cfg["shorts_leg_r"]
    for side_sign, zone_id in ((1.0, ZONE_LEG_L), (-1.0, ZONE_LEG_R)):
        p_top = Vector((side_sign * 0.086, 0.002, 0.900))
        p_bot = Vector((side_sign * 0.098, -0.005, 0.725))
        s_rings = []
        s_uvs = []
        for r in range(l_r + 1):
            t = r / float(l_r)  # 0 = hem (bottom), 1 = hip top
            pos = p_bot.lerp(p_top, t)
            # Smoothly narrows slightly into hip at top (0.086 + 0.078 = 0.164 <= pelvis 0.168!) -> zero hip ledge!
            rx = 0.086 - 0.008 * t
            ry = 0.088 + 0.008 * t
            v_uv = 0.02 + 0.60 * t
            row = []
            uv_row = []
            for c in range(l_c):
                frac = c / float(l_c)
                theta = -math.pi + frac * 2.0 * math.pi
                pt = pos + Vector((rx * math.sin(theta), -ry * math.cos(theta), 0.0))
                if side_sign > 0 and pt.x < 0.008:
                    pt.x = 0.008 + (pt.x - 0.008) * 0.25
                elif side_sign < 0 and pt.x > -0.008:
                    pt.x = -0.008 + (pt.x + 0.008) * 0.25
                row.append(pt)
                uv_row.append((frac, v_uv))
            uv_row.append((1.0, v_uv))
            s_rings.append(row)
            s_uvs.append(uv_row)

        add_lofted_tube(
            bm, s_rings, mat_index=MAT_SHORTS, zone_id=zone_id,
            ring_uvs=s_uvs, cap_start=True, cap_end=False, closed_u=True,
        )


# -----------------------------------------------------------------------------
# MUSCULAR ARMS, SLEEVES, HANDS & GOALKEEPER GLOVES
# -----------------------------------------------------------------------------

def build_arm(bm, side_sign: float, is_gk: bool, cfg):
    """
    Build sleeve + muscular arm + hand (or padded GK glove) along the EXACT
    bone chain Shoulder -> UpperArm -> ForeArm -> Hand.
    """
    suffix = "L" if side_sign > 0 else "R"
    arm_zone = ZONE_ARM_L if side_sign > 0 else ZONE_ARM_R
    hand_zone = ZONE_HAND_L if side_sign > 0 else ZONE_HAND_R

    p_sh_h = Vector(pr.BONE_MAP[f"Shoulder_{suffix}"][2])
    p_ua_h = Vector(pr.BONE_MAP[f"UpperArm_{suffix}"][2])
    p_fa_h = Vector(pr.BONE_MAP[f"ForeArm_{suffix}"][2])
    p_ha_h = Vector(pr.BONE_MAP[f"Hand_{suffix}"][2])
    p_ha_t = Vector(pr.BONE_MAP[f"Hand_{suffix}"][3])

    # Spine anchor tucked smoothly inside upper chest/shoulder so deltoid blends seamlessly!
    p_start = p_sh_h.lerp(p_ua_h, 0.45) + Vector((0.0, 0.0, -0.032))

    def _eval_arm_pos_and_frame(s_param: float):
        """
        Piecewise parameter s_param along arm:
          0.0..1.0: p_start -> p_ua_h (shoulder/deltoid cap)
          1.0..2.0: p_ua_h  -> p_fa_h (UpperArm: bicep/tricep)
          2.0..3.0: p_fa_h  -> p_ha_h (ForeArm: elbow to wrist)
        """
        if s_param <= 1.0:
            p0, p1, lt = p_start, p_ua_h, s_param
        elif s_param <= 2.0:
            p0, p1, lt = p_ua_h, p_fa_h, s_param - 1.0
        else:
            p0, p1, lt = p_fa_h, p_ha_h, min(1.0, s_param - 2.0)
        pos = p0.lerp(p1, lt)
        # Smoothly blend tangent across joints so elbows don't pinch
        t0 = (p_ua_h - p_start).normalized()
        t1 = (p_fa_h - p_ua_h).normalized()
        t2 = (p_ha_h - p_fa_h).normalized()
        if s_param < 1.0:
            tang = t0.lerp(t1, s_param * 0.5).normalized()
        elif s_param < 2.0:
            u = s_param - 1.0
            tang = (t0.lerp(t1, 0.5 + 0.5 * u) if u < 0.5 else t1.lerp(t2, (u - 0.5))).normalized()
        else:
            tang = t1.lerp(t2, min(1.0, 0.5 + (s_param - 2.0))).normalized()
        fwd = Vector((0.0, -1.0, 0.0))
        fwd = (fwd - tang * fwd.dot(tang)).normalized()
        up_ax = tang.cross(fwd).normalized()
        if up_ax.z < 0:
            up_ax = -up_ax
        return pos, tang, fwd, up_ax

    n_c = cfg["arm_c"]
    div = cfg["arm_seg_div"]

    # --- 1. Jersey Sleeve (short sleeve ends at s=1.56; GK long sleeve runs to s=2.92) ---
    sleeve_end = 2.92 if is_gk else 1.56
    # Build explicit sleeve samples including a crisp narrow cuff band at the end!
    n_sl_body = max(3, int(round(sleeve_end * div)))
    cuff_start = sleeve_end - (0.14 if not is_gk else 0.16)
    s_samples = [i / float(n_sl_body) * cuff_start for i in range(n_sl_body + 1)]
    s_samples.append(sleeve_end)

    sl_rings = []
    sl_uvs = []
    for idx, s_p in enumerate(s_samples):
        pos, tang, fwd, up_ax = _eval_arm_pos_and_frame(s_p)
        # Smooth deltoid dome: tapers smoothly INSIDE chest at s_p=0 (no shoulder-pad step!), swells over deltoid at s_p=0.9
        if s_p <= 1.0:
            t_sh = s_p
            # Small radius buried inside torso at s=0 -> smooth rounded deltoid at s=0.8..1.0
            r_up = 0.036 + 0.025 * math.sin(t_sh * math.pi * 0.5)
            r_fw = 0.044 + 0.015 * math.sin(t_sh * math.pi * 0.5)
            # Keep top of sleeve slightly tucked under trapezius slope at inner end
            pos = pos + Vector((0.0, 0.0, -0.014 * (1.0 - t_sh)))
        elif s_p <= 2.0:
            lt = s_p - 1.0
            r_up = 0.060 - 0.007 * lt
            r_fw = 0.058 - 0.006 * lt
        else:
            lt = s_p - 2.0
            r_up = 0.052 - 0.015 * lt
            r_fw = 0.050 - 0.015 * lt

        # Crisp narrow cuff stripe only on the final cuff ring!
        if idx == len(s_samples) - 1:
            v_uv = 0.012  # Cuff trim color
        elif idx == len(s_samples) - 2:
            v_uv = 0.052  # Edge right before cuff trim
        else:
            u_body = idx / float(max(1, len(s_samples) - 2))
            v_uv = 0.165 - u_body * 0.105

        row = []
        uv_row = []
        for c in range(n_c):
            frac = c / float(n_c)
            ang = frac * 2.0 * math.pi
            pt = pos + fwd * (r_fw * math.cos(ang)) + up_ax * (r_up * math.sin(ang))
            row.append(pt)
            uv_row.append((0.02 + frac * 0.66, v_uv))
        uv_row.append((0.68, v_uv))
        sl_rings.append(row)
        sl_uvs.append(uv_row)

    # Flip normals on left vs right so outward normals are always positive!
    flip_arm = (side_sign < 0)
    add_lofted_tube(
        bm, sl_rings, mat_index=MAT_JERSEY, zone_id=arm_zone,
        ring_uvs=sl_uvs, cap_start=True, cap_end=True, closed_u=True, flip_normals=flip_arm,
    )

    # --- 2. Bare Muscular Arm (for Outfield players: starts slightly inside sleeve at s=1.45 -> wrist s=3.00) ---
    if not is_gk:
        n_ba = max(4, int(round(1.55 * div)) + 1)
        ba_rings = []
        for r in range(n_ba + 1):
            u_t = r / float(n_ba)
            s_p = 1.45 + u_t * (3.00 - 1.45)
            pos, tang, fwd, up_ax = _eval_arm_pos_and_frame(s_p)
            if s_p <= 2.0:
                lt = s_p - 1.0
                # Bicep/tricep contour tapering to elbow
                bicep = math.sin(lt * math.pi) * 0.006
                r_up = 0.046 + bicep - 0.007 * lt
                r_fw = 0.043 + bicep * 0.6 - 0.006 * lt
            else:
                lt = s_p - 2.0
                # Forearm brachioradialis bulge near upper forearm tapering to wrist!
                fore_bulge = math.exp(-((lt - 0.24) / 0.24) ** 2) * 0.0065
                r_up = 0.039 + fore_bulge - 0.011 * lt
                r_fw = 0.037 + fore_bulge * 0.8 - 0.011 * lt
            row = []
            for c in range(n_c):
                ang = (c / float(n_c)) * 2.0 * math.pi
                row.append(pos + fwd * (r_fw * math.cos(ang)) + up_ax * (r_up * math.sin(ang)))
            ba_rings.append(row)

        _, arm_faces = add_lofted_tube(
            bm, ba_rings, mat_index=MAT_SKIN, zone_id=arm_zone,
            cap_start=False, cap_end=False, closed_u=True, flip_normals=flip_arm,
        )
        _assign_body_skin_uvs(arm_faces, bm)

    # --- 3. Sculpted Hand (Outfield) OR Padded Goalkeeper Glove (GK) ---
    h_tang = (p_ha_t - p_ha_h).normalized()
    h_fwd = Vector((0.0, -1.0, 0.0))
    h_fwd = (h_fwd - h_tang * h_fwd.dot(h_tang)).normalized()
    h_up = h_tang.cross(h_fwd).normalized()
    if h_up.z < 0:
        h_up = -h_up

    if is_gk:
        # Bulky padded Goalkeeper Glove with wrist cuff, thick latex palm & curved fingers!
        g_prof = [
            # (t_along_hand, r_fwd_width, r_up_thickness, up_curl_offset, v_uv)
            (-0.22, 0.041, 0.039,  0.000, 0.02),  # Velcro wrist cuff overlapping sleeve
            (-0.04, 0.042, 0.040,  0.000, 0.16),  # Wrist strap end
            ( 0.12, 0.052, 0.028,  0.002, 0.30),  # Heel of padded palm
            ( 0.45, 0.057, 0.027,  0.003, 0.55),  # Mid palm / knuckle armor
            ( 0.78, 0.053, 0.024, -0.004, 0.80),  # Curved padded fingers
            ( 1.05, 0.040, 0.018, -0.012, 0.96),  # Fingertips
        ]
        if cfg["arm_c"] <= 8:
            g_prof = [g_prof[0], g_prof[1], g_prof[3], g_prof[5]]
        g_rings = []
        g_uvs = []
        for t_h, rw, rt, curl, v_uv in g_prof:
            c_pos = p_ha_h + h_tang * (t_h * (p_ha_t - p_ha_h).length) + h_up * curl
            row = []
            uv_row = []
            for c in range(n_c):
                frac = c / float(n_c)
                ang = frac * 2.0 * math.pi
                # Superellipse flattened palm/backhand
                ca = math.cos(ang)
                sa = math.sin(ang)
                ca_s = (1.0 if ca >= 0 else -1.0) * (abs(ca) ** 0.78)
                sa_s = (1.0 if sa >= 0 else -1.0) * (abs(sa) ** 0.78)
                pt = c_pos + h_fwd * (rw * ca_s) + h_up * (rt * sa_s)
                row.append(pt)
                # Backhand (+h_up, sin>0) maps to top half V in [0.5, 1.0], palm (-h_up) to [0.18, 0.50], wrist to [0, 0.18]
                if t_h < 0.0:
                    uv_v = 0.02 + (t_h + 0.22) / 0.22 * 0.14
                else:
                    uv_v = (0.52 + 0.45 * min(1.0, t_h)) if sa >= 0 else (0.20 + 0.28 * min(1.0, t_h))
                uv_row.append((frac, uv_v))
            uv_row.append((1.0, uv_row[0][1]))
            g_rings.append(row)
            g_uvs.append(uv_row)

        add_lofted_tube(
            bm, g_rings, mat_index=MAT_GK_GLOVES, zone_id=hand_zone,
            ring_uvs=g_uvs, cap_start=True, cap_end=True, closed_u=True, flip_normals=flip_arm,
        )

        # Padded GK Thumb
        th_c = 6 if n_c <= 8 else 8
        th_base = p_ha_h + h_tang * 0.024 + h_fwd * 0.044 - h_up * 0.005
        th_dir = (h_tang * 0.65 + h_fwd * 0.70 - h_up * 0.28).normalized()
        _, th_r, th_f = _limb_frame(th_base, th_base + th_dir, h_up)
        th_rings = []
        th_uvs = []
        for idx, (dist, rad) in enumerate([(0.0, 0.020), (0.028, 0.019), (0.055, 0.014)]):
            row = []
            uv_row = []
            c_pos = th_base + th_dir * dist
            for c in range(th_c):
                ang = (c / float(th_c)) * 2.0 * math.pi
                row.append(c_pos + (th_r * math.cos(ang) + th_f * math.sin(ang)) * rad)
                uv_row.append((c / float(th_c), 0.35 if math.sin(ang) < 0 else 0.72))
            uv_row.append((1.0, uv_row[0][1]))
            th_rings.append(row)
            th_uvs.append(uv_row)
        add_lofted_tube(
            bm, th_rings, mat_index=MAT_GK_GLOVES, zone_id=hand_zone,
            ring_uvs=th_uvs, cap_start=False, cap_end=True, closed_u=True, flip_normals=flip_arm,
        )

    else:
        # Realistic Athletic Bare Hand (overlaps smoothly into wrist so zero wrist gap!)
        h_len = (p_ha_t - p_ha_h).length
        h_prof = [
            (-0.14, 0.029, 0.028,  0.000),  # Seamless overlap inside forearm wrist
            ( 0.02, 0.031, 0.023,  0.000),  # Wrist joint
            ( 0.24, 0.040, 0.018,  0.001),  # Palm base
            ( 0.54, 0.042, 0.016,  0.000),  # Knuckles
            ( 0.80, 0.038, 0.013, -0.006),  # Fingers mid (gentle natural athletic curl)
            ( 1.02, 0.026, 0.009, -0.014),  # Fingertips
        ]
        if cfg["arm_c"] <= 8:
            h_prof = [h_prof[0], h_prof[2], h_prof[3], h_prof[5]]
        h_rings = []
        for t_h, rw, rt, curl in h_prof:
            c_pos = p_ha_h + h_tang * (t_h * h_len) + h_up * curl
            row = []
            for c in range(n_c):
                ang = (c / float(n_c)) * 2.0 * math.pi
                ca = math.cos(ang)
                sa = math.sin(ang)
                ca_s = (1.0 if ca >= 0 else -1.0) * (abs(ca) ** 0.80)
                sa_s = (1.0 if sa >= 0 else -1.0) * (abs(sa) ** 0.85)
                row.append(c_pos + h_fwd * (rw * ca_s) + h_up * (rt * sa_s))
            h_rings.append(row)
        _, hand_faces = add_lofted_tube(
            bm, h_rings, mat_index=MAT_SKIN, zone_id=hand_zone,
            cap_start=False, cap_end=True, closed_u=True, flip_normals=flip_arm,
        )
        _assign_body_skin_uvs(hand_faces, bm)

        # Sculpted Thumb
        th_c = 6 if n_c <= 8 else 8
        th_base = p_ha_h + h_tang * 0.022 + h_fwd * 0.032 - h_up * 0.004
        th_dir = (h_tang * 0.62 + h_fwd * 0.72 - h_up * 0.30).normalized()
        _, th_r, th_f = _limb_frame(th_base, th_base + th_dir, h_up)
        th_rings = []
        for dist, rad in [(0.0, 0.013), (0.024, 0.011), (0.048, 0.0075)]:
            row = []
            c_pos = th_base + th_dir * dist
            for c in range(th_c):
                ang = (c / float(th_c)) * 2.0 * math.pi
                row.append(c_pos + (th_r * math.cos(ang) + th_f * math.sin(ang)) * rad)
            th_rings.append(row)
        _, th_faces = add_lofted_tube(
            bm, th_rings, mat_index=MAT_SKIN, zone_id=hand_zone,
            cap_start=False, cap_end=True, closed_u=True, flip_normals=flip_arm,
        )
        _assign_body_skin_uvs(th_faces, bm)


# -----------------------------------------------------------------------------
# ATHLETIC LEGS, KNEE-HIGH SOCKS & SCULPTED FOOTBALL BOOTS
# -----------------------------------------------------------------------------

def build_leg_and_sock(bm, side_sign: float, cfg):
    """Build exposed athletic thigh/knee + knee-high football sock with calf & shin-guard sculpt."""
    suffix = "L" if side_sign > 0 else "R"
    leg_zone = ZONE_LEG_L if side_sign > 0 else ZONE_LEG_R

    p_hip = Vector(pr.BONE_MAP[f"UpperLeg_{suffix}"][2])
    p_knee = Vector(pr.BONE_MAP[f"LowerLeg_{suffix}"][2])
    p_ank = Vector(pr.BONE_MAP[f"Foot_{suffix}"][2])

    n_c = cfg["leg_c"]

    # --- 1. Exposed Athletic Thigh & Knee (Z = 0.480..0.745, overlaps inside shorts & top of sock) ---
    n_th = cfg["thigh_r"]
    th_rings = []
    for r in range(n_th + 1):
        t = r / float(n_th)  # 0 = knee (0.480), 1 = inside shorts (0.745)
        z = 0.480 + t * (0.745 - 0.480)
        # Interpolate bone centerline X/Y at z
        u_leg = max(0.0, min(1.0, (p_hip.z - z) / (p_hip.z - p_knee.z)))
        center = p_hip.lerp(p_knee, u_leg)
        center.z = z

        # Athletic quadricep taper down to knee
        rx = 0.055 + 0.022 * (t ** 0.85)
        ry_f = 0.058 + 0.022 * (t ** 0.85)
        ry_b = 0.054 + 0.023 * (t ** 0.85)
        row = []
        for c in range(n_c):
            theta = -math.pi + (c / float(n_c)) * 2.0 * math.pi
            ct = math.cos(theta)
            st = math.sin(theta)
            ry = ry_f if ct >= 0 else ry_b
            # Subtle patella / kneecap contour around z ~ 0.515
            knee_bump = 0.004 * math.exp(-((z - 0.515) / 0.032) ** 2) * max(0.0, ct) ** 2
            pt = Vector((center.x + rx * st, center.y - (ry + knee_bump) * ct, z))
            row.append(pt)
        th_rings.append(row)

    _, th_faces = add_lofted_tube(
        bm, th_rings, mat_index=MAT_SKIN, zone_id=leg_zone,
        cap_start=False, cap_end=False, closed_u=True,
    )
    _assign_body_skin_uvs(th_faces, bm)

    # --- 2. Knee-High Football Sock (Z = 0.075..0.502) ---
    n_sk = cfg["sock_r"]
    sk_rings = []
    sk_uvs = []
    for r in range(n_sk + 1):
        t = r / float(n_sk)  # 0 = ankle (0.075), 1 = knee sock top (0.502)
        z = 0.075 + t * (0.502 - 0.075)
        u_ll = max(0.0, min(1.0, (p_knee.z - z) / (p_knee.z - p_ank.z)))
        center = p_knee.lerp(p_ank, u_ll)
        center.z = z

        # Athletic calf muscle (gastrocnemius) bulge at t ~ 0.65..0.75 + shin guard in front!
        calf = math.exp(-((t - 0.68) / 0.22) ** 2)
        shin = math.exp(-((t - 0.48) / 0.24) ** 2)
        cuff_lip = 0.0045 if t > 0.90 else 0.0

        rx = 0.038 + 0.022 * calf + 0.015 * (t ** 1.2) + cuff_lip
        ry_front = 0.043 + 0.014 * shin + 0.014 * t + cuff_lip
        ry_back = 0.042 + 0.028 * calf + 0.010 * t + cuff_lip

        v_uv = 0.02 + 0.96 * t
        row = []
        uv_row = []
        for c in range(n_c):
            frac = c / float(n_c)
            theta = -math.pi + frac * 2.0 * math.pi
            ct = math.cos(theta)
            st = math.sin(theta)
            ry = ry_front if ct >= 0 else ry_back
            # Subtle shin guard flattening across front (-Y)
            pt = Vector((center.x + rx * st, center.y - ry * ct, z))
            row.append(pt)
            uv_row.append((frac, v_uv))
        uv_row.append((1.0, v_uv))
        sk_rings.append(row)
        sk_uvs.append(uv_row)

    add_lofted_tube(
        bm, sk_rings, mat_index=MAT_SOCKS, zone_id=leg_zone,
        ring_uvs=sk_uvs, cap_start=False, cap_end=True, closed_u=True,
    )


def build_boot(bm, side_sign: float, cfg):
    """
    Build sleek, sculpted athletic Football Boot along Foot -> Toe (grounded strictly at Z = 0.000!).
    - LOW: sleek molded sole touching Z = 0.000 directly (low triangle budget).
    - MEDIUM / HIGH: elevated soleplate (Z = 0.014) + actual 3D molded cleats/studs touching Z = 0.000!
    """
    boot_zone = ZONE_BOOT_L if side_sign > 0 else ZONE_BOOT_R
    cx = side_sign * 0.100

    has_studs = cfg["boot_studs"] > 0
    sole_z = 0.014 if has_studs else 0.000

    n_c = cfg["boot_c"]
    n_r = cfg["boot_r"]

    # Longitudinal boot profile from heel (Y = +0.062) to aerodynamic toe tip (Y = -0.220)
    # (y_pos, half_width_x, z_bottom, z_top, x_anatomical_curve)
    boot_keys = [
        ( 0.062, 0.028, sole_z + 0.012, 0.088,  0.000),  # Heel counter back
        ( 0.042, 0.040, sole_z,         0.102,  0.000),  # Ankle collar rear
        ( 0.005, 0.043, sole_z,         0.106,  0.000),  # Ankle opening / tongue top
        (-0.040, 0.042, sole_z + 0.003, 0.086,  0.002),  # Instep / laces upper (slight arch lift!)
        (-0.085, 0.044, sole_z + 0.002, 0.070,  0.003),  # Midfoot / laces lower
        (-0.135, 0.048, sole_z,         0.056,  0.001),  # Ball of foot (widest point)
        (-0.180, 0.044, sole_z + 0.001, 0.044, -0.002),  # Forefoot taper
        (-0.208, 0.030, sole_z + 0.004, 0.034, -0.004),  # Sleek toe box
        (-0.220, 0.012, sole_z + 0.010, 0.022, -0.005),  # Aerodynamic toe tip
    ]

    def _interp_boot(t_norm):
        f_idx = t_norm * (len(boot_keys) - 1)
        i0 = min(len(boot_keys) - 2, int(f_idx))
        lt = f_idx - i0
        a = boot_keys[i0]
        b = boot_keys[i0 + 1]
        return tuple(a[k] * (1.0 - lt) + b[k] * lt for k in range(5))

    b_rings = []
    b_uvs = []
    for r in range(n_r + 1):
        t = r / float(n_r)
        y_pos, hw, zb, zt, x_shift = _interp_boot(t)
        # Mirror medial/lateral foot arch contour for left vs right foot
        x_center = cx + side_sign * x_shift
        z_mid = 0.5 * (zb + zt)
        hz = 0.5 * (zt - zb)
        row = []
        uv_row = []
        for c in range(n_c):
            frac = c / float(n_c)
            # ang = 0 -> bottom sole, pi/2 -> outer side, pi -> top vamp/laces, 3pi/2 -> inner side
            ang = frac * 2.0 * math.pi
            sa = math.sin(ang)
            ca = math.cos(ang)
            # Flat soleplate on bottom (ca > 0), sleek rounded vamp on top (ca < 0)!
            if ca >= 0.0:
                # Bottom sole: crisp flat athletic soleplate
                z_local = -hz * (ca ** 0.45)
                x_local = hw * (1.0 if sa >= 0 else -1.0) * (abs(sa) ** 0.72)
            else:
                # Upper vamp: smooth sculpted dome
                z_local = hz * ((-ca) ** 0.78)
                x_local = hw * (1.0 if sa >= 0 else -1.0) * (abs(sa) ** 0.85)
            pt = Vector((x_center + x_local, y_pos, z_mid + z_local))
            row.append(pt)

            # Boot UV: U wraps around (top vamp/laces at U=0.50!), V runs from sole (0.04) to collar/vamp (0.94)
            u_uv = frac
            # Map bottom sole to V in [0.02, 0.16], upper sides & vamp to V in [0.18, 0.94]
            if ca > 0.35:
                v_uv = 0.04 + 0.10 * (1.0 - t)
            else:
                v_uv = 0.22 + 0.70 * (1.0 - t)
            uv_row.append((u_uv, v_uv))
        uv_row.append((1.0, uv_row[0][1]))
        b_rings.append(row)
        b_uvs.append(uv_row)

    # Boot rings advance along -Y, so orient outward normals cleanly
    add_lofted_tube(
        bm, b_rings, mat_index=MAT_BOOTS, zone_id=boot_zone,
        ring_uvs=b_uvs, cap_start=True, cap_end=True, closed_u=True, flip_normals=True,
    )

    # --- Molded Cleats / Studs touching Z = 0.000 (MEDIUM: 8 studs, HIGH: 10 studs) ---
    if has_studs:
        stud_c = cfg["stud_c"]
        # Realistic football boot stud layout (4 heel studs + 4 or 6 forefoot studs)
        stud_coords = [
            (-0.023,  0.036), ( 0.023,  0.036),
            (-0.025,  0.002), ( 0.025,  0.002),
            (-0.030, -0.115), ( 0.030, -0.115),
            (-0.026, -0.160), ( 0.026, -0.160),
        ]
        if cfg["boot_studs"] >= 10:
            stud_coords.extend([
                (-0.015, -0.192), ( 0.015, -0.192),
            ])

        for dx, dy in stud_coords:
            sx = cx + dx
            sy = dy
            r_top = 0.0068
            r_bot = 0.0042
            z_top = sole_z + 0.003
            z_bot = 0.000
            st_rings = []
            st_uvs = []
            for rz, rad, v_uv in ((z_bot, r_bot, 0.02), (z_top, r_top, 0.14)):
                row = []
                uv_row = []
                for c in range(stud_c):
                    ang = (c / float(stud_c)) * 2.0 * math.pi
                    row.append(Vector((sx + rad * math.cos(ang), sy + rad * math.sin(ang), rz)))
                    uv_row.append((0.10 + 0.08 * (c / float(stud_c)), v_uv))
                uv_row.append((0.18, v_uv))
                st_rings.append(row)
                st_uvs.append(uv_row)
            add_lofted_tube(
                bm, st_rings, mat_index=MAT_BOOTS, zone_id=boot_zone,
                ring_uvs=st_uvs, cap_start=True, cap_end=False, closed_u=True, flip_normals=False,
            )


# =============================================================================
# 3. MATERIALS, SKINNING & FULL PLAYER ASSEMBLY
# =============================================================================

def create_player_materials(spec: dict, cfg: dict):
    """Create cleanly named PBR materials (Mat_Skin, Mat_Hair, Mat_Jersey, Mat_Shorts, Mat_Socks, Mat_Boots, [Mat_GK_Gloves])."""
    major_sz = cfg["tex_major"]
    minor_sz = cfg["tex_minor"]
    normal_path = get_lod_texture_path("fabric_normal.png", minor_sz)

    mat_skin = cu.make_pbr_material(
        name="Mat_Skin",
        albedo_path=get_lod_texture_path(spec["skin_tex"], major_sz),
        roughness=0.58,
        metallic=0.0,
    )
    mat_hair = cu.make_pbr_material(
        name="Mat_Hair",
        base_color=spec["hair_color"],
        roughness=0.68,
        metallic=0.0,
    )
    mat_jersey = cu.make_pbr_material(
        name="Mat_Jersey",
        albedo_path=get_lod_texture_path(spec["jersey_tex"], major_sz),
        normal_path=normal_path,
        normal_strength=0.35,
        roughness=0.78,
        metallic=0.0,
    )
    mat_shorts = cu.make_pbr_material(
        name="Mat_Shorts",
        albedo_path=get_lod_texture_path(spec["shorts_tex"], minor_sz),
        normal_path=normal_path,
        normal_strength=0.30,
        roughness=0.76,
        metallic=0.0,
    )
    mat_socks = cu.make_pbr_material(
        name="Mat_Socks",
        albedo_path=get_lod_texture_path(spec["socks_tex"], minor_sz),
        normal_path=normal_path,
        normal_strength=0.35,
        roughness=0.84,
        metallic=0.0,
    )
    mat_boots = cu.make_pbr_material(
        name="Mat_Boots",
        albedo_path=get_lod_texture_path("boots_pro.png", minor_sz),
        roughness=0.36,
        metallic=0.08,
    )

    mats = [mat_skin, mat_hair, mat_jersey, mat_shorts, mat_socks, mat_boots]
    if spec["is_gk"]:
        mat_gloves = cu.make_pbr_material(
            name="Mat_GK_Gloves",
            albedo_path=get_lod_texture_path("gk_gloves.png", minor_sz),
            roughness=0.62,
            metallic=0.0,
        )
        mats.append(mat_gloves)
    return mats


def _refine_precision_skin_weights(mesh_obj, zone_by_idx):
    """
    Post-refine weights assigned by player_rig.assign_smooth_skin_weights():
    - Hair & ears (ZONE_HEAD_LOCKED): 100% locked to Head (zero Neck pull!)
    - Boots & studs (ZONE_BOOT_L/R): strictly LowerLeg/Foot/Toe, with cleats/forefoot cleanly driven by Foot/Toe
    - Hands & GK gloves (ZONE_HAND_L/R): strictly ForeArm/Hand (zero UpperArm bleed!)
    """
    mesh = mesh_obj.data
    vgs = mesh_obj.vertex_groups
    all_vgs = list(vgs)

    def _set_exclusive_weights(v_idx, weight_pairs):
        for vg in all_vgs:
            try:
                vg.remove([v_idx])
            except RuntimeError:
                pass
        total = sum(w for _, w in weight_pairs)
        if total <= 1e-8:
            return
        for bname, w in weight_pairs:
            vgs[bname].add([v_idx], w / total, "REPLACE")

    for v in mesh.vertices:
        z_id = zone_by_idx[v.index]
        co = v.co

        if z_id == ZONE_HEAD_LOCKED:
            _set_exclusive_weights(v.index, [("Head", 1.0)])

        elif z_id in (ZONE_BOOT_L, ZONE_BOOT_R):
            suf = "L" if z_id == ZONE_BOOT_L else "R"
            # Blend smoothly along Y: heel/ankle -> LowerLeg + Foot, midfoot -> Foot, forefoot -> Foot + Toe
            if co.z > 0.082 and co.y > -0.025:
                t_ank = max(0.0, min(1.0, (co.z - 0.082) / 0.026))
                _set_exclusive_weights(v.index, [(f"LowerLeg_{suf}", 0.55 * t_ank), (f"Foot_{suf}", 1.0 - 0.55 * t_ank)])
            elif co.y >= -0.085:
                _set_exclusive_weights(v.index, [(f"Foot_{suf}", 1.0)])
            elif co.y >= -0.145:
                t_toe = (-0.085 - co.y) / 0.060
                t_toe = t_toe * t_toe * (3.0 - 2.0 * t_toe)
                _set_exclusive_weights(v.index, [(f"Foot_{suf}", 1.0 - t_toe), (f"Toe_{suf}", t_toe)])
            else:
                _set_exclusive_weights(v.index, [(f"Toe_{suf}", 1.0)])

        elif z_id in (ZONE_HAND_L, ZONE_HAND_R):
            suf = "L" if z_id == ZONE_HAND_L else "R"
            wrist_x = 0.680
            ax = abs(co.x)
            if ax < wrist_x - 0.015:
                _set_exclusive_weights(v.index, [(f"ForeArm_{suf}", 0.75), (f"Hand_{suf}", 0.25)])
            elif ax < wrist_x + 0.020:
                t_h = (ax - (wrist_x - 0.015)) / 0.035
                _set_exclusive_weights(v.index, [(f"ForeArm_{suf}", 0.75 * (1.0 - t_h)), (f"Hand_{suf}", 0.25 + 0.75 * t_h)])
            else:
                _set_exclusive_weights(v.index, [(f"Hand_{suf}", 1.0)])


def build_and_export_player(spec: dict, lod: str):
    """Build a complete rigged footballer mesh + FootballPlayerRig and export GLB."""
    cu.reset_scene()
    cfg = LOD_CONFIGS[lod]

    # 1. Create the exact unified 23-bone FootballPlayerRig
    arm_obj = pr.create_player_armature(name=pr.RIG_NAME)

    # 2. Build all anatomical parts in a single BMesh with exact per-vertex zone tagging
    bm = bmesh.new()
    _, zone_layer = _make_bm_helpers(bm)

    build_head_and_neck(bm, cfg)
    build_hair(bm, spec["hair_style"], cfg)
    build_torso_and_collar(bm, cfg)
    build_shorts(bm, cfg)

    build_arm(bm,  1.0, spec["is_gk"], cfg)
    build_arm(bm, -1.0, spec["is_gk"], cfg)

    build_leg_and_sock(bm,  1.0, cfg)
    build_leg_and_sock(bm, -1.0, cfg)

    build_boot(bm,  1.0, cfg)
    build_boot(bm, -1.0, cfg)

    # Ensure consistent outward winding and clean vertex indexing
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    zone_by_idx = [v[zone_layer] for v in bm.verts]

    # Create materials and mesh object
    mats = create_player_materials(spec, cfg)
    mesh_name = f"{spec['id']}_Mesh"
    mesh_obj = cu.create_mesh_object(mesh_name, bm, material=mats, smooth=True)

    # 3. Assign exact zone-aware smooth skin weights via player_rig.assign_smooth_skin_weights()
    def _part_hint(v):
        return ZONE_TO_HINT.get(zone_by_idx[v.index], None)

    pr.assign_smooth_skin_weights(mesh_obj, arm_obj, part_hint_fn=_part_hint)
    _refine_precision_skin_weights(mesh_obj, zone_by_idx)

    # 4. Export GLB with unified skeleton (no baked animations)
    out_path = os.path.join(PLAYERS_DIR, f"{spec['id']}_{lod}.glb")
    stats = cu.export_glb(
        filepath=out_path,
        use_selection=False,
        export_apply=False,
        export_animations=False,
        export_skins=True,
        record_stats=True,
        category="players",
        lod=lod,
        extra_meta={
            "player_id": spec["id"],
            "number": spec["number"],
            "team": spec["team"],
            "role": spec["role"],
            "hair_style": spec["hair_style"],
            "is_goalkeeper": spec["is_gk"],
            "rig": pr.RIG_NAME,
            "bones": len(arm_obj.data.bones),
            "material_slots": [m.name for m in mats],
        },
        manifest_path=MANIFEST_PLAYERS_PATH,
    )
    return out_path, stats


def main():
    cu.ensure_dir(PLAYERS_DIR)
    cu.ensure_dir(TEX_PLAYERS_DIR)

    # Step 1: Generate all 21 original PIL textures
    generate_all_textures()

    # Step 2: Generate all 6 players x 3 LODs = 18 rigged GLBs
    print("\n[PLAYERS] Generating 18 rigged football player GLBs...")
    summary = []
    for spec in PLAYER_SPECS:
        for lod in ("low", "medium", "high"):
            out_path, stats = build_and_export_player(spec, lod)
            summary.append((spec["id"], lod, stats))

    print("\n================ PLAYER ASSET SUMMARY ================")
    for pid, lod, st in summary:
        bbox = st.get("bbox_godot_yup", {})
        sz = bbox.get("size", [0, 0, 0])
        mn = bbox.get("min", [0, 0, 0])
        print(
            f"  {pid:24s} | {lod:6s} | tris={st['triangles']:5d} | mats={st['materials']} "
            f"| height={sz[1]:.3f}m | min_y={mn[1]:.3f}m"
        )
    print("======================================================")


if __name__ == "__main__":
    main()
