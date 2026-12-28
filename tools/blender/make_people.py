"""Builds the footballers from the MakeHuman base mesh (assets CC0, see assets/figuren/HERKUNFT.txt).

python3 make_people.py <makehuman/data> <repository> [look ...]      needs numpy, scipy, opencv, bpy
Every figure keeps the 23 bones of FootballPlayerRig, so all clips fit unchanged.
Work space: metres, x = left of the player, y = up, z = forward.
"""
import json, os, re, sys
import cv2
import numpy as np
from scipy.spatial import cKDTree
import scipy.sparse as sp

DATA, REPO = sys.argv[1], sys.argv[2]
OUT = REPO + "/assets/figuren"
LODS = {"high": 1.0, "medium": 0.5, "low": 0.24}

# origin of the face, share of muscle, face targets, hair style, hair colour, skin tone, stubble 0-1
LOOKS = [
    dict(face={"caucasian": 1.0}, muscle=0.55, hair="kurz", tone=(226, 178, 150), stubble=0.25, brow=(74, 52, 38),
         shape={"nose/nose-hump-incr": .4, "chin/chin-width-incr": .5, "head/head-square": .35}),
    dict(face={"caucasian": 0.8, "asian": 0.2}, muscle=0.45, hair="scheitel", tone=(232, 188, 162), stubble=0.0, brow=(120, 88, 54),
         shape={"nose/nose-scale-horiz-decr": .4, "chin/chin-height-incr": .4, "head/head-oval": .5}),
    dict(face={"african": 1.0}, muscle=0.65, hair="stoppel", tone=(112, 72, 50), stubble=0.2, brow=(22, 16, 13),
         shape={"head/head-oval": .3}),
    dict(face={"african": 0.55, "caucasian": 0.45}, muscle=0.6, hair="locken", tone=(164, 113, 82), stubble=0.45, brow=(28, 20, 15),
         shape={"chin/chin-width-incr": .3, "head/head-rectangular": .3}),
    dict(face={"asian": 1.0}, muscle=0.4, hair="kurz", tone=(222, 178, 140), stubble=0.0, brow=(26, 20, 17),
         shape={"head/head-round": .25}),
    dict(face={"caucasian": 1.0}, muscle=0.75, hair="bart", tone=(212, 162, 130), stubble=1.0, brow=(46, 32, 24),
         shape={"head/head-rectangular": .5, "nose/nose-scale-horiz-incr": .3, "chin/chin-bones-incr": .4}),
    dict(face={"caucasian": 0.75, "african": 0.25}, muscle=0.5, hair="dutt", tone=(204, 152, 116), stubble=0.6, brow=(40, 28, 21),
         shape={"head/head-triangular": .3, "nose/nose-hump-incr": .5}),
    dict(face={"african": 0.85, "asian": 0.15}, muscle=0.7, hair="afro", tone=(134, 89, 62), stubble=0.0, brow=(20, 15, 12),
         shape={"head/head-square": .25}),
    # keepers: long sleeves and gloves
    dict(face={"caucasian": 1.0}, muscle=0.7, hair="kurz", tone=(222, 174, 146), stubble=0.5, brow=(58, 42, 30), keeper=True,
         shape={"head/head-square": .5, "chin/chin-width-incr": .5}),
    dict(face={"african": 0.7, "caucasian": 0.3}, muscle=0.75, hair="stoppel", tone=(140, 94, 67), stubble=0.3, brow=(24, 18, 14), keeper=True,
         shape={"head/head-rectangular": .4}),
]

# Our skeleton in work space
def _b(x, y, z): return np.array([x, z, -y])
RIG = {
    "Root": (_b(0, 0, 0), _b(0, 0, .2)), "Hips": (_b(0, 0, .94), _b(0, 0, 1.06)), "Spine": (_b(0, 0, 1.06), _b(0, 0, 1.21)),
    "Spine1": (_b(0, 0, 1.21), _b(0, 0, 1.35)), "Chest": (_b(0, 0, 1.35), _b(0, 0, 1.5)), "Neck": (_b(0, 0, 1.5), _b(0, 0, 1.585)),
    "Head": (_b(0, 0, 1.585), _b(0, 0, 1.8)),
}
for side, s in (("L", 1), ("R", -1)):
    RIG["Shoulder_" + side] = (_b(.045 * s, 0, 1.455), _b(.185 * s, 0, 1.445))
    RIG["UpperArm_" + side] = (_b(.185 * s, 0, 1.445), _b(.445 * s, .015, 1.345))
    RIG["ForeArm_" + side] = (_b(.445 * s, .015, 1.345), _b(.68 * s, -.015, 1.255))
    RIG["Hand_" + side] = (_b(.68 * s, -.015, 1.255), _b(.785 * s, -.025, 1.215))
    RIG["UpperLeg_" + side] = (_b(.1 * s, 0, .92), _b(.1 * s, -.01, .5))
    RIG["LowerLeg_" + side] = (_b(.1 * s, -.01, .5), _b(.1 * s, .015, .085))
    RIG["Foot_" + side] = (_b(.1 * s, .015, .085), _b(.1 * s, -.115, .035))
    RIG["Toe_" + side] = (_b(.1 * s, -.115, .035), _b(.1 * s, -.205, .025))
BONES = list(RIG)


