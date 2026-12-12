#!/usr/bin/env python3
"""Generates the low-poly unit scenes in scenes/units/ from primitive meshes.

Each scene: Unit root (unit.gd) with Agent (NavigationAgent3D), Hitbox (layer 2), Muzzle,
and ModelAzure / ModelCrimson. Meshes tagged TEAM join group "team_color" and get the
faction color at runtime. Forward is -Z. Run from the repo root: python3 tools/make_units.py
"""
import math

TEAM = "team"
GREY, DARK, STEEL, OLIVE, SKIN = "8c9096", "2e2f33", "4a4d52", "5d6447", "c99f7d"


def box(sx, sy, sz):
    return ("BoxMesh", {"size": f"Vector3({sx}, {sy}, {sz})"})


def cyl(r_top, r_bot, h, seg=8):
    return ("CylinderMesh", {"top_radius": r_top, "bottom_radius": r_bot, "height": h,
                             "radial_segments": seg, "rings": 1})


# part = (name, mesh, color, (x, y, z), rot_x_deg, parent_relative_to_model or "")
def tank(crimson):
    w = 1.2 if crimson else 0.95  # half width of the tread centers
    parts = [
        ("TreadL", box(0.6 if crimson else 0.5, 0.55, 3.0), DARK, (-w, 0.28, 0), 0, ""),
        ("TreadR", box(0.6 if crimson else 0.5, 0.55, 3.0), DARK, (w, 0.28, 0), 0, ""),
        ("Hull", box(2.0 if crimson else 1.5, 0.55, 2.8 if crimson else 2.6), GREY, (0, 0.62, 0), 0, ""),
        ("Stripe", box(2.02 if crimson else 1.52, 0.12, 0.6), TEAM, (0, 0.8, 0.8), 0, ""),
        ("Turret/Body", box(1.4 if crimson else 1.0, 0.45, 1.3 if crimson else 1.1), TEAM, (0, 0.22, 0.1), 0, "Turret"),
    ]
    if crimson:
        parts += [("Turret/BarrelL", cyl(0.08, 0.08, 1.7, 6), STEEL, (-0.2, 0.25, -1.3), 90, "Turret"),
                  ("Turret/BarrelR", cyl(0.08, 0.08, 1.7, 6), STEEL, (0.2, 0.25, -1.3), 90, "Turret")]
    else:
        parts += [("Turret/Barrel", cyl(0.09, 0.09, 1.9, 6), STEEL, (0, 0.24, -1.4), 90, "Turret")]
    return parts, {"Turret": (0, 0.88, 0)}


def soldier(crimson, rocket):
    helmet = box(0.36, 0.34, 0.36) if crimson else box(0.32, 0.2, 0.32)
    parts = [
        ("Legs", box(0.3, 0.45, 0.2), DARK, (0, 0.23, 0), 0, ""),
        ("Body", cyl(0.2, 0.24, 0.6, 6), TEAM, (0, 0.75, 0), 0, ""),
        ("Head", box(0.22, 0.22, 0.22), SKIN, (0, 1.15, 0), 0, ""),
        ("Helmet", helmet, OLIVE if not crimson else STEEL, (0, 1.32 if crimson else 1.28, 0), 0, ""),
    ]
    if rocket:
        parts += [("Launcher", cyl(0.1, 0.1, 1.0, 6), OLIVE, (0.24, 1.05, -0.05), 90, "")]
    else:
        parts += [("Rifle", box(0.07, 0.08, 0.7), DARK, (0.2, 0.85, -0.3), 0, "")]
    return parts, {}


UNITS = {
    # name: (builder, radius, height, muzzle)
    "soldier": (lambda c: soldier(c, False), 0.4, 1.5, (0.2, 0.85, -0.7)),
    "rocket_soldier": (lambda c: soldier(c, True), 0.4, 1.5, (0.24, 1.05, -0.6)),
    "tank": (tank, 1.3, 1.4, (0, 1.12, -2.3)),
}


def tf(pos, rot_x_deg=0):
    a = math.radians(rot_x_deg)
    c, s = math.cos(a), math.sin(a)
    # rotation about X, written row by row: [[1,0,0],[0,c,-s],[0,s,c]]
    return f"Transform3D(1, 0, 0, 0, {c:.4f}, {-s:.4f}, 0, {s:.4f}, {c:.4f}, {pos[0]}, {pos[1]}, {pos[2]})"


def build(name, builder, radius, height, muzzle):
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

    for model, crimson in (("ModelAzure", False), ("ModelCrimson", True)):
        parts, groups = builder(crimson)
        nodes.append(f'[node name="{model}" type="Node3D" parent="."]\n' + ("visible = false\n" if crimson else ""))
        for g, pos in groups.items():
            nodes.append(f'[node name="{g}" type="Node3D" parent="{model}"]\ntransform = {tf(pos)}\n')
        for pname, mesh, color, pos, rot, parent in parts:
            leaf = pname.split("/")[-1]
            par = f"{model}/{parent}" if parent else model
            grp = ' groups=["team_color"]' if color == TEAM else ""
            nodes.append(f'[node name="{leaf}" type="MeshInstance3D" parent="{par}"{grp}]\n'
                         f'transform = {tf(pos, rot)}\nmesh = SubResource("{mesh_id(mesh)}")\n'
                         f'material_override = SubResource("{mat_id(color)}")\n')
    subs.append(f'[sub_resource type="CylinderShape3D" id="hit"]\nradius = {radius}\nheight = {height}\n')
    head = [f'[gd_scene load_steps={len(subs) + 2} format=3]\n',
            '[ext_resource type="Script" path="res://scenes/units/unit.gd" id="1"]\n']
    root = [f'[node name="{name.title().replace("_", "")}" type="Node3D"]\nscript = ExtResource("1")\nradius = {radius}\n',
            '[node name="Agent" type="NavigationAgent3D" parent="."]\n'
            f'path_desired_distance = 0.5\ntarget_desired_distance = 0.3\npath_height_offset = 0.5\nheight = {height}\n'
            f'radius = {radius}\navoidance_enabled = true\nneighbor_distance = 8.0\nmax_neighbors = 8\n'
            'time_horizon_agents = 0.5\n',
            '[node name="Hitbox" type="StaticBody3D" parent="."]\ncollision_layer = 2\ncollision_mask = 0\n',
            f'[node name="Shape" type="CollisionShape3D" parent="Hitbox"]\ntransform = {tf((0, height / 2, 0))}\n'
            'shape = SubResource("hit")\n',
            f'[node name="Muzzle" type="Marker3D" parent="."]\ntransform = {tf(muzzle)}\n']
    open(f"scenes/units/{name}.tscn", "w").write("\n".join(head + subs + root + nodes))


if __name__ == "__main__":
    for n, (b, r, h, m) in UNITS.items():
        build(n, b, r, h, m)
        print("wrote scenes/units/%s.tscn" % n)
