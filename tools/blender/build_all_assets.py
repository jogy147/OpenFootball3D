#!/usr/bin/env python3
"""
Master build script for the OpenFootball3D Blender 5.0.1 asset pipeline.
Runs all four procedural asset generators in headless Blender and merges
their manifests into assets/asset_manifest.json.
"""

import json
import os
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BLENDER = os.environ.get("BLENDER_BIN", "blender")

GENERATORS = [
    ("Pitch, Goals, Flags & Ball", "tools/blender/generate_pitch_assets.py", "assets/pitch/manifest_pitch.json"),
    ("Modular Stadiums & Arena Props", "tools/blender/generate_stadium_assets.py", "assets/stadium/manifest_stadium.json"),
    ("Rigged Players & Kit Variants", "tools/blender/generate_player_assets.py", "assets/players/manifest_players.json"),
    ("18-Clip Football Animation Library", "tools/blender/generate_animations.py", "assets/animations/manifest_animations.json"),
]


def main():
    t0 = time.time()
    merged = {}
    for label, script_rel, manifest_rel in GENERATORS:
        script_path = os.path.join(ROOT, script_rel)
        print(f"\n=== Running: {label} ({script_rel}) ===")
        res = subprocess.run([BLENDER, "-b", "--python", script_path], cwd=ROOT)
        if res.returncode != 0:
            print(f"[ERROR] Generator failed: {script_rel} (exit {res.returncode})", file=sys.stderr)
            sys.exit(res.returncode)
        mpath = os.path.join(ROOT, manifest_rel)
        if os.path.exists(mpath):
            with open(mpath, "r", encoding="utf-8") as f:
                merged.update(json.load(f))

    out_manifest = os.path.join(ROOT, "assets", "asset_manifest.json")
    with open(out_manifest, "w", encoding="utf-8") as f:
        json.dump(merged, f, indent=2, sort_keys=True)
    print(f"\n=== ALL GENERATORS COMPLETE in {time.time() - t0:.1f}s ({len(merged)} GLB assets indexed) ===")


if __name__ == "__main__":
    main()
