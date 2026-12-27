"""
Shared Blender 5.0.1 utilities for the OpenFootball3D procedural 3D asset pipeline.
Compatible with headless Blender 5.0+ and Godot 4.3+ (Compatibility / OpenGL3 renderer).
"""

import json
import math
import os
import random
import sys

# Ensure numpy is importable by Blender 5.0.1's io_scene_gltf2 on Linux hosts
# where system Python 3.14 lacks system-wide python3-numpy.
try:
    import numpy  # noqa: F401
except ImportError:
    for _candidate in (
        os.environ.get("OPENFOOTBALL_EXTRA_SITE_PACKAGES", ""),
        "/home/jogy/piper-umgebung/lib/python3.14/site-packages",
    ):
        if _candidate and os.path.isdir(_candidate) and _candidate not in sys.path:
            sys.path.append(_candidate)
            try:
                import numpy  # noqa: F401
                break
            except ImportError:
                pass

import bpy
import bmesh
from mathutils import Vector, Matrix, Euler
from PIL import Image, ImageDraw, ImageFilter, ImageFont

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ASSETS_DIR = os.path.join(PROJECT_ROOT, "assets")
TEXTURES_DIR = os.path.join(ASSETS_DIR, "textures")
MANIFEST_PATH = os.path.join(ASSETS_DIR, "asset_manifest.json")

LOD_TEX_SIZES = {
    "low": 512,
    "medium": 1024,
    "high": 2048,
}


def ensure_dir(path: str) -> str:
    os.makedirs(path, exist_ok=True)
    return path


