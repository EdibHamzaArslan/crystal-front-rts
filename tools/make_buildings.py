#!/usr/bin/env python3
"""Generates the low-poly building scenes in scenes/buildings/ from primitive meshes.

Each scene: Building root (building.gd) with Hitbox (StaticBody3D, layer 3 "buildings", group
navmesh_source so rebakes carve it out; a box the size of the footprint), Exit (Marker3D in front,
+Z, outside the footprint and its navmesh margin), Dock (refinery only) and Model. Grey concrete
bodies; meshes tagged TEAM join group "team_color" and get the faction color at runtime.
Footprints must match data/buildings/*.tres. Run from the repo root: python3 tools/make_buildings.py
"""
import math

TEAM = "team"
GREY, LIGHT, DARK, STEEL, WHITE = "9a9ea4", "b4b8bd", "2e2f33", "5a5e63", "e6e8ea"
EXIT_GAP = 2.0  # meters in front of the footprint edge (agent radius is 0.75)


def box(sx, sy, sz):
    return ("BoxMesh", {"size": f"Vector3({sx}, {sy}, {sz})"})


def cyl(r_top, r_bot, h, seg=10):
    return ("CylinderMesh", {"top_radius": r_top, "bottom_radius": r_bot, "height": h,
                             "radial_segments": seg, "rings": 1})


def prism(sx, sy, sz):
    return ("PrismMesh", {"size": f"Vector3({sx}, {sy}, {sz})"})


def quad(sx, sy):
    return ("QuadMesh", {"size": f"Vector2({sx}, {sy})"})


# part = (name, mesh, color, (x, y, z), rot_x_deg, rot_y_deg)
def hq(w, d):
    return [
        ("Base", box(w, 2.4, d), GREY, (0, 1.2, 0), 0, 0),
        ("Stripe", box(w + 0.04, 0.35, d + 0.04), TEAM, (0, 2.0, 0), 0, 0),
        ("Block", box(5.0, 1.8, 4.4), LIGHT, (-1.4, 3.3, -0.8), 0, 0),
        ("BlockRoof", box(5.2, 0.3, 4.6), TEAM, (-1.4, 4.35, -0.8), 0, 0),
        ("DishBase", cyl(0.25, 0.35, 0.6), STEEL, (2.8, 2.7, 1.8), 0, 0),
        ("Dish", cyl(1.1, 0.25, 0.4, 12), WHITE, (2.8, 3.2, 1.8), -30, 0),
        ("Antenna", cyl(0.06, 0.08, 3.2, 6), DARK, (3.6, 4.0, -2.6), 0, 0),
        ("Door", quad(2.4, 1.6), DARK, (0, 0.8, d / 2 + 0.01), 0, 0),
    ], 2.4


def power_plant(w, d):
    parts = [
        ("Base", box(w, 1.2, d), GREY, (0, 0.6, 0), 0, 0),
        ("Stripe", box(w + 0.04, 0.3, d + 0.04), TEAM, (0, 1.05, 0), 0, 0),
    ]
    for i, z in enumerate((-1.4, 1.4)):
        parts += [(f"Tower{i}", cyl(1.0, 1.35, 3.4, 12), LIGHT, (0, 2.9, z), 0, 0),
                  (f"TowerTop{i}", cyl(0.92, 0.92, 0.12, 12), DARK, (0, 4.62, z), 0, 0)]
    return parts, 1.2


def barracks(w, d):
    return [
        ("Body", box(w, 2.2, d), GREY, (0, 1.1, 0), 0, 0),
        # PrismMesh's triangle lies in its XY plane; turned 90° about Y so the ridge runs along X.
        ("Roof", prism(d + 0.3, 1.4, w + 0.3), TEAM, (0, 2.9, 0), 0, 90),
        ("Door", quad(1.6, 1.6), DARK, (0, 0.8, d / 2 + 0.01), 0, 0),
        ("Pole", cyl(0.05, 0.05, 2.0, 6), DARK, (w / 2 - 0.4, 4.2, d / 2 - 0.4), 0, 0),
        ("Flag", box(0.9, 0.5, 0.04), TEAM, (w / 2 - 0.85, 4.9, d / 2 - 0.4), 0, 0),
    ], 2.2


def refinery(w, d):
    return [
        ("Body", box(5.0, 2.6, d), GREY, (-1.5, 1.3, 0), 0, 0),
        ("Roof", box(5.1, 0.3, d + 0.1), TEAM, (-1.5, 2.75, 0), 0, 0),
        ("Tank", cyl(1.35, 1.35, 3.2, 12), LIGHT, (2.4, 1.6, -0.9), 0, 0),
        ("TankCap", cyl(1.1, 1.4, 0.35, 12), TEAM, (2.4, 3.37, -0.9), 0, 0),
        ("Pad", box(2.6, 0.15, 2.0), DARK, (2.4, 0.08, 1.9), 0, 0),
        ("Door", quad(2.6, 1.8), DARK, (-1.5, 0.9, d / 2 + 0.01), 0, 0),
    ], 2.6