def our_bone(name):
    side = "_" + name[-1] if name[-2:] in (".L", ".R") else ""
    core = name[:-2] if side else name
    for start, target in (("upperarm", "UpperArm"), ("lowerarm", "ForeArm"), ("shoulder", "Shoulder"), ("clavicle", "Shoulder"),
                          ("wrist", "Hand"), ("metacarpal", "Hand"), ("finger", "Hand"), ("upperleg", "UpperLeg"),
                          ("lowerleg", "LowerLeg"), ("foot", "Foot"), ("toe", "Toe")):
        if core.startswith(start):
            return target + side
    return {"root": "Hips", "pelvis": "Hips", "spine05": "Hips", "spine04": "Spine", "spine03": "Spine1", "spine02": "Chest",
            "spine01": "Chest", "breast": "Chest", "neck01": "Neck", "neck02": "Neck", "neck03": "Neck"}.get(core, "Head")


# ---- MakeHuman files ----
def read_obj(path):
    v, vt, faces, group = [], [], {}, ""
    for line in open(path):
        p = line.split()
        if not p: continue
        if p[0] == "v": v.append([float(a) for a in p[1:4]])
        elif p[0] == "vt": vt.append([float(a) for a in p[1:3]])
        elif p[0] == "g": group = p[1]
        elif p[0] == "f":
            c = [[int(a) - 1 for a in q.split("/")[:2]] for q in p[1:]]
            faces.setdefault(group, []).extend([[c[0], c[i], c[i + 1]] for i in range(1, len(c) - 1)])
    return np.array(v), np.array(vt), {k: np.array(f) for k, f in faces.items()}


BASE, UV, FACES = read_obj(DATA + "/3dobjs/base.obj")
SKEL = json.load(open(DATA + "/rigs/default.mhskel"))
_weights = json.load(open(DATA + "/rigs/default_weights.mhw"))["weights"]
MH_BONES = list(_weights)
W_MH = np.zeros((len(BASE), len(MH_BONES)))
for k, name in enumerate(MH_BONES):
    for i, w in _weights[name]: W_MH[i, k] = w


def target(name):
    d = np.zeros_like(BASE)
    for line in open(DATA + "/targets/" + name + ".target"):
        p = line.split()
        if len(p) == 4 and p[0] != "#": d[int(p[0])] = [float(a) for a in p[1:]]
    return d


def shaped(look):
    v = BASE.copy()
    for origin, share in look["face"].items(): v += share * target("macrodetails/%s-male-young" % origin)
    m = look["muscle"]
    for muscle, share in (("averagemuscle", 1 - m), ("maxmuscle", m)):
        v += share * target("macrodetails/universal-male-young-%s-averageweight" % muscle)
        v += 0.35 * share * target("macrodetails/proportions/male-young-%s-averageweight-idealproportions" % muscle)
    for name, share in look["shape"].items(): v += share * target(name)
    return v


def rotation(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    c = np.cross(a, b); d = a @ b
    k = np.array([[0, -c[2], c[1]], [c[2], 0, -c[0]], [-c[1], c[0], 0]])
    return np.eye(3) + k + k @ k / (1 + d)


def axis_turn(axis, angle):
    axis = axis / np.linalg.norm(axis)
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(angle) * k + (1 - np.cos(angle)) * k @ k


def posed(v):
    """From the pose and size of MakeHuman into the rest pose of our skeleton."""
    joint = {k: v[i].mean(0) for k, i in SKEL["joints"].items()}
    ends = lambda b: (joint[SKEL["bones"][b]["head"]], joint[SKEL["bones"][b]["tail"]])
    # 1. hands: fingers slightly bent, the way they hang when running
    v = v.copy()
    for side in "LR":
        wrist = ends("wrist." + side)[0]
        palm = np.cross(ends("finger2-1." + side)[0] - wrist, ends("finger5-1." + side)[0] - wrist)
        for finger in range(2, 6):
            moves = np.zeros_like(v); total = np.eye(4); 
            for part in range(1, 4):
                name = "finger%d-%d.%s" % (finger, part, side)
                h, t = ends(name)
                axis = np.cross(palm, t - h) * (1 if side == "L" else 1)
                turn = np.eye(4); turn[:3, :3] = axis_turn(axis, (-1 if side == "R" else 1) * (.42, .62, .45)[part - 1])
                turn[:3, 3] = h - turn[:3, :3] @ h
                total = total @ turn
                w = W_MH[:, MH_BONES.index(name)][:, None]
                moves += w * ((v @ total[:3, :3].T + total[:3, 3]) - v)
            v = v + moves
    # 2. one mapping for every bone of ours
    size = v[FACES["body"][:, :, 0].ravel(), 1]
    g = 1.80 / (size.max() - size.min())
    maps = {}
    hip = np.array([ends("upperleg01." + s)[0] for s in "LR"]).mean(0)
    arm = np.array([ends("upperarm01." + s)[0] for s in "LR"]).mean(0)
    up = (1.445 - 0.92) / (arm[1] - hip[1])
    wide = 0.185 / ends("upperarm01.L")[0][0]
    middle = (hip[2] + arm[2]) / 2
    trunk = np.array([[wide, 0, 0, 0], [0, up, 0, .92 - up * hip[1]], [0, 0, g, -g * middle]])
    for name in ("Root", "Hips", "Spine", "Spine1", "Chest", "Shoulder_L", "Shoulder_R"): maps[name] = trunk
    neck = ends("neck01")[0]
    at = trunk[:, :3] @ neck + trunk[:, 3]
    head = np.eye(3) * g * 1.02
    top = np.c_[head, at - head @ neck]
    crown = (top[1, :3] @ v[FACES["body"][:, :, 0].ravel()].T + top[1, 3]).max()
    top[1, 3] += min(0.0, 1.815 - crown)
    maps["Neck"] = maps["Head"] = top
    for side in "LR":
        chain = (("UpperArm_", "upperarm01.", "lowerarm01."), ("ForeArm_", "lowerarm01.", "wrist."), ("Hand_", "wrist.", "finger3-1."),
                 ("UpperLeg_", "upperleg01.", "lowerleg01."), ("LowerLeg_", "lowerleg01.", "foot."), ("Foot_", "foot.", "toe2-1."), ("Toe_", "toe2-1.", None))
        for ours, start, end in chain:
            h = ends(start + side)[0]; t = ends(end + side)[0] if end else ends(start + side)[1]
            H, T = RIG[ours + side]
            r = rotation(t - h, T - H); d = (T - H) / np.linalg.norm(T - H)
            along = np.linalg.norm(T - H) / np.linalg.norm(t - h) if ours not in ("Hand_", "Toe_") else g
            thick = g * (1.0 if "Leg" in ours else .97)
            m = (thick * np.eye(3) + (along - thick) * np.outer(d, d)) @ r
            maps[ours + side] = np.c_[m, H - m @ h]
    W = np.zeros((len(v), len(BONES)))
    for k, name in enumerate(MH_BONES): W[:, BONES.index(our_bone(name))] += W_MH[:, k]
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    out = np.zeros_like(v)
    for k, name in enumerate(BONES):
        if name in maps: out += W[:, k:k + 1] * (v @ maps[name][:, :3].T + maps[name][:, 3])
    return out, W


# ---- small mesh tools; a mesh is dict(v, f, w, uv) with one uv per vertex ----
def normals(v, f):
    n = np.zeros_like(v); c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3): np.add.at(n, f[:, k], c)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def compact(m):
    used, inv = np.unique(m["f"], return_inverse=True)
    out = {k: a[used] for k, a in m.items() if k != "f"}
    out["f"] = inv.reshape(-1, 3)
    return out