def reset_scene():
    """Clear the entire Blender scene cleanly."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = 30


def set_smooth_shading(obj, auto_angle_deg: float = None):
    """Apply smooth shading in Blender 5.0+ (no deprecated use_auto_smooth)."""
    if obj.type != "MESH" or not obj.data:
        return
    mesh = obj.data
    n = len(mesh.polygons)
    if n > 0:
        mesh.polygons.foreach_set("use_smooth", [True] * n)
    if auto_angle_deg is not None:
        # Use Edge Split modifier on sharp angles only when explicitly requested
        mod = obj.modifiers.new(name="EdgeSplitSmooth", type="EDGE_SPLIT")
        mod.use_edge_angle = True
        mod.split_angle = math.radians(auto_angle_deg)
    mesh.update()


def set_flat_shading(obj):
    if obj.type != "MESH" or not obj.data:
        return
    mesh = obj.data
    n = len(mesh.polygons)
    if n > 0:
        mesh.polygons.foreach_set("use_smooth", [False] * n)
    mesh.update()


def link_obj(obj, collection=None):
    col = collection or bpy.context.scene.collection
    if obj.name not in col.objects:
        col.objects.link(obj)
    return obj


def create_mesh_object(name: str, bm: bmesh.types.BMesh, material=None, smooth: bool = True, collection=None):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    link_obj(obj, collection)
    if material is not None:
        if isinstance(material, (list, tuple)):
            for m in material:
                mesh.materials.append(m)
        else:
            mesh.materials.append(material)
    if smooth:
        set_smooth_shading(obj)
    return obj


def load_font(size: int):
    """Find a crisp system TrueType sans-serif bold font on Linux."""
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
        "/usr/share/fonts/truetype/ubuntu/Ubuntu-B.ttf",
        "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


def height_to_normal_image(height_img: Image.Image, strength: float = 2.0) -> Image.Image:
    """Convert a grayscale height PIL Image into an OpenGL tangent-space normal map (RGB)."""
    gray = height_img.convert("L")
    w, h = gray.size
    pix = list(gray.getdata())
    out = bytearray(w * h * 3)
    s = strength / 255.0

    for y in range(h):
        ym = ((y - 1) % h) * w
        yc = y * w
        yp = ((y + 1) % h) * w
        row_out = y * w * 3
        for x in range(w):
            xm = (x - 1) % w
            xp = (x + 1) % w
            # Sobel X & Y
            gx = (
                (pix[ym + xp] + 2 * pix[yc + xp] + pix[yp + xp])
                - (pix[ym + xm] + 2 * pix[yc + xm] + pix[yp + xm])
            ) * s
            gy = (
                (pix[yp + xm] + 2 * pix[yp + x] + pix[yp + xp])
                - (pix[ym + xm] + 2 * pix[ym + x] + pix[ym + xp])
            ) * s
            nx = -gx
            ny = gy  # OpenGL +Y normal orientation for glTF/Godot
            nz = 1.0
            inv_len = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            idx = row_out + x * 3
            out[idx] = max(0, min(255, int((nx * inv_len * 0.5 + 0.5) * 255.0)))
            out[idx + 1] = max(0, min(255, int((ny * inv_len * 0.5 + 0.5) * 255.0)))
            out[idx + 2] = max(0, min(255, int((nz * inv_len * 0.5 + 0.5) * 255.0)))

    return Image.frombytes("RGB", (w, h), bytes(out))


def load_image_packed(filepath: str, colorspace: str = "sRGB"):
    """Load an image file into Blender and pack it for reliable GLB embedding."""
    abs_path = os.path.abspath(filepath)
    img = bpy.data.images.load(abs_path, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    try:
        img.pack()
    except Exception:
        pass
    return img


def make_pbr_material(
    name: str,
    base_color=(0.8, 0.8, 0.8, 1.0),
    metallic: float = 0.0,
    roughness: float = 0.5,
    albedo_path: str = None,
    normal_path: str = None,
    normal_strength: float = 1.0,
    roughness_path: str = None,
    emission_color=None,
    emission_strength: float = 0.0,
    emission_path: str = None,
    alpha_mode: str = "OPAQUE",  # OPAQUE, CLIP, BLEND
    alpha_value: float = 1.0,
    double_sided: bool = False,
    uv_scale=(1.0, 1.0),
):
    """Create a clean glTF-2.0-compatible Principled BSDF material."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if alpha_value < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha_value
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = None
    mapping = None
    if uv_scale != (1.0, 1.0):
        tex_coord = nodes.new("ShaderNodeTexCoord")
        tex_coord.location = (-700, 0)
        mapping = nodes.new("ShaderNodeMapping")
        mapping.location = (-500, 0)
        mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    def connect_uv(tex_node):
        if mapping is not None:
            links.new(mapping.outputs["Vector"], tex_node.inputs["Vector"])

    if albedo_path:
        tex = nodes.new("ShaderNodeTexImage")
        tex.location = (-250, 260)
        tex.image = load_image_packed(albedo_path, "sRGB")
        connect_uv(tex)
        links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_mode in ("CLIP", "BLEND"):
            links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])

    if roughness_path:
        tex_r = nodes.new("ShaderNodeTexImage")
        tex_r.location = (-250, 0)
        tex_r.image = load_image_packed(roughness_path, "Non-Color")
        connect_uv(tex_r)
        links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_path:
        tex_n = nodes.new("ShaderNodeTexImage")
        tex_n.location = (-320, -260)
        tex_n.image = load_image_packed(normal_path, "Non-Color")
        connect_uv(tex_n)
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.location = (-40, -260)
        nmap.inputs["Strength"].default_value = normal_strength
        links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_path:
        tex_e = nodes.new("ShaderNodeTexImage")
        tex_e.location = (-250, -520)
        tex_e.image = load_image_packed(emission_path, "sRGB")
        connect_uv(tex_e)
        links.new(tex_e.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength if emission_strength > 0 else 1.0
    elif emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    mat.use_backface_culling = not double_sided
    if alpha_mode == "CLIP":
        mat.blend_method = "CLIP" if hasattr(mat, "blend_method") else "OPAQUE"
        if hasattr(mat, "alpha_threshold"):
            mat.alpha_threshold = 0.45
    elif alpha_mode == "BLEND":
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"

    return mat


def compute_scene_stats(objects=None):
    """Return triangle count, vertex count, material count, and bounding box in Godot Y-up coords."""
    objs = objects if objects is not None else [o for o in bpy.context.scene.objects if o.type == "MESH"]
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    total_verts = 0
    mats = set()
    min_b = [float("inf")] * 3
    max_b = [float("-inf")] * 3

    for obj in objs:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        total_verts += len(mesh.vertices)
        for m in mesh.materials:
            if m:
                mats.add(m.name)
        mat_w = eval_obj.matrix_world
        for v in mesh.vertices:
            co = mat_w @ v.co
            # Convert Blender (X, Y, Z) -> Godot Y-up (X, Z, -Y)
            gx, gy, gz = co.x, co.z, -co.y
            min_b[0] = min(min_b[0], gx)
            min_b[1] = min(min_b[1], gy)
            min_b[2] = min(min_b[2], gz)
            max_b[0] = max(max_b[0], gx)
            max_b[1] = max(max_b[1], gy)
            max_b[2] = max(max_b[2], gz)
        eval_obj.to_mesh_clear()

    bbox = None
    if min_b[0] < float("inf"):
        bbox = {
            "min": [round(x, 3) for x in min_b],
            "max": [round(x, 3) for x in max_b],
            "size": [round(max_b[i] - min_b[i], 3) for i in range(3)],
        }
    return {
        "triangles": total_tris,
        "vertices": total_verts,
        "materials": len(mats),
        "bbox_godot_yup": bbox,
    }


def export_glb(
    filepath: str,
    use_selection: bool = False,
    export_apply: bool = True,
    export_animations: bool = False,
    export_skins: bool = False,
    animation_mode: str = "ACTIONS",
    record_stats: bool = True,
    category: str = "",
    lod: str = "",
    extra_meta: dict = None,
    manifest_path: str = None,
):
    """Export current scene (or selection) as GLB with consistent Godot-ready settings."""
    ensure_dir(os.path.dirname(filepath))

    objs = [o for o in (bpy.context.selected_objects if use_selection else bpy.context.scene.objects) if o.type == "MESH"]
    stats = compute_scene_stats(objs) if record_stats else {}

    kwargs = dict(
        filepath=filepath,
        export_format="GLB",
        export_yup=True,
        use_selection=use_selection,
        export_apply=export_apply if not export_skins else False,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_skins=export_skins,
        export_all_influences=False,
        export_influence_nb=4,
        export_animations=export_animations,
        export_def_bones=False,
        export_leaf_bone=False,
        export_lights=False,
        export_cameras=False,
    )
    if export_animations:
        kwargs["export_animation_mode"] = animation_mode
        kwargs["export_force_sampling"] = True
        kwargs["export_frame_step"] = 1
        kwargs["export_optimize_animation_size"] = True
        kwargs["export_anim_slide_to_zero"] = True
        kwargs["export_reset_pose_bones"] = True

    bpy.ops.export_scene.gltf(**kwargs)

    size_kb = round(os.path.getsize(filepath) / 1024.0, 1) if os.path.exists(filepath) else 0.0
    rel = os.path.relpath(filepath, PROJECT_ROOT)
    print(f"[EXPORT] {rel} | {size_kb} KB | tris={stats.get('triangles', 0)} | mats={stats.get('materials', 0)}")

    if record_stats:
        entry = {
            "path": rel,
            "category": category,
            "lod": lod,
            "size_kb": size_kb,
            **stats,
        }
        if extra_meta:
            entry.update(extra_meta)
        update_manifest(rel, entry, manifest_path=manifest_path)
    return stats


def update_manifest(key: str, entry: dict, manifest_path: str = None):
    """Thread/process-tolerant manifest update using atomic rename."""
    mpath = manifest_path or MANIFEST_PATH
    ensure_dir(os.path.dirname(mpath))
    data = {}
    if os.path.exists(mpath):
        try:
            with open(mpath, "r", encoding="utf-8") as f:
                data = json.load(f)
        except Exception:
            data = {}
    data[key] = entry
    tmp = mpath + f".{os.getpid()}.tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, sort_keys=True)
    os.replace(tmp, mpath)


def add_box_uv(bm: bmesh.types.BMesh, scale: float = 1.0):
    """Assign clean box-projected UVs to all faces of a BMesh."""
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def add_box_to_bm(bm: bmesh.types.BMesh, size, center=(0, 0, 0), rot_euler=(0, 0, 0), mat_index: int = 0):
    """Append a transformed box into an existing BMesh and return its created faces."""
    sx, sy, sz = size
    mat = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((sx, sy, sz, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts_set = set(ret["verts"])
    faces = [f for f in bm.faces if all(v in verts_set for v in f.verts)]
    for f in faces:
        f.material_index = mat_index
    return faces


def add_cylinder_to_bm(
    bm: bmesh.types.BMesh,
    radius1: float,
    radius2: float,
    depth: float,
    segments: int = 12,
    center=(0, 0, 0),
    rot_euler=(0, 0, 0),
    mat_index: int = 0,
    cap_ends: bool = True,
):
    mat = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=mat,
    )
    verts_set = set(ret["verts"])
    faces = [f for f in bm.faces if all(v in verts_set for v in f.verts)]
    for f in faces:
        f.material_index = mat_index
    return faces
