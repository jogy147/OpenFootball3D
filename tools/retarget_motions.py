"""Brings motions of Mesh2Motion (CC0) onto FootballPlayerRig.
1. unpack the clips to JSON (rest-pose included)  2. python3 tools/retarget_motions.py <in.json> <repository> <out.json>
3. godot --headless -s tools/store_motions.gd -- <out.json>   writes assets/animations/bewegungen.res"""
import json, struct, sys
import numpy as np
from scipy.spatial.transform import Rotation as Rot, Slerp
SRC = json.load(open(sys.argv[1])); FPS = 30
# clip in the game: (source, loop)
CLIPS = {"idle": ("idle-subtle", 1), "walk": ("walk", 1), "jog": ("jog", 1), "sprint": ("sprint", 1), "run_back": ("walk-backwards", 1),
         "strafe_left": ("strafe-left", 1), "strafe_right": ("strafe-right", 1), "celebrate_backflip": ("backflip", 0), "celebrate_victory": ("victory", 0),
         "celebrate_pump": ("victory-fist-pump", 0), "celebrate_cheer": ("cheer-two-arms", 1), "celebrate_dance": ("dance-arm-pump", 1),
         "celebrate_charleston": ("dance-charleston", 1), "clap": ("clapping", 1), "tired": ("tired-hunched", 1), "protest": ("reject", 0), "angry": ("angry", 1)}
MAP = {"Hips": "pelvis", "Spine": "spine_01", "Spine1": "spine_02", "Chest": "spine_03", "Neck": "neck_01", "Head": "head"}
for a, b in (("L", "l"), ("R", "r")):
    MAP.update({"Shoulder_" + a: "clavicle_" + b, "UpperArm_" + a: "upperarm_" + b, "ForeArm_" + a: "lowerarm_" + b, "Hand_" + a: "hand_" + b,
                "UpperLeg_" + a: "thigh_" + b, "LowerLeg_" + a: "calf_" + b, "Foot_" + a: "foot_" + b, "Toe_" + a: "ball_" + b})
NEXT = {"UpperArm": "ForeArm", "ForeArm": "Hand", "UpperLeg": "LowerLeg", "LowerLeg": "Foot", "Foot": "Toe"}