def cut(m, value):
    """Keeps the part where value > 0, with a clean edge."""
    keys = [k for k in m if k != "f"]
    data = {k: list(m[k]) for k in keys}; made = {}; faces = []
    def between(a, b):
        key = (min(a, b), max(a, b))
        if key not in made:
            t = value[a] / (value[a] - value[b]); made[key] = len(data["v"])
            for k in keys: data[k].append(m[k][a] * (1 - t) + m[k][b] * t)
        return made[key]
    for tri in m["f"]:
        inside = [value[i] > 0 for i in tri]; n = sum(inside)
        if n == 3: faces.append(tri)
        elif n == 1:
            k = inside.index(True); a, b, c = tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3]
            faces.append([a, between(a, b), between(a, c)])
        elif n == 2:
            k = inside.index(False); a, b, c = tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3]
            p, q = between(a, b), between(a, c)
            faces += [[p, b, c], [p, c, q]]
    return compact({**{k: np.array(data[k]) for k in keys}, "f": np.array(faces)})


def merged(*meshes):
    out = {k: np.concatenate([m[k] for m in meshes]) for k in meshes[0] if k != "f"}
    shift = np.cumsum([0] + [len(m["v"]) for m in meshes[:-1]])
    out["f"] = np.concatenate([m["f"] + s for m, s in zip(meshes, shift)])
    return out


def border(f):
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    key = np.sort(e, 1); _, first, count = np.unique(key, axis=0, return_index=True, return_counts=True)
    return e[first[count == 1]]


def smoothed(m, rounds, hold_border=True, amount=.5):
    f, n = m["f"], len(m["v"])
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]])
    A = sp.csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)); A.data[:] = 1
    A = sp.diags(1 / np.maximum(A.sum(1).A1 if hasattr(A.sum(1), "A1") else np.asarray(A.sum(1)).ravel(), 1)) @ A
    fixed = np.zeros(n, bool); fixed[border(f).ravel()] = hold_border
    v = m["v"].copy()
    for _ in range(rounds):
        nv = v + amount * (A @ v - v); nv[fixed] = v[fixed]; v = nv
    return v


def hem(m, depth, inward):
    """Folds the edge of the cloth back, so that it does not look like paper."""
    e = border(m["f"]); idx = np.unique(e); new = {i: len(m["v"]) + k for k, i in enumerate(idx)}
    out = {k: np.concatenate([a, a[idx]]) for k, a in m.items() if k != "f"}
    out["v"][len(m["v"]):] += inward[idx] * depth
    out["f"] = np.concatenate([m["f"], [[b, a, new[a]] for a, b in e], [[b, new[a], new[b]] for a, b in e]])
    return out


def noise3(p, size, seed):
    """Smooth noise from random waves."""
    r = np.random.default_rng(seed); s = np.zeros(len(p))
    for _ in range(14):
        k = r.normal(size=3); k *= r.uniform(.6, 1.6) / np.linalg.norm(k) * 2 * np.pi / size
        s += np.sin(p @ k + r.uniform(0, 7))
    return s / 14 ** .5


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


