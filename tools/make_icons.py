"""Draw the sidebar button icons (96x64 PNG per faction) with the mockup's 2D sprite functions.

Run from the project root: python3 tools/make_icons.py
Writes assets/icons/{azure,crimson}/<id>.png.
"""
import os
import sys

from PIL import Image

sys.dont_write_bytecode = True  # keep tools/ free of __pycache__
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mockup_art as art  # noqa: E402
from mockup_art import Canvas, building2d, harvester2d, soldier2d, tank2d, textured  # noqa: E402

W, H = 96, 64
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TEAMS = {"azure": (art.BLUE, art.BLUE_D), "crimson": (art.RED, art.RED_D)}
K = 1.2  # icons are a bit taller than the mockup's 100x50 tiles


def draw(c, kind, team):
    if kind == "power_plant":
        building2d(c, -18 * K, -22 * K, 36 * K, 44 * K, team, "power")
    elif kind == "barracks":
        building2d(c, -26 * K, -14 * K, 50 * K, 34 * K, team, "barracks")
    elif kind == "refinery":
        building2d(c, -30 * K, -19 * K, 58 * K, 38 * K, team, "refinery")
    elif kind == "war_factory":
        building2d(c, -32 * K, -20 * K, 62 * K, 40 * K, team, "factory")
    elif kind == "soldier":
        soldier2d(c, 0, 0, -0.6, team, s=2.8)
    elif kind == "rocket_soldier":
        soldier2d(c, 0, 0, -0.6, team, rocket=True, s=2.8)
    elif kind == "tank":
        tank2d(c, -4, 2, -0.5, team, s=1.7)
    elif kind == "harvester":
        harvester2d(c, 0, 0, -0.4, team, s=1.45)


def icon(kind, team):
    s = art.S
    img = textured((W * s, H * s), (72, 108, 60), (92, 128, 74), blotch=6 * s, sigma=30).convert("RGBA")
    draw(Canvas(img, W / 2, H / 2), kind, team)
    return img.resize((W, H), Image.LANCZOS)


def main():
    kinds = ["power_plant", "barracks", "refinery", "war_factory", "soldier", "rocket_soldier", "tank", "harvester"]
    for faction, team in TEAMS.items():
        out = os.path.join(ROOT, "assets", "icons", faction)
        os.makedirs(out, exist_ok=True)
        for kind in kinds:
            path = os.path.join(out, kind + ".png")
            icon(kind, team).save(path)
            print("wrote", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