raw = open(sys.argv[2] + "/assets/players/player_base_high.glb", "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; J = json.loads(raw[20:20 + n])["nodes"]
parent = {J[c]["name"]: x["name"] for x in J for c in x.get("children", [])}
order = ["Root", "Hips", "Spine", "Spine1", "Chest", "Neck", "Head"] + [b + s for s in ("_L", "_R") for b in ("Shoulder", "UpperArm", "ForeArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toe")]
loc = {x["name"]: (np.array(x.get("translation", [0, 0, 0]), float), Rot.from_quat(x.get("rotation", [0, 0, 0, 1]))) for x in J}


def ours(local, root=None):
    P, R = {}, {}
    for b in order:
        t, r = loc[b][0], local.get(b, loc[b][1])
        if b == "Hips" and root is not None: t = root
        if b == "Root": P[b], R[b] = t, r
        else: P[b] = P[parent[b]] + R[parent[b]].apply(t); R[b] = R[parent[b]] * r
    return P, R


REST_P, REST_R = ours({})


def source(clip, times):
    c = SRC[clip]; nodes = {x["n"]: x for x in c["nodes"]}; N = len(times); T, Q = {}, {}
    for name, x in nodes.items(): T[name] = np.tile(np.array(x["t"], float), (N, 1)); Q[name] = Rot.from_quat(np.tile(x["r"], (N, 1)))
    for ch in c["ch"]:
        t = np.array(ch["t"]); v = np.array(ch["v"], float); at = np.clip(times, t[0], t[-1])
        if ch["k"] == "translation": T[ch["n"]] = np.stack([np.interp(at, t, v[:, k]) for k in range(3)], 1) if len(t) > 1 else np.tile(v[0], (N, 1))
        elif ch["k"] == "rotation": Q[ch["n"]] = Slerp(t, Rot.from_quat(v))(at) if len(t) > 1 else Rot.from_quat(np.tile(v[0], (N, 1)))
    P, R = {}, {}
    def walk(name):
        if name in P: return
        p = nodes[name]["p"]
        if p is None: P[name], R[name] = T[name], Q[name]; return
        walk(p); P[name] = P[p] + R[p].apply(T[name] * np.array(nodes[p]["s"])); R[name] = R[p] * Q[name]
    for name in nodes: walk(name)
    return P, R


RP, RR = source("rest-pose", np.array([0.0]))
print("source forward", (RP["ball_l"] - RP["foot_l"])[0].round(2), "left", RP["hand_l"][0].round(2), "pelvis", RP["pelvis"][0].round(2))
size = (REST_P["Hips"][1] - REST_P["Foot_L"][1]) / (RP["pelvis"][0, 1] - RP["foot_l"][0, 1])
turn = {}
for b in MAP:
    core, side = (b[:-2], b[-2:]) if b[-2:] in ("_L", "_R") else (b, "")
    if core in NEXT:
        a = REST_P[NEXT[core] + side] - REST_P[b]; q = (RP[MAP[NEXT[core] + side]] - RP[MAP[b]])[0]
        a, q = a / np.linalg.norm(a), q / np.linalg.norm(q); x = np.cross(a, q); s = np.linalg.norm(x)
        turn[b] = Rot.from_rotvec(x / max(s, 1e-9) * np.arctan2(s, a @ q))
    elif core in ("Hand", "Toe"): turn[b] = turn[("ForeArm" if core == "Hand" else "Foot") + side]
    else: turn[b] = Rot.identity()
out = {}
for clip, (name, loop) in CLIPS.items():
    length = max(c["t"][-1] for c in SRC[name]["ch"]); N = int(round(length * FPS)) + 1; times = np.linspace(0, length, N)
    P, R = source(name, times); world = {b: R[s] * RR[s][0].inv() * turn[b] * REST_R[b] for b, s in MAP.items()}
    move = (P["pelvis"] - RP["pelvis"][0]) * size
    if loop: # on the spot
        move -= np.outer(np.linspace(0, 1, N), (move[-1] - move[0]) * [1, 0, 1]); move[:, [0, 2]] -= move[:, [0, 2]].mean(0)
    local = {"Root": [loc["Root"][1]] * N}; hips = np.zeros((N, 3)); feet = np.zeros((N, 4, 3))
    for b in order[1:]:
        up = world.get(parent[b]) ; local[b] = (up.inv() * world[b]) if up is not None else REST_R[parent[b]].inv() * world[b]
    for i in range(N):
        at = REST_P["Hips"] + move[i]; hips[i] = REST_R["Root"].inv().apply(at - REST_P["Root"])
        p, _ = ours({b: local[b][i] for b in order[1:]}, hips[i]); feet[i] = [p["Foot_L"], p["Foot_R"], p["Toe_L"], p["Toe_R"]]
    ground = min((feet[:, :2, 1]).min() - REST_P["Foot_L"][1], (feet[:, 2:, 1]).min() - REST_P["Toe_L"][1])
    hips -= REST_R["Root"].inv().apply([0, ground, 0])
    # speed over the ground while a foot stands
    v = np.gradient(feet[:, 2:], times, axis=0); low = feet[:, 2:, 1] < feet[:, 2:, 1].min() + .02
    speed = np.median(np.linalg.norm(v[..., [0, 2]], axis=-1)[low])
    print("%-22s %.2f s  ground %+.3f  speed %.2f" % (clip, length, ground, speed))
    out[clip] = {"length": length, "loop": loop, "times": times.round(4).tolist(), "hips": hips.round(5).tolist(), "bones": {b: local[b].as_quat().round(5).tolist() for b in order[1:]}}
json.dump(out, open(sys.argv[3], "w"))
