"""
OpenFootball3D Stadium Architect — Procedural European Broadcast-TV Stadium & Modular Prop Generator.

Generates in headless Blender 5.0.1:
1. Original PBR texture atlases in `assets/textures/stadium/` (low/medium/high):
   - ad_boards_atlas_{lod}.png + ad_boards_emissive_{lod}.png (8 fictional European sponsors)
   - scoreboard_screen_{lod}.png (broadcast jumbotron display)
   - crowd_seats_atlas_{lod}.png (stylized European crowd & folding seats with baked row AO)
   - concrete_steel_atlas_{lod}.png + concrete_steel_atlas_normal_{lod}.png
2. Modular stadium props in `assets/stadium/` (low/medium/high):
   - team_bench_{lod}.glb
   - player_tunnel_{lod}.glb
   - floodlight_tower_{lod}.glb
   - scoreboard_{lod}.glb
   - ad_boards_ring_{lod}.glb
3. Three complete expandable stadium sizes in `assets/stadium/` (low/medium/high):
   - stadium_small_{lod}.glb  (~8,000-seat Regional Ground)
   - stadium_medium_{lod}.glb (~25,000-seat Modern League Arena)
   - stadium_large_{lod}.glb  (~55,000-seat Championship Arena)

Run:
    /usr/bin/blender -b --python /home/jogy/projekte/fussball-spiel/tools/blender/generate_stadium_assets.py
"""

import json
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFilter

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from common_utils import (
    PROJECT_ROOT,
    ASSETS_DIR,
    TEXTURES_DIR,
    LOD_TEX_SIZES,
    ensure_dir,
    reset_scene,
    create_mesh_object,
    make_pbr_material,
    height_to_normal_image,
    export_glb,
    load_font,
    set_flat_shading,
    set_smooth_shading,
)

STADIUM_ASSETS_DIR = os.path.join(ASSETS_DIR, "stadium")
STADIUM_TEX_DIR = os.path.join(TEXTURES_DIR, "stadium")
STADIUM_MANIFEST_PATH = os.path.join(STADIUM_ASSETS_DIR, "manifest_stadium.json")

LODS = ("low", "medium", "high")

# Material slot indices (strictly <= 10 materials total including translucent glass!)
MAT_CONCRETE = 0      # Shared architectural concrete / apron / white PTFE roof atlas
MAT_STEEL = 1
MAT_ROOF = 0          # Uses white PTFE quadrant of concrete_steel_atlas -> saves 1 draw call!
MAT_CROWD = 2
MAT_AD_BOARDS = 3
MAT_SCOREBOARD = 4
MAT_FLOODLIGHT_LED = 5
MAT_SKYBOX_GLASS = 6
MAT_CLUB_RED = 7
MAT_CLUB_BLUE = 8
# Separate translucent object uses 1 material (MAT_GLASS = 0 on glass mesh) -> 10 total max!

# Atlas UV quadrants in concrete_steel_atlas (with safe 0.02 margin to prevent mipmap bleed)
UV_QUAD = {
    "concrete": (0.02, 0.52, 0.48, 0.98),  # PIL Top-Left
    "steel": (0.52, 0.52, 0.98, 0.98),     # PIL Top-Right
    "roof": (0.02, 0.02, 0.48, 0.48),      # PIL Bottom-Left
    "apron": (0.52, 0.02, 0.98, 0.48),     # PIL Bottom-Right
}

# ============================================================================
# 1. PROCEDURAL TEXTURE GENERATION (PIL — 100% ORIGINAL FICTIONAL DESIGNS)
# ============================================================================


def _draw_gradient_rect(img: Image.Image, box, c_top, c_bot, horizontal: bool = False):
    x0, y0, x1, y1 = box
    draw = ImageDraw.Draw(img)
    if horizontal:
        span = max(1, x1 - x0 - 1)
        for x in range(x0, x1):
            t = (x - x0) / span
            c = tuple(int(c_top[i] + (c_bot[i] - c_top[i]) * t) for i in range(3))
            draw.line([(x, y0), (x, y1 - 1)], fill=c)
    else:
        span = max(1, y1 - y0 - 1)
        for y in range(y0, y1):
            t = (y - y0) / span
            c = tuple(int(c_top[i] + (c_bot[i] - c_top[i]) * t) for i in range(3))
            draw.line([(x0, y), (x1 - 1, y)], fill=c)


def _draw_text_centered(draw: ImageDraw.ImageDraw, cx: float, cy: float, text: str, font, fill, shadow=None):
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = cx - tw * 0.5 - bbox[0]
    ty = cy - th * 0.5 - bbox[1]
    if shadow is not None:
        off = max(1, int(th * 0.06))
        draw.text((tx + off, ty + off), text, font=font, fill=shadow)
    draw.text((tx, ty), text, font=font, fill=fill)


