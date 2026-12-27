"""
Procedural Pitch & Match Equipment Asset Generator for OpenFootball3D.
Run headless with Blender 5.0.1:
    /usr/bin/blender -b --python /home/jogy/projekte/fussball-spiel/tools/blender/generate_pitch_assets.py

Generates broadcast-TV-grade, Intel HD Graphics 620 optimized textures & GLB models
across 3 LOD tiers (low, medium, high) for:
  - Pitch 60x40 m + 6m turf apron + perimeter technical border + raised crisp markings
  - Football goals (7.32m x 2.44m inner opening, aluminum frame, stanchions, alpha-clip net)
  - Corner flags (1.55m fiberglass pole, base socket, wavy pennant flag)
  - Official size-5 football (radius 0.11m, 32-panel geometric tournament design)
"""

import math
import os
import random
import sys
import time

import bpy
import bmesh
from mathutils import Vector, Matrix, Euler
from PIL import Image, ImageDraw, ImageFilter, ImageChops

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from common_utils import (
    ASSETS_DIR,
    LOD_TEX_SIZES,
    TEXTURES_DIR,
    add_box_uv,
    add_cylinder_to_bm,
    create_mesh_object,
    ensure_dir,
    export_glb,
    height_to_normal_image,
    load_font,
    make_pbr_material,
    reset_scene,
    set_flat_shading,
    set_smooth_shading,
)

PITCH_TEX_DIR = os.path.join(TEXTURES_DIR, "pitch")
PITCH_OUT_DIR = os.path.join(ASSETS_DIR, "pitch")
MANIFEST_PITCH_PATH = os.path.join(PITCH_OUT_DIR, "manifest_pitch.json")

LODS = ("low", "medium", "high")


# =============================================================================
# 1. PROCEDURAL TEXTURE GENERATION (100% ORIGINAL, PURE PYTHON + PIL)
# =============================================================================

def _clamp_u8(v: float) -> int:
    if v <= 0.0:
        return 0
    if v >= 255.0:
        return 255
    return int(v)


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    if edge1 == edge0:
        return 0.0
    t = (x - edge0) / (edge1 - edge0)
    if t <= 0.0:
        return 0.0
    if t >= 1.0:
        return 1.0
    return t * t * (3.0 - 2.0 * t)


def _make_grass_blade_tile(tile_size: int = 256, seed: int = 42):
    """Create a seamless fine turf blade tile (color delta RGB + micro height L)."""
    rng = random.Random(seed)
    w = h = tile_size

    # Start with medium-frequency organic turf clumps (low-res upscaled)
    c_sz = 32
    clump_vals = [rng.randint(95, 160) for _ in range(c_sz * c_sz)]
    clump_img = Image.new("L", (c_sz, c_sz))
    clump_img.putdata(clump_vals)
    clump_img = clump_img.resize((w, h), Image.Resampling.BICUBIC)
    clump_data = clump_img.tobytes()

    # Fine vertical/horizontal blade grain
    blade_h = bytearray(w * h)
    # Multi-pass fine directional noise
    base_noise = [rng.randint(0, 255) for _ in range(w * h)]
    for y in range(h):
        row = y * w
        row_prev = ((y - 1) % h) * w
        row_next = ((y + 1) % h) * w
        for x in range(w):
            # Subtle directional grass blade micro-streaks
            n0 = base_noise[row + x]
            n1 = base_noise[row_prev + x]
            n2 = base_noise[row_next + x]
            n3 = base_noise[row + ((x + 1) % w)]
            # Combine fine blade + organic clump
            val = int(0.45 * n0 + 0.22 * n1 + 0.13 * n2 + 0.20 * n3)
            c = clump_data[row + x]
            blade_h[row + x] = _clamp_u8(val * 0.65 + c * 0.35)

    height_tile = Image.frombytes("L", (w, h), bytes(blade_h))
    return height_tile


def _tile_image(tile: Image.Image, target_w: int, target_h: int) -> Image.Image:
    out = Image.new(tile.mode, (target_w, target_h))
    tw, th = tile.size
    for y in range(0, target_h, th):
        for x in range(0, target_w, tw):
            out.paste(tile, (x, y))
    return out