# ---- the figure ----
def build(number):
    look = LOOKS[number]; keeper = look.get("keeper", False)
    raw = shaped(look); v, W = posed(raw)
    HEAD["ear"] = v[ear_points()].mean(0)
    tri = FACES["body"]
    # one vertex for every pair of position and uv
    pair, inv = np.unique(tri.reshape(-1, 2), axis=0, return_inverse=True)
    N = normals(v, tri[:, :, 0])
    body = dict(v=v[pair[:, 0]], n=N[pair[:, 0]], w=W[pair[:, 0]], uv=UV[pair[:, 1]], raw=raw[pair[:, 0]], id=pair[:, 0:1].astype(float), f=inv.reshape(-1, 3))
    solid = dict(v=v, n=N, w=W, uv=np.zeros((len(v), 2)), f=tri[:, :, 0])
    share = lambda m, *names: sum(m["w"][:, BONES.index(b)] for b in names)
    arms = lambda m: share(m, "UpperArm_L", "UpperArm_R", "ForeArm_L", "ForeArm_R", "Hand_L", "Hand_R")
    parts = {}
    def along(m, bone, both=True):
        s = np.sign(m["v"][:, 0:1]) if both else 1
        H, T = RIG[bone + "_L"]; p = m["v"] * np.c_[s, np.ones(len(s)), np.ones(len(s))]
        return (p - H) @ (T - H) / ((T - H) @ (T - H))
    def cone(m, y, r):  # distance to the ring at the neck, lower in front
        p = m["v"]; line = y + np.where(p[:, 2] > 0, -.35, -.05) * p[:, 2]
        return np.maximum(line - p[:, 1], np.hypot(p[:, 0] / .92, p[:, 2] + .012) - r)
    eye = lambda m: m

    # skin: head and neck, arms, a strip at the knee
    top = cut(body, np.where(arms(body) > .5, -1, cut_neck(body, -.022)))
    sleeve = 1.62 if keeper else .62
    lower = cut(body, np.where(arms(body) > .35, arm_way(body) - (sleeve - .16), -1))
    leg = cut(body, np.where((share(body, "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R") > .6), np.minimum(.60 + .06 - body["v"][:, 1], body["v"][:, 1] - .40), -1))
    if keeper:
        glove = cut(lower, arm_way(lower) - 1.86); lower = cut(lower, 1.90 - arm_way(lower))
        glove["v"] = smoothed(glove, 5, False) + glove["n"] * .007
        glove["uv"] = np.c_[glove["v"][:, 0] * 3, glove["v"][:, 2] * 3]
        parts["Handschuhe"] = hem(strip(glove), .010, -glove["n"])
    # eyes lie in the free corner of the picture
    eyes = []
    for side, k in (("l", 0), ("r", 1)):
        f = FACES["helper-%s-eye" % side][:, :, 0]; m = compact(dict(v=v, n=np.zeros_like(v), w=W * 0, raw=raw, uv=np.zeros((len(v), 2)), id=np.zeros((len(v), 1)), f=f))
        m["w"][:, BONES.index("Head")] = 1; m["n"] = normals(m["v"], m["f"])
        c = (m["v"].max(0) + m["v"].min(0)) / 2; r = (m["v"].max(0) - m["v"].min(0)).max() / 2
        d = (m["v"] - c) / r
        m["uv"] = np.c_[EYE[0] + d[:, 0] * EYE[2] * .98, EYE[1] + d[:, 1] * EYE[2] * .98]
        m["v"] = c + (m["v"] - c) * .985
        eyes.append(cut(m, d[:, 2] - .15))
    parts["Kopf"] = strip(merged(top, *eyes)); parts["Haut"] = strip(merged(lower, leg))

    # shirt
    m = cut(solid, np.where(arms(solid) > .5, sleeve - arm_way(solid), -cut_neck(solid)))
    m = cut(m, m["v"][:, 1] - .888)
    m["v"] = round_hips(m, arms(m))
    m["n"] = normals(m["v"], m["f"])
    under = m["v"].copy(); n = m["n"]; y = under[:, 1]; a = arm_way(m); on_arm = arms(m) > .5
    loose = np.where(on_arm, .008 + .016 * smoothstep(.1, sleeve, a) * (.4 if keeper else 1), .008 + .020 * smoothstep(1.32, .98, y))
    m["v"] = under + n * loose[:, None]
    for _ in range(6):
        m["v"] = smoothed(m, 6, True)
        gap = ((m["v"] - under) * n).sum(1); m["v"] += n * np.maximum(0, loose * .8 - gap)[:, None]
    # folds: across the belly, from the armpits, at the elbow
    p = m["v"]; flat = np.c_[p[:, 0] * .55, p[:, 1] * 1.5 + np.abs(p[:, 0]) * .8, p[:, 2] * .55]
    m["v"] = p + n * ((1 - np.abs(noise3(flat, .16, 5))) * .006 * (.35 + smoothstep(1.35, 1.0, y)))[:, None]
    m["v"] = smoothed(m, 1, True)
    m["uv"] = shirt_uv(m, on_arm, a, sleeve)
    m = split_uv(m, on_arm); band = cut_neck(m) + .016
    collar = cut(m, band); collar["uv"][:] = (.5, .815); collar["v"] += collar["n"] * .0015
    parts["Trikot"] = merged(hem(strip(cut(m, -band)), .011, None), hem(strip(collar), .006, None))

    # shorts
    m = cut(solid, np.where(arms(solid) > .3, -1, np.minimum(1.03 - solid["v"][:, 1], solid["v"][:, 1] - .60)))
    under = m["v"].copy(); n = m["n"]; y = under[:, 1]
    loose = .006 + .030 * smoothstep(.98, .66, y)
    side_n = n * [1, .2, 1]; side_n /= np.maximum(np.linalg.norm(side_n, axis=1, keepdims=True), 1e-6)
    inner = np.clip(-n[:, 0] * np.sign(under[:, 0]), 0, 1)
    loose = loose * (1 - .62 * inner)
    m["v"] = under + side_n * loose[:, None]
    for _ in range(6):
        m["v"] = smoothed(m, 6, True)
        gap = ((m["v"] - under) * side_n).sum(1); m["v"] += side_n * np.maximum(0, loose * .85 - gap)[:, None]
    p = m["v"]; m["v"] = p + side_n * ((1 - np.abs(noise3(p * [1, .5, 1], .11, 9))) * .007 * smoothstep(.98, .7, y))[:, None]
    m["v"] = smoothed(m, 1, True)
    front = n[:, 2] > 0
    m["uv"] = np.c_[(m["v"][:, 0] / .52 + .5) * .5 + np.where(front, 0, .5), (1.05 - m["v"][:, 1]) / .48]
    parts["Hose"] = hem(strip(split_uv(m, front)), .012, None)

    # socks up to below the knee
    m = cut(solid, np.where(arms(solid) > .3, -1, np.minimum(.445 - solid["v"][:, 1], solid["v"][:, 1] - .060)))
    under = m["v"].copy(); n = m["n"]; y = under[:, 1]
    m["v"] = smoothed(m, 3, False)
    gap = ((m["v"] - under) * n).sum(1); m["v"] += n * np.maximum(0, .0045 + .004 * smoothstep(.405, .425, y) - gap)[:, None]
    pads = np.clip(n[:, 2], 0, 1) * smoothstep(.13, .19, y) * smoothstep(.40, .33, y); m["v"] += n * (pads * .006)[:, None] # shin pads
    c = np.c_[np.sign(under[:, 0]) * .1, y, y * 0]; d = under - c
    m["uv"] = np.c_[np.arctan2(d[:, 0], -d[:, 2]) / (2 * np.pi) + .5, (.45 - y) / .40]
    parts["Stutzen"] = hem(strip(split_uv(m, None)), .008, None)

    parts.update(hair(look, solid, v))
    return look, parts, body, raw


