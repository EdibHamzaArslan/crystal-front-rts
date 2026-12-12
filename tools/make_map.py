#!/usr/bin/env python3
"""Generates scenes/map/map01.tscn. Every obstacle, ore field and road is emitted together
with its mirror through the origin, so the map is point-symmetric by construction.

Run from the repo root:  python3 tools/make_map.py
"""
import math

TREES, ROCKS, POND, RIDGE = 0, 1, 2, 3

# (kind, x, z, size_x, size_z) for the player's half; the mirror (-x, -z) is added automatically.
OBSTACLES = [
    (TREES, -72, 10, 8, 14),
    (TREES, -35, 30, 7, 6),
    (TREES, -52, -10, 10, 8),
    (TREES, -12, 48, 7, 7),
    (TREES, -62, -62, 12, 10),
    (ROCKS, -14, 32, 5, 4),
    (ROCKS, -75, -45, 5, 6),
    (ROCKS, -30, -8, 4, 4),
    (RIDGE, -40, -30, 22, 4),
    (POND, 0, 0, 10, 10),  # sits on the origin, so it is its own mirror
]
# (x, z, amount): home field next to the player base, contested field in the middle.
ORE = [(-38, 64, 10000), (-22, -18, 15000)]
# Decorative dirt roads as polylines (mirrored too): two middle routes around the pond, one flank.
ROADS = [
    [(-48, 48), (-18, 10), (4, -14), (48, -48)],
    [(-60, 40), (-66, -30), (-30, -66), (42, -62)],
]
BASE_PAD = 26.0


def mirrored(items, key):
    out = []
    for it in items:
        out.append(it)
        m = key(it)
        if m != it:
            out.append(m)
    return out


def main():
    obstacles = mirrored(OBSTACLES, lambda o: (o[0], -o[1], -o[2], o[3], o[4]))
    ore = mirrored(ORE, lambda o: (-o[0], -o[1], o[2]))
    roads = mirrored(ROADS, lambda r: [(-x, -z) for x, z in r])

    L = ['[gd_scene load_steps=12 format=3]', '',
         '[ext_resource type="Script" path="res://scenes/map/game_map.gd" id="1"]',
         '[ext_resource type="Script" path="res://scenes/map/obstacle.gd" id="2"]',
         '[ext_resource type="PackedScene" path="res://scenes/ore/ore_field.tscn" id="3"]', '',
         '[sub_resource type="NavigationMesh" id="nav"]', 'resource_local_to_scene = true',
         'geometry_parsed_geometry_type = 1',
         'geometry_source_geometry_mode = 1',
         'geometry_source_group_name = &"navmesh_source"',
         'cell_size = 0.25', 'cell_height = 0.25', 'agent_radius = 0.75',
         'region_min_size = 40.0',  # drops walkable islands on top of obstacles (and later buildings)
         '',
         '[sub_resource type="BoxShape3D" id="ground_shape"]', 'size = Vector3(160, 2, 160)', '',
         '[sub_resource type="StandardMaterial3D" id="grass"]', 'albedo_color = Color(0.33, 0.55, 0.22, 1)', 'roughness = 1.0', '',
         '[sub_resource type="PlaneMesh" id="ground_mesh"]', 'material = SubResource("grass")', 'size = Vector2(240, 240)', '',
         '[sub_resource type="StandardMaterial3D" id="dirt"]', 'albedo_color = Color(0.55, 0.43, 0.27, 1)', 'roughness = 1.0', '',
         '[sub_resource type="PlaneMesh" id="road_mesh"]', 'material = SubResource("dirt")', 'size = Vector2(1, 1)', '',
         '[sub_resource type="StandardMaterial3D" id="pad"]', 'albedo_color = Color(0.62, 0.53, 0.38, 1)', 'roughness = 1.0', '',
         '[sub_resource type="PlaneMesh" id="pad_mesh"]', 'material = SubResource("pad")', f'size = Vector2({BASE_PAD}, {BASE_PAD})', '',
         '[sub_resource type="StandardMaterial3D" id="edge"]', 'albedo_color = Color(0.26, 0.42, 0.18, 1)', 'roughness = 1.0', '',
         '[sub_resource type="PlaneMesh" id="edge_mesh"]', 'material = SubResource("edge")', 'size = Vector2(240, 240)', '',
         '[node name="Map01" type="Node3D"]', 'script = ExtResource("1")', '',
         '[node name="NavRegion" type="NavigationRegion3D" parent="."]', 'navigation_mesh = SubResource("nav")', '',
         '[node name="Ground" type="StaticBody3D" parent="NavRegion" groups=["navmesh_source"]]', 'collision_mask = 0', '',
         '[node name="Shape" type="CollisionShape3D" parent="NavRegion/Ground"]',
         'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -1, 0)', 'shape = SubResource("ground_shape")', '',
         '[node name="Grass" type="MeshInstance3D" parent="NavRegion/Ground"]', 'mesh = SubResource("ground_mesh")', '',
         '[node name="Outside" type="MeshInstance3D" parent="NavRegion/Ground"]',
         'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.05, 0)', 'mesh = SubResource("edge_mesh")', '',
         '[node name="Obstacles" type="Node3D" parent="NavRegion"]', '']
    names = {TREES: "Trees", ROCKS: "Rocks", POND: "Pond", RIDGE: "Ridge"}
    for i, (kind, x, z, sx, sz) in enumerate(obstacles):
        L += [f'[node name="{names[kind]}{i}" type="StaticBody3D" parent="NavRegion/Obstacles"]',
              f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})',
              'script = ExtResource("2")', f'kind = {kind}', f'size = Vector2({sx}, {sz})', f'seed = {i // 2 + 1}', '']
    L += ['[node name="OreFields" type="Node3D" parent="."]', '']
    for i, (x, z, amount) in enumerate(ore):
        L += [f'[node name="Ore{i}" parent="OreFields" instance=ExtResource("3")]',
              f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})', f'amount = {amount}', '']
    L += ['[node name="Decor" type="Node3D" parent="."]', '']
    for side, (x, z) in enumerate([(-55, 55), (55, -55)]):
        L += [f'[node name="BasePad{side}" type="MeshInstance3D" parent="Decor"]',
              f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0.015, {z})', 'mesh = SubResource("pad_mesh")', '']
    n = 0
    for road in roads:
        for (x0, z0), (x1, z1) in zip(road, road[1:]):
            dx, dz = x1 - x0, z1 - z0
            length = math.hypot(dx, dz) + 4.0  # overlap at joints
            yaw = math.atan2(-dz, dx)  # rotate the local X axis onto the segment
            c, s = math.cos(yaw), math.sin(yaw)
            w = 4.5
            # basis = rotation_y(yaw) * scale(length, 1, w), written row by row as .tscn expects
            L += [f'[node name="Road{n}" type="MeshInstance3D" parent="Decor"]',
                  f'transform = Transform3D({c*length:.4f}, 0, {s*w:.4f}, 0, 1, 0, {-s*length:.4f}, 0, {c*w:.4f}, '
                  f'{(x0+x1)/2:.3f}, 0.01, {(z0+z1)/2:.3f})', 'mesh = SubResource("road_mesh")', '']
            n += 1
    open("scenes/map/map01.tscn", "w").write("\n".join(L))
    print(f"wrote scenes/map/map01.tscn: {len(obstacles)} obstacles, {len(ore)} ore fields, {n} road segments")


if __name__ == "__main__":
    main()