def generate_ad_board_textures():
    """Generate 8 fictional European football LED sponsor boards in a 2x4 grid (8:1 aspect per panel)."""
    ensure_dir(STADIUM_TEX_DIR)
    specs = {
        "low": (512, 128),
        "medium": (1024, 256),
        "high": (2048, 512),
    }

    sponsors = [
        ("NORDSTROM ENERGIE", (8, 22, 54), (14, 48, 102), (40, 220, 255), (245, 250, 255), "bolt"),
        ("VELOFORM SPORT", (148, 14, 30), (208, 24, 48), (255, 255, 255), (255, 248, 248), "chevrons"),
        ("KRONBERG BANK", (14, 42, 108), (24, 72, 166), (245, 198, 66), (255, 250, 232), "crest"),
        ("ALPENQUELL", (10, 96, 112), (22, 152, 168), (215, 248, 255), (255, 255, 255), "mountain"),
        ("SOLARIS TECH", (24, 28, 36), (44, 50, 62), (255, 142, 24), (255, 244, 230), "bars"),
        ("AEROSTEP", (8, 98, 60), (20, 156, 94), (225, 255, 240), (255, 255, 255), "speed"),
        ("VERDE MOBILITY", (16, 68, 34), (30, 114, 56), (168, 242, 64), (244, 255, 235), "wheel"),
        ("OPENFOOTBALL 3D", (12, 38, 96), (22, 74, 164), (250, 204, 56), (255, 255, 255), "star"),
    ]

    paths = {}
    for lod, (w, h) in specs.items():
        alb_path = os.path.join(STADIUM_TEX_DIR, f"ad_boards_atlas_{lod}.png")
        em_path = os.path.join(STADIUM_TEX_DIR, f"ad_boards_emissive_{lod}.png")
        paths[lod] = (alb_path, em_path)

        img = Image.new("RGB", (w, h), (12, 14, 20))
        em = Image.new("RGB", (w, h), (0, 0, 0))
        draw = ImageDraw.Draw(img)
        em_draw = ImageDraw.Draw(em)

        pw = w // 2
        ph = h // 4
        font_sz = max(12, int(ph * 0.42))
        font = load_font(font_sz)
        pad = max(2, ph // 24)

        for idx, (name, c0, c1, accent, txt_col, icon) in enumerate(sponsors):
            col = idx % 2
            row = idx // 2
            x0, y0 = col * pw, row * ph
            x1, y1 = x0 + pw, y0 + ph

            _draw_gradient_rect(img, (x0 + pad, y0 + pad, x1 - pad, y1 - pad), c0, c1, horizontal=True)
            ec0 = tuple(int(v * 0.58) for v in c0)
            ec1 = tuple(int(v * 0.68) for v in c1)
            _draw_gradient_rect(em, (x0 + pad, y0 + pad, x1 - pad, y1 - pad), ec0, ec1, horizontal=True)

            bar_h = max(2, ph // 18)
            for d_target in (draw, em_draw):
                d_target.rectangle([x0 + pad, y0 + pad, x1 - pad, y0 + pad + bar_h], fill=accent)
                d_target.rectangle([x0 + pad, y1 - pad - bar_h, x1 - pad, y1 - pad], fill=accent)

            ic_x = x0 + int(pw * 0.10)
            ic_y = y0 + ph * 0.5
            r = ph * 0.27

            def _icon(d, cx, cy, rad, col_a, col_b):
                if icon == "bolt":
                    pts = [
                        (cx + rad * 0.15, cy - rad),
                        (cx - rad * 0.55, cy + rad * 0.1),
                        (cx + rad * 0.05, cy + rad * 0.1),
                        (cx - rad * 0.15, cy + rad),
                        (cx + rad * 0.58, cy - rad * 0.12),
                        (cx - rad * 0.02, cy - rad * 0.12),
                    ]
                    d.polygon(pts, fill=col_a)
                elif icon == "chevrons":
                    for k in (-0.52, 0.18):
                        ox = cx + k * rad
                        pts = [
                            (ox - rad * 0.28, cy - rad * 0.72),
                            (ox + rad * 0.10, cy - rad * 0.72),
                            (ox + rad * 0.52, cy),
                            (ox + rad * 0.10, cy + rad * 0.72),
                            (ox - rad * 0.28, cy + rad * 0.72),
                            (ox + rad * 0.14, cy),
                        ]
                        d.polygon(pts, fill=col_a)
                elif icon == "crest":
                    pts = [
                        (cx - rad * 0.68, cy - rad * 0.68),
                        (cx + rad * 0.68, cy - rad * 0.68),
                        (cx + rad * 0.68, cy + rad * 0.08),
                        (cx, cy + rad * 0.84),
                        (cx - rad * 0.68, cy + rad * 0.08),
                    ]
                    d.polygon(pts, fill=col_a)
                    inner = [
                        (cx - rad * 0.40, cy - rad * 0.40),
                        (cx + rad * 0.40, cy - rad * 0.40),
                        (cx + rad * 0.40, cy + rad * 0.02),
                        (cx, cy + rad * 0.48),
                        (cx - rad * 0.40, cy + rad * 0.02),
                    ]
                    d.polygon(inner, fill=c0)
                elif icon == "mountain":
                    p1 = [(cx - rad * 0.92, cy + rad * 0.64), (cx - rad * 0.22, cy - rad * 0.74), (cx + rad * 0.38, cy + rad * 0.64)]
                    p2 = [(cx - rad * 0.08, cy + rad * 0.64), (cx + rad * 0.42, cy - rad * 0.46), (cx + rad * 0.92, cy + rad * 0.64)]
                    d.polygon(p1, fill=col_a)
                    d.polygon(p2, fill=col_b)
                elif icon == "bars":
                    for i, h_frac in enumerate((0.45, 0.72, 1.0, 0.64)):
                        bx = cx - rad * 0.82 + i * rad * 0.46
                        bh = rad * 1.38 * h_frac
                        d.rectangle([bx, cy + rad * 0.68 - bh, bx + rad * 0.30, cy + rad * 0.68], fill=col_a)
                elif icon == "speed":
                    for i in range(3):
                        yy = cy - rad * 0.52 + i * rad * 0.52
                        off = i * rad * 0.16
                        pts = [
                            (cx - rad * 0.85 + off, yy - rad * 0.13),
                            (cx + rad * 0.75 + off, yy - rad * 0.13),
                            (cx + rad * 0.52 + off, yy + rad * 0.13),
                            (cx - rad * 1.08 + off, yy + rad * 0.13),
                        ]
                        d.polygon(pts, fill=col_a)
                elif icon == "wheel":
                    d.ellipse([cx - rad * 0.76, cy - rad * 0.76, cx + rad * 0.76, cy + rad * 0.76], outline=col_a, width=max(2, int(rad * 0.22)))
                    d.polygon([(cx - rad * 0.24, cy + rad * 0.34), (cx + rad * 0.42, cy - rad * 0.42), (cx + rad * 0.32, cy + rad * 0.28)], fill=col_a)
                elif icon == "star":
                    pts = []
                    for k in range(10):
                        ang = math.radians(-90 + k * 36)
                        rr = rad * (0.90 if k % 2 == 0 else 0.38)
                        pts.append((cx + math.cos(ang) * rr, cy + math.sin(ang) * rr))
                    d.polygon(pts, fill=col_a)

            _icon(draw, ic_x, ic_y, r, accent, txt_col)
            _icon(em_draw, ic_x, ic_y, r, accent, txt_col)
            _icon(draw, x1 - int(pw * 0.10), ic_y, r * 0.84, accent, txt_col)
            _icon(em_draw, x1 - int(pw * 0.10), ic_y, r * 0.84, accent, txt_col)

            _draw_text_centered(draw, x0 + pw * 0.5, y0 + ph * 0.5, name, font, txt_col, shadow=(6, 8, 12))
            _draw_text_centered(em_draw, x0 + pw * 0.5, y0 + ph * 0.5, name, font, txt_col)

            draw.rectangle([x0, y0, x1 - 1, y1 - 1], outline=(10, 12, 16), width=pad)
            em_draw.rectangle([x0, y0, x1 - 1, y1 - 1], outline=(0, 0, 0), width=pad)

        # Gentle LED pixel-grid overlay (16% dark lines) on medium/high
        if lod in ("medium", "high"):
            grid = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            gd = ImageDraw.Draw(grid)
            step = 4 if lod == "high" else 3
            for y in range(0, h, step):
                gd.line([(0, y), (w - 1, y)], fill=(0, 0, 0, 38))
            for x in range(0, w, step * 2):
                gd.line([(x, 0), (x, h - 1)], fill=(0, 0, 0, 22))
            img = Image.alpha_composite(img.convert("RGBA"), grid).convert("RGB")
            em = Image.alpha_composite(em.convert("RGBA"), grid).convert("RGB")

        alb_path, em_path = paths[lod]
        img.save(alb_path, "PNG", optimize=True)
        em.save(em_path, "PNG", optimize=True)

    return paths


def generate_scoreboard_textures():
    """Generate crisp broadcast stadium jumbotron LED screen textures."""
    ensure_dir(STADIUM_TEX_DIR)
    specs = {
        "low": (512, 256),
        "medium": (1024, 512),
        "high": (1024, 512),
    }
    paths = {}
    for lod, (w, h) in specs.items():
        img = Image.new("RGB", (w, h), (6, 14, 34))
        _draw_gradient_rect(img, (0, 0, w, h), (8, 22, 56), (4, 10, 24), horizontal=False)
        draw = ImageDraw.Draw(img)

        m = max(6, w // 48)
        # Outer glowing border & tech corner brackets
        draw.rectangle([m, m, w - m, h - m], outline=(40, 185, 255), width=max(2, w // 220))
        draw.rectangle([m * 2, m * 2, w - m * 2, h - m * 2], outline=(24, 72, 138), width=max(1, w // 400))

        # Top stadium header band
        hdr_y0 = int(h * 0.08)
        hdr_y1 = int(h * 0.25)
        _draw_gradient_rect(img, (m * 2, hdr_y0, w - m * 2, hdr_y1), (16, 52, 122), (10, 32, 82), horizontal=True)
        draw.line([(m * 2, hdr_y1), (w - m * 2, hdr_y1)], fill=(250, 198, 52), width=max(2, h // 128))
        font_hdr = load_font(max(14, int(h * 0.10)))
        _draw_text_centered(draw, w * 0.5, (hdr_y0 + hdr_y1) * 0.5, "OPENFOOTBALL ARENA", font_hdr, (250, 212, 76), shadow=(4, 8, 18))

        # Center score strip
        mid_y0 = int(h * 0.30)
        mid_y1 = int(h * 0.70)
        mid_cy = (mid_y0 + mid_y1) * 0.5
        _draw_gradient_rect(img, (m * 3, mid_y0, w - m * 3, mid_y1), (10, 24, 58), (16, 38, 86), horizontal=False)
        draw.rectangle([m * 3, mid_y0, w - m * 3, mid_y1], outline=(50, 128, 210), width=max(1, w // 350))

        # Home badge (crimson) & Away badge (royal blue)
        badge_r = int(h * 0.082)
        hb_cx = int(w * 0.115)
        ab_cx = int(w * 0.885)
        # Home shield
        draw.polygon([
            (hb_cx - badge_r, mid_cy - badge_r * 0.8),
            (hb_cx + badge_r, mid_cy - badge_r * 0.8),
            (hb_cx + badge_r, mid_cy + badge_r * 0.15),
            (hb_cx, mid_cy + badge_r * 0.95),
            (hb_cx - badge_r, mid_cy + badge_r * 0.15),
        ], fill=(208, 26, 46), outline=(255, 255, 255))
        # Away shield
        draw.polygon([
            (ab_cx - badge_r, mid_cy - badge_r * 0.8),
            (ab_cx + badge_r, mid_cy - badge_r * 0.8),
            (ab_cx + badge_r, mid_cy + badge_r * 0.15),
            (ab_cx, mid_cy + badge_r * 0.95),
            (ab_cx - badge_r, mid_cy + badge_r * 0.15),
        ], fill=(26, 98, 218), outline=(255, 212, 68))

        font_team = load_font(max(13, int(h * 0.10)))
        font_score = load_font(max(18, int(h * 0.165)))
        _draw_text_centered(draw, w * 0.265, mid_cy, "HOME", font_team, (255, 255, 255), shadow=(4, 8, 16))
        _draw_text_centered(draw, w * 0.735, mid_cy, "AWAY", font_team, (255, 255, 255), shadow=(4, 8, 16))

        # Glowing score pill box with clean breathing room around "0 - 0"
        sb_x0, sb_x1 = int(w * 0.375), int(w * 0.625)
        sb_y0, sb_y1 = int(mid_y0 + h * 0.05), int(mid_y1 - h * 0.05)
        draw.rectangle([sb_x0, sb_y0, sb_x1, sb_y1], fill=(5, 12, 28), outline=(250, 200, 56), width=max(2, w // 260))
        _draw_text_centered(draw, w * 0.5, mid_cy, "0 - 0", font_score, (255, 245, 200))

        # Lower clock & half bar
        clk_y0 = int(h * 0.76)
        clk_y1 = int(h * 0.91)
        clk_cy = (clk_y0 + clk_y1) * 0.5
        draw.rectangle([int(w * 0.24), clk_y0, int(w * 0.76), clk_y1], fill=(12, 32, 72), outline=(44, 180, 245), width=max(1, w // 400))
        dot_r = max(3, int(h * 0.025))
        dot_cx = int(w * 0.29)
        draw.ellipse([dot_cx - dot_r, clk_cy - dot_r, dot_cx + dot_r, clk_cy + dot_r], fill=(50, 245, 110))
        font_clk = load_font(max(12, int(h * 0.085)))
        _draw_text_centered(draw, w * 0.52, clk_cy, "45:00   1ST HALF", font_clk, (225, 248, 255))

        # Subtle LED pixel-grid mask
        grid = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        gd = ImageDraw.Draw(grid)
        step = 4 if w >= 1024 else 3
        for y in range(0, h, step):
            gd.line([(0, y), (w - 1, y)], fill=(0, 0, 0, 42))
        for x in range(0, w, step):
            gd.line([(x, 0), (x, h - 1)], fill=(0, 0, 0, 26))
        img = Image.alpha_composite(img.convert("RGBA"), grid).convert("RGB")

        out_path = os.path.join(STADIUM_TEX_DIR, f"scoreboard_screen_{lod}.png")
        img.save(out_path, "PNG", optimize=True)
        paths[lod] = out_path
    return paths


def generate_crowd_seats_textures():
    """
    Generate stylized broadcast European football crowd & stadium seats atlas.
    Seamless in U and V: 16 rows x 32 seats with baked row ambient occlusion,
    folding stadium seats, and varied stylized spectators in team colors & jackets.
    """
    ensure_dir(STADIUM_TEX_DIR)
    paths = {}

    shirt_palette = [
        (195, 28, 42),   # Home crimson
        (175, 22, 36),   # Home deep red
        (235, 238, 244), # White jersey
        (28, 76, 178),   # Royal blue
        (20, 48, 115),   # Navy
        (46, 52, 64),    # Charcoal jacket
        (68, 74, 86),    # Slate jacket
        (30, 34, 42),    # Black coat
        (230, 182, 42),  # Gold scarf/shirt
        (24, 136, 152),  # Teal jacket
        (215, 220, 228), # Light gray hoodie
        (145, 32, 48),   # Burgundy
    ]
    shirt_weights = [22, 14, 16, 14, 10, 10, 8, 8, 5, 4, 7, 5]
    skin_palette = [
        (232, 192, 162),
        (212, 168, 136),
        (184, 134, 98),
        (142, 96, 68),
        (240, 206, 182),
    ]
    hair_palette = [
        (28, 22, 18),
        (56, 38, 24),
        (96, 68, 38),
        (162, 132, 78),
        (148, 150, 156),
        (36, 30, 26),
    ]

    for lod in LODS:
        sz = LOD_TEX_SIZES[lod]
        rng = random.Random(2026)
        img = Image.new("RGB", (sz, sz), (62, 66, 74))
        draw = ImageDraw.Draw(img)

        n_rows = 16
        n_cols = 32
        row_h = sz / n_rows
        col_w = sz / n_cols

        for r in range(n_rows):
            y0 = int(r * row_h)
            y1 = int((r + 1) * row_h)
            rh = max(4, y1 - y0)

            # Concrete stepped base & row ambient occlusion band
            # Bottom 32% of row = footwell shadow, top = lighter concrete tread
            for dy in range(rh):
                t = dy / max(1, rh - 1)
                if t < 0.25:
                    shade = int(42 + 45 * (t / 0.25))
                elif t > 0.78:
                    shade = int(78 - 38 * ((t - 0.78) / 0.22))
                else:
                    shade = int(86 - 10 * t)
                draw.line([(0, y0 + dy), (sz - 1, y0 + dy)], fill=(shade, shade + 2, shade + 6))

            # Subtle horizontal concrete step edge highlight
            draw.line([(0, y0), (sz - 1, y0)], fill=(118, 122, 130), width=max(1, sz // 1024))
            draw.line([(0, y1 - 1), (sz - 1, y1 - 1)], fill=(26, 28, 34), width=max(1, sz // 512))

            for c in range(n_cols):
                x0 = c * col_w
                cx = x0 + col_w * 0.5
                sx0 = int(x0 + col_w * 0.12)
                sx1 = int(x0 + col_w * 0.88)

                # Stadium folding seat back (deep stadium blue with highlight)
                seat_c = (24, 58, 124) if (r % 4 != 1) else (32, 72, 146)
                seat_hi = (52, 98, 178)
                sy0 = int(y0 + rh * 0.20)
                sy1 = int(y0 + rh * 0.86)
                draw.rounded_rectangle([sx0, sy0, sx1, sy1], radius=max(1, int(col_w * 0.14)), fill=seat_c)
                draw.line([(sx0 + 1, sy0 + 1), (sx1 - 1, sy0 + 1)], fill=seat_hi, width=max(1, sz // 1024))

                # 82% occupancy with lively stylized spectators
                if rng.random() < 0.82:
                    jx = rng.uniform(-0.08, 0.08) * col_w
                    jy = rng.uniform(-0.04, 0.06) * rh
                    scx = cx + jx

                    # Pick jersey/jacket color with slight value jitter
                    base_shirt = rng.choices(shirt_palette, weights=shirt_weights, k=1)[0]
                    jitter = rng.randint(-14, 14)
                    shirt = tuple(max(12, min(248, ch + jitter)) for ch in base_shirt)
                    shirt_dark = tuple(max(8, int(ch * 0.68)) for ch in shirt)

                    # Shoulders & torso
                    tw = col_w * rng.uniform(0.36, 0.44)
                    ty0 = y0 + rh * 0.34 + jy
                    ty1 = y0 + rh * 0.92
                    draw.rounded_rectangle(
                        [int(scx - tw), int(ty0), int(scx + tw), int(ty1)],
                        radius=max(1, int(tw * 0.45)),
                        fill=shirt,
                        outline=shirt_dark,
                    )

                    # Occasional team scarf / jersey stripe accent
                    if rng.random() < 0.32:
                        scarf_c = (240, 240, 245) if shirt[0] > 120 else (210, 32, 46)
                        sw = max(1, int(col_w * 0.10))
                        draw.rectangle([int(scx - sw), int(ty0 + rh * 0.06), int(scx + sw), int(ty1 - rh * 0.06)], fill=scarf_c)

                    # Head + hair cap
                    hr = col_w * rng.uniform(0.17, 0.21)
                    hy = y0 + rh * 0.24 + jy
                    skin = rng.choice(skin_palette)
                    hair = rng.choice(hair_palette)
                    draw.ellipse([int(scx - hr), int(hy - hr), int(scx + hr), int(hy + hr)], fill=skin)
                    # Hair cap on top half of head
                    draw.pieslice([int(scx - hr * 1.05), int(hy - hr * 1.12), int(scx + hr * 1.05), int(hy + hr * 0.85)], start=190, end=350, fill=hair)

        # Subtle soft blur on high/medium? Keep crisp! Just save cleanly.
        out_path = os.path.join(STADIUM_TEX_DIR, f"crowd_seats_atlas_{lod}.png")
        img.save(out_path, "PNG", optimize=True)
        paths[lod] = out_path
    return paths


def generate_concrete_steel_textures():
    """
    Generate 2x2 architectural material atlas + matching tangent-space normal map:
      TL: Architectural poured concrete (panel joints + tie-rod holes)
      TR: Dark brushed structural steel (riveted seam panels)
      BL: White PTFE stadium roof tension membrane (ribbed panels)
      BR: Dark slate pitch-surround perimeter apron (textured asphalt/concrete)
    """
    ensure_dir(STADIUM_TEX_DIR)
    paths = {}

    for lod in LODS:
        sz = LOD_TEX_SIZES[lod]
        half = sz // 2
        rng = random.Random(777)

        alb = Image.new("RGB", (sz, sz), (140, 142, 146))
        hgt = Image.new("L", (sz, sz), 128)
        da = ImageDraw.Draw(alb)
        dh = ImageDraw.Draw(hgt)

        # --- TL: Architectural Poured Concrete (0..half, 0..half) ---
        da.rectangle([0, 0, half - 1, half - 1], fill=(164, 166, 170))
        dh.rectangle([0, 0, half - 1, half - 1], fill=136)
        # Subtle concrete speckle & formwork streaks
        n_specks = sz * 3
        for _ in range(n_specks):
            px = rng.randint(0, half - 2)
            py = rng.randint(0, half - 2)
            dv = rng.randint(-14, 12)
            w_s = rng.randint(1, max(2, sz // 256))
            c = max(110, min(200, 164 + dv))
            da.rectangle([px, py, min(half - 1, px + w_s), min(half - 1, py + w_s)], fill=(c, c + 1, c + 3))
            dh.rectangle([px, py, min(half - 1, px + w_s), min(half - 1, py + w_s)], fill=max(90, min(175, 136 + dv)))

        # Formwork panel seams & tie-rod dimples
        grid_c = 4
        step_c = half // grid_c
        for i in range(grid_c + 1):
            p = min(half - 1, i * step_c)
            da.line([(0, p), (half - 1, p)], fill=(122, 124, 128), width=max(1, sz // 512))
            dh.line([(0, p), (half - 1, p)], fill=72, width=max(1, sz // 512))
            da.line([(p, 0), (p, half - 1)], fill=(128, 130, 134), width=max(1, sz // 512))
            dh.line([(p, 0), (p, half - 1)], fill=82, width=max(1, sz // 512))
        dot_r = max(1, sz // 380)
        for gy in range(grid_c):
            for gx in range(grid_c):
                for ox in (0.22, 0.78):
                    for oy in (0.25, 0.75):
                        cx = int((gx + ox) * step_c)
                        cy = int((gy + oy) * step_c)
                        da.ellipse([cx - dot_r, cy - dot_r, cx + dot_r, cy + dot_r], fill=(112, 114, 118))
                        dh.ellipse([cx - dot_r, cy - dot_r, cx + dot_r, cy + dot_r], fill=64)

        # --- TR: Dark Brushed Structural Steel (half..sz, 0..half) ---
        da.rectangle([half, 0, sz - 1, half - 1], fill=(44, 50, 58))
        dh.rectangle([half, 0, sz - 1, half - 1], fill=132)
        for y in range(0, half, max(1, sz // 512)):
            dv = rng.randint(-6, 6)
            da.line([(half, y), (sz - 1, y)], fill=(44 + dv, 50 + dv, 58 + dv))
            dh.line([(half, y), (sz - 1, y)], fill=132 + dv * 2)
        step_s = half // 4
        for i in range(4):
            px = half + i * step_s
            py = i * step_s
            da.line([(px, 0), (px, half - 1)], fill=(26, 30, 36), width=max(1, sz // 512))
            dh.line([(px, 0), (px, half - 1)], fill=86, width=max(1, sz // 512))
            da.line([(half, py), (sz - 1, py)], fill=(28, 32, 38), width=max(1, sz // 512))
            dh.line([(half, py), (sz - 1, py)], fill=90, width=max(1, sz // 512))

        # --- BL: White PTFE Roof Tension Membrane (0..half, half..sz) ---
        da.rectangle([0, half, half - 1, sz - 1], fill=(232, 236, 242))
        dh.rectangle([0, half, half - 1, sz - 1], fill=134)
        n_ribs = 6
        rib_w = half / n_ribs
        for i in range(n_ribs):
            rx0 = int(i * rib_w)
            rx1 = int((i + 1) * rib_w)
            # Soft tension pillow shading across each PTFE panel
            for x in range(rx0, min(half, rx1)):
                t = (x - rx0) / max(1, (rx1 - rx0))
                arch = math.sin(t * math.pi)
                c = int(214 + 24 * arch)
                da.line([(x, half), (x, sz - 1)], fill=(c, c + 3, min(255, c + 7)))
                dh.line([(x, half), (x, sz - 1)], fill=int(108 + 56 * arch))
            da.line([(rx0, half), (rx0, sz - 1)], fill=(182, 188, 196), width=max(1, sz // 420))
            dh.line([(rx0, half), (rx0, sz - 1)], fill=80, width=max(1, sz // 420))
        # Subtle cross cable weld lines
        for j in range(1, 4):
            ry = half + int(j * half / 4)
            da.line([(0, ry), (half - 1, ry)], fill=(204, 210, 218), width=max(1, sz // 512))
            dh.line([(0, ry), (half - 1, ry)], fill=112, width=max(1, sz // 512))

        # --- BR: Pitch-Surround Dark Concrete / Track Apron (half..sz, half..sz) ---
        da.rectangle([half, half, sz - 1, sz - 1], fill=(58, 64, 72))
        dh.rectangle([half, half, sz - 1, sz - 1], fill=128)
        for _ in range(sz * 4):
            px = rng.randint(half, sz - 2)
            py = rng.randint(half, sz - 2)
            dv = rng.randint(-12, 12)
            w_s = rng.randint(1, max(2, sz // 256))
            da.rectangle([px, py, min(sz - 1, px + w_s), min(sz - 1, py + w_s)], fill=(58 + dv, 64 + dv, 72 + dv))
            dh.rectangle([px, py, min(sz - 1, px + w_s), min(sz - 1, py + w_s)], fill=128 + dv * 2)
        for i in range(1, 4):
            p = half + i * (half // 4)
            da.line([(half, p), (sz - 1, p)], fill=(42, 46, 52), width=max(1, sz // 512))
            dh.line([(half, p), (sz - 1, p)], fill=84, width=max(1, sz // 512))
            da.line([(p, half), (p, sz - 1)], fill=(42, 46, 52), width=max(1, sz // 512))
            dh.line([(p, half), (p, sz - 1)], fill=84, width=max(1, sz // 512))

        # Subtle normal smoothing before Sobel conversion
        hgt_blur = hgt.filter(ImageFilter.GaussianBlur(radius=0.8 if sz >= 1024 else 0.5))
        nrm = height_to_normal_image(hgt_blur, strength=2.2)

        alb_path = os.path.join(STADIUM_TEX_DIR, f"concrete_steel_atlas_{lod}.png")
        nrm_path = os.path.join(STADIUM_TEX_DIR, f"concrete_steel_atlas_normal_{lod}.png")
        alb.save(alb_path, "PNG", optimize=True)
        nrm.save(nrm_path, "PNG", optimize=True)
        paths[lod] = (alb_path, nrm_path)
    return paths


# ============================================================================
# 2. MATERIAL LIBRARY FACTORY
# ============================================================================


def create_stadium_materials(lod: str, tex_paths: dict):
    """Create the consolidated <=10-material palette for a given LOD."""
    ad_alb, ad_em = tex_paths["ad_boards"][lod]
    sb_alb = tex_paths["scoreboard"][lod]
    crowd_alb = tex_paths["crowd"][lod]
    cs_alb, cs_nrm = tex_paths["concrete_steel"][lod]

    mat_concrete = make_pbr_material(
        f"Mat_ArchConcreteRoof_{lod}",
        base_color=(0.96, 0.97, 0.98, 1.0),
        metallic=0.02,
        roughness=0.68,
        albedo_path=cs_alb,
        normal_path=cs_nrm,
        normal_strength=0.85,
        double_sided=True,
    )
    mat_steel = make_pbr_material(
        f"Mat_DarkSteel_{lod}",
        base_color=(0.75, 0.78, 0.82, 1.0),
        metallic=0.72,
        roughness=0.36,
        albedo_path=cs_alb,
        normal_path=cs_nrm,
        normal_strength=0.7,
    )
    mat_crowd = make_pbr_material(
        f"Mat_CrowdSeats_{lod}",
        base_color=(1.0, 1.0, 1.0, 1.0),
        metallic=0.0,
        roughness=0.84,
        albedo_path=crowd_alb,
        double_sided=True,
    )
    mat_ad = make_pbr_material(
        f"Mat_AdBoards_{lod}",
        base_color=(1.0, 1.0, 1.0, 1.0),
        metallic=0.05,
        roughness=0.32,
        albedo_path=ad_alb,
        emission_path=ad_em,
        emission_strength=1.2,
    )
    mat_scoreboard = make_pbr_material(
        f"Mat_Scoreboard_{lod}",
        base_color=(1.0, 1.0, 1.0, 1.0),
        metallic=0.05,
        roughness=0.25,
        albedo_path=sb_alb,
        emission_path=sb_alb,
        emission_strength=1.45,
    )
    mat_led = make_pbr_material(
        f"Mat_FloodlightLED_{lod}",
        base_color=(0.95, 0.98, 1.0, 1.0),
        metallic=0.1,
        roughness=0.15,
        emission_color=(0.94, 0.97, 1.0, 1.0),
        emission_strength=5.5,
    )
    mat_skybox = make_pbr_material(
        f"Mat_SkyboxGlass_{lod}",
        base_color=(0.14, 0.22, 0.34, 1.0),
        metallic=0.25,
        roughness=0.10,
        emission_color=(0.95, 0.78, 0.48, 1.0),
        emission_strength=0.32,
    )
    mat_club_red = make_pbr_material(
        f"Mat_ClubRed_{lod}",
        base_color=(0.72, 0.08, 0.12, 1.0),
        metallic=0.08,
        roughness=0.42,
    )
    mat_club_blue = make_pbr_material(
        f"Mat_ClubBlue_{lod}",
        base_color=(0.08, 0.24, 0.64, 1.0),
        metallic=0.08,
        roughness=0.42,
    )
    mat_translucent = make_pbr_material(
        f"Mat_TranslucentPolycarb_{lod}",
        base_color=(0.76, 0.88, 0.96, 1.0),
        metallic=0.05,
        roughness=0.14,
        alpha_mode="BLEND",
        alpha_value=0.38,
        double_sided=True,
    )

    opaque_mats = [
        mat_concrete,
        mat_steel,
        mat_crowd,
        mat_ad,
        mat_scoreboard,
        mat_led,
        mat_skybox,
        mat_club_red,
        mat_club_blue,
    ]
    return opaque_mats, mat_translucent


# ============================================================================
# 3. FAST O(1) BMESH GEOMETRY BUILDER WITH CLEAN ATLAS UVS
# ============================================================================


def _sponsor_uv_rect(sponsor_idx: int):
    idx = sponsor_idx % 8
    col = idx % 2
    row = idx // 2  # 0=top in PIL -> v highest in Blender
    u0 = 0.008 + col * 0.5
    u1 = 0.492 + col * 0.5
    v1 = 0.992 - row * 0.25
    v0 = 0.758 - row * 0.25
    return (u0, v0, u1, v1)


class MeshBuilder:
    """Fast O(1) multi-material BMesh builder with transform stack and explicit UVs."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv_layer = self.bm.loops.layers.uv.verify()
        self.xform = Matrix.Identity(4)

    def push_xform(self, mat: Matrix):
        old = self.xform
        self.xform = self.xform @ mat
        return old

    def pop_xform(self, old: Matrix):
        self.xform = old

    def _pt(self, p):
        return self.xform @ Vector(p)

    def add_quad(self, p0, p1, p2, p3, mat_idx: int, uv_rect=(0.0, 0.0, 1.0, 1.0), flip: bool = False):
        pts = [self._pt(p0), self._pt(p1), self._pt(p2), self._pt(p3)]
        if flip:
            pts = [pts[0], pts[3], pts[2], pts[1]]
        verts = [self.bm.verts.new(p) for p in pts]
        try:
            f = self.bm.faces.new(verts)
        except ValueError:
            return None
        f.material_index = mat_idx
        u0, v0, u1, v1 = uv_rect
        uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
        if flip:
            uvs = [uvs[0], uvs[3], uvs[2], uvs[1]]
        for loop, uv in zip(f.loops, uvs):
            loop[self.uv_layer].uv = uv
        return f

    def add_tri(self, p0, p1, p2, mat_idx: int, uv_rect=(0.02, 0.52, 0.48, 0.98)):
        verts = [self.bm.verts.new(self._pt(p)) for p in (p0, p1, p2)]
        try:
            f = self.bm.faces.new(verts)
        except ValueError:
            return None
        f.material_index = mat_idx
        u0, v0, u1, v1 = uv_rect
        for loop, uv in zip(f.loops, ((u0, v0), (u1, v0), (0.5 * (u0 + u1), v1))):
            loop[self.uv_layer].uv = uv
        return f

    def _assign_quadrant_box_uvs(self, faces, uv_quad: str):
        u0, v0, u1, v1 = UV_QUAD[uv_quad] if isinstance(uv_quad, str) else uv_quad
        du, dv = u1 - u0, v1 - v0
        for f in faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            # Normalize per-face coordinates into [0,1]x[0,1] then map into quadrant
            coords = []
            for lp in f.loops:
                co = lp.vert.co
                if az >= ax and az >= ay:
                    coords.append((co.x, co.y))
                elif ax >= ay and ax >= az:
                    coords.append((co.y, co.z))
                else:
                    coords.append((co.x, co.z))
            xs = [c[0] for c in coords]
            ys = [c[1] for c in coords]
            minx, maxx = min(xs), max(xs)
            miny, maxy = min(ys), max(ys)
            sx = max(1e-5, maxx - minx)
            sy = max(1e-5, maxy - miny)
            for lp, (cx, cy) in zip(f.loops, coords):
                lp[self.uv_layer].uv = (u0 + ((cx - minx) / sx) * du, v0 + ((cy - miny) / sy) * dv)

    def add_box(self, size, center=(0, 0, 0), rot_euler=(0, 0, 0), mat_idx: int = 0, uv_quad: str = "concrete"):
        sx, sy, sz = size
        local_m = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((sx, sy, sz, 1.0))
        mat = self.xform @ local_m
        ret = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)
        faces = set()
        for v in ret["verts"]:
            for f in v.link_faces:
                faces.add(f)
        for f in faces:
            f.material_index = mat_idx
        self._assign_quadrant_box_uvs(faces, uv_quad)
        return faces

    def add_beam(self, p0, p1, width: float, height: float, mat_idx: int = MAT_STEEL, uv_quad: str = "steel"):
        """Create a rectangular structural steel beam connecting p0 to p1 in local space."""
        v0 = Vector(p0)
        v1 = Vector(p1)
        diff = v1 - v0
        length = diff.length
        if length < 1e-4:
            return set()
        mid = (v0 + v1) * 0.5
        z_axis = diff.normalized()
        up = Vector((0, 0, 1)) if abs(z_axis.z) < 0.96 else Vector((1, 0, 0))
        x_axis = up.cross(z_axis).normalized()
        y_axis = z_axis.cross(x_axis).normalized()

        rot = Matrix((
            (x_axis.x, y_axis.x, z_axis.x, 0.0),
            (x_axis.y, y_axis.y, z_axis.y, 0.0),
            (x_axis.z, y_axis.z, z_axis.z, 0.0),
            (0.0, 0.0, 0.0, 1.0),
        ))
        local_m = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((width, height, length, 1.0))
        ret = bmesh.ops.create_cube(self.bm, size=1.0, matrix=self.xform @ local_m)
        faces = set()
        for v in ret["verts"]:
            for f in v.link_faces:
                faces.add(f)
        for f in faces:
            f.material_index = mat_idx
        self._assign_quadrant_box_uvs(faces, uv_quad)
        return faces

    def add_cylinder(self, p0, p1, r0: float, r1: float, segments: int = 8, mat_idx: int = MAT_STEEL, uv_quad: str = "steel", cap_ends: bool = True):
        v0 = Vector(p0)
        v1 = Vector(p1)
        diff = v1 - v0
        length = diff.length
        if length < 1e-4:
            return set()
        mid = (v0 + v1) * 0.5
        z_axis = diff.normalized()
        up = Vector((0, 0, 1)) if abs(z_axis.z) < 0.96 else Vector((1, 0, 0))
        x_axis = up.cross(z_axis).normalized()
        y_axis = z_axis.cross(x_axis).normalized()
        rot = Matrix((
            (x_axis.x, y_axis.x, z_axis.x, 0.0),
            (x_axis.y, y_axis.y, z_axis.y, 0.0),
            (x_axis.z, y_axis.z, z_axis.z, 0.0),
            (0.0, 0.0, 0.0, 1.0),
        ))
        local_m = Matrix.Translation(mid) @ rot
        ret = bmesh.ops.create_cone(
            self.bm,
            cap_ends=cap_ends,
            cap_tris=False,
            segments=segments,
            radius1=r0,
            radius2=r1,
            depth=length,
            matrix=self.xform @ local_m,
        )
        faces = set()
        for v in ret["verts"]:
            for f in v.link_faces:
                faces.add(f)
        for f in faces:
            f.material_index = mat_idx
        self._assign_quadrant_box_uvs(faces, uv_quad)
        return faces

    def add_prism_quad(self, p0, p1, p2, p3, z_bot: float, z_top: float, mat_idx: int, uv_quad: str = "concrete"):
        """Extrude a CCW 2D quad (p0, p1, p2, p3) from z_bot to z_top."""
        uv = UV_QUAD[uv_quad]
        b = [(p[0], p[1], z_bot) for p in (p0, p1, p2, p3)]
        t = [(p[0], p[1], z_top) for p in (p0, p1, p2, p3)]
        # Top (+Z) and bottom (-Z)
        self.add_quad(t[0], t[1], t[2], t[3], mat_idx, uv)
        self.add_quad(b[3], b[2], b[1], b[0], mat_idx, uv)
        # 4 outward side walls
        for i in range(4):
            j = (i + 1) % 4
            self.add_quad(b[i], b[j], t[j], t[i], mat_idx, uv)

    def add_thick_quad_slab(self, p0, p1, p2, p3, thickness: float, mat_idx: int, uv_quad: str = "roof"):
        """Create a 3D slab from a 4-point surface by offsetting along -Z by thickness."""
        uv = UV_QUAD[uv_quad]
        t = [Vector(p) for p in (p0, p1, p2, p3)]
        b = [p - Vector((0, 0, thickness)) for p in t]
        # Top face (normal ~ +Z if CCW)
        self.add_quad(t[0], t[1], t[2], t[3], mat_idx, uv)
        # Bottom face
        self.add_quad(b[3], b[2], b[1], b[0], mat_idx, uv)
        # 4 edges
        for i in range(4):
            j = (i + 1) % 4
            self.add_quad(b[i], b[j], t[j], t[i], mat_idx, uv)

    def finalize(self, name: str, materials, smooth: bool = False):
        if len(self.bm.faces) == 0:
            self.bm.free()
            return None
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.normal_update()
        # Open crowd seating quads must always point upward (+Z) toward the stadium lights/camera
        for f in self.bm.faces:
            if f.material_index == MAT_CROWD and f.normal.z < 0.0:
                f.normal_flip()
        self.bm.normal_update()
        obj = create_mesh_object(name, self.bm, material=materials, smooth=smooth)
        if not smooth:
            set_flat_shading(obj)
        else:
            set_smooth_shading(obj)
        return obj


# ============================================================================
# 4. MODULAR PROP BUILDERS (REUSED STANDALONE + INSIDE FULL STADIUMS)
# ============================================================================


def build_team_bench(opaque: MeshBuilder, glass: MeshBuilder, lod: str, seat_mat: int = MAT_CLUB_RED):
    """
    Modern European translucent-canopy football team dugout.
    Grounded at Z=0, centered X=0, facing -Y in Blender (+Z in Godot).
    """
    width = 4.6
    depth = 1.45
    height = 2.15
    y_front = -0.35
    y_back = y_front + depth

    # Base plinth platform
    opaque.add_box((width, depth, 0.12), center=(0.0, y_front + depth * 0.5, 0.06), mat_idx=MAT_STEEL, uv_quad="steel")

    # Curved steel frame ribs
    n_ribs = 3 if lod == "low" else (4 if lod == "medium" else 5)
    arc_segs = 4 if lod == "low" else (7 if lod == "medium" else 12)
    rib_w = 0.065

    def canopy_pt(t):
        # t=0: back bottom (y_back, z=0.12) -> rises vertically to z=1.45 -> curves forward to (y_front-0.12, z=2.12)
        if t <= 0.45:
            u = t / 0.45
            return (y_back, 0.12 + u * 1.25)
        else:
            u = (t - 0.45) / 0.55
            ang = u * (math.pi * 0.52)
            cy = y_back - (depth + 0.15) * (1.0 - math.cos(ang))
            cz = 1.37 + 0.78 * math.sin(ang)
            return (cy, cz)

    profile = [canopy_pt(i / arc_segs) for i in range(arc_segs + 1)]

    for i in range(n_ribs):
        rx = -width * 0.48 + i * (width * 0.96) / max(1, n_ribs - 1)
        for s in range(arc_segs):
            y0, z0 = profile[s]
            y1, z1 = profile[s + 1]
            opaque.add_beam((rx, y0, z0), (rx, y1, z1), rib_w, rib_w, mat_idx=MAT_STEEL, uv_quad="steel")

    # Horizontal steel purlins along roof & back
    for idx_p in (arc_segs // 2, arc_segs):
        py, pz = profile[idx_p]
        opaque.add_beam((-width * 0.49, py, pz), (width * 0.49, py, pz), 0.06, 0.06, mat_idx=MAT_STEEL, uv_quad="steel")

    # Club accent header trim on top front edge
    fy, fz = profile[-1]
    opaque.add_box((width, 0.08, 0.10), center=(0.0, fy, fz + 0.02), mat_idx=seat_mat, uv_quad="steel")

    # Curved translucent polycarbonate shelter shell (back + roof + side windscreens)
    for s in range(arc_segs):
        y0, z0 = profile[s]
        y1, z1 = profile[s + 1]
        glass.add_quad(
            (-width * 0.485, y0, z0),
            (width * 0.485, y0, z0),
            (width * 0.485, y1, z1),
            (-width * 0.485, y1, z1),
            mat_idx=0,
        )
    # Side transparent windscreens
    for sx in (-width * 0.485, width * 0.485):
        glass.add_quad((sx, y_back, 0.12), (sx, y_front + 0.10, 0.12), (sx, y_front + 0.10, 1.85), (sx, y_back, 1.90), mat_idx=0)

    # 6 Contoured dugout seats
    n_seats = 6
    seat_y = y_back - 0.48
    # Horizontal support bar under seats
    opaque.add_beam((-width * 0.44, seat_y, 0.40), (width * 0.44, seat_y, 0.40), 0.07, 0.07, mat_idx=MAT_STEEL, uv_quad="steel")
    for k in range(n_seats):
        sx = -width * 0.40 + k * (width * 0.80) / (n_seats - 1)
        # Pedestal leg
        opaque.add_box((0.08, 0.10, 0.34), center=(sx, seat_y, 0.27), mat_idx=MAT_STEEL, uv_quad="steel")
        # Seat cushion
        opaque.add_box((0.50, 0.46, 0.10), center=(sx, seat_y - 0.04, 0.48), mat_idx=seat_mat, uv_quad="steel")
        # Contoured backrest
        opaque.add_box((0.48, 0.10, 0.62), center=(sx, seat_y + 0.18, 0.80), rot_euler=(-0.16, 0, 0), mat_idx=seat_mat, uv_quad="steel")
        if lod in ("medium", "high"):
            # Headrest + side bolsters
            opaque.add_box((0.30, 0.10, 0.20), center=(sx, seat_y + 0.24, 1.18), rot_euler=(-0.12, 0, 0), mat_idx=MAT_STEEL, uv_quad="steel")
            opaque.add_box((0.07, 0.16, 0.56), center=(sx - 0.24, seat_y + 0.12, 0.78), rot_euler=(-0.16, 0, 0), mat_idx=MAT_STEEL, uv_quad="steel")
            opaque.add_box((0.07, 0.16, 0.56), center=(sx + 0.24, seat_y + 0.12, 0.78), rot_euler=(-0.16, 0, 0), mat_idx=MAT_STEEL, uv_quad="steel")
        if lod == "high":
            # Armrests
            opaque.add_box((0.05, 0.34, 0.05), center=(sx - 0.26, seat_y - 0.02, 0.68), mat_idx=MAT_STEEL, uv_quad="steel")
            opaque.add_box((0.05, 0.34, 0.05), center=(sx + 0.26, seat_y - 0.02, 0.68), mat_idx=MAT_STEEL, uv_quad="steel")


def build_player_tunnel(opaque: MeshBuilder, glass: MeshBuilder, lod: str):
    """
    Modern arched retractable-style player tunnel (4.4m W x 3.0m H x 4.5m D).
    Grounded at Z=0, opening at Y=0 facing -Y, extending to Y=+4.5m.
    """
    w = 4.4
    h = 3.0
    d = 4.5
    wall_h = 1.05
    half_w = w * 0.5

    # Rubberized turf/runner floor strip
    opaque.add_box((w - 0.2, d, 0.06), center=(0.0, d * 0.5, 0.03), mat_idx=MAT_CONCRETE, uv_quad="apron")
    opaque.add_box((w - 1.2, d, 0.02), center=(0.0, d * 0.5, 0.07), mat_idx=MAT_CLUB_RED, uv_quad="steel")

    # Concrete stairwell side walls
    for sx in (-half_w + 0.18, half_w - 0.18):
        opaque.add_box((0.36, d, wall_h), center=(sx, d * 0.5, wall_h * 0.5), mat_idx=MAT_CONCRETE, uv_quad="concrete")

    # Dark interior stairwell recessed back wall + descending steps
    opaque.add_box((w - 0.4, 0.30, h - 0.2), center=(0.0, d - 0.15, (h - 0.2) * 0.5), mat_idx=MAT_STEEL, uv_quad="steel")

    # Arched canopy profile
    arch_segs = 6 if lod == "low" else (10 if lod == "medium" else 16)
    n_ribs = 4 if lod == "low" else (6 if lod == "medium" else 9)

    arch_pts = []
    for i in range(arch_segs + 1):
        ang = math.pi * (1.0 - i / arch_segs)  # pi -> 0 (left to right)
        ax = math.cos(ang) * (half_w - 0.10)
        az = wall_h + math.sin(ang) * (h - wall_h)
        arch_pts.append((ax, az))

    # Canopy skin (club-red lower flanks + white translucent/PTFE top skylight)
    for i in range(arch_segs):
        x0, z0 = arch_pts[i]
        x1, z1 = arch_pts[i + 1]
        frac = (i + 0.5) / arch_segs
        if 0.30 <= frac <= 0.70 and lod != "low":
            # Translucent top skylight strip
            glass.add_quad((x0, 0.0, z0), (x1, 0.0, z1), (x1, d, z1), (x0, d, z0), mat_idx=0)
        else:
            mat_i = MAT_ROOF if 0.30 <= frac <= 0.70 else MAT_CLUB_RED
            uv_q = UV_QUAD["roof"] if mat_i == MAT_ROOF else UV_QUAD["steel"]
            opaque.add_quad((x0, 0.0, z0), (x1, 0.0, z1), (x1, d, z1), (x0, d, z0), mat_idx=mat_i, uv_rect=uv_q)
            opaque.add_quad((x0, d, z0 - 0.04), (x1, d, z1 - 0.04), (x1, 0.0, z1 - 0.04), (x0, 0.0, z0 - 0.04), mat_idx=MAT_STEEL, uv_rect=UV_QUAD["steel"])

    # External steel arch ribs
    for r in range(n_ribs):
        ry = 0.06 + r * (d - 0.12) / max(1, n_ribs - 1)
        for i in range(arch_segs):
            x0, z0 = arch_pts[i]
            x1, z1 = arch_pts[i + 1]
            opaque.add_beam((x0 * 1.01, ry, z0 + 0.03), (x1 * 1.01, ry, z1 + 0.03), 0.08, 0.09, mat_idx=MAT_STEEL, uv_quad="steel")

    # Side scissor bracing struts on high LOD
    if lod == "high":
        for r in range(n_ribs - 1):
            y0 = 0.06 + r * (d - 0.12) / (n_ribs - 1)
            y1 = 0.06 + (r + 1) * (d - 0.12) / (n_ribs - 1)
            for sx in (-half_w + 0.04, half_w - 0.04):
                opaque.add_beam((sx, y0, wall_h + 0.05), (sx, y1, wall_h + 0.75), 0.04, 0.04, mat_idx=MAT_STEEL, uv_quad="steel")
                opaque.add_beam((sx, y1, wall_h + 0.05), (sx, y0, wall_h + 0.75), 0.04, 0.04, mat_idx=MAT_STEEL, uv_quad="steel")

    # Entrance arch header bar
    opaque.add_box((w + 0.16, 0.22, 0.26), center=(0.0, 0.08, h + 0.06), mat_idx=MAT_STEEL, uv_quad="steel")


def build_floodlight_tower(opaque: MeshBuilder, lod: str, tower_height: float = 26.0):
    """
    Modern European stadium floodlight mast (26m default).
    Grounded at Z=0, lamp head bank angled downward facing -Y.
    """
    # Concrete base plinth
    opaque.add_box((2.1, 2.1, 1.4), center=(0.0, 0.0, 0.7), mat_idx=MAT_CONCRETE, uv_quad="concrete")
    if lod != "low":
        opaque.add_box((2.4, 2.4, 0.35), center=(0.0, 0.0, 0.18), mat_idx=MAT_CONCRETE, uv_quad="concrete")

    mast_top = tower_height - 2.6

    if lod == "high":
        # Architectural 4-chord tapered steel lattice mast
        n_bays = 10
        r_bot = 0.68
        r_top = 0.34
        for b in range(n_bays):
            t0 = b / n_bays
            t1 = (b + 1) / n_bays
            z0 = 1.4 + t0 * (mast_top - 1.4)
            z1 = 1.4 + t1 * (mast_top - 1.4)
            r0 = r_bot + (r_top - r_bot) * t0
            r1 = r_bot + (r_top - r_bot) * t1
            c0 = [(-r0, -r0, z0), (r0, -r0, z0), (r0, r0, z0), (-r0, r0, z0)]
            c1 = [(-r1, -r1, z1), (r1, -r1, z1), (r1, r1, z1), (-r1, r1, z1)]
            for k in range(4):
                kn = (k + 1) % 4
                opaque.add_beam(c0[k], c1[k], 0.14, 0.14, mat_idx=MAT_STEEL, uv_quad="steel")
                opaque.add_beam(c1[k], c1[kn], 0.09, 0.09, mat_idx=MAT_STEEL, uv_quad="steel")
                # X-bracing diagonal
                opaque.add_beam(c0[k], c1[kn], 0.06, 0.06, mat_idx=MAT_STEEL, uv_quad="steel")
    else:
        segs = 6 if lod == "low" else 10
        opaque.add_cylinder((0, 0, 1.4), (0, 0, mast_top), 0.72, 0.36, segments=segs, mat_idx=MAT_STEEL, uv_quad="steel")

    # Mid-height service ring platform on medium/high
    if lod in ("medium", "high"):
        mid_z = tower_height * 0.56
        opaque.add_box((1.7, 1.7, 0.14), center=(0.0, 0.0, mid_z), mat_idx=MAT_STEEL, uv_quad="steel")
        for sx in (-0.8, 0.8):
            opaque.add_beam((sx, -0.8, mid_z + 0.9), (sx, 0.8, mid_z + 0.9), 0.05, 0.05, mat_idx=MAT_STEEL, uv_quad="steel")

    # Cantilevered head yoke
    head_y = -0.85
    head_z = tower_height - 1.35
    opaque.add_beam((-0.3, 0.0, mast_top - 0.6), (-1.4, head_y + 0.35, head_z), 0.18, 0.18, mat_idx=MAT_STEEL, uv_quad="steel")
    opaque.add_beam((0.3, 0.0, mast_top - 0.6), (1.4, head_y + 0.35, head_z), 0.18, 0.18, mat_idx=MAT_STEEL, uv_quad="steel")
    opaque.add_beam((0.0, 0.0, mast_top), (0.0, head_y + 0.25, head_z + 0.8), 0.20, 0.20, mat_idx=MAT_STEEL, uv_quad="steel")

    # Angled LED projector lamp head bank (tilted 24 deg downward toward -Y)
    tilt = math.radians(-24.0)
    old = opaque.push_xform(Matrix.Translation((0.0, head_y, head_z)) @ Euler((tilt, 0.0, 0.0), "XYZ").to_matrix().to_4x4())

    head_w = 4.6
    head_h = 2.7
    # Backing frame box
    opaque.add_box((head_w, 0.42, head_h), center=(0.0, 0.22, 0.0), mat_idx=MAT_STEEL, uv_quad="steel")
    # Perimeter protective hood
    opaque.add_box((head_w + 0.14, 0.35, 0.12), center=(0.0, -0.08, head_h * 0.5 + 0.04), mat_idx=MAT_STEEL, uv_quad="steel")
    opaque.add_box((head_w + 0.14, 0.30, 0.12), center=(0.0, -0.05, -head_h * 0.5 - 0.04), mat_idx=MAT_STEEL, uv_quad="steel")

    if lod == "low":
        # Single crisp glowing LED bank panel
        opaque.add_quad(
            (-head_w * 0.46, -0.02, -head_h * 0.44),
            (head_w * 0.46, -0.02, -head_h * 0.44),
            (head_w * 0.46, -0.02, head_h * 0.44),
            (-head_w * 0.46, -0.02, head_h * 0.44),
            mat_idx=MAT_FLOODLIGHT_LED,
        )
    else:
        cols = 4 if lod == "medium" else 6
        rows = 3 if lod == "medium" else 4
        cw = (head_w - 0.36) / cols
        ch = (head_h - 0.32) / rows
        for r in range(rows):
            for c in range(cols):
                lx = -head_w * 0.5 + 0.18 + (c + 0.5) * cw
                lz = -head_h * 0.5 + 0.16 + (r + 0.5) * ch
                # Projector housing bezel + bright emissive lens
                opaque.add_box((cw * 0.84, 0.22, ch * 0.80), center=(lx, -0.05, lz), mat_idx=MAT_STEEL, uv_quad="steel")
                opaque.add_quad(
                    (lx - cw * 0.36, -0.17, lz - ch * 0.32),
                    (lx + cw * 0.36, -0.17, lz - ch * 0.32),
                    (lx + cw * 0.36, -0.17, lz + ch * 0.32),
                    (lx - cw * 0.36, -0.17, lz + ch * 0.32),
                    mat_idx=MAT_FLOODLIGHT_LED,
                )

    opaque.pop_xform(old)


def build_scoreboard(opaque: MeshBuilder, lod: str, screen_w: float = 12.0, screen_h: float = 5.2, base_z: float = 6.5, with_legs: bool = True):
    """
    Giant modern stadium LED jumbotron (12m x 5.2m screen) facing -Y.
    Grounded at Z=0 when with_legs=True, or suspended truss mount when with_legs=False.
    """
    frame_w = screen_w + 0.7
    frame_h = screen_h + 0.65
    frame_d = 0.85
    sc_cz = base_z + frame_h * 0.5

    if with_legs:
        leg_x = screen_w * 0.32
        for sx in (-leg_x, leg_x):
            # Concrete footing
            opaque.add_box((1.4, 1.4, 0.8), center=(sx, 0.15, 0.4), mat_idx=MAT_CONCRETE, uv_quad="concrete")
            # Twin steel truss legs
            opaque.add_beam((sx - 0.28, -0.15, 0.8), (sx - 0.28, -0.15, base_z + 0.4), 0.22, 0.22, mat_idx=MAT_STEEL, uv_quad="steel")
            opaque.add_beam((sx + 0.28, 0.45, 0.8), (sx + 0.28, 0.45, base_z + 0.4), 0.22, 0.22, mat_idx=MAT_STEEL, uv_quad="steel")
            if lod != "low":
                n_br = 4 if lod == "medium" else 6
                for b in range(n_br):
                    zb0 = 0.9 + b * (base_z - 0.9) / n_br
                    zb1 = 0.9 + (b + 1) * (base_z - 0.9) / n_br
                    opaque.add_beam((sx - 0.28, -0.15, zb0), (sx + 0.28, 0.45, zb1), 0.09, 0.09, mat_idx=MAT_STEEL, uv_quad="steel")
                    opaque.add_beam((sx + 0.28, 0.45, zb0), (sx - 0.28, -0.15, zb1), 0.09, 0.09, mat_idx=MAT_STEEL, uv_quad="steel")
        # Cross tie beam between legs
        opaque.add_beam((-leg_x, 0.15, base_z * 0.55), (leg_x, 0.15, base_z * 0.55), 0.20, 0.22, mat_idx=MAT_STEEL, uv_quad="steel")
    else:
        # Roof suspension hanger struts above frame
        for sx in (-screen_w * 0.36, 0.0, screen_w * 0.36):
            opaque.add_beam((sx, 0.15, sc_cz + frame_h * 0.5), (sx, 0.15, sc_cz + frame_h * 0.5 + 2.4), 0.18, 0.18, mat_idx=MAT_STEEL, uv_quad="steel")

    # Main dark steel casing
    opaque.add_box((frame_w, frame_d, frame_h), center=(0.0, 0.15, sc_cz), mat_idx=MAT_STEEL, uv_quad="steel")
    # Sleek top accent bar
    opaque.add_box((frame_w + 0.2, 0.35, 0.22), center=(0.0, -0.12, sc_cz + frame_h * 0.5 + 0.11), mat_idx=MAT_CLUB_BLUE, uv_quad="steel")

    # Glowing LED jumbotron display face (strictly facing -Y, UV [0..1]x[0..1])
    y_scr = -frame_d * 0.5 + 0.13
    opaque.add_quad(
        (-screen_w * 0.5, y_scr, sc_cz - screen_h * 0.5),
        (screen_w * 0.5, y_scr, sc_cz - screen_h * 0.5),
        (screen_w * 0.5, y_scr, sc_cz + screen_h * 0.5),
        (-screen_w * 0.5, y_scr, sc_cz + screen_h * 0.5),
        mat_idx=MAT_SCOREBOARD,
        uv_rect=(0.0, 0.0, 1.0, 1.0),
    )

    # Rear service catwalk & bracing on medium/high
    if lod in ("medium", "high"):
        cat_y = 0.15 + frame_d * 0.5 + 0.45
        cat_z = sc_cz - frame_h * 0.35
        opaque.add_box((frame_w - 0.4, 0.85, 0.10), center=(0.0, cat_y, cat_z), mat_idx=MAT_STEEL, uv_quad="steel")
        # Safety handrail
        opaque.add_beam((-frame_w * 0.48, cat_y + 0.40, cat_z + 1.0), (frame_w * 0.48, cat_y + 0.40, cat_z + 1.0), 0.05, 0.05, mat_idx=MAT_STEEL, uv_quad="steel")
        for sx in (-frame_w * 0.46, -frame_w * 0.15, frame_w * 0.15, frame_w * 0.46):
            opaque.add_beam((sx, cat_y + 0.40, cat_z), (sx, cat_y + 0.40, cat_z + 1.0), 0.05, 0.05, mat_idx=MAT_STEEL, uv_quad="steel")
    if lod == "high":
        # Rear structural ribs & upper catwalk
        for sx in (-screen_w * 0.42, -screen_w * 0.14, screen_w * 0.14, screen_w * 0.42):
            opaque.add_box((0.18, 0.26, frame_h - 0.3), center=(sx, 0.15 + frame_d * 0.5 + 0.12, sc_cz), mat_idx=MAT_STEEL, uv_quad="steel")


def _add_ad_board_run(opaque: MeshBuilder, p_start, p_end, normal_inward, lod: str, start_sponsor_idx: int = 0):
    """
    Add a straight perimeter LED ad-board run from p_start to p_end (both Z=0).
    normal_inward points toward the pitch. Board sits behind the line (away from pitch).
    """
    v0 = Vector((p_start[0], p_start[1], 0.0))
    v1 = Vector((p_end[0], p_end[1], 0.0))
    span = v1 - v0
    length = span.length
    if length < 0.5:
        return start_sponsor_idx
    tangent = span.normalized()
    n_in = Vector((normal_inward[0], normal_inward[1], 0.0)).normalized()
    n_out = -n_in

    # Ensure tangent goes LEFT -> RIGHT when viewer stands on pitch looking at board
    # Check tangent x +Z should equal n_in!
    up = Vector((0, 0, 1))
    if tangent.cross(up).dot(n_in) < 0:
        v0, v1 = v1, v0
        tangent = -tangent

    board_h = 0.95
    plinth_h = 0.08
    depth = 0.22

    # Divide run into ~5.6m sponsor panels
    n_panels = max(1, int(round(length / 5.6)))
    seg_len = length / n_panels

    for i in range(n_panels):
        a = v0 + tangent * (i * seg_len)
        b = v0 + tangent * ((i + 1) * seg_len)
        sp_idx = (start_sponsor_idx + i) % 8
        uv_rect = _sponsor_uv_rect(sp_idx)

        # Glowing LED front face (Z = plinth_h..board_h)
        opaque.add_quad(
            a + Vector((0, 0, plinth_h)),
            b + Vector((0, 0, plinth_h)),
            b + Vector((0, 0, board_h)),
            a + Vector((0, 0, board_h)),
            mat_idx=MAT_AD_BOARDS,
            uv_rect=uv_rect,
        )
        # Bottom plinth front strip
        opaque.add_quad(
            a,
            b,
            b + Vector((0, 0, plinth_h)),
            a + Vector((0, 0, plinth_h)),
            mat_idx=MAT_STEEL,
            uv_rect=UV_QUAD["steel"],
        )

    # Single merged rear casing box along entire run (low draw / low poly)
    ab_mid = (v0 + v1) * 0.5 + n_out * (depth * 0.5 + 0.01)
    # Build top, back, and end caps via quads cleanly
    a_out = v0 + n_out * depth
    b_out = v1 + n_out * depth
    # Top cap
    opaque.add_quad(
        v0 + Vector((0, 0, board_h)),
        v1 + Vector((0, 0, board_h)),
        b_out + Vector((0, 0, board_h)),
        a_out + Vector((0, 0, board_h)),
        mat_idx=MAT_STEEL,
        uv_rect=UV_QUAD["steel"],
    )
    # Back face
    opaque.add_quad(
        b_out,
        a_out,
        a_out + Vector((0, 0, board_h)),
        b_out + Vector((0, 0, board_h)),
        mat_idx=MAT_STEEL,
        uv_rect=UV_QUAD["steel"],
    )
    # End caps
    opaque.add_quad(a_out, v0, v0 + Vector((0, 0, board_h)), a_out + Vector((0, 0, board_h)), mat_idx=MAT_STEEL, uv_rect=UV_QUAD["steel"])
    opaque.add_quad(v1, b_out, b_out + Vector((0, 0, board_h)), v1 + Vector((0, 0, board_h)), mat_idx=MAT_STEEL, uv_rect=UV_QUAD["steel"])

    # Rear angled A-frame support struts on medium/high
    if lod in ("medium", "high"):
        strut_step = 3.2 if lod == "medium" else 2.2
        n_struts = max(2, int(length / strut_step))
        for k in range(n_struts + 1):
            t = 0.04 + 0.92 * (k / n_struts)
            p_base = v0 + tangent * (t * length)
            opaque.add_beam(
                p_base + n_out * depth + Vector((0, 0, board_h * 0.85)),
                p_base + n_out * (depth + 0.55) + Vector((0, 0, 0.02)),
                0.055,
                0.055,
                mat_idx=MAT_STEEL,
                uv_quad="steel",
            )
            if lod == "high":
                opaque.add_beam(
                    p_base + n_out * depth + Vector((0, 0, 0.04)),
                    p_base + n_out * (depth + 0.55) + Vector((0, 0, 0.04)),
                    0.05,
                    0.04,
                    mat_idx=MAT_STEEL,
                    uv_quad="steel",
                )

    return start_sponsor_idx + n_panels


def build_ad_boards_ring(opaque: MeshBuilder, lod: str):
    """
    Complete perimeter LED ad-board ring for 60x40m pitch:
      North: Y = +23.2, X in [-33.4, -12.2] and [+12.2, +33.4] (gap for benches & tunnel!)
      South: Y = -23.2, X in [-33.4, +33.4]
      East:  X = +33.4, Y in [-23.2, +23.2]
      West:  X = -33.4, Y in [-23.2, +23.2]
    """
    idx = 0
    idx = _add_ad_board_run(opaque, (-33.4, 23.2), (-12.2, 23.2), (0, -1), lod, idx)
    idx = _add_ad_board_run(opaque, (12.2, 23.2), (33.4, 23.2), (0, -1), lod, idx)
    idx = _add_ad_board_run(opaque, (33.4, -23.2), (-33.4, -23.2), (0, 1), lod, idx)
    idx = _add_ad_board_run(opaque, (33.4, 23.2), (33.4, -23.2), (-1, 0), lod, idx)
    idx = _add_ad_board_run(opaque, (-33.4, -23.2), (-33.4, 23.2), (1, 0), lod, idx)

    # Neat dark steel corner joiner posts outside the pitch ring
    for sx in (-33.52, 33.52):
        for sy in (-23.32, 23.32):
            opaque.add_box((0.28, 0.28, 0.96), center=(sx, sy, 0.48), mat_idx=MAT_STEEL, uv_quad="steel")


# ============================================================================
# 5. ARCHITECTURAL STADIUM BOWL & ROOF BUILDERS
# ============================================================================


def add_pitch_surround_apron(opaque: MeshBuilder, outer_x: float, outer_y: float):
    """
    Build ground apron outside the pitch clearance zone (|X|>=31.65, |Y|>=21.65).
    100% clear inside |X| <= 31.5, |Y| <= 21.5!
    """
    ix, iy = 31.65, 21.65
    z_top, z_bot = -0.01, -0.25
    # North strip
    opaque.add_prism_quad((-outer_x, iy), (outer_x, iy), (outer_x, outer_y), (-outer_x, outer_y), z_bot, z_top, MAT_CONCRETE, "apron")
    # South strip
    opaque.add_prism_quad((-outer_x, -outer_y), (outer_x, -outer_y), (outer_x, -iy), (-outer_x, -iy), z_bot, z_top, MAT_CONCRETE, "apron")
    # East strip
    opaque.add_prism_quad((ix, -iy), (outer_x, -iy), (outer_x, iy), (ix, iy), z_bot, z_top, MAT_CONCRETE, "apron")
    # West strip
    opaque.add_prism_quad((-outer_x, -iy), (-ix, -iy), (-ix, iy), (-outer_x, iy), z_bot, z_top, MAT_CONCRETE, "apron")


def add_stepped_seating_block(
    opaque: MeshBuilder,
    p_fl,
    p_fr,
    p_bl,
    p_br,
    z_front: float,
    z_back: float,
    z_ground: float,
    lod: str,
    add_aisles: bool = True,
    add_front_wall: bool = True,
    add_rear_wall_h: float = 0.0,
    add_led_front_band: bool = False,
):
    """
    Build a stepped stadium crowd seating tier on ANY convex quad (rectangles AND chamfered corners!).
    p_fl -> p_fr runs LEFT to RIGHT when viewed from the pitch; p_bl -> p_br is the upper back edge.
    """
    fl = Vector((p_fl[0], p_fl[1], 0.0))
    fr = Vector((p_fr[0], p_fr[1], 0.0))
    bl = Vector((p_bl[0], p_bl[1], 0.0))
    br = Vector((p_br[0], p_br[1], 0.0))

    front_len = (fr - fl).length
    depth_est = ((bl - fl).length + (br - fr).length) * 0.5
    if front_len < 0.5 or depth_est < 0.5:
        return

    # Front retaining wall (pitch-facing)
    if add_front_wall:
        if add_led_front_band:
            # Glowing LED fascia ribbon on upper-tier front edge!
            n_sp = max(1, int(round(front_len / 6.0)))
            for i in range(n_sp):
                t0, t1 = i / n_sp, (i + 1) / n_sp
                a = fl.lerp(fr, t0)
                b = fl.lerp(fr, t1)
                opaque.add_quad(
                    a + Vector((0, 0, z_ground)),
                    b + Vector((0, 0, z_ground)),
                    b + Vector((0, 0, z_front)),
                    a + Vector((0, 0, z_front)),
                    mat_idx=MAT_AD_BOARDS,
                    uv_rect=_sponsor_uv_rect(i),
                )
        else:
            # Concrete front retaining wall subdivided into clean bays
            n_bays = max(1, int(round(front_len / 10.0)))
            for i in range(n_bays):
                a = fl.lerp(fr, i / n_bays)
                b = fl.lerp(fr, (i + 1) / n_bays)
                opaque.add_quad(
                    a + Vector((0, 0, z_ground)),
                    b + Vector((0, 0, z_ground)),
                    b + Vector((0, 0, z_front)),
                    a + Vector((0, 0, z_front)),
                    mat_idx=MAT_CONCRETE,
                    uv_rect=UV_QUAD["concrete"],
                )
        # Sleek dark steel safety balustrade on top of front wall
        opaque.add_beam(fl + Vector((0, 0, z_front + 0.55)), fr + Vector((0, 0, z_front + 0.55)), 0.07, 0.07, mat_idx=MAT_STEEL, uv_quad="steel")
        if lod != "low":
            n_posts = max(2, int(front_len / 4.0))
            for k in range(n_posts + 1):
                pt = fl.lerp(fr, k / n_posts)
                opaque.add_beam(pt + Vector((0, 0, z_front)), pt + Vector((0, 0, z_front + 0.55)), 0.06, 0.06, mat_idx=MAT_STEEL, uv_quad="steel")

    # Stepped crowd seating deck
    n_steps = 2 if lod == "low" else (6 if lod == "medium" else 10)
    u_tiles = max(1.0, front_len / 7.5)
    v_tiles_total = max(0.5, depth_est / 6.5)

    for s in range(n_steps):
        t0 = s / n_steps
        t1 = (s + 1) / n_steps
        zs0 = z_front + t0 * (z_back - z_front)
        zs1 = z_front + t1 * (z_back - z_front)
        l0 = fl.lerp(bl, t0)
        r0 = fr.lerp(br, t0)
        l1 = fl.lerp(bl, t1)
        r1 = fr.lerp(br, t1)

        # Concrete step riser face on medium/high for crisp broadcast shadow relief
        if lod != "low" and s > 0:
            z_riser_bot = zs0 - (z_back - z_front) / (n_steps * 2.2)
            opaque.add_quad(
                l0 + Vector((0, 0, z_riser_bot)),
                r0 + Vector((0, 0, z_riser_bot)),
                r0 + Vector((0, 0, zs0)),
                l0 + Vector((0, 0, zs0)),
                mat_idx=MAT_CONCRETE,
                uv_rect=UV_QUAD["concrete"],
            )
        # Crowd seating surface
        v0 = t0 * v_tiles_total
        v1 = t1 * v_tiles_total
        opaque.add_quad(
            l0 + Vector((0, 0, zs0)),
            r0 + Vector((0, 0, zs0)),
            r1 + Vector((0, 0, zs1)),
            l1 + Vector((0, 0, zs1)),
            mat_idx=MAT_CROWD,
            uv_rect=(0.0, v0, u_tiles, v1),
        )

    # Concrete radial stair aisles overlaid cleanly just above crowd slope (+0.06m)
    if add_aisles and front_len >= 12.0:
        n_aisles = max(2, int(front_len / 14.0))
        aisle_w = 1.15
        for k in range(1, n_aisles + 1):
            frac = k / (n_aisles + 1)
            df = (aisle_w * 0.5) / front_len
            back_len = max(1.0, (br - bl).length)
            db = (aisle_w * 0.5) / back_len
            al0 = fl.lerp(fr, max(0.02, frac - df)) + Vector((0, 0, z_front + 0.08))
            ar0 = fl.lerp(fr, min(0.98, frac + df)) + Vector((0, 0, z_front + 0.08))
            al1 = bl.lerp(br, max(0.02, frac - db)) + Vector((0, 0, z_back + 0.08))
            ar1 = bl.lerp(br, min(0.98, frac + db)) + Vector((0, 0, z_back + 0.08))
            opaque.add_quad(al0, ar0, ar1, al1, mat_idx=MAT_CONCRETE, uv_rect=UV_QUAD["concrete"])
            # Dark recessed vomitory entrance portal at top of aisle on medium/high
            if lod != "low":
                vm_l = al0.lerp(al1, 0.72)
                vm_r = ar0.lerp(ar1, 0.72)
                vm_mid = (vm_l + vm_r) * 0.5
                dir_back = (bl - fl).normalized()
                # Subtle dark entrance portal block
                opaque.add_quad(
                    vm_l,
                    vm_r,
                    vm_r + Vector((0, 0, 1.85)),
                    vm_l + Vector((0, 0, 1.85)),
                    mat_idx=MAT_STEEL,
                    uv_rect=UV_QUAD["steel"],
                )
                # Concrete hood over vomitory
                opaque.add_quad(
                    vm_l + Vector((0, 0, 1.85)),
                    vm_r + Vector((0, 0, 1.85)),
                    vm_r + dir_back * 1.4 + Vector((0, 0, 2.05)),
                    vm_l + dir_back * 1.4 + Vector((0, 0, 2.05)),
                    mat_idx=MAT_CONCRETE,
                    uv_rect=UV_QUAD["concrete"],
                )

    # Rear concourse / exterior wall
    if add_rear_wall_h > 0.0:
        z_rw_top = z_back + add_rear_wall_h
        n_bays = max(1, int(round((br - bl).length / 10.0)))
        for i in range(n_bays):
            a = br.lerp(bl, i / n_bays)
            b = br.lerp(bl, (i + 1) / n_bays)
            # Outer back face
            opaque.add_quad(
                a + Vector((0, 0, z_ground)),
                b + Vector((0, 0, z_ground)),
                b + Vector((0, 0, z_rw_top)),
                a + Vector((0, 0, z_rw_top)),
                mat_idx=MAT_CONCRETE,
                uv_rect=UV_QUAD["concrete"],
            )
            # Inner upper wall face above crowd
            opaque.add_quad(
                b + Vector((0, 0, z_back)),
                a + Vector((0, 0, z_back)),
                a + Vector((0, 0, z_rw_top)),
                b + Vector((0, 0, z_rw_top)),
                mat_idx=MAT_CONCRETE,
                uv_rect=UV_QUAD["concrete"],
            )

    # Closed side cheeks (concrete structural end walls)
    opaque.add_quad(
        bl + Vector((0, 0, z_ground)),
        fl + Vector((0, 0, z_ground)),
        fl + Vector((0, 0, z_front)),
        bl + Vector((0, 0, z_back)),
        mat_idx=MAT_CONCRETE,
        uv_rect=UV_QUAD["concrete"],
    )
    opaque.add_quad(
        fr + Vector((0, 0, z_ground)),
        br + Vector((0, 0, z_ground)),
        br + Vector((0, 0, z_back)),
        fr + Vector((0, 0, z_front)),
        mat_idx=MAT_CONCRETE,
        uv_rect=UV_QUAD["concrete"],
    )


def add_cantilever_roof(
    opaque: MeshBuilder,
    glass: MeshBuilder,
    p_fl,
    p_fr,
    p_bl,
    p_br,
    z_front: float,
    z_back: float,
    z_col_base: float,
    lod: str,
    n_trusses: int = 7,
    translucent_lip_frac: float = 0.24,
    add_columns: bool = True,
):
    """
    Build a modern European cantilevered steel-truss roof with PTFE outer panels,
    translucent polycarbonate front skylight strip, and rear support columns.
    """
    fl = Vector((p_fl[0], p_fl[1], z_front))
    fr = Vector((p_fr[0], p_fr[1], z_front))
    bl = Vector((p_bl[0], p_bl[1], z_back))
    br = Vector((p_br[0], p_br[1], z_back))

    # Split into translucent front skylight strip & opaque white PTFE main roof
    ml = fl.lerp(bl, translucent_lip_frac)
    mr = fr.lerp(br, translucent_lip_frac)

    # White PTFE main roof (subdivided into clean membrane bays)
    n_bays = max(2, n_trusses - 1)
    for i in range(n_bays):
        t0, t1 = i / n_bays, (i + 1) / n_bays
        a0 = ml.lerp(mr, t0)
        a1 = ml.lerp(mr, t1)
        b0 = bl.lerp(br, t0)
        b1 = bl.lerp(br, t1)
        opaque.add_thick_quad_slab(a0, a1, b1, b0, thickness=0.22, mat_idx=MAT_ROOF, uv_quad="roof")

    # Translucent front polycarbonate skylight strip
    if translucent_lip_frac > 0.01:
        glass.add_quad(fl, fr, mr, ml, mat_idx=0)
        # Sleek front fascia lip beam
        opaque.add_beam(fl, fr, 0.24, 0.34, mat_idx=MAT_STEEL, uv_quad="steel")
        opaque.add_beam(ml, mr, 0.22, 0.26, mat_idx=MAT_STEEL, uv_quad="steel")

    # Structural steel cantilever trusses + rear columns
    truss_h = 0.95 if lod != "low" else 0.55
    for i in range(n_trusses):
        t = i / max(1, n_trusses - 1)
        pf = fl.lerp(fr, t)
        pb = bl.lerp(br, t)
        # Top & bottom truss chords
        opaque.add_beam(pf - Vector((0, 0, 0.15)), pb - Vector((0, 0, 0.15)), 0.22, 0.24, mat_idx=MAT_STEEL, uv_quad="steel")
        opaque.add_beam(pf - Vector((0, 0, 0.25)), pb - Vector((0, 0, truss_h + 0.35)), 0.18, 0.18, mat_idx=MAT_STEEL, uv_quad="steel")
        if lod != "low":
            n_web = 3 if lod == "medium" else 5
            for w in range(n_web):
                u0, u1 = w / n_web, (w + 1) / n_web
                top0 = pf.lerp(pb, u0) - Vector((0, 0, 0.15))
                top1 = pf.lerp(pb, u1) - Vector((0, 0, 0.15))
                bot0 = (pf - Vector((0, 0, 0.25))).lerp(pb - Vector((0, 0, truss_h + 0.35)), u0)
                bot1 = (pf - Vector((0, 0, 0.25))).lerp(pb - Vector((0, 0, truss_h + 0.35)), u1)
                opaque.add_beam(top0, bot1, 0.10, 0.10, mat_idx=MAT_STEEL, uv_quad="steel")
                if lod == "high":
                    opaque.add_beam(bot0, top1, 0.08, 0.08, mat_idx=MAT_STEEL, uv_quad="steel")
        if add_columns:
            col_bot = Vector((pb.x, pb.y, z_col_base))
            opaque.add_beam(col_bot, pb, 0.42, 0.42, mat_idx=MAT_STEEL, uv_quad="steel")


def add_vip_skybox_gallery(opaque: MeshBuilder, x0: float, x1: float, y_front: float, y_back: float, z_bot: float, z_top: float, lod: str, levels: int = 1):
    """Build illuminated broadcast VIP skyboxes & media press gallery along the North Hero Stand."""
    # Structural concrete/steel floor & roof slabs
    depth = y_back - y_front
    width = x1 - x0
    cx = (x0 + x1) * 0.5
    cy = (y_front + y_back) * 0.5
    opaque.add_box((width, depth, 0.35), center=(cx, cy, z_bot + 0.175), mat_idx=MAT_CONCRETE, uv_quad="concrete")
    opaque.add_box((width + 0.4, depth + 0.6, 0.38), center=(cx, cy - 0.15, z_top - 0.19), mat_idx=MAT_STEEL, uv_quad="steel")
    # Solid rear & side walls
    opaque.add_box((width, 0.35, z_top - z_bot), center=(cx, y_back - 0.175, (z_bot + z_top) * 0.5), mat_idx=MAT_CONCRETE, uv_quad="concrete")
    opaque.add_box((0.40, depth, z_top - z_bot), center=(x0 + 0.2, cy, (z_bot + z_top) * 0.5), mat_idx=MAT_CONCRETE, uv_quad="concrete")
    opaque.add_box((0.40, depth, z_top - z_bot), center=(x1 - 0.2, cy, (z_bot + z_top) * 0.5), mat_idx=MAT_CONCRETE, uv_quad="concrete")

    # Warm illuminated skybox glass front facing -Y (pitch!)
    opaque.add_quad(
        (x0 + 0.3, y_front + 0.08, z_bot + 0.35),
        (x1 - 0.3, y_front + 0.08, z_bot + 0.35),
        (x1 - 0.3, y_front + 0.08, z_top - 0.38),
        (x0 + 0.3, y_front + 0.08, z_top - 0.38),
        mat_idx=MAT_SKYBOX_GLASS,
    )

    # Horizontal level divider + sleek dark-steel window mullions
    if levels >= 2:
        z_mid = (z_bot + z_top) * 0.5
        opaque.add_box((width + 0.2, 0.55, 0.32), center=(cx, y_front, z_mid), mat_idx=MAT_STEEL, uv_quad="steel")

    mullion_step = 6.0 if lod == "low" else (3.6 if lod == "medium" else 2.4)
    n_m = max(2, int(width / mullion_step))
    for i in range(n_m + 1):
        mx = x0 + 0.35 + i * (width - 0.7) / n_m
        opaque.add_beam((mx, y_front + 0.04, z_bot + 0.3), (mx, y_front + 0.04, z_top - 0.3), 0.12, 0.16, mat_idx=MAT_STEEL, uv_quad="steel")


def add_fieldside_package(opaque: MeshBuilder, glass: MeshBuilder, lod: str):
    """Add full ad-board ring, Home & Away team benches, and centered North player tunnel."""
    build_ad_boards_ring(opaque, lod)

    # Home team bench at (-8.0, +22.8, 0), facing -Y
    old = opaque.push_xform(Matrix.Translation((-8.0, 22.8, 0.0)))
    old_g = glass.push_xform(Matrix.Translation((-8.0, 22.8, 0.0)))
    build_team_bench(opaque, glass, lod, seat_mat=MAT_CLUB_RED)
    opaque.pop_xform(old)
    glass.pop_xform(old_g)

    # Away team bench at (+8.0, +22.8, 0), facing -Y
    old = opaque.push_xform(Matrix.Translation((8.0, 22.8, 0.0)))
    old_g = glass.push_xform(Matrix.Translation((8.0, 22.8, 0.0)))
    build_team_bench(opaque, glass, lod, seat_mat=MAT_CLUB_BLUE)
    opaque.pop_xform(old)
    glass.pop_xform(old_g)

    # Player tunnel at (0.0, +24.8, 0), opening facing -Y
    old = opaque.push_xform(Matrix.Translation((0.0, 24.8, 0.0)))
    old_g = glass.push_xform(Matrix.Translation((0.0, 24.8, 0.0)))
    build_player_tunnel(opaque, glass, lod)
    opaque.pop_xform(old)
    glass.pop_xform(old_g)


def add_placed_floodlight(opaque: MeshBuilder, pos, target, lod: str, height: float = 26.0):
    """Place a floodlight tower at pos aimed cleanly toward target."""
    dx = target[0] - pos[0]
    dy = target[1] - pos[1]
    # Default floodlight faces -Y -> angle for (dx, dy) from (0, -1):
    rot_z = math.atan2(dy, dx) + math.pi * 0.5
    mat = Matrix.Translation(Vector(pos)) @ Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
    old = opaque.push_xform(mat)
    build_floodlight_tower(opaque, lod, tower_height=height)
    opaque.pop_xform(old)


def add_placed_scoreboard(opaque: MeshBuilder, pos, rot_z: float, tilt_x: float, lod: str, w=12.0, h=5.2, base_z=6.5, with_legs=True):
    mat = Matrix.Translation(Vector(pos)) @ Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4() @ Euler((tilt_x, 0.0, 0.0), "XYZ").to_matrix().to_4x4()
    old = opaque.push_xform(mat)
    build_scoreboard(opaque, lod, screen_w=w, screen_h=h, base_z=base_z, with_legs=with_legs)
    opaque.pop_xform(old)


# ============================================================================
# 6. THREE EXPANDABLE STADIUM GENERATORS (SMALL / MEDIUM / LARGE)
# ============================================================================


def build_stadium_small(opaque: MeshBuilder, glass: MeshBuilder, lod: str):
    """
    ~8,000-seat Regional European Football Ground.
    - Covered North Hero Main Stand (tunnel cutout + press box + cantilevered roof)
    - Lower open South Stand (100% clear Broadcast TV camera sightline!)
    - Compact East & West behind-goal stands with slim roofs
    - 4 corner floodlight towers at (+/-38, +/-28)
    - East-end scoreboard, ad-boards ring, tunnel, 2 benches, perimeter wall
    """
    add_pitch_surround_apron(opaque, outer_x=45.0, outer_y=37.5)
    add_fieldside_package(opaque, glass, lod)

    # --- North Hero Main Stand (split left/right around player tunnel cutout X in [-2.6, +2.6]) ---
    # Left & Right wings: Y = +25.2 to +36.8, Z = 1.1 to 8.4
    add_stepped_seating_block(opaque, (-31.5, 25.2), (-2.6, 25.2), (-31.5, 36.8), (-2.6, 36.8), 1.1, 8.4, 0.0, lod, add_rear_wall_h=2.8)
    add_stepped_seating_block(opaque, (2.6, 25.2), (31.5, 25.2), (2.6, 36.8), (31.5, 36.8), 1.1, 8.4, 0.0, lod, add_rear_wall_h=2.8)
    # Upper seating section cleanly above the player tunnel roof (Y = 29.6..36.8, Z = 3.8..8.4)
    add_stepped_seating_block(opaque, (-2.6, 29.6), (2.6, 29.6), (-2.6, 36.8), (2.6, 36.8), 3.8, 8.4, 3.0, lod, add_aisles=False, add_rear_wall_h=2.8)
    # Concrete tunnel surround bridge beam
    opaque.add_box((5.6, 0.55, 0.75), center=(0.0, 29.6, 3.45), mat_idx=MAT_CONCRETE, uv_quad="concrete")

    # Broadcast Press Box & VIP Box at top of North Stand
    add_vip_skybox_gallery(opaque, -10.5, 10.5, 34.4, 37.2, 8.4, 11.1, lod, levels=1)

    # Cantilevered North Hero Roof
    n_tr_n = 7 if lod == "low" else (11 if lod == "medium" else 13)
    add_cantilever_roof(opaque, glass, (-32.2, 25.0), (32.2, 25.0), (-32.2, 37.4), (32.2, 37.4), 12.2, 11.2, 0.0, lod, n_trusses=n_tr_n, translucent_lip_frac=0.22)

    # --- South Stand (Lower open single-tier terrace — ZERO TV camera obstruction!) ---
    add_stepped_seating_block(opaque, (30.5, -25.2), (-30.5, -25.2), (30.5, -33.8), (-30.5, -33.8), 1.0, 5.6, 0.0, lod, add_rear_wall_h=1.2)

    # --- East & West Behind-Goal Stands ---
    # East stand (X = +35.8 to +43.8, Y in [-19.5, +19.5])
    add_stepped_seating_block(opaque, (35.8, 19.5), (35.8, -19.5), (43.8, 19.5), (43.8, -19.5), 1.0, 5.4, 0.0, lod, add_rear_wall_h=2.4)
    n_tr_ew = 5 if lod == "low" else (7 if lod == "medium" else 9)
    add_cantilever_roof(opaque, glass, (35.6, 20.0), (35.6, -20.0), (44.2, 20.0), (44.2, -20.0), 8.6, 7.8, 0.0, lod, n_trusses=n_tr_ew, translucent_lip_frac=0.18)

    # West stand (X = -35.8 to -43.8, Y in [-19.5, +19.5])
    add_stepped_seating_block(opaque, (-35.8, -19.5), (-35.8, 19.5), (-43.8, -19.5), (-43.8, 19.5), 1.0, 5.4, 0.0, lod, add_rear_wall_h=2.4)
    add_cantilever_roof(opaque, glass, (-35.6, -20.0), (-35.6, 20.0), (-44.2, -20.0), (-44.2, 20.0), 8.6, 7.8, 0.0, lod, n_trusses=n_tr_ew, translucent_lip_frac=0.18)

    # --- 4 Corner Floodlight Towers at (+/-38, +/-28) ---
    for fx, fy in ((-38.0, 28.0), (38.0, 28.0), (-38.0, -28.0), (38.0, -28.0)):
        add_placed_floodlight(opaque, (fx, fy, 0.0), (0.0, 0.0, 0.0), lod, height=26.0)

    # --- East-End Scoreboard rising cleanly behind East roof ---
    # Facing -X: default scoreboard faces -Y -> rotate -90 deg (-pi/2) around Z!
    add_placed_scoreboard(opaque, (45.2, 0.0, 2.6), rot_z=-math.pi * 0.5, tilt_x=0.0, lod=lod, w=11.0, h=4.8, base_z=6.6, with_legs=True)

    # --- Outer Perimeter Boundary Wall enclosing corner gaps ---
    wall_h = 2.8
    # Corner perimeter segments connecting stands cleanly
    corner_segs = [
        ((-44.2, 20.0), (-44.2, 36.8)),
        ((-44.2, 36.8), (-31.5, 36.8)),
        ((44.2, 20.0), (44.2, 36.8)),
        ((44.2, 36.8), (31.5, 36.8)),
        ((-44.2, -20.0), (-44.2, -33.8)),
        ((-44.2, -33.8), (-30.5, -33.8)),
        ((44.2, -20.0), (44.2, -33.8)),
        ((44.2, -33.8), (30.5, -33.8)),
    ]
    for p0, p1 in corner_segs:
        opaque.add_beam((p0[0], p0[1], wall_h * 0.5), (p1[0], p1[1], wall_h * 0.5), wall_h, 0.45, mat_idx=MAT_CONCRETE, uv_quad="concrete")


def build_stadium_medium(opaque: MeshBuilder, glass: MeshBuilder, lod: str):
    """
    ~25,000-seat Modern European League Arena.
    - Full 4-sided enclosed bowl with chamfered corner stands
    - North stand VIP glass skyboxes
    - Sculpted wave-profile cantilevered translucent roofs on all 4 sides + corners
      (high clearance Z=25.4m on South & North -> 100% clear Broadcast TV sightline!)
    - 4 tall corner floodlight masts integrated at outer corners
    - Dual suspended LED scoreboards at East & West fascias
    """
    add_pitch_surround_apron(opaque, outer_x=51.0, outer_y=42.0)
    add_fieldside_package(opaque, glass, lod)

    # Inner & outer bowl footprint
    ix, iy = 35.8, 25.2
    nx_end, ew_end = 32.5, 22.0
    ox, oy = 49.8, 40.2

    # --- North Hero Stand (with player tunnel cutout X in [-2.6, +2.6]) ---
    add_stepped_seating_block(opaque, (-nx_end, iy), (-2.6, iy), (-nx_end, oy), (-2.6, oy), 1.2, 11.4, 0.0, lod, add_rear_wall_h=4.0)
    add_stepped_seating_block(opaque, (2.6, iy), (nx_end, iy), (2.6, oy), (nx_end, oy), 1.2, 11.4, 0.0, lod, add_rear_wall_h=4.0)
    add_stepped_seating_block(opaque, (-2.6, 29.6), (2.6, 29.6), (-2.6, oy), (2.6, oy), 4.0, 11.4, 3.0, lod, add_aisles=False, add_rear_wall_h=4.0)
    opaque.add_box((5.6, 0.55, 0.85), center=(0.0, 29.6, 3.55), mat_idx=MAT_CONCRETE, uv_quad="concrete")

    # Full-width North VIP Skybox & Press Deck
    add_vip_skybox_gallery(opaque, -28.0, 28.0, 38.4, 41.6, 11.4, 15.0, lod, levels=1)

    # --- South Stand ---
    add_stepped_seating_block(opaque, (nx_end, -iy), (-nx_end, -iy), (nx_end, -oy), (-nx_end, -oy), 1.2, 11.2, 0.0, lod, add_rear_wall_h=4.0)

    # --- East & West Stands ---
    add_stepped_seating_block(opaque, (ix, ew_end), (ix, -ew_end), (ox, ew_end), (ox, -ew_end), 1.2, 10.8, 0.0, lod, add_rear_wall_h=3.8)
    add_stepped_seating_block(opaque, (-ix, -ew_end), (-ix, ew_end), (-ox, -ew_end), (-ox, ew_end), 1.2, 10.8, 0.0, lod, add_rear_wall_h=3.8)

    # --- 4 Chamfered Corner Bowls (connecting side & end stands seamlessly!) ---
    # Each corner spans from inner chamfer edge to outer chamfered corner
    corners = [
        # NE: front left=(nx_end, iy), front right=(ix, ew_end)
        ((nx_end, iy), (ix, ew_end), (nx_end, oy), (ox, oy * 0.90), (ox, ew_end)),
        # SE: front left=(ix, -ew_end), front right=(nx_end, -iy)
        ((ix, -ew_end), (nx_end, -iy), (ox, -ew_end), (ox, -oy * 0.90), (nx_end, -oy)),
        # SW: front left=(-nx_end, -iy), front right=(-ix, -ew_end)
        ((-nx_end, -iy), (-ix, -ew_end), (-nx_end, -oy), (-ox, -oy * 0.90), (-ox, -ew_end)),
        # NW: front left=(-ix, ew_end), front right=(-nx_end, iy)
        ((-ix, ew_end), (-nx_end, iy), (-ox, ew_end), (-ox, oy * 0.90), (-nx_end, oy)),
    ]
    for f0, f1, b0, b_mid, b1 in corners:
        f_mid = ((f0[0] + f1[0]) * 0.5, (f0[1] + f1[1]) * 0.5)
        add_stepped_seating_block(opaque, f0, f_mid, b0, b_mid, 1.2, 10.8, 0.0, lod, add_aisles=False, add_rear_wall_h=3.8)
        add_stepped_seating_block(opaque, f_mid, f1, b_mid, b1, 1.2, 10.8, 0.0, lod, add_aisles=False, add_rear_wall_h=3.8)

    # --- Cantilevered Steel-Truss Translucent Roofs (All 4 Sides + Corners) ---
    # High sideline clearance Z=25.4m on South & North guarantees unobstructed TV broadcast camera at (0,-34,24) and (0,-34,22)!
    n_tr_ns = 7 if lod == "low" else (11 if lod == "medium" else 15)
    n_tr_ew = 5 if lod == "low" else (9 if lod == "medium" else 11)

    # North Roof
    add_cantilever_roof(opaque, glass, (-nx_end - 1.5, 25.0), (nx_end + 1.5, 25.0), (-nx_end - 1.5, oy + 1.2), (nx_end + 1.5, oy + 1.2), 21.8, 20.5, 0.0, lod, n_trusses=n_tr_ns, translucent_lip_frac=0.25)
    # South Roof (elevated broadcast-friendly high canopy: front Z=25.6m at Y=-26.8, rear Z=26.6m at Y=-41.4)
    add_cantilever_roof(opaque, glass, (nx_end + 1.5, -26.8), (-nx_end - 1.5, -26.8), (nx_end + 1.5, -oy - 1.2), (-nx_end - 1.5, -oy - 1.2), 25.6, 26.6, 0.0, lod, n_trusses=n_tr_ns, translucent_lip_frac=0.26)
    # East Roof
    add_cantilever_roof(opaque, glass, (35.5, ew_end + 1.5), (35.5, -ew_end - 1.5), (ox + 1.2, ew_end + 1.5), (ox + 1.2, -ew_end - 1.5), 21.5, 20.2, 0.0, lod, n_trusses=n_tr_ew, translucent_lip_frac=0.24)
    # West Roof
    add_cantilever_roof(opaque, glass, (-35.5, -ew_end - 1.5), (-35.5, ew_end + 1.5), (-ox - 1.2, -ew_end - 1.5), (-ox - 1.2, ew_end + 1.5), 21.5, 20.2, 0.0, lod, n_trusses=n_tr_ew, translucent_lip_frac=0.24)

    # Corner Roof Wedges
    corner_roofs = [
        ((nx_end, 25.0), (35.5, ew_end), (nx_end, oy + 1.0), (ox + 1.0, ew_end), 21.6, 20.4),
        ((35.5, -ew_end), (nx_end, -26.8), (ox + 1.0, -ew_end), (nx_end, -oy - 1.0), 23.2, 22.8),
        ((-nx_end, -26.8), (-35.5, -ew_end), (-nx_end, -oy - 1.0), (-ox - 1.0, -ew_end), 23.2, 22.8),
        ((-35.5, ew_end), (-nx_end, 25.0), (-ox - 1.0, ew_end), (-nx_end, oy + 1.0), 21.6, 20.4),
    ]
    for f0, f1, b0, b1, zf, zb in corner_roofs:
        add_cantilever_roof(opaque, glass, f0, f1, b0, b1, zf, zb, 0.0, lod, n_trusses=3 if lod == "low" else 4, translucent_lip_frac=0.20, add_columns=True)

    # --- 4 Tall Integrated Corner Floodlight Masts (30m) ---
    for fx, fy in ((-46.5, 36.5), (46.5, 36.5), (-46.5, -36.5), (46.5, -36.5)):
        add_placed_floodlight(opaque, (fx, fy, 0.0), (0.0, 0.0, 0.0), lod, height=30.5)

    # --- Dual Giant Suspended LED Scoreboards (East & West Fascias) ---
    # East fascia: at X = +36.8, facing -X, tilted 8 deg downward
    add_placed_scoreboard(opaque, (37.2, 0.0, 0.0), rot_z=-math.pi * 0.5, tilt_x=math.radians(-8.0), lod=lod, w=12.0, h=5.0, base_z=14.0, with_legs=False)
    # West fascia: at X = -36.8, facing +X, tilted 8 deg downward
    add_placed_scoreboard(opaque, (-37.2, 0.0, 0.0), rot_z=math.pi * 0.5, tilt_x=math.radians(-8.0), lod=lod, w=12.0, h=5.0, base_z=14.0, with_legs=False)

    # --- Exterior Architectural Cladding Columns on medium/high ---
    if lod != "low":
        col_step = 7.5 if lod == "medium" else 5.0
        for sx in (-1, 1):
            # North/South exterior ribs
            n_c = int((nx_end * 2) / col_step)
            for i in range(n_c + 1):
                cx = -nx_end + i * (nx_end * 2) / n_c
                opaque.add_box((0.55, 0.70, 15.2), center=(cx, sx * (oy + 0.35), 7.6), mat_idx=MAT_CONCRETE, uv_quad="concrete")
            # East/West exterior ribs
            n_e = int((ew_end * 2) / col_step)
            for i in range(n_e + 1):
                cy = -ew_end + i * (ew_end * 2) / n_e
                opaque.add_box((0.70, 0.55, 14.6), center=(sx * (ox + 0.35), cy, 7.3), mat_idx=MAT_CONCRETE, uv_quad="concrete")


def build_stadium_large(opaque: MeshBuilder, glass: MeshBuilder, lod: str):
    """
    ~55,000-seat Championship Arena (UEFA Category 4 Showcase).
    - Double-tier continuous bowl (Lower Tier + Glowing LED Middle Fascia Ribbon + Upper Tier)
    - Double-level VIP glass skyboxes on North Hero Main Stand
    - Sweeping architectural white tension-membrane roof ring (high Z=29.2m inner lip -> 100% TV camera clear!)
    - Twin monumental steel mega-arches spanning the North & South sidelines
    - Integrated roof-edge LED floodlight gantries + 4 corner pylons
    - Dual giant suspended LED scoreboards (East & West)
    - Outer architectural stadium facade colonnade
    """
    add_pitch_surround_apron(opaque, outer_x=62.0, outer_y=54.0)
    add_fieldside_package(opaque, glass, lod)

    # Geometry constants
    ix, iy = 35.8, 25.2
    nx_end, ew_end = 33.0, 22.2

    # Lower tier back boundary
    lx_out, ly_out = 47.6, 37.8
    # Upper tier front & outer boundaries
    ux_in, uy_in = 46.2, 36.6
    ux_out, uy_out = 59.8, 51.8

    # ==========================================================
    # LOWER TIER (All 4 Sides + 4 Chamfered Corners)
    # ==========================================================
    # North lower tier (with tunnel cutout X in [-2.6, +2.6])
    add_stepped_seating_block(opaque, (-nx_end, iy), (-2.6, iy), (-nx_end, ly_out), (-2.6, ly_out), 1.2, 9.2, 0.0, lod, add_rear_wall_h=1.2)
    add_stepped_seating_block(opaque, (2.6, iy), (nx_end, iy), (2.6, ly_out), (nx_end, ly_out), 1.2, 9.2, 0.0, lod, add_rear_wall_h=1.2)
    add_stepped_seating_block(opaque, (-2.6, 29.6), (2.6, 29.6), (-2.6, ly_out), (2.6, ly_out), 3.8, 9.2, 3.0, lod, add_aisles=False, add_rear_wall_h=1.2)
    opaque.add_box((5.6, 0.55, 0.85), center=(0.0, 29.6, 3.55), mat_idx=MAT_CONCRETE, uv_quad="concrete")

    # South lower tier
    add_stepped_seating_block(opaque, (nx_end, -iy), (-nx_end, -iy), (nx_end, -ly_out), (-nx_end, -ly_out), 1.2, 9.0, 0.0, lod, add_rear_wall_h=1.2)
    # East & West lower tiers
    add_stepped_seating_block(opaque, (ix, ew_end), (ix, -ew_end), (lx_out, ew_end), (lx_out, -ew_end), 1.2, 8.8, 0.0, lod, add_rear_wall_h=1.2)
    add_stepped_seating_block(opaque, (-ix, -ew_end), (-ix, ew_end), (-lx_out, -ew_end), (-lx_out, ew_end), 1.2, 8.8, 0.0, lod, add_rear_wall_h=1.2)

    # Lower tier chamfered corners
    lower_corners = [
        ((nx_end, iy), (ix, ew_end), (nx_end, ly_out), (lx_out * 0.96, ly_out * 0.94), (lx_out, ew_end)),
        ((ix, -ew_end), (nx_end, -iy), (lx_out, -ew_end), (lx_out * 0.96, -ly_out * 0.94), (nx_end, -ly_out)),
        ((-nx_end, -iy), (-ix, -ew_end), (-nx_end, -ly_out), (-lx_out * 0.96, -ly_out * 0.94), (-lx_out, -ew_end)),
        ((-ix, ew_end), (-nx_end, iy), (-lx_out, ew_end), (-lx_out * 0.96, ly_out * 0.94), (-nx_end, ly_out)),
    ]
    for f0, f1, b0, b_mid, b1 in lower_corners:
        fm = ((f0[0] + f1[0]) * 0.5, (f0[1] + f1[1]) * 0.5)
        add_stepped_seating_block(opaque, f0, fm, b0, b_mid, 1.2, 8.8, 0.0, lod, add_aisles=False, add_rear_wall_h=1.0)
        add_stepped_seating_block(opaque, fm, f1, b_mid, b1, 1.2, 8.8, 0.0, lod, add_aisles=False, add_rear_wall_h=1.0)

    # ==========================================================
    # DOUBLE-LEVEL VIP GLASS SKYBOXES (NORTH HERO MAIN STAND)
    # ==========================================================
    add_vip_skybox_gallery(opaque, -32.0, 32.0, 37.4, 41.8, 9.2, 14.4, lod, levels=2)

    # ==========================================================
    # UPPER TIER + GLOWING LED MIDDLE FASCIA RIBBON
    # ==========================================================
    # North upper tier (rises majestically above the 2-level VIP boxes!)
    add_stepped_seating_block(
        opaque, (-nx_end, uy_in + 0.6), (nx_end, uy_in + 0.6), (-nx_end, uy_out), (nx_end, uy_out),
        z_front=15.6, z_back=25.8, z_ground=14.4, lod=lod, add_rear_wall_h=4.6, add_led_front_band=True
    )
    # South upper tier (starts at Y=-36.6 -> Camera at (0,-34,24) has 100% open air!)
    add_stepped_seating_block(
        opaque, (nx_end, -uy_in), (-nx_end, -uy_in), (nx_end, -uy_out), (-nx_end, -uy_out),
        z_front=11.4, z_back=22.4, z_ground=10.2, lod=lod, add_rear_wall_h=6.8, add_led_front_band=True
    )
    # East & West upper tiers
    add_stepped_seating_block(
        opaque, (ux_in, ew_end), (ux_in, -ew_end), (ux_out, ew_end), (ux_out, -ew_end),
        z_front=11.2, z_back=22.0, z_ground=10.0, lod=lod, add_rear_wall_h=7.0, add_led_front_band=True
    )
    add_stepped_seating_block(
        opaque, (-ux_in, -ew_end), (-ux_in, ew_end), (-ux_out, -ew_end), (-ux_out, ew_end),
        z_front=11.2, z_back=22.0, z_ground=10.0, lod=lod, add_rear_wall_h=7.0, add_led_front_band=True
    )

    # Upper tier chamfered corners (with continuous glowing LED middle fascia!)
    upper_corners = [
        ((nx_end, uy_in), (ux_in, ew_end), (nx_end, uy_out), (ux_out * 0.94, uy_out * 0.92), (ux_out, ew_end)),
        ((ux_in, -ew_end), (nx_end, -uy_in), (ux_out, -ew_end), (ux_out * 0.94, -uy_out * 0.92), (nx_end, -uy_out)),
        ((-nx_end, -uy_in), (-ux_in, -ew_end), (-nx_end, -uy_out), (-ux_out * 0.94, -uy_out * 0.92), (-ux_out, -ew_end)),
        ((-ux_in, ew_end), (-nx_end, uy_in), (-ux_out, ew_end), (-ux_out * 0.94, uy_out * 0.92), (-nx_end, uy_out)),
    ]
    for f0, f1, b0, b_mid, b1 in upper_corners:
        fm = ((f0[0] + f1[0]) * 0.5, (f0[1] + f1[1]) * 0.5)
        add_stepped_seating_block(opaque, f0, fm, b0, b_mid, 11.2, 22.0, 10.0, lod, add_aisles=False, add_rear_wall_h=7.0, add_led_front_band=True)
        add_stepped_seating_block(opaque, fm, f1, b_mid, b1, 11.2, 22.0, 10.0, lod, add_aisles=False, add_rear_wall_h=7.0, add_led_front_band=True)

    # Under-tier concourse soffits sealing the gap beneath upper tier (clean exterior look)
    opaque.add_box((nx_end * 2, 14.0, 10.2), center=(0.0, -44.8, 5.1), mat_idx=MAT_CONCRETE, uv_quad="concrete")
    opaque.add_box((nx_end * 2, 11.0, 9.2), center=(0.0, 46.3, 4.6), mat_idx=MAT_CONCRETE, uv_quad="concrete")
    opaque.add_box((13.0, ew_end * 2, 10.0), center=(53.3, 0.0, 5.0), mat_idx=MAT_CONCRETE, uv_quad="concrete")
    opaque.add_box((13.0, ew_end * 2, 10.0), center=(-53.3, 0.0, 5.0), mat_idx=MAT_CONCRETE, uv_quad="concrete")

    # ==========================================================
    # SWEEPING WHITE TENSION-MEMBRANE ROOF RING
    # ==========================================================
    # High inner edge Z=29.2m at |Y|=27.0m -> 100% unobstructed sightline for Broadcast TV camera!
    z_roof_in = 29.2
    z_roof_out = 31.6
    r_in_x, r_in_y = 36.8, 27.0
    r_out_x, r_out_y = 60.8, 52.8

    n_tr_ns = 9 if lod == "low" else (13 if lod == "medium" else 17)
    n_tr_ew = 7 if lod == "low" else (9 if lod == "medium" else 13)

    add_cantilever_roof(opaque, glass, (-nx_end - 2.0, r_in_y), (nx_end + 2.0, r_in_y), (-nx_end - 2.0, r_out_y), (nx_end + 2.0, r_out_y), z_roof_in, z_roof_out, 0.0, lod, n_trusses=n_tr_ns, translucent_lip_frac=0.20, add_columns=False)
    add_cantilever_roof(opaque, glass, (nx_end + 2.0, -r_in_y), (-nx_end - 2.0, -r_in_y), (nx_end + 2.0, -r_out_y), (-nx_end - 2.0, -r_out_y), z_roof_in, z_roof_out, 0.0, lod, n_trusses=n_tr_ns, translucent_lip_frac=0.20, add_columns=False)
    add_cantilever_roof(opaque, glass, (r_in_x, ew_end + 2.0), (r_in_x, -ew_end - 2.0), (r_out_x, ew_end + 2.0), (r_out_x, -ew_end - 2.0), z_roof_in, z_roof_out, 0.0, lod, n_trusses=n_tr_ew, translucent_lip_frac=0.18, add_columns=False)
    add_cantilever_roof(opaque, glass, (-r_in_x, -ew_end - 2.0), (-r_in_x, ew_end + 2.0), (-r_out_x, -ew_end - 2.0), (-r_out_x, ew_end + 2.0), z_roof_in, z_roof_out, 0.0, lod, n_trusses=n_tr_ew, translucent_lip_frac=0.18, add_columns=False)

    # Sweeping Corner Roof Ring Sections
    c_roofs = [
        ((nx_end + 1.5, r_in_y), (r_in_x, ew_end + 1.5), (nx_end + 1.5, r_out_y), (r_out_x, ew_end + 1.5)),
        ((r_in_x, -ew_end - 1.5), (nx_end + 1.5, -r_in_y), (r_out_x, -ew_end - 1.5), (nx_end + 1.5, -r_out_y)),
        ((-nx_end - 1.5, -r_in_y), (-r_in_x, -ew_end - 1.5), (-nx_end - 1.5, -r_out_y), (-r_out_x, -ew_end - 1.5)),
        ((-r_in_x, ew_end + 1.5), (-nx_end - 1.5, r_in_y), (-r_out_x, ew_end + 1.5), (-nx_end - 1.5, r_out_y)),
    ]
    for f0, f1, b0, b1 in c_roofs:
        add_cantilever_roof(opaque, glass, f0, f1, b0, b1, z_roof_in, z_roof_out, 0.0, lod, n_trusses=3 if lod == "low" else 5, translucent_lip_frac=0.18, add_columns=False)

    # ==========================================================
    # TWIN MONUMENTAL STEEL MEGA-ARCHES (NORTH & SOUTH)
    # ==========================================================
    arch_segs = 10 if lod == "low" else (16 if lod == "medium" else 24)
    arch_span = 58.0
    arch_y = 35.5
    arch_base_z = 22.0
    arch_peak_z = 42.0

    for sy in (-1, 1):
        ay = sy * arch_y
        # Twin chord parabolic arch
        prev_top = None
        prev_bot = None
        for i in range(arch_segs + 1):
            u = -1.0 + 2.0 * (i / arch_segs)
            ax = u * arch_span
            az = arch_base_z + (arch_peak_z - arch_base_z) * (1.0 - u * u)
            p_top = Vector((ax, ay, az + 1.4))
            p_bot = Vector((ax, ay, az))
            if prev_top is not None:
                opaque.add_beam(prev_top, p_top, 0.65, 0.65, mat_idx=MAT_STEEL, uv_quad="steel")
                opaque.add_beam(prev_bot, p_bot, 0.55, 0.55, mat_idx=MAT_STEEL, uv_quad="steel")
                if lod != "low":
                    opaque.add_beam(prev_bot, p_top, 0.25, 0.25, mat_idx=MAT_STEEL, uv_quad="steel")
                if lod == "high":
                    opaque.add_beam(prev_top, p_bot, 0.20, 0.20, mat_idx=MAT_STEEL, uv_quad="steel")
            # Vertical tension hangers down to roof ring
            if 0 < i < arch_segs and (lod != "low" or i % 2 == 0) and az > z_roof_out:
                opaque.add_beam(p_bot, (ax, ay, z_roof_out - 0.5), 0.16, 0.16, mat_idx=MAT_STEEL, uv_quad="steel")
            prev_top, prev_bot = p_top, p_bot

        # Arch end thrust piers down to ground
        for sx in (-arch_span, arch_span):
            opaque.add_beam((sx, ay, arch_base_z + 0.6), (sx * 1.04, sy * 44.0, 0.0), 1.6, 1.6, mat_idx=MAT_CONCRETE, uv_quad="concrete")

    # ==========================================================
    # INTEGRATED ROOF-EDGE LED FLOODLIGHT GANTRIES + CORNER MASTS
    # ==========================================================
    n_banks = 6 if lod == "low" else (10 if lod == "medium" else 14)
    for sy in (-1, 1):
        gy = sy * (r_in_y + 0.5)
        for i in range(n_banks):
            gx = -30.0 + i * (60.0 / max(1, n_banks - 1))
            # Floodlight gantry housing + bright emissive LED strip facing downward/inward
            opaque.add_box((3.2, 0.7, 0.55), center=(gx, gy, z_roof_in - 0.55), mat_idx=MAT_STEEL, uv_quad="steel")
            pitch_dir = -sy
            # Emissive downward-inward LED face
            opaque.add_quad(
                (gx - 1.45, gy + pitch_dir * 0.36, z_roof_in - 0.80),
                (gx + 1.45, gy + pitch_dir * 0.36, z_roof_in - 0.80),
                (gx + 1.45, gy + pitch_dir * 0.12, z_roof_in - 0.32),
                (gx - 1.45, gy + pitch_dir * 0.12, z_roof_in - 0.32),
                mat_idx=MAT_FLOODLIGHT_LED,
                flip=(sy < 0),
            )

    # 4 Tall Architectural Corner Lighting Pylons (35m)
    for fx, fy in ((-54.0, 44.0), (54.0, 44.0), (-54.0, -44.0), (54.0, -44.0)):
        add_placed_floodlight(opaque, (fx, fy, 0.0), (0.0, 0.0, 0.0), lod, height=35.5)

    # ==========================================================
    # DUAL GIANT SUSPENDED LED SCOREBOARDS (EAST & WEST)
    # ==========================================================
    add_placed_scoreboard(opaque, (38.8, 0.0, 0.0), rot_z=-math.pi * 0.5, tilt_x=math.radians(-10.0), lod=lod, w=14.0, h=6.0, base_z=21.2, with_legs=False)
    add_placed_scoreboard(opaque, (-38.8, 0.0, 0.0), rot_z=math.pi * 0.5, tilt_x=math.radians(-10.0), lod=lod, w=14.0, h=6.0, base_z=21.2, with_legs=False)

    # ==========================================================
    # OUTER STADIUM ARCHITECTURAL FACADE COLONNADE
    # ==========================================================
    col_step = 9.0 if lod == "low" else (6.0 if lod == "medium" else 4.2)
    # North & South outer colonnade piers + horizontal concourse rings
    for sy in (-1, 1):
        fy = sy * (uy_out + 0.6)
        n_c = max(4, int((nx_end * 2) / col_step))
        for i in range(n_c + 1):
            cx = -nx_end + i * (nx_end * 2) / n_c
            opaque.add_box((0.95, 1.35, z_roof_out), center=(cx, fy, z_roof_out * 0.5), mat_idx=MAT_CONCRETE, uv_quad="concrete")
        # Illuminated exterior glass concourse band + upper steel ring beam
        opaque.add_box((nx_end * 2 + 2.0, 0.45, 3.6), center=(0.0, fy - sy * 0.2, 12.2), mat_idx=MAT_SKYBOX_GLASS)
        opaque.add_box((nx_end * 2 + 3.0, 1.5, 1.4), center=(0.0, fy, z_roof_out - 0.7), mat_idx=MAT_STEEL, uv_quad="steel")

    # East & West outer colonnade piers + concourse bands
    for sx in (-1, 1):
        fx = sx * (ux_out + 0.6)
        n_e = max(4, int((ew_end * 2) / col_step))
        for i in range(n_e + 1):
            cy = -ew_end + i * (ew_end * 2) / n_e
            opaque.add_box((1.35, 0.95, z_roof_out), center=(fx, cy, z_roof_out * 0.5), mat_idx=MAT_CONCRETE, uv_quad="concrete")
        opaque.add_box((0.45, ew_end * 2 + 2.0, 3.6), center=(fx - sx * 0.2, 0.0, 12.2), mat_idx=MAT_SKYBOX_GLASS)
        opaque.add_box((1.5, ew_end * 2 + 3.0, 1.4), center=(fx, 0.0, z_roof_out - 0.7), mat_idx=MAT_STEEL, uv_quad="steel")

    # Corner colonnade drums sealing exterior corners cleanly
    for sx in (-1, 1):
        for sy in (-1, 1):
            p_a = Vector((sx * nx_end, sy * (uy_out + 0.6), 0.0))
            p_b = Vector((sx * (ux_out + 0.6), sy * ew_end, 0.0))
            n_cc = 3 if lod == "low" else (5 if lod == "medium" else 7)
            for k in range(1, n_cc):
                t = k / n_cc
                # Slight outward bow for architectural curvature
                pt = p_a.lerp(p_b, t)
                bow = math.sin(t * math.pi) * 4.5
                out_dir = Vector((sx * 0.7, sy * 0.7, 0.0)).normalized()
                cp = pt + out_dir * bow
                opaque.add_box((1.2, 1.2, z_roof_out), center=(cp.x, cp.y, z_roof_out * 0.5), mat_idx=MAT_CONCRETE, uv_quad="concrete")


# ============================================================================
# 7. VERIFICATION: PITCH CLEARANCE & BROADCAST TV CAMERA SIGHTLINE CHECK
# ============================================================================


def verify_stadium_clearance_and_sightlines(stadium_name: str, lod: str):
    """
    Mathematically verify:
      1. ZERO vertices inside pitch clearance zone |X| <= 31.5m, |Y| <= 21.5m.
      2. Broadcast TV camera sightline rays from (0,-34,22), (0,-34,24), (0,-28,17)
         to pitch center (0,0,0), near touchline (0,-20,0), and far touchline (0,+20,0)
         have ZERO obstructions!
    """
    depsgraph = bpy.context.evaluated_depsgraph_get()
    pitch_violations = 0
    all_verts = []
    all_polys = []
    v_offset = 0

    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mat_w = eval_obj.matrix_world
        for v in mesh.vertices:
            co = mat_w @ v.co
            all_verts.append(co)
            if abs(co.x) <= 31.5 and abs(co.y) <= 21.5:
                pitch_violations += 1
        for p in mesh.polygons:
            if len(p.vertices) >= 3:
                for k in range(1, len(p.vertices) - 1):
                    all_polys.append((v_offset + p.vertices[0], v_offset + p.vertices[k], v_offset + p.vertices[k + 1]))
        v_offset += len(mesh.vertices)
        eval_obj.to_mesh_clear()

    bvh = BVHTree.FromPolygons(all_verts, all_polys)
    cam_positions = [
        ("TV_High_34_24", Vector((0.0, -34.0, 24.0))),
        ("TV_Main_34_22", Vector((0.0, -34.0, 22.0))),
        ("TV_Low_28_17", Vector((0.0, -28.0, 17.0))),
    ]
    targets = [
        ("Center", Vector((0.0, 0.0, 0.2))),
        ("NearTouchline", Vector((0.0, -20.0, 0.2))),
        ("FarTouchline", Vector((0.0, 20.0, 0.2))),
    ]

    blocked = []
    for cname, cpos in cam_positions:
        for tname, tpos in targets:
            vec = tpos - cpos
            dist = vec.length
            hit_loc, _, _, hit_dist = bvh.ray_cast(cpos, vec.normalized(), dist - 0.1)
            if hit_loc is not None:
                blocked.append(f"{cname}->{tname} blocked at ({hit_loc.x:.1f},{hit_loc.y:.1f},{hit_loc.z:.1f})")

    status = "PASS" if (pitch_violations == 0 and len(blocked) == 0) else "FAIL"
    print(f"[VERIFY] {stadium_name}_{lod}: {status} | pitch_clearance_violations={pitch_violations} | blocked_rays={len(blocked)}")
    if blocked:
        for b in blocked:
            print(f"   [WARN] {b}")
    return {
        "pitch_clearance_ok": pitch_violations == 0,
        "pitch_violations": pitch_violations,
        "broadcast_sightline_ok": len(blocked) == 0,
        "blocked_rays": blocked,
    }


# ============================================================================
# 8. EXPORT PIPELINE
# ============================================================================


def export_asset(name: str, category: str, lod: str, tex_paths: dict, build_fn, is_stadium: bool = False):
    reset_scene()
    opaque_mats, glass_mat = create_stadium_materials(lod, tex_paths)
    opaque_b = MeshBuilder()
    glass_b = MeshBuilder()

    build_fn(opaque_b, glass_b, lod)

    # Filter only used opaque materials so material count in GLB stays minimal & clean!
    used_indices = sorted({f.material_index for f in opaque_b.bm.faces})
    remap = {old_i: new_i for new_i, old_i in enumerate(used_indices)}
    for f in opaque_b.bm.faces:
        f.material_index = remap[f.material_index]
    compact_mats = [opaque_mats[i] for i in used_indices]

    opaque_b.finalize(f"{name}_Main", compact_mats, smooth=False)
    glass_b.finalize(f"{name}_Glass", [glass_mat], smooth=False)

    extra_meta = {}
    if is_stadium:
        extra_meta["verification"] = verify_stadium_clearance_and_sightlines(name, lod)

    out_path = os.path.join(STADIUM_ASSETS_DIR, f"{name}_{lod}.glb")
    stats = export_glb(
        filepath=out_path,
        category=category,
        lod=lod,
        extra_meta=extra_meta if extra_meta else None,
        manifest_path=STADIUM_MANIFEST_PATH,
    )
    return stats


def main():
    ensure_dir(STADIUM_ASSETS_DIR)
    ensure_dir(STADIUM_TEX_DIR)

    # Clear old stadium manifest for a fresh run
    if os.path.exists(STADIUM_MANIFEST_PATH):
        os.remove(STADIUM_MANIFEST_PATH)

    print("=== Generating Procedural Stadium Textures (PIL) ===")
    tex_paths = {
        "ad_boards": generate_ad_board_textures(),
        "scoreboard": generate_scoreboard_textures(),
        "crowd": generate_crowd_seats_textures(),
        "concrete_steel": generate_concrete_steel_textures(),
    }
    print(f"Generated 18 texture files in {STADIUM_TEX_DIR}")

    print("\n=== Generating Modular Stadium Props ===")
    prop_specs = [
        ("team_bench", "stadium_prop", lambda ob, gb, lod: build_team_bench(ob, gb, lod, seat_mat=MAT_CLUB_RED)),
        ("player_tunnel", "stadium_prop", lambda ob, gb, lod: build_player_tunnel(ob, gb, lod)),
        ("floodlight_tower", "stadium_prop", lambda ob, gb, lod: build_floodlight_tower(ob, lod, tower_height=26.0)),
        ("scoreboard", "stadium_prop", lambda ob, gb, lod: build_scoreboard(ob, lod, screen_w=12.0, screen_h=5.2, base_z=6.5, with_legs=True)),
        ("ad_boards_ring", "stadium_prop", lambda ob, gb, lod: build_ad_boards_ring(ob, lod)),
    ]
    for pname, cat, fn in prop_specs:
        for lod in LODS:
            export_asset(pname, cat, lod, tex_paths, fn, is_stadium=False)

    print("\n=== Generating 3 Complete Expandable Stadium Sizes ===")
    stadium_specs = [
        ("stadium_small", "stadium", build_stadium_small),
        ("stadium_medium", "stadium", build_stadium_medium),
        ("stadium_large", "stadium", build_stadium_large),
    ]
    for sname, cat, fn in stadium_specs:
        for lod in LODS:
            export_asset(sname, cat, lod, tex_paths, fn, is_stadium=True)

    print(f"\n=== DONE! Manifest written to {STADIUM_MANIFEST_PATH} ===")


if __name__ == "__main__":
    main()