def round_hips(m, arm):
    """The shirt hangs over the hips and the small of the back, it does not follow every hollow."""
    from scipy.spatial import ConvexHull
    v = m["v"].copy(); out = v.copy(); trunk = np.nonzero((arm < .3) & (v[:, 1] < 1.34))[0]
    for i in trunk:
        y = v[i, 1]; near = trunk[np.abs(v[trunk, 1] - y) < .022]
        if len(near) < 8: continue
        q = v[near][:, [0, 2]]; h = ConvexHull(q); c = q[h.vertices].mean(0); d = v[i, [0, 2]] - c; r = np.linalg.norm(d); d = d / max(r, 1e-9)
        a = h.equations[:, :2] @ d; b = -(h.equations[:, :2] @ c + h.equations[:, 2]); reach = (b[a > 1e-9] / a[a > 1e-9]).min()
        share = .55 + .45 * smoothstep(1.02, .94, y)
        out[i, [0, 2]] = c + d * (r + (reach - r) * share)
    return out


def arm_way(m):
    """0 at the shoulder, 1 at the elbow, 2 at the wrist."""
    p = m["v"] * np.c_[np.sign(m["v"][:, 0:1]), np.ones((len(m["v"]), 2))]
    out = []
    for name in ("UpperArm_L", "ForeArm_L", "Hand_L"):
        H, T = RIG[name]; out.append((p - H) @ (T - H) / ((T - H) @ (T - H)))
    return np.where(out[0] < 1, out[0], np.where(out[1] < 1, 1 + np.maximum(out[1], 0), 2 + np.maximum(out[2], 0)))


def cut_neck(m, more=0.0):
    """Positive above the collar."""
    p = m["v"]; ring = .080 - more - np.hypot(p[:, 0], (p[:, 2] + .012) * np.where(p[:, 2] > 0, .80, 1.0))
    low = p[:, 1] - np.where(p[:, 2] > 0, 1.405, 1.462)
    return np.maximum(np.minimum(ring, low), p[:, 1] - 1.553 - more)


EYE = (.90, .925, .060)  # Middle and radius of the eye in the free corner of the skin picture


def strip(m): return {k: m[k] for k in ("v", "w", "uv", "f")} | {"n": normals(m["v"], m["f"])}


_hem = hem
def hem(m, depth, inward):
    return _hem(m, depth, -m["n"] if inward is None or len(inward) != len(m["v"]) else inward)


def split_uv(m, flag):
    """Faces across the edge of two parts of the picture (or across its seam) get vertices of their own."""
    uv = m["uv"]; f = m["f"]; extra = {k: [] for k in m if k != "f"}; made = {}; faces = f.copy()
    for i, t in enumerate(f):
        u = uv[t, 0]
        if u.max() - u.min() > .3 if flag is None else len(set(flag[t])) > 1:
            if flag is None: wanted = [("s", 1.0 if a < .5 else 0.0) for a in u]
            else:
                k = [q for q in t if flag[q] == (sum(flag[t]) > 1)][0]; wanted = [("f", bool(flag[k]))] * 3
            for c, (kind, value) in enumerate(wanted):
                old = t[c]
                if kind == "s" and value == 0.0 or kind == "f" and bool(flag[old]) == value: continue
                key = (old, value)
                if key not in made:
                    made[key] = len(m["v"]) + len(extra["v"])
                    for name in extra: extra[name].append(m[name][old].copy())
                    if kind == "s": extra["uv"][-1][0] += value
                    else: extra["uv"][-1] = m["other"][old].copy() if "other" in m else extra["uv"][-1]
                faces[i, c] = made[key]
    out = {k: np.concatenate([m[k], np.array(extra[k]).reshape(-1, *m[k].shape[1:])]) for k in extra}
    out["f"] = faces
    return out


def shirt_uv(m, on_arm, a, sleeve):
    """Picture of the shirt: front on the left, back on the right, sleeves in the strip below."""
    p, n = m["v"], m["n"]
    back = n[:, 2] < 0
    body = np.c_[np.clip(p[:, 0] / .56 + .5, .01, .99) * .5 , np.clip((1.55 - p[:, 1]) / .68, 0, 1) * .78]
    # seen from behind, the left side of the player is on the left
    body[back, 0] = .5 + np.clip(.5 - p[back, 0] / .56, .01, .99) * .5
    turn = np.arctan2(p[:, 1] - (1.445 - .385 * np.maximum(np.abs(p[:, 0]) - .185, 0)), p[:, 2]) / (2 * np.pi) + .5
    arm = np.c_[np.clip(turn, .02, .98) * .5 + np.where(p[:, 0] < 0, .5, 0), .85 + .15 * np.clip(a / sleeve, 0, 1)]
    m["other"] = np.where(on_arm[:, None], body, arm)
    return np.where(on_arm[:, None], arm, body)