def war_factory(w, d):
    return [
        ("Body", box(w, 3.0, d), GREY, (0, 1.5, 0), 0, 0),
        ("Roof", box(w + 0.1, 0.3, d + 0.1), TEAM, (0, 3.15, 0), 0, 0),
        ("RoofRaise", box(w - 3.0, 0.5, d - 2.5), LIGHT, (0, 3.55, -0.3), 0, 0),
        ("Stripe", box(w + 0.04, 0.3, d + 0.04), TEAM, (0, 2.3, 0), 0, 0),
        ("Door", quad(4.4, 2.2), DARK, (0, 1.1, d / 2 + 0.01), 0, 0),
    ], 3.0


BUILDINGS = {
    # name: (builder, footprint (x, z), has_dock)
    "hq": (hq, (10, 8), False),
    "power_plant": (power_plant, (5, 6), False),
    "barracks": (barracks, (7, 5), False),
    "refinery": (refinery, (8, 6), True),
    "war_factory": (war_factory, (9, 7), False),
}


def tf(pos, rot_x_deg=0, rot_y_deg=0):
    ax, ay = math.radians(rot_x_deg), math.radians(rot_y_deg)
    cx, sx, cy, sy = math.cos(ax), math.sin(ax), math.cos(ay), math.sin(ay)
    # basis = Ry * Rx, written row by row
    rows = [(cy, sy * sx, sy * cx), (0, cx, -sx), (-sy, cy * sx, cy * cx)]
    # Transform3D takes the basis column by column (x axis, y axis, z axis)
    cols = [rows[r][c] for c in range(3) for r in range(3)]
    return "Transform3D(" + ", ".join(f"{v:.4f}" for v in cols) + f", {pos[0]}, {pos[1]}, {pos[2]})"


def build(name, builder, footprint, has_dock):
    w, d = footprint
    parts, height = builder(w, d)
    subs, nodes, mats, meshes = [], [], {}, {}

    def mat_id(color):
        if color not in mats:
            mid = f"mat_{len(mats)}"
            mats[color] = mid
            rgb = (1, 1, 1) if color == TEAM else tuple(int(color[i:i + 2], 16) / 255 for i in (0, 2, 4))
            subs.append(f'[sub_resource type="StandardMaterial3D" id="{mid}"]\n'
                        f'albedo_color = Color({rgb[0]:.3f}, {rgb[1]:.3f}, {rgb[2]:.3f}, 1)\nroughness = 1.0\n')
        return mats[color]

    def mesh_id(mesh):
        key = repr(mesh)
        if key not in meshes:
            mid = f"mesh_{len(meshes)}"
            meshes[key] = mid
            props = "\n".join(f"{k} = {v}" for k, v in mesh[1].items())
            subs.append(f'[sub_resource type="{mesh[0]}" id="{mid}"]\n{props}\n')
        return meshes[key]

    nodes.append('[node name="Model" type="Node3D" parent="."]\n')
    for pname, mesh, color, pos, rx, ry in parts:
        grp = ' groups=["team_color"]' if color == TEAM else ""
        nodes.append(f'[node name="{pname}" type="MeshInstance3D" parent="Model"{grp}]\n'
                     f'transform = {tf(pos, rx, ry)}\nmesh = SubResource("{mesh_id(mesh)}")\n'
                     f'material_override = SubResource("{mat_id(color)}")\n')
    subs.append(f'[sub_resource type="BoxShape3D" id="hit"]\nsize = Vector3({w}, {height}, {d})\n')
    head = [f'[gd_scene load_steps={len(subs) + 2} format=3]\n',
            '[ext_resource type="Script" path="res://scenes/buildings/building.gd" id="1"]\n']
    front = d / 2 + EXIT_GAP
    root = [f'[node name="{name.title().replace("_", "")}" type="Node3D"]\nscript = ExtResource("1")\n',
            '[node name="Hitbox" type="StaticBody3D" parent="." groups=["navmesh_source"]]\n'
            'collision_layer = 4\ncollision_mask = 0\n',
            f'[node name="Shape" type="CollisionShape3D" parent="Hitbox"]\ntransform = {tf((0, height / 2, 0))}\n'
            'shape = SubResource("hit")\n',
            f'[node name="Exit" type="Marker3D" parent="."]\ntransform = {tf((0, 0, front))}\n']
    if has_dock:
        root.append(f'[node name="Dock" type="Marker3D" parent="."]\ntransform = {tf((2.4, 0, front))}\n')
    open(f"scenes/buildings/{name}.tscn", "w").write("\n".join(head + subs + root + nodes))


if __name__ == "__main__":
    for n, (b, fp, dock) in BUILDINGS.items():
        build(n, b, fp, dock)
        print("wrote scenes/buildings/%s.tscn" % n)