def generate_pitch_grass_textures():
    """
    Generate broadcast-TV UEFA/Bundesliga turf textures:
      - pitch_grass_{low,medium,high}.png (512, 1024, 2048)
      - pitch_grass_normal_{medium,high}.png (1024, 2048)
      - pitch_grass_roughness_{medium,high}.png (1024, 2048)
    12 realistic alternating light/dark mowed stripes along X (U), fine turf blade grain,
    and subtle natural goal-mouth & penalty-box wear.
    """
    ensure_dir(PITCH_TEX_DIR)
    t0 = time.time()
    print("[TEX] Generating stadium pitch grass textures...")

    size_hi = LOD_TEX_SIZES["high"]  # 2048
    w = h = size_hi

    # Seamless blade grain tiles (2 variants for alternating mow directions)
    blade_tile_a = _make_grass_blade_tile(256, seed=101)
    blade_tile_b = blade_tile_a.transpose(Image.Transpose.ROTATE_90)
    grain_a = _tile_image(blade_tile_a, w, h)
    grain_b = _tile_image(blade_tile_b, w, h)
    ga_pix = grain_a.tobytes()
    gb_pix = grain_b.tobytes()

    # Low-frequency organic field tone variation (smooth upscaled noise)
    rng = random.Random(77)
    macro_sz = 64
    macro_img = Image.new("L", (macro_sz, macro_sz))
    macro_img.putdata([rng.randint(80, 175) for _ in range(macro_sz * macro_sz)])
    macro_img = macro_img.resize((w, h), Image.Resampling.BICUBIC)
    macro_img = macro_img.filter(ImageFilter.GaussianBlur(radius=6))
    macro_pix = macro_img.tobytes()

    # Precompute 1D stripe factor along X (12 alternating mowed bands with soft mowed edges)
    num_stripes = 12
    stripe_w = w / float(num_stripes)
    stripe_x = [0.0] * w
    for x in range(w):
        pos = x / stripe_w
        idx = int(pos)
        frac = pos - idx
        is_light = 1.0 if (idx % 2 == 0) else 0.0
        # Soft 2.5% mowed edge feather at boundaries between stripes
        edge = 0.025
        if frac < edge and idx > 0:
            t = _smoothstep(0.0, edge, frac)
            prev_light = 1.0 - is_light
            val = prev_light * (1.0 - t) + is_light * t
        elif frac > 1.0 - edge and idx < num_stripes - 1:
            t = _smoothstep(1.0 - edge, 1.0, frac)
            next_light = 1.0 - is_light
            val = is_light * (1.0 - t) + next_light * t
        else:
            val = is_light
        stripe_x[x] = val

    # Precompute very subtle cross-mow ghost pattern along Y (8 bands, ~3% effect)
    cross_y = [0.0] * h
    for y in range(h):
        cy = math.sin((y / float(h)) * 8.0 * math.pi)
        cross_y[y] = 0.5 + 0.5 * max(-1.0, min(1.0, cy * 2.5))

    # Build wear mask at 512x512 then smoothly upscale to 2048x2048
    wear_sz = 512
    wear_img = Image.new("L", (wear_sz, wear_sz), 0)
    wdraw = ImageDraw.Draw(wear_img)
    # Goal mouths (X near 0 and 1, Y centered at 0.5; goal width 7.32/40 = 0.183)
    gm_ry = int(wear_sz * 0.115)
    gm_rx = int(wear_sz * 0.045)
    cy = wear_sz // 2
    # Left goal mouth wear
    wdraw.ellipse((-gm_rx, cy - gm_ry, gm_rx, cy + gm_ry), fill=150)
    wdraw.ellipse((-int(gm_rx * 0.55), cy - int(gm_ry * 0.65), int(gm_rx * 0.55), cy + int(gm_ry * 0.65)), fill=215)
    # Right goal mouth wear
    wdraw.ellipse((wear_sz - gm_rx, cy - gm_ry, wear_sz + gm_rx, cy + gm_ry), fill=150)
    wdraw.ellipse((wear_sz - int(gm_rx * 0.55), cy - int(gm_ry * 0.65), wear_sz + int(gm_rx * 0.55), cy + int(gm_ry * 0.65)), fill=215)
    # Penalty box subtle general traffic (X in [0..0.21] & [0.79..1.0], Y in [0.22..0.78])
    pb_rx = int(wear_sz * 0.15)
    pb_ry = int(wear_sz * 0.24)
    wdraw.ellipse((int(wear_sz * 0.01), cy - pb_ry, int(wear_sz * 0.01) + pb_rx, cy + pb_ry), fill=42)
    wdraw.ellipse((wear_sz - int(wear_sz * 0.01) - pb_rx, cy - pb_ry, wear_sz - int(wear_sz * 0.01), cy + pb_ry), fill=42)
    # Penalty spots (X = ±21.5 -> U = 8.5/60 = 0.1417 & 0.8583)
    for px_u in (8.5 / 60.0, 51.5 / 60.0):
        px = int(wear_sz * px_u)
        pr = int(wear_sz * 0.018)
        wdraw.ellipse((px - pr, cy - pr, px + pr, cy + pr), fill=135)
    # Subtle center circle & kickoff spot foot traffic
    cc_r = int(wear_sz * 0.085)
    wdraw.ellipse((wear_sz // 2 - cc_r, cy - cc_r, wear_sz // 2 + cc_r, cy + cc_r), fill=32)
    ks_r = int(wear_sz * 0.014)
    wdraw.ellipse((wear_sz // 2 - ks_r, cy - ks_r, wear_sz // 2 + ks_r, cy + ks_r), fill=105)
    # Assistant referee subtle run tracks along touchlines
    wdraw.rectangle((0, 0, wear_sz, int(wear_sz * 0.016)), fill=35)
    wdraw.rectangle((0, int(wear_sz * 0.984), wear_sz, wear_sz), fill=35)

    wear_img = wear_img.filter(ImageFilter.GaussianBlur(radius=9))
    wear_hi = wear_img.resize((w, h), Image.Resampling.BICUBIC)
    wear_pix = wear_hi.tobytes()

    # Realistic Bundesliga / UEFA broadcast green palette (natural sunlit turf, not neon)
    # Dark mowed stripe:  (46, 102, 38)
    # Light mowed stripe: (66, 128, 49)
    # Worn natural turf:  (96, 112, 58)
    albedo_buf = bytearray(w * h * 3)
    rough_buf = bytearray(w * h)
    height_buf = bytearray(w * h)

    for y in range(h):
        row = y * w
        row3 = row * 3
        cy_mod = (cross_y[y] - 0.5) * 3.5  # subtle +/- 1.75 cross-mow sheen
        for x in range(w):
            idx = row + x
            s = stripe_x[x]  # 0 = dark stripe, 1 = light stripe

            # Directional grain blends between A and B based on mow direction
            g_val = ga_pix[idx] * s + gb_pix[idx] * (1.0 - s)
            g_delta = (g_val - 128.0) * 0.15  # +/- ~19 subtle turf texture

            # Macro organic variation
            m_delta = (macro_pix[idx] - 128.0) * 0.08

            # Base stripe color
            r = 46.0 + 20.0 * s + cy_mod + g_delta * 0.85 + m_delta * 0.7
            g = 102.0 + 26.0 * s + cy_mod * 1.2 + g_delta * 1.15 + m_delta * 1.0
            b = 38.0 + 11.0 * s + cy_mod * 0.5 + g_delta * 0.55 + m_delta * 0.5

            # Blend subtle organic wear modulated by blade grain
            wear_raw = wear_pix[idx]
            if wear_raw > 2:
                # Modulate wear with fine grain so wear looks patchy & natural
                w_amt = (wear_raw / 255.0) * (0.28 + 0.16 * (ga_pix[idx] / 255.0))
                if w_amt > 0.42:
                    w_amt = 0.42
                inv_w = 1.0 - w_amt
                r = r * inv_w + 102.0 * w_amt
                g = g * inv_w + 114.0 * w_amt
                b = b * inv_w + 60.0 * w_amt

            i3 = row3 + x * 3
            albedo_buf[i3] = _clamp_u8(r)
            albedo_buf[i3 + 1] = _clamp_u8(g)
            albedo_buf[i3 + 2] = _clamp_u8(b)

            # Roughness: light mowed stripes catch more floodlight sheen (lower roughness ~0.73),
            # dark stripes trap light (higher roughness ~0.88). Wear increases roughness slightly.
            rough_val = 224.0 - 38.0 * s - (g_val - 128.0) * 0.12 + wear_raw * 0.06
            rough_buf[idx] = _clamp_u8(rough_val)

            # Micro-blade height for normal map
            h_val = g_val * 0.82 + 22.0 * s
            height_buf[idx] = _clamp_u8(h_val)

    albedo_hi = Image.frombytes("RGB", (w, h), bytes(albedo_buf))
    rough_hi = Image.frombytes("L", (w, h), bytes(rough_buf))
    height_hi = Image.frombytes("L", (w, h), bytes(height_buf))

    # Save albedo LODs (high 2048, medium 1024, low 512)
    albedo_hi.save(os.path.join(PITCH_TEX_DIR, "pitch_grass_high.png"), optimize=True)
    albedo_med = albedo_hi.resize((LOD_TEX_SIZES["medium"], LOD_TEX_SIZES["medium"]), Image.Resampling.LANCZOS)
    albedo_med.save(os.path.join(PITCH_TEX_DIR, "pitch_grass_medium.png"), optimize=True)
    albedo_low = albedo_med.resize((LOD_TEX_SIZES["low"], LOD_TEX_SIZES["low"]), Image.Resampling.LANCZOS)
    albedo_low.save(os.path.join(PITCH_TEX_DIR, "pitch_grass_low.png"), optimize=True)

    # Save roughness LODs (high 2048, medium 1024)
    rough_hi.save(os.path.join(PITCH_TEX_DIR, "pitch_grass_roughness_high.png"), optimize=True)
    rough_med = rough_hi.resize((LOD_TEX_SIZES["medium"], LOD_TEX_SIZES["medium"]), Image.Resampling.LANCZOS)
    rough_med.save(os.path.join(PITCH_TEX_DIR, "pitch_grass_roughness_medium.png"), optimize=True)

    # Generate & save normal maps (high 2048, medium 1024) via height_to_normal_image
    normal_hi = height_to_normal_image(height_hi, strength=1.6)
    normal_hi.save(os.path.join(PITCH_TEX_DIR, "pitch_grass_normal_high.png"), optimize=True)
    height_med = height_hi.resize((LOD_TEX_SIZES["medium"], LOD_TEX_SIZES["medium"]), Image.Resampling.LANCZOS)
    normal_med = height_to_normal_image(height_med, strength=1.5)
    normal_med.save(os.path.join(PITCH_TEX_DIR, "pitch_grass_normal_medium.png"), optimize=True)

    print(f"[TEX] Pitch grass textures done in {time.time() - t0:.2f}s")


def generate_goal_net_texture():
    """
    Generate crisp 512x512 RGBA seamless white hexagonal/diamond braided football net texture.
    4x4 cells per tile -> at 2.2 repeats/m each cell is ~11.4cm (official FIFA net mesh).
    Transparent pixels carry light white-grey RGB to eliminate dark mipmap halos under alpha-clip.
    """
    ensure_dir(PITCH_TEX_DIR)
    size = 512
    # Supersample 2x for crisp anti-aliased braided cords, then downsample
    ss = size * 2  # 1024
    # RGB background is light net white so mipmaps never bleed black into alpha-clip edges
    rgb_img = Image.new("RGB", (ss, ss), (232, 236, 240))
    alpha_img = Image.new("L", (ss, ss), 0)

    rdraw = ImageDraw.Draw(rgb_img)
    adraw = ImageDraw.Draw(alpha_img)

    # 4x4 seamless hexagonal/diamond honeycomb football net pattern
    # Each repeating cell has width cell_w = ss/4 = 256, height cell_h = ss/4 = 256
    nx = 4
    ny = 4
    cw = ss / float(nx)
    ch = ss / float(ny)

    cord_w_outer = 24  # 12px at 512x512 -> crisp visible braided cord at broadcast distance
    cord_w_inner = 14  # bright braided highlight core
    knot_r = 15

    def draw_cord_segment(p0, p1):
        # Outer slightly shaded cord silhouette
        rdraw.line([p0, p1], fill=(208, 214, 220), width=cord_w_outer)
        adraw.line([p0, p1], fill=255, width=cord_w_outer)
        # Bright braided core
        rdraw.line([p0, p1], fill=(248, 250, 252), width=cord_w_inner)

    def draw_knot(p):
        x, y = p
        rdraw.ellipse((x - knot_r, y - knot_r, x + knot_r, y + knot_r), fill=(224, 229, 234))
        adraw.ellipse((x - knot_r, y - knot_r, x + knot_r, y + knot_r), fill=255)
        kr2 = int(knot_r * 0.62)
        rdraw.ellipse((x - kr2, y - kr2, x + kr2, y + kr2), fill=(252, 253, 255))

    # Draw with -1..n+1 padding so every seam tiles 100% seamlessly
    for iy in range(-1, ny + 1):
        for ix in range(-1, nx + 1):
            x0 = ix * cw
            y0 = iy * ch
            # Hexagonal net geometry inside each cell:
            # Vertical short stem + angled diagonals forming classic UEFA stadium hex net
            p_top_mid = (x0 + cw * 0.5, y0 + ch * 0.14)
            p_bot_mid = (x0 + cw * 0.5, y0 + ch * 0.86)
            p_left_up = (x0, y0 + ch * 0.36)
            p_left_dn = (x0, y0 + ch * 0.64)
            p_right_up = (x0 + cw, y0 + ch * 0.36)
            p_right_dn = (x0 + cw, y0 + ch * 0.64)
            p_top_edge = (x0 + cw * 0.5, y0)
            p_bot_edge = (x0 + cw * 0.5, y0 + ch)

            # Vertical tie segments
            draw_cord_segment(p_top_edge, p_top_mid)
            draw_cord_segment(p_bot_mid, p_bot_edge)
            draw_cord_segment(p_left_up, p_left_dn)
            draw_cord_segment(p_right_up, p_right_dn)

            # Diagonal hex arms
            draw_cord_segment(p_top_mid, p_left_up)
            draw_cord_segment(p_top_mid, p_right_up)
            draw_cord_segment(p_bot_mid, p_left_dn)
            draw_cord_segment(p_bot_mid, p_right_dn)

            # Knots at junctions
            for pt in (p_top_mid, p_bot_mid, p_left_up, p_left_dn, p_right_up, p_right_dn):
                draw_knot(pt)

    # Downsample to 512x512 cleanly
    rgb_final = rgb_img.resize((size, size), Image.Resampling.LANCZOS)
    alpha_final = alpha_img.resize((size, size), Image.Resampling.LANCZOS)
    # Boost alpha slightly so clip threshold 0.45 preserves full crisp cord thickness
    alpha_final = alpha_final.point(lambda a: 255 if a > 130 else (0 if a < 40 else a))

    rgba = Image.merge("RGBA", (*rgb_final.split(), alpha_final))
    out_path = os.path.join(PITCH_TEX_DIR, "goal_net_alpha.png")
    rgba.save(out_path, optimize=True)
    print(f"[TEX] Goal net texture saved: {out_path}")


def generate_corner_flag_texture():
    """Generate vibrant 256x256 original orange/gold & white diagonal-checkered match flag texture."""
    ensure_dir(PITCH_TEX_DIR)
    size = 256
    img = Image.new("RGB", (size, size), (246, 248, 250))
    px = img.load()
    rng = random.Random(303)

    # Colors: vibrant match orange, warm tournament gold, crisp white, dark hoist sleeve
    c_orange = (240, 94, 22)
    c_gold = (248, 178, 24)
    c_white = (246, 248, 250)
    c_sleeve = (30, 36, 44)

    diag_cells = 6  # diagonal checkerboard frequency
    sleeve_w = int(size * 0.085)

    for y in range(size):
        v = y / float(size)
        for x in range(size):
            u = x / float(size)
            # Subtle woven ripstop fabric micro-grid
            weave = ((x % 4 == 0) or (y % 4 == 0))
            w_mod = -5 if weave else rng.randint(-3, 3)

            if x < sleeve_w:
                # Reinforced dark hoist sleeve along flagpole side
                r, g, b = c_sleeve
                if x == sleeve_w - 2 or x == sleeve_w - 3:
                    # Gold double-stitched seam line
                    r, g, b = (235, 165, 35)
            else:
                # Diagonal checkered pattern in orange/gold/white
                du = (u - 0.085) / 0.915
                s1 = int(math.floor((du + v) * diag_cells))
                s2 = int(math.floor((du - v + 4.0) * diag_cells))
                if (s1 + s2) % 2 == 0:
                    # Alternating rich orange & tournament gold diamond tiles
                    if s1 % 2 == 0:
                        r, g, b = c_orange
                    else:
                        r, g, b = c_gold
                else:
                    r, g, b = c_white

                # Clean thin orange/gold perimeter hem border
                if y < 6 or y >= size - 6 or x >= size - 6:
                    r, g, b = c_orange
                elif y == 9 or y == size - 10 or x == size - 10:
                    # Subtle stitched hem thread
                    r = int(r * 0.88)
                    g = int(g * 0.88)
                    b = int(b * 0.88)

            px[x, y] = (_clamp_u8(r + w_mod), _clamp_u8(g + w_mod), _clamp_u8(b + w_mod))

    out_path = os.path.join(PITCH_TEX_DIR, "corner_flag_tex.png")
    img.save(out_path, optimize=True)
    print(f"[TEX] Corner flag texture saved: {out_path}")


def _build_truncated_icosahedron_planes():
    """
    Return 32 weighted 3D panel vectors W_k = N_k / d_k for an exact spherical
    truncated icosahedron (12 pentagons + 20 hexagons).
    Maximizing dot(v, W_k) for unit sphere vector v gives exact undistorted panels everywhere.
    """
    phi = (1.0 + math.sqrt(5.0)) * 0.5
    inv_phi = 1.0 / phi

    # Exact plane distances for edge-length-2 truncated icosahedron
    inv_len_p = 1.0 / math.sqrt(1.0 + phi * phi)
    d_p = (1.0 + 3.0 * phi * phi) * inv_len_p

    inv_len_h = 1.0 / math.sqrt(3.0)
    d_h = math.sqrt(3.0) * phi * phi

    planes = []  # list of (wx, wy, wz, is_pentagon, idx, nx, ny, nz)

    # 12 pentagon normals: cyclic perms of (0, +/-1, +/-phi)
    raw_p = []
    for s1 in (-1.0, 1.0):
        for s2 in (-1.0, 1.0):
            raw_p.append((0.0, s1, s2 * phi))
            raw_p.append((s1, s2 * phi, 0.0))
            raw_p.append((s2 * phi, 0.0, s1))
    for i, (x, y, z) in enumerate(raw_p):
        nx, ny, nz = x * inv_len_p, y * inv_len_p, z * inv_len_p
        planes.append((nx / d_p, ny / d_p, nz / d_p, True, i, nx, ny, nz))

    # 20 hexagon normals: (+/-1,+/-1,+/-1) and cyclic perms of (+/-1/phi, 0, +/-phi)
    raw_h = []
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            for sz in (-1.0, 1.0):
                raw_h.append((sx, sy, sz))
    for s1 in (-1.0, 1.0):
        for s2 in (-1.0, 1.0):
            raw_h.append((s1 * inv_phi, 0.0, s2 * phi))
            raw_h.append((0.0, s2 * phi, s1 * inv_phi))
            raw_h.append((s2 * phi, s1 * inv_phi, 0.0))
    for j, (x, y, z) in enumerate(raw_h):
        nx, ny, nz = x * inv_len_h, y * inv_len_h, z * inv_len_h
        planes.append((nx / d_h, ny / d_h, nz / d_h, False, 12 + j, nx, ny, nz))

    return planes


def generate_football_textures():
    """
    Generate original tournament match ball textures ("OF3D PRO MATCH"):
      - football_albedo_{low,medium,high}.png (512, 1024, 1024)
      - football_normal_{medium,high}.png (512, 1024)
      - football_roughness_{medium,high}.png (512, 1024)
    Classic-modern 3D truncated icosahedron geometry evaluated directly on the sphere
    (zero pole pinching!) with white/navy/electric-teal/amber tournament graphics,
    realistic recessed stitched seams, panel curvature, and synthetic leather micro-dimples.
    """
    ensure_dir(PITCH_TEX_DIR)
    t0 = time.time()
    print("[TEX] Generating tournament football textures...")

    size = 1024
    w = h = size
    planes = _build_truncated_icosahedron_planes()

    # Precompute trig tables for fast spherical coordinate evaluation
    cos_phi = [0.0] * w
    sin_phi = [0.0] * w
    for x in range(w):
        u = (x + 0.5) / float(w)
        ang = (u - 0.5) * 2.0 * math.pi
        cos_phi[x] = math.cos(ang)
        sin_phi[x] = math.sin(ang)

    cos_th = [0.0] * h
    sin_th = [0.0] * h
    for y in range(h):
        v = (y + 0.5) / float(h)
        # v=0 -> north pole (+Z), v=1 -> south pole (-Z)
        th = (0.5 - v) * math.pi
        cos_th[y] = math.cos(th)
        sin_th[y] = math.sin(th)

    # Spatial acceleration: divide 1024x1024 into 32x32 tiles of 32x32 px.
    # For each tile, find the candidate panels whose score at the tile center is within
    # generous angular margin of the top score (reduces 32 dot products -> ~5 per pixel!).
    tile_sz = 32
    nt = size // tile_sz

    albedo_buf = bytearray(w * h * 3)
    height_buf = bytearray(w * h)
    rough_buf = bytearray(w * h)

    # Color palette (100% original OF3D modern match ball)
    # Pearl white, deep midnight navy, electric teal, tournament amber-gold, seam charcoal
    c_white = (244, 246, 249)
    c_navy = (16, 32, 62)
    c_navy_hi = (26, 48, 88)
    c_teal = (0, 200, 184)
    c_amber = (245, 166, 35)
    c_seam = (54, 62, 74)

    for ty in range(nt):
        y0 = ty * tile_sz
        y1 = y0 + tile_sz
        # Sample 5 points (4 corners + center) of tile to guarantee exact candidate set
        sample_ys = (y0, y0 + tile_sz // 2, y1 - 1)
        for tx in range(nt):
            x0 = tx * tile_sz
            x1 = x0 + tile_sz
            sample_xs = (x0, x0 + tile_sz // 2, x1 - 1)

            cand_indices = set()
            for sy in sample_ys:
                ct = cos_th[sy]
                st = sin_th[sy]
                for sx in sample_xs:
                    vx = ct * cos_phi[sx]
                    vy = ct * sin_phi[sx]
                    vz = st
                    # Keep top 5 panels at every corner & center
                    scored = []
                    for pi, p in enumerate(planes):
                        sc = vx * p[0] + vy * p[1] + vz * p[2]
                        scored.append((sc, pi))
                    scored.sort(reverse=True)
                    for _, pi in scored[:5]:
                        cand_indices.add(pi)
            cands = [planes[pi] for pi in cand_indices]

            # Evaluate every pixel in this 32x32 tile
            for y in range(y0, y1):
                ct = cos_th[y]
                st = sin_th[y]
                row = y * w
                row3 = row * 3
                for x in range(x0, x1):
                    vx = ct * cos_phi[x]
                    vy = ct * sin_phi[x]
                    vz = st

                    best1_sc = -1e9
                    best2_sc = -1e9
                    best3_sc = -1e9
                    best1_p = None
                    best2_p = None

                    for p in cands:
                        sc = vx * p[0] + vy * p[1] + vz * p[2]
                        if sc > best1_sc:
                            best3_sc = best2_sc
                            best2_sc = best1_sc
                            best2_p = best1_p
                            best1_sc = sc
                            best1_p = p
                        elif sc > best2_sc:
                            best3_sc = best2_sc
                            best2_sc = sc
                            best2_p = p
                        elif sc > best3_sc:
                            best3_sc = sc

                    # Gap to nearest panel seam (best1_sc - best2_sc) and corner (best1_sc - best3_sc)
                    gap = best1_sc - best2_sc
                    gap_corner = best1_sc - best3_sc
                    is_pent = best1_p[3]
                    neighbor_is_pent = best2_p[3]

                    # Subtle polyurethane dimple pattern (3D sinusoidal micro-texture -> zero pole stretch!)
                    dimple = math.sin(vx * 165.0) * math.sin(vy * 165.0) * math.sin(vz * 165.0)

                    # Panel coloring & modern tournament geometric graphics
                    if is_pent:
                        # Deep navy pentagon with electric-teal inner frame & faceted center
                        if gap < 0.0042:
                            r, g, b = c_navy
                        elif gap < 0.0076:
                            # Crisp electric-teal geometric perimeter accent inside pentagon
                            r, g, b = c_teal
                        elif gap < 0.0110:
                            r, g, b = c_navy
                        else:
                            # Subtle lighter navy geometric core
                            t_core = _smoothstep(0.011, 0.022, gap)
                            r = c_navy[0] + (c_navy_hi[0] - c_navy[0]) * t_core
                            g = c_navy[1] + (c_navy_hi[1] - c_navy[1]) * t_core
                            b = c_navy[2] + (c_navy_hi[2] - c_navy[2]) * t_core
                    else:
                        # Pearl-white hexagon with sleek tournament amber & teal corner chevrons
                        r, g, b = c_white
                        if neighbor_is_pent and gap < 0.0072:
                            # Sleek amber-gold tournament accent bar flanking each pentagon
                            if gap_corner < 0.0165:
                                r, g, b = c_teal
                            else:
                                r, g, b = c_amber
                        elif (not neighbor_is_pent) and gap_corner < 0.0125 and gap < 0.0055:
                            # Crisp navy corner dart at hexagon-hexagon-pentagon junctions
                            r, g, b = c_navy
                        elif gap < 0.0028:
                            # Soft subtle panel edge shading
                            r, g, b = (224, 229, 236)

                    # Recessed seam groove & stitch bumps
                    if gap < 0.0022:
                        # Deep stitched seam channel
                        t_s = _smoothstep(0.0, 0.0022, gap)
                        r = c_seam[0] * (1.0 - t_s) + r * t_s
                        g = c_seam[1] * (1.0 - t_s) + g * t_s
                        b = c_seam[2] * (1.0 - t_s) + b * t_s
                        # Subtle stitch rhythm along seam
                        stitch = 0.5 + 0.5 * math.sin((vx + vy + vz) * 240.0)
                        h_val = 28.0 + 135.0 * t_s + 14.0 * stitch * (1.0 - t_s)
                        rough_val = 195.0 - 95.0 * t_s
                    else:
                        # Pillowy panel curvature rising away from seam + micro-dimples
                        puff = _smoothstep(0.0022, 0.014, gap)
                        h_val = 163.0 + 72.0 * puff + dimple * 9.0
                        # Glossy-satin polyurethane match ball panels (navy slightly glossier, white satin)
                        base_r = 76.0 if is_pent else 86.0
                        rough_val = base_r + dimple * 12.0 + (1.0 - puff) * 28.0

                    # Subtle micro-grain tint on albedo
                    d_tint = dimple * 2.5
                    idx = row + x
                    i3 = row3 + x * 3
                    albedo_buf[i3] = _clamp_u8(r + d_tint)
                    albedo_buf[i3 + 1] = _clamp_u8(g + d_tint)
                    albedo_buf[i3 + 2] = _clamp_u8(b + d_tint)
                    height_buf[idx] = _clamp_u8(h_val)
                    rough_buf[idx] = _clamp_u8(rough_val)

    albedo_hi = Image.frombytes("RGB", (w, h), bytes(albedo_buf))
    height_hi = Image.frombytes("L", (w, h), bytes(height_buf))
    rough_hi = Image.frombytes("L", (w, h), bytes(rough_buf))

    # Print crisp original "OF3D PRO MATCH" + geometric badge on two opposite equatorial hexagons!
    # Equatorial hexagon centers: (+/-phi, +/-1/phi, 0) -> longitude atan2(+/-1/phi, +/-phi) = +/-20.905 deg
    # Specifically (+phi, +1/phi, 0) at phi = +20.905 deg -> u = 0.5 + 20.905/360 = 0.5581, v = 0.5
    # and (-phi, -1/phi, 0) at phi = -159.095 deg -> u = 0.5 - 159.095/360 = 0.0581, v = 0.5
    draw = ImageDraw.Draw(albedo_hi)
    font_title = load_font(18)
    font_sub = load_font(11)
    for u_center in (0.5581, 0.0581):
        cx = int(u_center * w)
        cy = int(0.5 * h)
        # Small sleek geometric emblem ring
        draw.ellipse((cx - 14, cy - 30, cx + 14, cy - 2), outline=c_navy, width=2)
        draw.polygon([(cx, cy - 26), (cx + 10, cy - 16), (cx, cy - 6), (cx - 10, cy - 16)], fill=c_teal)
        draw.polygon([(cx, cy - 21), (cx + 5, cy - 16), (cx, cy - 11), (cx - 5, cy - 16)], fill=c_amber)
        # Brandless original tournament lettering
        txt1 = "OF3D"
        txt2 = "PRO MATCH"
        b1 = draw.textbbox((0, 0), txt1, font=font_title)
        b2 = draw.textbbox((0, 0), txt2, font=font_sub)
        tw1 = b1[2] - b1[0]
        tw2 = b2[2] - b2[0]
        draw.text((cx - tw1 // 2, cy + 2), txt1, fill=c_navy, font=font_title)
        draw.text((cx - tw2 // 2, cy + 23), txt2, fill=(45, 70, 105), font=font_sub)

    # Save albedo LODs: low=512, medium=1024, high=1024
    albedo_hi.save(os.path.join(PITCH_TEX_DIR, "football_albedo_high.png"), optimize=True)
    albedo_hi.save(os.path.join(PITCH_TEX_DIR, "football_albedo_medium.png"), optimize=True)
    albedo_low = albedo_hi.resize((512, 512), Image.Resampling.LANCZOS)
    albedo_low.save(os.path.join(PITCH_TEX_DIR, "football_albedo_low.png"), optimize=True)

    # Save normal maps (high 1024, medium 512)
    normal_hi = height_to_normal_image(height_hi, strength=2.6)
    normal_hi.save(os.path.join(PITCH_TEX_DIR, "football_normal_high.png"), optimize=True)
    height_med = height_hi.resize((512, 512), Image.Resampling.LANCZOS)
    normal_med = height_to_normal_image(height_med, strength=2.3)
    normal_med.save(os.path.join(PITCH_TEX_DIR, "football_normal_medium.png"), optimize=True)

    # Save roughness maps (high 1024, medium 512)
    rough_hi.save(os.path.join(PITCH_TEX_DIR, "football_roughness_high.png"), optimize=True)
    rough_med = rough_hi.resize((512, 512), Image.Resampling.LANCZOS)
    rough_med.save(os.path.join(PITCH_TEX_DIR, "football_roughness_medium.png"), optimize=True)

    print(f"[TEX] Football textures done in {time.time() - t0:.2f}s")


# =============================================================================
# 2. PITCH 60x40m GLB GENERATION (LOW / MEDIUM / HIGH)
# =============================================================================

def _add_flat_quad(bm, uv_layer, p0, p1, p2, p3, z, mat_idx, uv_fn):
    v0 = bm.verts.new((p0[0], p0[1], z))
    v1 = bm.verts.new((p1[0], p1[1], z))
    v2 = bm.verts.new((p2[0], p2[1], z))
    v3 = bm.verts.new((p3[0], p3[1], z))
    face = bm.faces.new((v0, v1, v2, v3))
    face.material_index = mat_idx
    for loop in face.loops:
        co = loop.vert.co
        loop[uv_layer].uv = uv_fn(co.x, co.y)
    return face


def _add_rect_line(bm, uv_layer, x0, x1, y0, y1, z, mat_idx):
    """Add a clean non-overlapping white line strip rectangle at elevation z."""
    if x1 <= x0 or y1 <= y0:
        return
    _add_flat_quad(
        bm,
        uv_layer,
        (x0, y0),
        (x1, y0),
        (x1, y1),
        (x0, y1),
        z,
        mat_idx,
        lambda x, y: (x * 0.5, y * 0.5),
    )


def _add_disk_marking(bm, uv_layer, cx, cy, radius, segs, z, mat_idx):
    """Add a flat circular spot (center spot / penalty spot) at elevation z."""
    vc = bm.verts.new((cx, cy, z))
    ring = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        ring.append(bm.verts.new((cx + math.cos(a) * radius, cy + math.sin(a) * radius, z)))
    for i in range(segs):
        v1 = ring[i]
        v2 = ring[(i + 1) % segs]
        face = bm.faces.new((vc, v1, v2))
        face.material_index = mat_idx
        for loop in face.loops:
            co = loop.vert.co
            loop[uv_layer].uv = ((co.x - cx) / (2.0 * radius) + 0.5, (co.y - cy) / (2.0 * radius) + 0.5)


def _add_ring_arc_marking(
    bm,
    uv_layer,
    cx,
    cy,
    r_in,
    r_out,
    a_in_start,
    a_in_end,
    a_out_start,
    a_out_end,
    segs,
    z,
    mat_idx,
    closed=False,
):
    """
    Add a crisp curved line ring or clipped arc between inner and outer radii.
    Supports separate inner/outer start & end angles so clipped arcs terminate
    perfectly flush against straight lines with zero overlap!
    """
    in_verts = []
    out_verts = []
    count = segs if closed else segs + 1
    for i in range(count):
        t = i / float(segs)
        ai = a_in_start + (a_in_end - a_in_start) * t
        ao = a_out_start + (a_out_end - a_out_start) * t
        in_verts.append(bm.verts.new((cx + math.cos(ai) * r_in, cy + math.sin(ai) * r_in, z)))
        out_verts.append(bm.verts.new((cx + math.cos(ao) * r_out, cy + math.sin(ao) * r_out, z)))

    for i in range(segs):
        j = (i + 1) % segs if closed else i + 1
        face = bm.faces.new((in_verts[i], out_verts[i], out_verts[j], in_verts[j]))
        face.material_index = mat_idx
        for loop in face.loops:
            co = loop.vert.co
            loop[uv_layer].uv = (co.x * 0.5, co.y * 0.5)


def build_pitch_glb(lod: str):
    """Build pitch_60x40_{lod}.glb with exact UEFA-proportion markings and zero Z-fighting."""
    reset_scene()

    # LOD parameters
    if lod == "low":
        pitch_gx, pitch_gy = 6, 4
        cc_segs, spot_segs, parc_segs, carc_segs = 24, 12, 10, 6
    elif lod == "medium":
        pitch_gx, pitch_gy = 12, 8
        cc_segs, spot_segs, parc_segs, carc_segs = 48, 20, 20, 12
    else:
        pitch_gx, pitch_gy = 24, 16
        cc_segs, spot_segs, parc_segs, carc_segs = 64, 28, 32, 18

    # Materials
    albedo_path = os.path.join(PITCH_TEX_DIR, f"pitch_grass_{lod}.png")
    normal_path = os.path.join(PITCH_TEX_DIR, f"pitch_grass_normal_{lod}.png") if lod != "low" else None
    rough_path = os.path.join(PITCH_TEX_DIR, f"pitch_grass_roughness_{lod}.png") if lod != "low" else None

    mat_pitch = make_pbr_material(
        name="PitchTurf",
        albedo_path=albedo_path,
        normal_path=normal_path,
        normal_strength=0.45,
        roughness_path=rough_path,
        roughness=0.84,
        metallic=0.0,
    )

    # Outer 6m stadium turf apron: rich perimeter mowed green matching stadium broadcast look
    mat_apron = make_pbr_material(
        name="PitchApronTurf",
        base_color=(0.042, 0.145, 0.028, 1.0),  # linear sRGB matching lush dark stadium turf
        normal_path=normal_path,
        normal_strength=0.35,
        roughness=0.88,
        metallic=0.0,
    )

    # Subtle technical-track perimeter border strip (dark architectural stadium track rubber/asphalt)
    mat_track = make_pbr_material(
        name="PerimeterTrackBorder",
        base_color=(0.042, 0.052, 0.062, 1.0),
        roughness=0.86,
        metallic=0.0,
    )

    # Thin concrete safety curb between apron turf & perimeter technical track
    mat_curb = make_pbr_material(
        name="PerimeterCurb",
        base_color=(0.45, 0.47, 0.49, 1.0),
        roughness=0.78,
        metallic=0.0,
    )

    # Crisp matte white painted pitch lines
    mat_lines = make_pbr_material(
        name="PitchLinesWhite",
        base_color=(0.94, 0.95, 0.94, 1.0),
        roughness=0.72,
        metallic=0.0,
    )

    # --- 1. Main Playing Field + Outer Turf Apron + Technical Track Border ---
    bm_turf = bmesh.new()
    uv_t = bm_turf.loops.layers.uv.verify()

    # Main 60m x 40m playing field grid (X in [-30, +30], Y in [-20, +20], Z = 0.0)
    dx = 60.0 / pitch_gx
    dy = 40.0 / pitch_gy
    grid_verts = []
    for iy in range(pitch_gy + 1):
        row = []
        y = -20.0 + iy * dy
        for ix in range(pitch_gx + 1):
            x = -30.0 + ix * dx
            row.append(bm_turf.verts.new((x, y, 0.0)))
        grid_verts.append(row)

    for iy in range(pitch_gy):
        for ix in range(pitch_gx):
            f = bm_turf.faces.new((
                grid_verts[iy][ix],
                grid_verts[iy][ix + 1],
                grid_verts[iy + 1][ix + 1],
                grid_verts[iy + 1][ix],
            ))
            f.material_index = 0  # PitchTurf
            for loop in f.loops:
                co = loop.vert.co
                u = (co.x + 30.0) / 60.0
                v = (co.y + 20.0) / 40.0
                loop[uv_layer_val := uv_t].uv = (u, v)

    # Outer 6m perimeter surround:
    # Grass apron: X in [-35.0, +35.0], Y in [-25.0, +25.0] outside [-30, +30]x[-20, +20]
    # Curb strip:  0.15m wide at 35.0..35.15 / 25.0..25.15
    # Track strip: 0.85m wide at 35.15..36.0 / 25.15..26.0
    # Total exact bounds: X in [-36.0, +36.0], Y in [-26.0, +26.0]
    def add_ring_band(x_in, y_in, x_out, y_out, mat_idx, z_val=0.0, uv_scale_val=1.0):
        # 4 non-overlapping rectangular strips forming a clean rectangular frame
        uv_fn = lambda x, y: (x * uv_scale_val, y * uv_scale_val)
        # Bottom (-Y)
        _add_flat_quad(bm_turf, uv_t, (-x_out, -y_out), (x_out, -y_out), (x_out, -y_in), (-x_out, -y_in), z_val, mat_idx, uv_fn)
        # Top (+Y)
        _add_flat_quad(bm_turf, uv_t, (-x_out, y_in), (x_out, y_in), (x_out, y_out), (-x_out, y_out), z_val, mat_idx, uv_fn)
        # Left (-X)
        _add_flat_quad(bm_turf, uv_t, (-x_out, -y_in), (-x_in, -y_in), (-x_in, y_in), (-x_out, y_in), z_val, mat_idx, uv_fn)
        # Right (+X)
        _add_flat_quad(bm_turf, uv_t, (x_in, -y_in), (x_out, -y_in), (x_out, y_in), (x_in, y_in), z_val, mat_idx, uv_fn)

    add_ring_band(30.0, 20.0, 35.0, 25.0, mat_idx=1, z_val=0.0, uv_scale_val=0.08)   # PitchApronTurf
    add_ring_band(35.0, 25.0, 35.15, 25.15, mat_idx=2, z_val=0.0, uv_scale_val=0.5)  # PerimeterCurb
    add_ring_band(35.15, 25.15, 36.0, 26.0, mat_idx=3, z_val=0.0, uv_scale_val=0.5)  # PerimeterTrackBorder

    turf_obj = create_mesh_object(
        "PitchSurface",
        bm_turf,
        material=[mat_pitch, mat_apron, mat_curb, mat_track],
        smooth=False,
    )
    set_flat_shading(turf_obj)

    # --- 2. Crisp Raised White Pitch Markings Mesh (Z = 0.008m, line width = 0.12m) ---
    bm_lines = bmesh.new()
    uv_l = bm_lines.loops.layers.uv.verify()
    z_line = 0.008
    hw = 0.06  # half of 0.12m line width

    # Touchlines (Y = +/-20.0, full length including corners)
    _add_rect_line(bm_lines, uv_l, -30.0 - hw, 30.0 + hw, 20.0 - hw, 20.0 + hw, z_line, 0)
    _add_rect_line(bm_lines, uv_l, -30.0 - hw, 30.0 + hw, -20.0 - hw, -20.0 + hw, z_line, 0)

    # Goal lines (X = +/-30.0, trimmed flush to inner edge of touchlines)
    _add_rect_line(bm_lines, uv_l, -30.0 - hw, -30.0 + hw, -20.0 + hw, 20.0 - hw, z_line, 0)
    _add_rect_line(bm_lines, uv_l, 30.0 - hw, 30.0 + hw, -20.0 + hw, 20.0 - hw, z_line, 0)

    # Halfway line (X = 0.0, cleanly split around center circle & center spot -> zero overlap!)
    r_cc = 5.5
    r_cs = 0.22
    _add_rect_line(bm_lines, uv_l, -hw, hw, -20.0 + hw, -r_cc - hw, z_line, 0)
    _add_rect_line(bm_lines, uv_l, -hw, hw, -r_cc + hw, -r_cs, z_line, 0)
    _add_rect_line(bm_lines, uv_l, -hw, hw, r_cs, r_cc - hw, z_line, 0)
    _add_rect_line(bm_lines, uv_l, -hw, hw, r_cc + hw, 20.0 - hw, z_line, 0)

    # Center circle (r = 5.5m) + Center spot (r = 0.22m)
    _add_ring_arc_marking(
        bm_lines, uv_l, 0.0, 0.0, r_cc - hw, r_cc + hw,
        0.0, 2.0 * math.pi, 0.0, 2.0 * math.pi,
        cc_segs, z_line, 0, closed=True,
    )
    _add_disk_marking(bm_lines, uv_l, 0.0, 0.0, r_cs, spot_segs, z_line, 0)

    # Both Penalty Areas (12.5m deep -> X = +/-17.5 to +/-30.0, 25.0m wide -> Y = +/-12.5)
    # Both Goal Areas (4.5m deep -> X = +/-25.5 to +/-30.0, 13.0m wide -> Y = +/-6.5)
    # Both Penalty Spots (X = +/-21.5, r = 0.18m) + Clipped Penalty Arcs (r = 5.5m outside |X| < 17.5)
    r_pa = 5.5
    r_ps = 0.18
    for side in (-1.0, 1.0):
        # Goal line inner edge on pitch side
        gx_in = side * (30.0 - hw)

        # Penalty area top & bottom lines (Y = +/-12.5)
        px_front = side * 17.5
        px_outer = side * (17.5 - hw)  # closer to center of pitch
        x_lo, x_hi = (gx_in, px_outer) if side < 0 else (px_outer, gx_in)
        _add_rect_line(bm_lines, uv_l, x_lo, x_hi, 12.5 - hw, 12.5 + hw, z_line, 0)
        _add_rect_line(bm_lines, uv_l, x_lo, x_hi, -12.5 - hw, -12.5 + hw, z_line, 0)
        # Penalty area front vertical line (X = +/-17.5, trimmed between top & bottom)
        _add_rect_line(bm_lines, uv_l, px_front - hw, px_front + hw, -12.5 + hw, 12.5 - hw, z_line, 0)

        # Goal area (5m box) top & bottom lines (Y = +/-6.5)
        g5_front = side * 25.5
        g5_outer = side * (25.5 - hw)
        x5_lo, x5_hi = (gx_in, g5_outer) if side < 0 else (g5_outer, gx_in)
        _add_rect_line(bm_lines, uv_l, x5_lo, x5_hi, 6.5 - hw, 6.5 + hw, z_line, 0)
        _add_rect_line(bm_lines, uv_l, x5_lo, x5_hi, -6.5 - hw, -6.5 + hw, z_line, 0)
        # Goal area front vertical line (X = +/-25.5)
        _add_rect_line(bm_lines, uv_l, g5_front - hw, g5_front + hw, -6.5 + hw, 6.5 - hw, z_line, 0)

        # Penalty spot (X = +/-21.5, Y = 0)
        ps_x = side * 21.5
        _add_disk_marking(bm_lines, uv_l, ps_x, 0.0, r_ps, spot_segs, z_line, 0)

        # Penalty arc: radius 5.5m around penalty spot, clipped cleanly flush at |X| = 17.5 - hw
        dx_clip = (21.5 - 17.5) + hw  # 4.06m from penalty spot to outer edge of penalty box line
        th_in = math.acos(dx_clip / (r_pa - hw))
        th_out = math.acos(dx_clip / (r_pa + hw))
        if side < 0:
            # Left penalty arc faces +X (angle 0)
            _add_ring_arc_marking(
                bm_lines, uv_l, ps_x, 0.0, r_pa - hw, r_pa + hw,
                -th_in, th_in, -th_out, th_out,
                parc_segs, z_line, 0, closed=False,
            )
        else:
            # Right penalty arc faces -X (angle pi)
            _add_ring_arc_marking(
                bm_lines, uv_l, ps_x, 0.0, r_pa - hw, r_pa + hw,
                math.pi - th_in, math.pi + th_in, math.pi - th_out, math.pi + th_out,
                parc_segs, z_line, 0, closed=False,
            )

    # All 4 Corner Arcs (radius 1.0m inside the 4 corners (+/-30, +/-20))
    r_ca = 1.0
    eps_in = math.asin(hw / (r_ca - hw))
    eps_out = math.asin(hw / (r_ca + hw))
    corners = [
        (-30.0, -20.0, 0.0, 0.5 * math.pi),
        (30.0, -20.0, 0.5 * math.pi, math.pi),
        (30.0, 20.0, math.pi, 1.5 * math.pi),
        (-30.0, 20.0, 1.5 * math.pi, 2.0 * math.pi),
    ]
    for cx, cy, a0, a1 in corners:
        _add_ring_arc_marking(
            bm_lines, uv_l, cx, cy, r_ca - hw, r_ca + hw,
            a0 + eps_in, a1 - eps_in, a0 + eps_out, a1 - eps_out,
            carc_segs, z_line, 0, closed=False,
        )

    lines_obj = create_mesh_object("PitchMarkings", bm_lines, material=mat_lines, smooth=False)
    set_flat_shading(lines_obj)

    out_path = os.path.join(PITCH_OUT_DIR, f"pitch_60x40_{lod}.glb")
    return export_glb(
        out_path,
        category="pitch",
        lod=lod,
        extra_meta={"asset": "pitch_60x40", "field_m": [60.0, 40.0], "apron_m": [72.0, 52.0]},
        manifest_path=MANIFEST_PITCH_PATH,
    )


# =============================================================================
# 3. FOOTBALL GOAL GLB GENERATION (LOW / MEDIUM / HIGH)
# =============================================================================

def _add_tube_between(bm, p0: Vector, p1: Vector, radius: float, segments: int, mat_idx: int, cap_ends: bool = True):
    """Create a cylinder oriented cleanly from p0 to p1."""
    vec = p1 - p0
    length = vec.length
    if length < 1e-6:
        return
    mid = (p0 + p1) * 0.5
    z_axis = Vector((0.0, 0.0, 1.0))
    rot_q = z_axis.rotation_difference(vec.normalized())
    mat = Matrix.Translation(mid) @ rot_q.to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=mat,
    )
    vset = set(ret["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def _add_swept_tube(bm, points, radius: float, segments: int, mat_idx: int, cap_start: bool = True, cap_end: bool = True):
    """Sweep a smooth circular tube along a 3D polyline (for curved top-corner elbows & stanchions)."""
    if len(points) < 2:
        return
    rings = []
    prev_n = None
    for i, pt in enumerate(points):
        if i == 0:
            tang = (points[1] - points[0]).normalized()
        elif i == len(points) - 1:
            tang = (points[-1] - points[-2]).normalized()
        else:
            t1 = (points[i] - points[i - 1]).normalized()
            t2 = (points[i + 1] - points[i]).normalized()
            tang = (t1 + t2).normalized()
            if tang.length < 1e-5:
                tang = t1

        if prev_n is None:
            ref = Vector((1.0, 0.0, 0.0)) if abs(tang.x) < 0.8 else Vector((0.0, 1.0, 0.0))
            n = tang.cross(ref).normalized()
        else:
            # Parallel transport to prevent twist
            n = (prev_n - tang * prev_n.dot(tang))
            if n.length < 1e-5:
                ref = Vector((1.0, 0.0, 0.0)) if abs(tang.x) < 0.8 else Vector((0.0, 1.0, 0.0))
                n = tang.cross(ref).normalized()
            else:
                n.normalize()
        prev_n = n
        b = tang.cross(n).normalized()

        ring = []
        for s in range(segments):
            ang = (2.0 * math.pi * s) / segments
            offset = (n * math.cos(ang) + b * math.sin(ang)) * radius
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(segments):
            s2 = (s + 1) % segments
            f = bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
            f.material_index = mat_idx

    if cap_start:
        f = bm.faces.new(list(reversed(rings[0])))
        f.material_index = mat_idx
    if cap_end:
        f = bm.faces.new(rings[-1])
        f.material_index = mat_idx


def build_goal_glb(lod: str):
    """
    Build goal_{lod}.glb:
      - Grounded at Z = 0, centered on Y = 0, opening facing +X, net extending to -X (X in [-2.1, 0.0]).
      - Inner opening: 7.32m wide (Y in [-3.66, +3.66]) x 2.44m high (Z in [0.0, 2.44]).
      - White powder-coated aluminum posts & crossbar (r = 0.06m), smooth curved elbows on med/high,
        black rubber base collars, ground base frame, angled rear stanchions & tension bar,
        realistic double-sided alpha-clip draped net.
    """
    reset_scene()

    if lod == "low":
        post_segs, elbow_steps = 8, 1
        stanchion_segs = 6
        net_nx, net_ny, net_nz = 6, 3, 4
        sag_amt = 0.02
    elif lod == "medium":
        post_segs, elbow_steps = 16, 4
        stanchion_segs = 10
        net_nx, net_ny, net_nz = 14, 5, 8
        sag_amt = 0.065
    else:
        post_segs, elbow_steps = 24, 8
        stanchion_segs = 14
        net_nx, net_ny, net_nz = 22, 7, 12
        sag_amt = 0.075

    # Exact geometry coordinates
    r_post = 0.06       # 12cm diameter official goalposts
    collar_extra = 0.008
    x_post = -(r_post + collar_extra)  # -0.068 -> entire goal including base collars sits strictly in X in [-2.10, 0.00]!
    y_post = 3.66 + r_post  # 3.72m -> inner opening Y in [-3.66, +3.66] (7.32m wide)
    z_bar = 2.44 + r_post   # 2.50m -> inner opening Z in [0.00, 2.44] (2.44m high)

    x_top_back = -0.95
    z_top_back = 2.38
    x_bot_back = -2.04
    r_frame = 0.028

    # Materials
    mat_post = make_pbr_material(
        name="GoalAluminumWhite",
        base_color=(0.93, 0.94, 0.95, 1.0),
        metallic=0.18,
        roughness=0.28,
    )
    mat_rubber = make_pbr_material(
        name="GoalBaseRubber",
        base_color=(0.04, 0.045, 0.05, 1.0),
        metallic=0.0,
        roughness=0.82,
    )
    mat_stanchion = make_pbr_material(
        name="GoalStanchionSteel",
        base_color=(0.68, 0.71, 0.74, 1.0),
        metallic=0.72,
        roughness=0.36,
    )
    mat_net = make_pbr_material(
        name="GoalNetAlphaClip",
        albedo_path=os.path.join(PITCH_TEX_DIR, "goal_net_alpha.png"),
        roughness=0.86,
        metallic=0.0,
        alpha_mode="CLIP",
        double_sided=True,
    )
    # Blender 5.0 io_scene_gltf2 emits alphaMode="MASK" (alpha clip) when Alpha passes
    # through a Math GREATER_THAN threshold node before Principled BSDF.
    nt_net = mat_net.node_tree
    bsdf_net = next(n for n in nt_net.nodes if n.type == "BSDF_PRINCIPLED")
    tex_net = next(n for n in nt_net.nodes if n.type == "TEX_IMAGE")
    for lk in list(bsdf_net.inputs["Alpha"].links):
        nt_net.links.remove(lk)
    clip_node = nt_net.nodes.new("ShaderNodeMath")
    clip_node.operation = "GREATER_THAN"
    clip_node.inputs[1].default_value = 0.45
    nt_net.links.new(tex_net.outputs["Alpha"], clip_node.inputs[0])
    nt_net.links.new(clip_node.outputs["Value"], bsdf_net.inputs["Alpha"])

    # --- 1. Goalposts, Crossbar & Curved Top Elbows ---
    bm_frame = bmesh.new()
    if lod == "low":
        # Clean straight posts + crossbar with capped corners
        _add_tube_between(bm_frame, Vector((x_post, -y_post, 0.0)), Vector((x_post, -y_post, z_bar + r_post * 0.5)), r_post, post_segs, 0)
        _add_tube_between(bm_frame, Vector((x_post, y_post, 0.0)), Vector((x_post, y_post, z_bar + r_post * 0.5)), r_post, post_segs, 0)
        _add_tube_between(bm_frame, Vector((x_post, -y_post - r_post * 0.5, z_bar)), Vector((x_post, y_post + r_post * 0.5, z_bar)), r_post, post_segs, 0)
    else:
        # Single continuous swept frame with smooth curved top-corner elbows (bend radius 0.16m)
        bend_r = 0.16
        pts = [Vector((x_post, -y_post, 0.0)), Vector((x_post, -y_post, z_bar - bend_r))]
        # Left top corner arc (from (-y_post, z_bar - bend_r) to (-y_post + bend_r, z_bar))
        for k in range(1, elbow_steps + 1):
            a = math.pi - (0.5 * math.pi * k / elbow_steps)
            cy = -y_post + bend_r + math.cos(a) * bend_r
            cz = z_bar - bend_r + math.sin(a) * bend_r
            pts.append(Vector((x_post, cy, cz)))
        # Right top corner arc (from (y_post - bend_r, z_bar) to (y_post, z_bar - bend_r))
        pts.append(Vector((x_post, y_post - bend_r, z_bar)))
        for k in range(1, elbow_steps + 1):
            a = 0.5 * math.pi * (1.0 - k / elbow_steps)
            cy = y_post - bend_r + math.cos(a) * bend_r
            cz = z_bar - bend_r + math.sin(a) * bend_r
            pts.append(Vector((x_post, cy, cz)))
        pts.append(Vector((x_post, y_post, 0.0)))
        _add_swept_tube(bm_frame, pts, r_post, post_segs, 0, cap_start=True, cap_end=True)

    # Black rubber base collars at bottom of both posts
    for sy in (-1.0, 1.0):
        add_cylinder_to_bm(
            bm_frame,
            radius1=r_post + collar_extra,
            radius2=r_post + collar_extra * 0.65,
            depth=0.11,
            segments=post_segs,
            center=(x_post, sy * y_post, 0.055),
            mat_index=1,
        )

    # Ground base frame bar (side rails + rear ground bar)
    z_g = r_frame
    _add_tube_between(bm_frame, Vector((x_post, -y_post, z_g)), Vector((x_bot_back, -y_post, z_g)), r_frame, stanchion_segs, 0)
    _add_tube_between(bm_frame, Vector((x_post, y_post, z_g)), Vector((x_bot_back, y_post, z_g)), r_frame, stanchion_segs, 0)
    _add_tube_between(bm_frame, Vector((x_bot_back, -y_post, z_g)), Vector((x_bot_back, y_post, z_g)), r_frame, stanchion_segs, 0)

    # Rear net support stanchions & top tension bar
    r_stan = 0.022
    for sy in (-1.0, 1.0):
        yy = sy * y_post
        if lod == "low":
            _add_tube_between(bm_frame, Vector((x_post - 0.04, yy, z_bar - 0.04)), Vector((x_top_back, yy, z_top_back)), r_stan, stanchion_segs, 2)
            _add_tube_between(bm_frame, Vector((x_top_back, yy, z_top_back)), Vector((x_bot_back, yy, z_g)), r_stan, stanchion_segs, 2)
        else:
            # Smoothly curved rear stanchion profile
            s_pts = [
                Vector((x_post - 0.04, yy, z_bar - 0.04)),
                Vector((x_top_back + 0.14, yy, z_top_back + 0.02)),
                Vector((x_top_back, yy, z_top_back)),
                Vector((x_top_back - 0.10, yy, z_top_back - 0.14)),
                Vector((x_bot_back, yy, z_g)),
            ]
            _add_swept_tube(bm_frame, s_pts, r_stan, stanchion_segs, 2, cap_start=True, cap_end=True)

            # Diagonal lower brace strut on high LOD for authentic Bundesliga goal structure
            if lod == "high":
                _add_tube_between(
                    bm_frame,
                    Vector((x_bot_back + 0.65, yy, z_g)),
                    Vector(((x_top_back + x_bot_back) * 0.5, yy, (z_top_back + z_g) * 0.5)),
                    0.015,
                    10,
                    2,
                )

    # Rear top horizontal tension bar (medium & high)
    if lod != "low":
        _add_tube_between(
            bm_frame,
            Vector((x_top_back, -y_post, z_top_back)),
            Vector((x_top_back, y_post, z_top_back)),
            0.018,
            stanchion_segs,
            2,
        )

    add_box_uv(bm_frame, scale=0.5)
    create_mesh_object(
        "GoalFrame",
        bm_frame,
        material=[mat_post, mat_rubber, mat_stanchion],
        smooth=True,
    )

    # --- 2. Realistic Draped Double-Sided Goal Net (UV-tiled ~11.4cm mesh squares) ---
    bm_net = bmesh.new()
    uv_n = bm_net.loops.layers.uv.verify()

    # Net attachment coordinates (just behind inner face of posts & crossbar)
    nx_front = x_post - 0.035  # -0.095
    ny_half = y_post - 0.035   # 3.685
    nz_front = 2.44
    nx_top = x_top_back + 0.02
    nz_top = z_top_back - 0.01
    nx_bot = x_bot_back + 0.02
    nz_bot = z_g + 0.01

    uv_per_m = 2.2  # 4 cells per tile * 2.2 tiles/m = 8.8 cells/m -> ~11.4cm mesh size!

    def build_net_grid(cols, rows, pos_fn, uv_fn):
        verts = []
        for r in range(rows + 1):
            v_row = []
            tv = r / float(rows)
            for c in range(cols + 1):
                tu = c / float(cols)
                v_row.append(bm_net.verts.new(pos_fn(tu, tv)))
            verts.append(v_row)
        for r in range(rows):
            for c in range(cols):
                f = bm_net.faces.new((
                    verts[r][c],
                    verts[r][c + 1],
                    verts[r + 1][c + 1],
                    verts[r + 1][c],
                ))
                f.material_index = 0
                for idx_l, (rr, cc) in enumerate(((r, c), (r, c + 1), (r + 1, c + 1), (r + 1, c))):
                    f.loops[idx_l][uv_n].uv = uv_fn(cc / float(cols), rr / float(rows))

    # 2a. Top roof panel: tu along width Y (-ny_half..+ny_half), tv along depth (front..top_back)
    roof_len = math.hypot(nx_top - nx_front, nz_top - nz_front)
    roof_w = 2.0 * ny_half

    def roof_pos(tu, tv):
        y = -ny_half + tu * roof_w
        x = nx_front + (nx_top - nx_front) * tv
        z = nz_front + (nz_top - nz_front) * tv
        # Natural catenary roof sag (zero at front crossbar & side posts)
        sag = sag_amt * math.sin(math.pi * tu) * math.sin(math.pi * tv)
        return (x, y, z - sag)

    build_net_grid(
        net_nx, net_ny, roof_pos,
        lambda tu, tv: (tu * roof_w * uv_per_m, tv * roof_len * uv_per_m),
    )

    # 2b. Back sloped net panel: tu along width Y, tv along slope (top_back..bot_back)
    back_len = math.hypot(nx_bot - nx_top, nz_bot - nz_top)

    def back_pos(tu, tv):
        y = -ny_half + tu * roof_w
        x = nx_top + (nx_bot - nx_top) * tv
        z = nz_top + (nz_bot - nz_top) * tv
        # Subtle natural drape curve (slightly concave catenary hang, staying within X >= -2.10)
        drape_x = sag_amt * 0.75 * math.sin(math.pi * tv) * (0.4 + 0.6 * math.sin(math.pi * tu))
        # Clamp strictly inside X >= -2.10
        x_final = max(-2.095, x + drape_x)
        return (x_final, y, z)

    build_net_grid(
        net_nx, net_nz, back_pos,
        lambda tu, tv: (tu * roof_w * uv_per_m, (roof_len + tv * back_len) * uv_per_m),
    )

    # 2c. Left & Right side panels: tv from top (0) to bottom (1), tu from front post (0) to rear slope (1)
    for sy in (-1.0, 1.0):
        yy = sy * ny_half

        def side_pos(tu, tv, _sy=sy, _yy=yy):
            # Front vertical edge at tu=0: (nx_front, nz_front -> nz_bot)
            # Rear edge at tu=1 follows the sloped back edge: (nx_top -> nx_bot, nz_top -> nz_bot)
            x_rear = nx_top + (nx_bot - nx_top) * tv
            z_rear = nz_top + (nz_bot - nz_top) * tv
            z_front_v = nz_front + (nz_bot - nz_front) * tv
            x = nx_front + (x_rear - nx_front) * tu
            z = z_front_v + (z_rear - z_front_v) * tu
            # Slight inward natural drape tension on side net
            inward = sag_amt * 0.45 * math.sin(math.pi * tu) * math.sin(math.pi * tv)
            return (x, _yy - _sy * inward, z)

        def side_uv(tu, tv):
            # World-scale planar UV on XZ so net cells match roof & back identically
            x_rear = nx_top + (nx_bot - nx_top) * tv
            x = nx_front + (x_rear - nx_front) * tu
            z = nz_front + (nz_bot - nz_front) * tv
            return (abs(x - nx_front) * uv_per_m, z * uv_per_m)

        build_net_grid(net_ny + 2, net_nz, side_pos, side_uv)

    create_mesh_object("GoalNet", bm_net, material=mat_net, smooth=(lod != "low"))

    out_path = os.path.join(PITCH_OUT_DIR, f"goal_{lod}.glb")
    return export_glb(
        out_path,
        category="pitch",
        lod=lod,
        extra_meta={"asset": "goal", "inner_opening_m": [7.32, 2.44]},
        manifest_path=MANIFEST_PITCH_PATH,
    )


# =============================================================================
# 4. CORNER FLAG GLB GENERATION (LOW / MEDIUM / HIGH)
# =============================================================================

def build_corner_flag_glb(lod: str):
    """
    Build corner_flag_{lod}.glb:
      - Grounded at (0, 0, 0), flexible white/yellow fiberglass pole 1.55m tall (r = 0.015m),
        dark base socket collar, wavy fabric pennant flag (0.42m x 0.30m) at top.
    """
    reset_scene()

    if lod == "low":
        pole_segs = 8
        flag_nx, flag_ny = 4, 2
        wave_amp = 0.018
    elif lod == "medium":
        pole_segs = 12
        flag_nx, flag_ny = 10, 5
        wave_amp = 0.032
    else:
        pole_segs = 16
        flag_nx, flag_ny = 18, 8
        wave_amp = 0.036

    pole_h = 1.55
    pole_r = 0.015

    # Materials
    mat_pole_white = make_pbr_material(
        name="CornerPoleWhite",
        base_color=(0.94, 0.95, 0.93, 1.0),
        metallic=0.05,
        roughness=0.35,
    )
    mat_pole_yellow = make_pbr_material(
        name="CornerPoleYellow",
        base_color=(0.96, 0.78, 0.08, 1.0),
        metallic=0.05,
        roughness=0.32,
    )
    mat_socket = make_pbr_material(
        name="CornerBaseSocket",
        base_color=(0.04, 0.045, 0.055, 1.0),
        metallic=0.25,
        roughness=0.72,
    )
    mat_flag = make_pbr_material(
        name="CornerFlagFabric",
        albedo_path=os.path.join(PITCH_TEX_DIR, "corner_flag_tex.png"),
        roughness=0.82,
        metallic=0.0,
        double_sided=True,
    )

    # --- 1. Pole + Base Socket Collar + Safety Yellow Band + Top Cap ---
    bm_pole = bmesh.new()

    # Dark base socket collar (Z in [0.0, 0.085])
    add_cylinder_to_bm(bm_pole, radius1=0.026, radius2=0.020, depth=0.085, segments=pole_segs, center=(0.0, 0.0, 0.0425), mat_index=2)

    # Lower white fiberglass section (Z in [0.08, 0.90])
    add_cylinder_to_bm(bm_pole, radius1=pole_r, radius2=pole_r, depth=0.82, segments=pole_segs, center=(0.0, 0.0, 0.49), mat_index=0)
    # High-visibility safety yellow band (Z in [0.90, 1.18])
    add_cylinder_to_bm(bm_pole, radius1=pole_r * 1.02, radius2=pole_r * 1.02, depth=0.28, segments=pole_segs, center=(0.0, 0.0, 1.04), mat_index=1)
    # Upper white fiberglass section (Z in [1.18, 1.54])
    add_cylinder_to_bm(bm_pole, radius1=pole_r, radius2=pole_r, depth=0.36, segments=pole_segs, center=(0.0, 0.0, 1.36), mat_index=0)
    # Rounded top safety finial cap (reaches exact Z = 1.55m)
    add_cylinder_to_bm(bm_pole, radius1=pole_r * 1.2, radius2=pole_r * 0.7, depth=0.012, segments=pole_segs, center=(0.0, 0.0, pole_h - 0.006), mat_index=1)

    # On high LOD, add two neat flag clip rings at top & bottom of pennant sleeve
    if lod == "high":
        for rz in (1.225, 1.515):
            add_cylinder_to_bm(bm_pole, radius1=pole_r + 0.004, radius2=pole_r + 0.004, depth=0.014, segments=pole_segs, center=(0.0, 0.0, rz), mat_index=2)

    add_box_uv(bm_pole, scale=1.0)
    create_mesh_object(
        "CornerFlagPole",
        bm_pole,
        material=[mat_pole_white, mat_pole_yellow, mat_socket],
        smooth=True,
    )

    # --- 2. Wavy Fabric Pennant Flag (0.42m x 0.30m) at top ---
    bm_flag = bmesh.new()
    uv_f = bm_flag.loops.layers.uv.verify()

    flag_w = 0.42
    flag_h = 0.30
    z_bot = 1.22
    x_start = pole_r * 0.9

    verts = []
    for iy in range(flag_ny + 1):
        row = []
        v = iy / float(flag_ny)  # 0 at bottom, 1 at top
        for ix in range(flag_nx + 1):
            u = ix / float(flag_nx)  # 0 at pole, 1 at free edge
            # Gentle fabric wave displacement increasing smoothly from hoist to free edge
            flutter = u * u
            y_wave = (
                wave_amp * math.sin(u * 2.15 * math.pi + v * 0.55) * (0.25 + 0.75 * u)
                + (wave_amp * 0.25) * math.sin(u * 4.2 * math.pi - v * 1.1) * flutter
            )
            # Subtle foreshortening & natural gravity droop at free corner
            x = x_start + u * flag_w * (1.0 - 0.03 * flutter)
            z = z_bot + v * flag_h - 0.022 * flutter * (1.0 - 0.35 * v)
            row.append(bm_flag.verts.new((x, y_wave, z)))
        verts.append(row)

    for iy in range(flag_ny):
        for ix in range(flag_nx):
            f = bm_flag.faces.new((
                verts[iy][ix],
                verts[iy][ix + 1],
                verts[iy + 1][ix + 1],
                verts[iy + 1][ix],
            ))
            f.material_index = 0
            # Map V cleanly (1 at top, 0 at bottom)
            uvs = (
                (ix / float(flag_nx), iy / float(flag_ny)),
                ((ix + 1) / float(flag_nx), iy / float(flag_ny)),
                ((ix + 1) / float(flag_nx), (iy + 1) / float(flag_ny)),
                (ix / float(flag_nx), (iy + 1) / float(flag_ny)),
            )
            for loop, uv_val in zip(f.loops, uvs):
                loop[uv_f].uv = uv_val

    create_mesh_object("CornerFlagPennant", bm_flag, material=mat_flag, smooth=True)

    out_path = os.path.join(PITCH_OUT_DIR, f"corner_flag_{lod}.glb")
    return export_glb(
        out_path,
        category="pitch",
        lod=lod,
        extra_meta={"asset": "corner_flag", "pole_height_m": pole_h, "flag_size_m": [flag_w, flag_h]},
        manifest_path=MANIFEST_PITCH_PATH,
    )


# =============================================================================
# 5. FOOTBALL GLB GENERATION (LOW / MEDIUM / HIGH)
# =============================================================================

def _build_seamless_uv_sphere(radius: float, segs: int, rings: int) -> bmesh.types.BMesh:
    """
    Build a watertight UV sphere (welded vertices -> 100% smooth seam-free normals!)
    with exact equirectangular per-loop UVs matching our 3D-projected football texture.
    When segs is a multiple of 4 and rings is even, bbox is exact [-radius, +radius] on all axes.
    Triangle count = 2 * segs * (rings - 1).
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    v_north = bm.verts.new((0.0, 0.0, radius))
    v_south = bm.verts.new((0.0, 0.0, -radius))

    # Intermediate latitude rings r = 1 .. rings-1
    ring_verts = []
    for r in range(1, rings):
        v_coord = 1.0 - (r / float(rings))  # Blender V: 1 at north pole, 0 at south pole
        theta = (0.5 - (r / float(rings))) * math.pi  # +pi/2 .. -pi/2
        ct = math.cos(theta)
        st = math.sin(theta)
        row = []
        for s in range(segs):
            u = s / float(segs)
            phi = (u - 0.5) * 2.0 * math.pi
            x = radius * ct * math.cos(phi)
            y = radius * ct * math.sin(phi)
            z = radius * st
            row.append(bm.verts.new((x, y, z)))
        ring_verts.append((v_coord, row))

    # North pole cap triangles (CCW looking from outside +Z)
    v_top_coord, top_row = ring_verts[0]
    for s in range(segs):
        s2 = (s + 1) % segs
        u0 = s / float(segs)
        u1 = (s + 1) / float(segs)
        u_mid = 0.5 * (u0 + u1)
        f = bm.faces.new((v_north, top_row[s], top_row[s2]))
        f.loops[0][uv_layer].uv = (u_mid, 1.0)
        f.loops[1][uv_layer].uv = (u0, v_top_coord)
        f.loops[2][uv_layer].uv = (u1, v_top_coord)

    # Middle quad bands
    for r in range(len(ring_verts) - 1):
        v0, row0 = ring_verts[r]
        v1, row1 = ring_verts[r + 1]
        for s in range(segs):
            s2 = (s + 1) % segs
            u0 = s / float(segs)
            u1 = (s + 1) / float(segs)
            f = bm.faces.new((row0[s], row1[s], row1[s2], row0[s2]))
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u0, v1)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u1, v0)

    # South pole cap triangles
    v_bot_coord, bot_row = ring_verts[-1]
    for s in range(segs):
        s2 = (s + 1) % segs
        u0 = s / float(segs)
        u1 = (s + 1) / float(segs)
        u_mid = 0.5 * (u0 + u1)
        f = bm.faces.new((bot_row[s], v_south, bot_row[s2]))
        f.loops[0][uv_layer].uv = (u0, v_bot_coord)
        f.loops[1][uv_layer].uv = (u_mid, 0.0)
        f.loops[2][uv_layer].uv = (u1, v_bot_coord)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def build_football_glb(lod: str):
    """
    Build football_{lod}.glb:
      - Centered at (0, 0, 0), exact radius 0.11m (diameter 0.22m — FIFA size 5).
      - LOW: ~320 tris, MEDIUM: ~1,280 tris, HIGH: ~4,000 tris.
    """
    reset_scene()

    # Exact even rings & mult-of-4 segs -> exact [-0.110, +0.110] bbox on X, Y, Z!
    # Tris = 2 * segs * (rings - 1):
    #   low:    2 * 16 * 11 = 352 tris (right around ~320)
    #   medium: 2 * 32 * 19 = 1,216 tris (right around ~1,280)
    #   high:   2 * 56 * 35 = 3,920 tris (right around ~4,000)
    if lod == "low":
        segs, rings = 16, 12
    elif lod == "medium":
        segs, rings = 32, 20
    else:
        segs, rings = 56, 36

    radius = 0.11
    albedo_path = os.path.join(PITCH_TEX_DIR, f"football_albedo_{lod}.png")
    normal_path = os.path.join(PITCH_TEX_DIR, f"football_normal_{lod}.png") if lod != "low" else None
    rough_path = os.path.join(PITCH_TEX_DIR, f"football_roughness_{lod}.png") if lod != "low" else None

    mat_ball = make_pbr_material(
        name="FootballMatchPBR",
        albedo_path=albedo_path,
        normal_path=normal_path,
        normal_strength=0.85,
        roughness_path=rough_path,
        roughness=0.35,
        metallic=0.0,
    )

    bm = _build_seamless_uv_sphere(radius=radius, segs=segs, rings=rings)
    create_mesh_object("Football", bm, material=mat_ball, smooth=True)

    out_path = os.path.join(PITCH_OUT_DIR, f"football_{lod}.glb")
    return export_glb(
        out_path,
        category="pitch",
        lod=lod,
        extra_meta={"asset": "football", "radius_m": radius, "diameter_m": round(radius * 2.0, 3)},
        manifest_path=MANIFEST_PITCH_PATH,
    )


# =============================================================================
# MAIN ENTRYPOINT
# =============================================================================

def main():
    t_start = time.time()
    ensure_dir(PITCH_TEX_DIR)
    ensure_dir(PITCH_OUT_DIR)

    # Clear old pitch manifest so stats are fresh & exact
    if os.path.exists(MANIFEST_PITCH_PATH):
        os.remove(MANIFEST_PITCH_PATH)

    print("=== OpenFootball3D Pitch & Match Equipment Asset Pipeline ===")

    # Step 1: Generate all procedural textures
    generate_pitch_grass_textures()
    generate_goal_net_texture()
    generate_corner_flag_texture()
    generate_football_textures()

    # Step 2: Build & export all 12 GLB models (4 assets x 3 LODs)
    for lod in LODS:
        build_pitch_glb(lod)
    for lod in LODS:
        build_goal_glb(lod)
    for lod in LODS:
        build_corner_flag_glb(lod)
    for lod in LODS:
        build_football_glb(lod)

    print(f"=== All 12 pitch/equipment GLBs & textures completed in {time.time() - t_start:.2f}s ===")


if __name__ == "__main__":
    main()