def hair(look, solid, v):
    style = look["hair"]
    head = cut(solid, np.where(solid["w"][:, BONES.index("Head")] > .5, 1.0, -1.0))
    p, n = head["v"], head["n"]
    c = np.array([0, HEAD["ear"][1] + .035, HEAD["ear"][2] + .012]); d = p - c
    front = smoothstep(-.02, .07, d[:, 2])
    height = {"kurz": .013, "scheitel": .024, "stoppel": .0035, "locken": .026, "bart": .017, "dutt": .008, "afro": .050}[style]
    cap = dict(head)
    value = hairline(p) - np.where(np.abs(p[:, 0]) > HEAD["ear"][0] - .004, .008, 0)
    grow = smoothstep(.0, .045, value)
    cap["value"] = value
    r = n * .6 + d / np.linalg.norm(d, axis=1, keepdims=True) * .4
    thick = .0015 + height * grow
    if style == "scheitel": thick *= 1 + .7 * front * smoothstep(-.06, .05, d[:, 0]) ; r = r + np.array([.25, .1, 0]) * (front * grow)[:, None]
    if style == "kurz" or style == "bart": thick *= 1 + .5 * front
    if style in ("locken", "afro"): thick *= 1 + .16 * noise3(p, .022, 3)
    elif style != "stoppel": thick *= 1 + .16 * noise3(p * [1, .25, .35], .013, 4)
    cap["v"] = p + r * thick[:, None]
    keep = cut(cap, value)
    keep["v"] = smoothed(keep, 1, True)
    q = keep["v"] - c
    keep["uv"] = np.c_[np.arctan2(q[:, 0], q[:, 2]) / (2 * np.pi) + .5, np.arccos(np.clip(q[:, 1] / np.linalg.norm(q, axis=1), -1, 1)) / 2.2]
    keep.pop("value")
    out = [strip(split_uv(keep, None))]
    if style == "dutt":
        a, b = np.meshgrid(np.linspace(0, 2 * np.pi, 13), np.linspace(0, np.pi, 8))
        s = np.c_[(np.sin(b) * np.cos(a)).ravel(), np.cos(b).ravel(), (np.sin(b) * np.sin(a)).ravel()]
        i = np.arange(7 * 13).reshape(7, 13)[:, :12].ravel()
        f = np.concatenate([np.c_[i, i + 1, i + 14], np.c_[i, i + 14, i + 13]])
        w = np.zeros((len(s), len(BONES))); w[:, BONES.index("Head")] = 1
        ball = s * [.030, .027, .030] + c + [0, .085, -.085]
        out.append(strip(dict(v=ball, w=w, n=s, uv=np.c_[a.ravel() / 6.28, b.ravel() / 3.14], f=f)))
    return {"Haare": merged(*out)}


HEAD = {}


def ear_points():
    if "points" not in HEAD:
        size = np.linalg.norm(target("ears/l-ear-scale-incr"), axis=1)
        HEAD["points"] = np.nonzero(size > size.max() * .3)[0]
    e = HEAD["points"]
    return np.concatenate([e])


def hairline(p):
    """Height above the edge of the hair; the same line for the hair and for the picture of the skin."""
    y, z = HEAD["ear"][1] + .035, HEAD["ear"][2] + .012
    dz = p[..., 2] - z
    side = .012 + .040 * smoothstep(.0, .045, dz)
    line = np.where(dz > .045, .052, np.where(dz > -.02, side, .012 - .062 * smoothstep(-.02, -.07, dz)))
    line = line - .022 * np.exp(-((dz - .035) / .012) ** 2)  # sideburns
    return p[..., 1] - y - line


def paint_skin(look, body, raw, v, size=1024):
    """The skin, painted in the picture of the MakeHuman base mesh."""
    m = body; n = len(m["v"])
    # hollows of the face: how far a point lies below its neighbours
    whole = dict(v=v, f=FACES["body"][:, :, 0]); nn = normals(v, whole["f"])
    hollow = ((smoothed(whole, 3, False) - v) * nn).sum(1)
    ids = m["id"][:, 0].astype(int)
    def region(*names):
        s = sum(np.linalg.norm(target(q), axis=1) for q in names); return s / s.max()
    lips = region("mouth/mouth-lowerlip-volume-incr", "mouth/mouth-upperlip-volume-incr")
    data = np.c_[v[ids], nn[ids], hollow[ids], lips[ids]]
    img = np.zeros((size, size, data.shape[1]), np.float32); have = np.zeros((size, size), bool)
    uv = m["uv"] * [size, -size] + [0, size]
    for t in m["f"]:
        q = uv[t]; lo = np.maximum(np.floor(q.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(q.max(0)).astype(int) + 2, size)
        if (hi <= lo).any(): continue
        X, Y = np.meshgrid(np.arange(lo[0], hi[0]) + .5, np.arange(lo[1], hi[1]) + .5)
        A = np.array([q[1] - q[0], q[2] - q[0]]).T; det = np.linalg.det(A)
        if abs(det) < 1e-9: continue
        b = np.einsum("ij,jkl->ikl", np.linalg.inv(A), np.array([X - q[0, 0], Y - q[0, 1]]))
        w = np.array([1 - b[0] - b[1], b[0], b[1]]); inside = (w > -.35).all(0) # a little beyond the edge
        part = np.einsum("ikl,ij->klj", w, data[t])
        spot = img[lo[1]:hi[1], lo[0]:hi[0]]; old = have[lo[1]:hi[1], lo[0]:hi[0]]
        full = (w > -1e-4).all(0); put = inside & (full | ~old)
        spot[put] = part[put]; old |= full
    P, N, H, L = img[..., :3], img[..., 3:6], img[..., 6], img[..., 7]
    flat = P.reshape(-1, 3).astype(np.float64); nz = lambda s, k, st=(1, 1, 1): noise3(flat * st, s, k).reshape(size, size)
    tone = np.array(look["tone"], float) / 255; col = np.ones((size, size, 3)) * tone
    dark = 1 - tone.mean()
    def mix(mask, c, amount=1.0):
        nonlocal col; a = np.clip(mask, 0, 1)[..., None] * amount; col = col * (1 - a) + np.array(c) * a
    red = tone * [1.02, .74, .70]
    eyes = [v[np.unique(FACES["helper-%s-eye" % s][:, :, 0])] for s in "lr"]
    centre = [(e.max(0) + e.min(0)) / 2 for e in eyes]; radius = (eyes[0].max(0) - eyes[0].min(0)).max() / 2
    mouth = v[np.nonzero(lips > .5)[0]].mean(0); face = smoothstep(.0, .5, N[..., 2]) * (P[..., 1] > 1.52)
    blob = lambda c, r: np.exp(-(((P - c) / r) ** 2).sum(-1))
    for s in (1, -1): mix(blob([s * .042, (mouth[1] + centre[0][1]) / 2, mouth[2] - .01], [.022, .020, .04]), red, .35)
    tip = P[P[..., 1] > 1.55]; tip = tip[np.argmax(tip[:, 2])]
    mix(blob(tip, .016), red, .35); mix(blob([.075, HEAD["ear"][1], HEAD["ear"][2]], [.014, .035, .03]) + blob([-.075, HEAD["ear"][1], HEAD["ear"][2]], [.014, .035, .03]), red, .4)
    mix(smoothstep(.62, .75, np.abs(P[..., 0])), red, .16)
    col *= 1 + (.035 * nz(.03, 1) + .025 * nz(.008, 2) + .02 * nz(.0025, 3))[..., None]
    col *= np.clip(1 - np.clip(H, 0, .004) / .004 * .42 + np.clip(-H, 0, .004) / .004 * .08, .45, 1.1)[..., None]
    mix(smoothstep(.42, .72, L), tone * [.86, .56, .54], .75)
    # shade of the beard
    jaw = smoothstep(mouth[1] + .034, mouth[1] + .012, P[..., 1]) * smoothstep(HEAD["ear"][2] - .005, HEAD["ear"][2] + .022, P[..., 2]) * smoothstep(1.53, 1.57, P[..., 1] + .35 * P[..., 2] - .02)
    jaw *= 1 - blob([0, tip[1], tip[2]], [.018, .016, .03])
    cheek = smoothstep(mouth[1] + .010 + .5 * np.abs(P[..., 0]) + .010, mouth[1] - .004 + .5 * np.abs(P[..., 0]), P[..., 1])
    lipfree = 1 - smoothstep(.30, .55, L)
    brow = np.array(look["brow"], float) / 255
    beard = jaw * cheek * lipfree * (.72 + .28 * nz(.002, 7)); mix(beard, brow * .9 + .05, .80 if look["hair"] == "bart" else .34 * look["stubble"])
    # eyebrows, lashes
    for c, s in zip(centre, (1, -1)):
        x = (P[..., 0] - c[0]) * s; arch = c[1] + .0185 + .0060 * smoothstep(-.02, .012, x) - .006 * smoothstep(.014, .034, x)
        thick = .0046 * smoothstep(-.024, -.010, x) * smoothstep(.034, .014, x) + 1e-5
        mix(np.exp(-((P[..., 1] - arch) / thick) ** 2) * (np.abs(x) < .04) * face * (.85 + .15 * nz(.003, 8, (1, .3, 1))), brow, .88)
        near = np.linalg.norm(P - c, axis=-1) / radius
        mix(smoothstep(1.17, 1.05, near) * (P[..., 1] > 1.5), brow * .5, .75)
        mix(smoothstep(1.7, 1.2, near) * (P[..., 1] < c[1]) * (P[..., 1] > 1.5), tone * [.80, .66, .64], .35)
    # scalp
    edge = hairline(P); on_head = (P[..., 1] > 1.50) & (np.abs(P[..., 0]) < .12) & (np.linalg.norm(P - HEAD["ear"] * [0, 1, 1], axis=-1) < .2)
    away = np.abs(P[..., 0]) - np.interp(P[..., 1], [HEAD["ear"][1] - .03, HEAD["ear"][1] + .03], [.074, .074])
    mix(smoothstep(-.010, .008, edge + .003 * nz(.004, 9)) * on_head, brow * 1.02, .9)
    out = np.clip(col, 0, 1)
    # the eye
    Y, X = np.mgrid[0:size, 0:size] / size; d = np.hypot(X - EYE[0], (1 - Y) - EYE[1]) / EYE[2]
    ang = np.arctan2((1 - Y) - EYE[1], X - EYE[0]); iris = np.array([.30, .19, .11]) if dark > .3 or look["brow"][0] < 60 else np.array([.33, .46, .56])
    eye = np.ones((size, size, 3)) * [.90, .87, .85]; eye *= (1 - .25 * smoothstep(.6, 1.0, d))[..., None]
    iris = iris * (1 + .25 * np.sin(ang * 23) * smoothstep(.2, .4, d))[..., None]
    a = smoothstep(.50, .46, d)[..., None]; eye = eye * (1 - a) + iris * (1 - .55 * smoothstep(.38, .48, d))[..., None] * a
    a = smoothstep(.22, .19, d)[..., None]; eye = eye * (1 - a) + .02 * a
    a = smoothstep(.10, .06, np.hypot(X - EYE[0] + .012, (1 - Y) - EYE[1] - .012) / EYE[2])[..., None]; eye = eye * (1 - a) + a
    out[d < 1.25] = eye[d < 1.25]
    # fill the empty ground so that small copies of the picture get no dark seams
    free = ~have & (d >= 1.25)
    _, label = cv2.distanceTransformWithLabels((~have).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    at = np.zeros(label.max() + 1, int); ys, xs = np.nonzero(have); at[label[have]] = ys * size + xs
    out[free] = out.reshape(-1, 3)[at[label[free]]]
    return (out[..., ::-1] * 255).astype(np.uint8)


def boots(level):
    """The shoes with studs of the earlier players sit on the same bones."""
    import struct
    raw = open(REPO + "/assets/players/player_base_%s.glb" % level, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]; j = json.loads(raw[20:20 + n]); blob = raw[28 + n:]
    def acc(i):
        a = j["accessors"][i]; b = j["bufferViews"][a["bufferView"]]
        kind = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]; width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(blob, kind, a["count"] * width, b.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, width)
    prim = [p for p in j["meshes"][0]["primitives"] if "Boots" in j["materials"][p["material"]]["name"]][0]
    names = [j["nodes"][k]["name"] for k in j["skins"][0]["joints"]]; at = prim["attributes"]
    pos = acc(at["POSITION"]).astype(float); W = np.zeros((len(pos), len(BONES)))
    for joints, weights in zip(acc(at["JOINTS_0"]).T, acc(at["WEIGHTS_0"]).T):
        W[np.arange(len(pos)), [BONES.index(names[k]) for k in joints]] += weights
    uv = acc(at["TEXCOORD_0"]) * [1, -1] + [0, 1]
    return dict(v=pos, w=W, uv=uv, n=np.zeros_like(pos), f=acc(prim["indices"]).reshape(-1, 3).astype(int))


TRIANGLES = {"Kopf": 3000, "Haut": 1500, "Trikot": 2300, "Hose": 1100, "Stutzen": 800, "Haare": 1000, "Handschuhe": 900, "Schuhe": 0}
SMOOTH_UV_DOWN = {"Trikot", "Hose", "Stutzen", "Haare"}  # these pictures count from the top


def export(number, look, parts):
    import bpy
    for level, share in LODS.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=REPO + "/assets/players/player_base_%s.glb" % level)
        rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
        for o in [o for o in bpy.data.objects if o.type == "MESH"]: bpy.data.objects.remove(o)
        for a in list(bpy.data.materials): bpy.data.materials.remove(a)
        made = []; total = 0
        for name, m in {**parts, "Schuhe": boots(level)}.items():
            key = np.round(m["v"], 5); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
            f = inv[m["f"]]; good = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2]); f = f[good]; corner = m["f"][good]
            v = m["v"][first] * [1, 1, 1]; me = bpy.data.meshes.new(name)
            me.from_pydata(np.c_[v[:, 0], -v[:, 2], v[:, 1]].tolist(), [], f.tolist())
            uv = m["uv"].copy()
            if name in SMOOTH_UV_DOWN: uv[:, 1] = 1 - uv[:, 1]
            layer = me.uv_layers.new(name="UVMap"); layer.data.foreach_set("uv", uv[corner.ravel()].astype(np.float32).ravel())
            me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); me.update()
            o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
            w = m["w"][first]
            for k, bone in enumerate(BONES):
                has = np.nonzero(w[:, k] > .004)[0]
                if len(has) == 0: continue
                g = o.vertex_groups.new(name=bone)
                for i in has: g.add([int(i)], float(w[i, k]), "REPLACE")
            me.materials.append(bpy.data.materials.new("Figur_" + ("Haut" if name == "Kopf" else name)))
            goal = TRIANGLES[name] * share
            bpy.context.view_layer.objects.active = o; o.select_set(True)
            if goal and len(f) > goal:
                d = o.modifiers.new("d", "DECIMATE"); d.ratio = goal / len(f); bpy.ops.object.modifier_apply(modifier="d")
            total += len(o.data.polygons); o.select_set(False); made.append(o)
        for o in made: o.select_set(True)
        bpy.context.view_layer.objects.active = made[0]; bpy.ops.object.join(); o = made[0]; o.name = "Figur"
        # skin of the head and of the arms share one material
        names = [s.material.name.split(".")[0] for s in o.material_slots]; first = {}
        for i, n in enumerate(names): first.setdefault(n, i)
        for p in o.data.polygons: p.material_index = first[names[p.material_index]]
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.ops.object.material_slot_remove_unused()
        bpy.ops.object.vertex_group_limit_total(limit=4); bpy.ops.object.vertex_group_normalize_all(lock_active=False)
        o.parent = rig; o.modifiers.new("Armature", "ARMATURE").object = rig
        bpy.ops.export_scene.gltf(filepath=OUT + "/figur_%d_%s.glb" % (number, level), export_format="GLB", export_yup=True, export_animations=False, export_skins=True, export_materials="EXPORT", export_normals=True, export_tangents=False)
        print("figur", number, level, total, flush=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for number in ([int(a) for a in sys.argv[3:]] or range(len(LOOKS))):
        look, parts, body, raw = build(number)
        cv2.imwrite(OUT + "/haut_%d.jpg" % number, paint_skin(look, body, raw, posed(raw)[0]), [cv2.IMWRITE_JPEG_QUALITY, 90])
        export(number, look, parts)
