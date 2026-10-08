"""生成小镇相关的场景文件。

这批场景节点多又重复（十几件道具、一屋子摆件、一镇子房子），
手写 .tscn 既慢又容易写错一个 transform。所以用代码生成，
布局全在下面的数据表里，想挪东西改一行再跑一次就行。

用法：python3 tools/gen_town_scenes.py
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROP_DIR = ROOT / "scenes" / "props"
TOWN_DIR = ROOT / "scenes" / "town"

## Sprite3D 的统一参数：和野外道具一致，1 个美术像素 = 0.022 世界单位。
PIXEL = 0.022


## 道具表：名字、贴图、画布高、占地（宽,深）、要不要碰撞
## 房子不用精灵，直接用 3D 几何体 —— 广告牌会跟着相机转，
## 而房子有明确的正反面，一转就露馅。屋顶颜色见 HOUSES。
HOUSES = {
    "house_red": "0.71, 0.31, 0.25",
    "house_blue": "0.29, 0.38, 0.55",
    "house_green": "0.33, 0.46, 0.30",
}

## 名字、贴图、画布高、占地（宽,深）、要不要碰撞、原点偏移（可选）
PROPS = [
    ("room_wall", "room_wall", 62, (2.8, 0.4), True),
    ("room_wall_window", "room_wall_window", 62, (2.8, 0.4), True),
    ("well", "well", 34, (1.3, 1.3), True),
    ("fence", "fence", 22, (1.3, 0.35), True),
    ("signpost", "signpost", 34, (0.4, 0.4), True),
    ("barrel", "barrel", 20, (0.75, 0.75), True),
    ("crate", "crate", 15, (0.7, 0.6), True),
    ("bed", "bed", 28, (2.0, 1.1), True),
    ("table", "table", 20, (1.4, 0.9), True),
    ("table_candle", "table_candle", 28, (1.4, 0.9), True),
    ("bookshelf", "bookshelf", 42, (1.1, 0.5), True),
    ("rug", "rug", 26, (1.9, 1.1), False),
    ("door_mat", "door_mat", 12, (0.9, 0.55), False),
]


def prop_scene(name, tex, canvas_h, size, solid, pivot=(0.0, 0.0)):
    root_type = "StaticBody3D" if solid else "Node3D"
    height = 1.4
    out = ['[gd_scene load_steps=%d format=3]' % (6 if solid else 5), '']
    out.append('[ext_resource type="Texture2D" path="res://assets/sprites/%s.png" '
               'id="1_tex"]' % tex)
    out.append('[ext_resource type="Texture2D" path="res://assets/sprites/shadow.png" '
               'id="2_shadow_tex"]')
    out.append('')
    shadow_w = round(max(size) * 1.25, 2)
    out.append('[sub_resource type="QuadMesh" id="QuadMesh_shadow"]')
    out.append('size = Vector2(%s, %s)' % (shadow_w, shadow_w))
    out.append('')
    out.append('[sub_resource type="StandardMaterial3D" id="Mat_shadow"]')
    out.append('transparency = 1')
    out.append('shading_mode = 0')
    out.append('cull_mode = 2')
    out.append('albedo_texture = ExtResource("2_shadow_tex")')
    if solid:
        out.append('')
        out.append('[sub_resource type="BoxShape3D" id="BoxShape3D_body"]')
        out.append('size = Vector3(%s, %s, %s)' % (size[0], height, size[1]))
    out.append('')
    out.append('[node name="%s" type="%s"]' % (_pascal(name), root_type))
    if solid:
        out.append('collision_layer = 1')
        out.append('collision_mask = 0')
    out.append('')
    px, pz = pivot
    out.append('[node name="Shadow" type="MeshInstance3D" parent="."]')
    out.append('transform = Transform3D(1, 0, 0, 0, 0, -1, 0, 1, 0, %s, 0.02, %s)'
               % (round(px, 2), round(pz, 2)))
    out.append('mesh = SubResource("QuadMesh_shadow")')
    out.append('material_override = SubResource("Mat_shadow")')
    out.append('')
    out.append('[node name="Sprite" type="Sprite3D" parent="."]')
    out.append('texture_filter = 0')
    out.append('cast_shadow = 0')
    out.append('texture = ExtResource("1_tex")')
    out.append('billboard = 1')
    out.append('alpha_cut = 1')
    out.append('pixel_size = %s' % PIXEL)
    # offset.y = 画布高（贴图高的一半），让脚底正好落在地面
    out.append('offset = Vector2(0, %d)' % canvas_h)
    if solid:
        out.append('')
        out.append('[node name="Body" type="CollisionShape3D" parent="."]')
        out.append('transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)'
                   % (round(px, 2), round(height * 0.5, 2), round(pz, 2)))
        out.append('shape = SubResource("BoxShape3D_body")')
    return "\n".join(out) + "\n"


def _pascal(name):
    return "".join(p.capitalize() for p in name.split("_"))


def transform(x, z, scale=1.0, y=0.0):
    return 'Transform3D(%s, 0, 0, 0, %s, 0, 0, 0, %s, %s, %s, %s)' % (
        scale, scale, scale, round(x, 2), round(y, 2), round(z, 2))


def instance(name, parent, path, x, z, scale=1.0, y=0.0):
    return ['[node name="%s" parent="%s" instance=ExtResource("%s")]' % (name, parent, path),
            'transform = %s' % transform(x, z, scale, y)]


def write(path, lines):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("→", path.relative_to(ROOT))


# ── 场景拼装的小工具 ───────────────────────────────────────────────────


class Scene:
    """攒 .tscn 文本。资源按路径自动编号，省得手写一堆 id。"""

    def __init__(self, script=None):
        self.ext = []          # (id, type, path)
        self.sub = []          # 整段 sub_resource 文本
        self.nodes = []        # 整段 node 文本
        self._ids = {}
        if script:
            self.script_id = self.ext_id("Script", script)
        else:
            self.script_id = None

    def ext_id(self, kind, path):
        key = (kind, path)
        if key in self._ids:
            return self._ids[key]
        rid = "%s_%d" % (kind.lower(), len(self.ext) + 1)
        self._ids[key] = rid
        self.ext.append((rid, kind, path))
        return rid

    def add_sub(self, text):
        self.sub.append(text.strip("\n"))

    def add_node(self, text):
        self.nodes.append(text.strip("\n"))

    def text(self):
        parts = ['[gd_scene load_steps=%d format=3]' % (len(self.ext) + len(self.sub) + 1),
                 '']
        for rid, kind, path in self.ext:
            parts.append('[ext_resource type="%s" path="%s" id="%s"]' % (kind, path, rid))
        if self.sub:
            parts.append('')
            parts.extend(self.sub)
        parts.append('')
        parts.extend(self.nodes)
        return "\n".join(parts) + "\n"


ENV_SUB = """[sub_resource type="Environment" id="Environment_main"]
background_mode = 1
background_color = Color(0.07, 0.08, 0.11, 1)
ambient_light_source = 2
ambient_light_color = Color(0.55, 0.58, 0.72, 1)
ambient_light_energy = 0.45"""


def add_surround(sc, size, color):
    """地板外面再铺一层很暗的大地面。

    不铺的话，地板边缘之外就是环境背景色，看起来像房子浮在虚空里。
    这层没有碰撞，纯粹是"把画面填满"。
    """
    sc.add_sub('[sub_resource type="PlaneMesh" id="PlaneMesh_surround"]\n'
               'size = Vector2(%s, %s)' % (size, size))
    sc.add_sub('[sub_resource type="StandardMaterial3D" id="Mat_surround"]\n'
               'albedo_color = Color(%s, 1)\n'
               'shading_mode = 0' % color)
    sc.add_node("""[node name="Surround" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.06, 0)
mesh = SubResource("PlaneMesh_surround")
material_override = SubResource("Mat_surround")""")


def add_ground(sc, size_x, size_z, tex_path, tile_units, dark=0.0):
    """铺一块地：PlaneMesh + 材质 + 碰撞。tile_units = 一张贴图铺多少米。"""
    tex = sc.ext_id("Texture2D", tex_path)
    sc.add_sub('[sub_resource type="PlaneMesh" id="PlaneMesh_ground"]\n'
               'size = Vector2(%s, %s)' % (size_x, size_z))
    sc.add_sub('[sub_resource type="StandardMaterial3D" id="Mat_ground"]\n'
               'albedo_texture = ExtResource("%s")\n'
               'texture_filter = 0\n'
               'uv1_scale = Vector3(%s, %s, %s)' % (
                   tex, round(size_x / tile_units, 3), round(size_z / tile_units, 3),
                   round(size_x / tile_units, 3)))
    sc.add_sub('[sub_resource type="BoxShape3D" id="BoxShape3D_ground"]\n'
               'size = Vector3(%s, 0.5, %s)' % (size_x, size_z))
    sc.add_node("""[node name="Ground" type="StaticBody3D" parent="."]
collision_layer = 1
collision_mask = 0

[node name="Mesh" type="MeshInstance3D" parent="Ground"]
mesh = SubResource("PlaneMesh_ground")
material_override = SubResource("Mat_ground")

[node name="Collision" type="CollisionShape3D" parent="Ground"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.25, 0)
shape = SubResource("BoxShape3D_ground")""")


def add_boundary(sc, segments, radius, height=3.0):
    """一圈看不见的墙。做法和第一关的竞技场边界一样。"""
    import math
    seg = round(math.tau * radius / segments * 1.25, 3)
    sc.add_sub('[sub_resource type="BoxShape3D" id="BoxShape3D_wall"]\n'
               'size = Vector3(%s, %s, 0.6)' % (seg, height))
    lines = ['[node name="Boundary" type="StaticBody3D" parent="."]',
             'collision_layer = 1', 'collision_mask = 0']
    for i in range(segments):
        a = math.tau * i / segments
        x = round(math.cos(a) * radius, 3)
        z = round(math.sin(a) * radius, 3)
        # 绕 Y 转 -(a + 90°)：盒子长边贴着圆的切线，接缝才合得上
        c = round(math.cos(a + math.pi / 2), 4)
        s_ = round(math.sin(a + math.pi / 2), 4)
        lines.append('')
        lines.append('[node name="Wall%d" type="CollisionShape3D" parent="Boundary"]' % i)
        lines.append('transform = Transform3D(%s, 0, %s, 0, 1, 0, %s, 0, %s, %s, %s, %s)'
                     % (c, s_, -s_, c, x, round(height * 0.5, 2), z))
        lines.append('shape = SubResource("BoxShape3D_wall")')
    sc.add_node("\n".join(lines))


def add_rect_boundary(sc, half_x, half_z, height=3.0, thickness=0.6):
    """围墙。**必须贴着地板的边**。

    之前这里用的是"一圈圆弧"，半径 6.2 比地板的半宽 5.5 还大，
    玩家顺着地板边走出去就踩空了 —— 边界一定要比地板小。
    """
    sc.add_sub('[sub_resource type="BoxShape3D" id="BoxShape3D_wall_x"]\n'
               'size = Vector3(%s, %s, %s)' % (round(half_x * 2 + thickness, 3),
                                               height, thickness))
    sc.add_sub('[sub_resource type="BoxShape3D" id="BoxShape3D_wall_z"]\n'
               'size = Vector3(%s, %s, %s)' % (thickness, height,
                                               round(half_z * 2 + thickness, 3)))
    lines = ['[node name="Boundary" type="StaticBody3D" parent="."]',
             'collision_layer = 1',
             'collision_mask = 0']
    # 名字里的 x / z 是墙的**长边方向**，要和上面两个 BoxShape3D 对上
    walls = (("North", 0.0, -half_z, 'x'), ("South", 0.0, half_z, 'x'),
             ("West", -half_x, 0.0, 'z'), ("East", half_x, 0.0, 'z'))
    for name, x, z, kind in walls:
        lines += ['',
                  '[node name="%s" type="CollisionShape3D" parent="Boundary"]' % name,
                  'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)'
                  % (round(x, 3), round(height * 0.5, 2), round(z, 3)),
                  'shape = SubResource("BoxShape3D_wall_%s")' % kind]
    sc.add_node("\n".join(lines))


PIVOT_BY_PROP = {spec[0]: spec[5] for spec in PROPS if len(spec) > 5}


def add_prop(sc, parent, prop, x, z, y=0.0, scale=1.0, name=None):
    """x / z 传的是**地基中心**。带 pivot 的道具会自己把节点挪到前角。"""
    rid = sc.ext_id("PackedScene", "res://scenes/props/%s.tscn" % prop)
    nm = name or ("%s_%d_%d" % (prop, round(x), round(z))).replace("-", "m")
    px, pz = PIVOT_BY_PROP.get(prop, (0.0, 0.0))
    sc.add_node('[node name="%s" parent="%s" instance=ExtResource("%s")]\n'
                'transform = %s' % (nm, parent, rid,
                                    transform(x - px, z - pz, scale, y)))


def build_room():
    sc = Scene(script="res://scripts/world/room.gd")
    sc.ext_id("Script", "res://scripts/camera/camera_rig.gd")
    sc.ext_id("PackedScene", "res://scenes/player/player.tscn")
    sc.ext_id("PackedScene", "res://scenes/ui/hud.tscn")
    sc.ext_id("PackedScene", "res://scenes/ui/dialogue_box.tscn")
    sc.ext_id("PackedScene", "res://scenes/ui/pause_menu.tscn")
    sc.ext_id("Script", "res://scripts/ui/book_ui.gd")
    door_id = sc.ext_id("Script", "res://scripts/world/door.gd")
    sc.add_sub(ENV_SUB)

    sc.add_node('[node name="Room" type="Node3D"]\nscript = ExtResource("%s")' % sc.script_id)
    # 根节点必须先写出来，之后挂的才都算它的孩子
    add_ground(sc, 12.0, 9.0, "res://assets/sprites/room_floor.png", 2.82)
    # 地板外面垫一层暗地面，免得边缘之外直接是虚空
    add_surround(sc, 60.0, "0.09, 0.07, 0.06")
    sc.add_node("""[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Environment_main")

[node name="Sun" type="DirectionalLight3D" parent="."]
light_energy = 0.85
light_color = Color(1, 0.93, 0.82, 1)

[node name="Props" type="Node3D" parent="."]""")

    # 北墙：一排墙板，z 统一压在 -4.0。
    # 其中一块换成带窗的贴图 —— 窗是画在墙里的，不是单独一个精灵，
    # 不然相机一动窗就会沿着墙滑。
    for i, x in enumerate((-5.6, -2.8, 0.0, 2.8, 5.6)):
        kind = "room_wall_window" if i == 1 else "room_wall"
        add_prop(sc, "Props", kind, x, -4.0, name="Wall%d" % i)

    # 家具。都往中间靠一点：左边那半屏被 HUD 盖着，摆过去就看不见了。
    add_prop(sc, "Props", "bed", -2.4, -2.3)
    add_prop(sc, "Props", "bookshelf", 3.2, -3.4)
    # 桌子连同桌上的蜡烛是一张图，理由同上
    add_prop(sc, "Props", "table_candle", 3.4, 0.8)
    add_prop(sc, "Props", "rug", -0.6, 1.3)
    add_prop(sc, "Props", "door_mat", 0.0, 3.4)

    # 围墙贴着地板边。地板半宽 6 / 半深 4.5，墙收进来一点，
    # 绝不能让墙跑到地板外面 —— 那样玩家顺着地板边就踩空了。
    add_rect_boundary(sc, 5.7, 4.2)

    # 出口：南边那道门口，按 F 去镇上
    sc.add_sub("""[sub_resource type="SphereShape3D" id="SphereShape3D_door"]
radius = 1.4""")
    sc.add_node("""[node name="ExitDoor" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.6, 3.9)
collision_layer = 16
collision_mask = 0
script = ExtResource("%s")
prompt = "推门出去"
target_scene = "res://scenes/town/town.tscn"

[node name="Shape" type="CollisionShape3D" parent="ExitDoor"]
shape = SubResource("SphereShape3D_door")""" % door_id)

    # 屋里把相机转正（yaw = 0）。45° 视角下沿 X 轴排的一列墙，在屏幕上
    # 会画成一条斜着的阶梯；转正之后墙才是一条平整的横带。
    add_player_and_ui(sc, spawn=(0.0, 2.0), distance=19.0, yaw=0.0)
    write(TOWN_DIR / "room.tscn", sc.text().split("\n"))


def add_player_and_ui(sc, spawn, distance, yaw=-45.0):
    player_id = sc.ext_id("PackedScene", "res://scenes/player/player.tscn")
    cam_id = sc.ext_id("Script", "res://scripts/camera/camera_rig.gd")
    hud_id = sc.ext_id("PackedScene", "res://scenes/ui/hud.tscn")
    dlg_id = sc.ext_id("PackedScene", "res://scenes/ui/dialogue_box.tscn")
    pause_id = sc.ext_id("PackedScene", "res://scenes/ui/pause_menu.tscn")
    book_id = sc.ext_id("Script", "res://scripts/ui/book_ui.gd")
    sc.add_node("""[node name="Player" parent="." instance=ExtResource("%s")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, 0, %s)

[node name="CameraRig" type="Node3D" parent="."]
script = ExtResource("%s")
target_path = NodePath("../Player")
yaw = %s
distance = %s

[node name="Camera3D" type="Camera3D" parent="CameraRig"]
current = true
near = 0.3
far = 200.0

[node name="HUD" parent="." instance=ExtResource("%s")]

[node name="DialogueBox" parent="." instance=ExtResource("%s")]

[node name="BookUI" type="CanvasLayer" parent="."]
script = ExtResource("%s")

[node name="PauseMenu" parent="." instance=ExtResource("%s")]"""
        % (player_id, spawn[0], spawn[1], cam_id, yaw, distance, hud_id, dlg_id,
           book_id, pause_id))


def build_town():
    sc = Scene(script="res://scripts/world/town.gd")
    door_id = sc.ext_id("Script", "res://scripts/world/door.gd")
    sc.add_sub(ENV_SUB)

    sc.add_node('[node name="Town" type="Node3D"]\nscript = ExtResource("%s")' % sc.script_id)
    add_ground(sc, 52.0, 42.0, "res://assets/sprites/ground.png", 2.5)
    add_surround(sc, 120.0, "0.08, 0.10, 0.07")
    sc.add_node("""[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Environment_main")

[node name="Sun" type="DirectionalLight3D" parent="."]
light_energy = 1.0
shadow_enabled = true

[node name="Paths" type="Node3D" parent="."]

[node name="Props" type="Node3D" parent="."]""")

    # 土路：门前一条竖的，加一条横的主街
    path_tex = sc.ext_id("Texture2D", "res://assets/sprites/path.png")
    for idx, (x, z, sx, sz) in enumerate((
            (0.0, -3.6, 4.2, 12.0),        # 家门前的路
            (0.0, 4.0, 30.0, 4.2),         # 横穿镇子的主街
            (-15.0, -1.0, 4.2, 12.0),      # 往西的岔路
            (15.0, -1.0, 4.2, 12.0))):     # 往东的岔路
        sc.add_sub('[sub_resource type="PlaneMesh" id="PlaneMesh_path%d"]\n'
                   'size = Vector2(%s, %s)' % (idx, sx, sz))
        sc.add_sub('[sub_resource type="StandardMaterial3D" id="Mat_path%d"]\n'
                   'albedo_texture = ExtResource("%s")\n'
                   'texture_filter = 0\n'
                   'uv1_scale = Vector3(%s, %s, %s)'
                   % (idx, path_tex, round(sx / 2.82, 3), round(sz / 2.82, 3),
                      round(sx / 2.82, 3)))
        sc.add_node('[node name="Path%d" type="MeshInstance3D" parent="Paths"]\n'
                    'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, 0.012, %s)\n'
                    'mesh = SubResource("PlaneMesh_path%d")\n'
                    'material_override = SubResource("Mat_path%d")'
                    % (idx, x, z, idx, idx))

    # 房子：主角家在正北，其余围着主街摆
    add_prop(sc, "Props", "house_red", 0.0, -11.0, name="Home")
    add_prop(sc, "Props", "house_blue", -15.0, -10.0)
    add_prop(sc, "Props", "house_green", 15.0, -10.5)
    add_prop(sc, "Props", "house_blue", -17.0, 10.0)
    add_prop(sc, "Props", "house_green", 16.0, 11.0)

    # 镇中心
    add_prop(sc, "Props", "well", 0.0, 4.0, name="Well")
    add_prop(sc, "Props", "signpost", 4.6, -1.6, name="Sign")
    for i, (x, z) in enumerate(((-7.0, 1.5), (-7.0, 3.0), (7.0, 1.5), (7.0, 3.0))):
        add_prop(sc, "Props", "barrel", x, z, name="Barrel%d" % i)
    for i, (x, z) in enumerate(((-4.0, 6.4), (-2.2, 6.4), (8.2, -3.0))):
        add_prop(sc, "Props", "crate", x, z, name="Crate%d" % i)

    # 栅栏：把主街两侧圈一下
    fence_spots = []
    for i in range(4):
        fence_spots.append((-9.5 + i * 1.35, -3.2))
        fence_spots.append((8.4 + i * 1.35, -3.2))
    for i, (x, z) in enumerate(fence_spots):
        add_prop(sc, "Props", "fence", x, z, name="Fence%d" % i)

    # 外围的树和石头，把镇子围起来
    import math
    trees = []
    for i in range(26):
        a = math.tau * i / 26
        trees.append((math.cos(a) * 24.5, math.sin(a) * 20.0))
    for i, (x, z) in enumerate(trees):
        kind = "tree" if i % 3 else "pine"
        add_prop(sc, "Props", kind, x, z, scale=1.0, name="Tree%d" % i)
    for i in range(10):
        a = math.tau * (i + 0.5) / 10
        add_prop(sc, "Props", "bush",
                 math.cos(a) * 20.0, math.sin(a) * 16.0, name="Bush%d" % i)
    for i in range(6):
        a = math.tau * (i + 0.35) / 6
        add_prop(sc, "Props", "rock",
                 math.cos(a) * 18.0, math.sin(a) * 14.5, name="Rock%d" % i)

    # 同样贴住地板边：地板 52x42，半宽 26 / 半深 21，墙收进来一点
    add_rect_boundary(sc, 24.5, 19.5)

    # 家门：站在门口按 F 回房间
    sc.add_sub("""[sub_resource type="SphereShape3D" id="SphereShape3D_home"]
radius = 1.8""")
    sc.add_node("""[node name="HomeDoor" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 1.8, 0.8, -7.2)
collision_layer = 16
collision_mask = 0
script = ExtResource("%s")
prompt = "回屋里"
target_scene = "res://scenes/town/room.tscn"

[node name="Shape" type="CollisionShape3D" parent="HomeDoor"]
shape = SubResource("SphereShape3D_home")""" % door_id)

    add_player_and_ui(sc, spawn=(0.0, -5.6), distance=21.0)
    write(TOWN_DIR / "town.tscn", sc.text().split("\n"))


def house_scene(name, roof_color):
    """房子场景：一个 StaticBody3D + 脚本，几何体由脚本在 _ready 里搭。"""
    return """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/props/town_house.gd" id="1_house"]

[node name="%s" type="StaticBody3D"]
collision_layer = 1
collision_mask = 0
script = ExtResource("1_house")
roof_color = Color(%s, 1)
""" % (_pascal(name), roof_color)


def main() -> None:
    for name, roof_color in HOUSES.items():
        write(PROP_DIR / ("%s.tscn" % name), house_scene(name, roof_color).split("\n"))
    for spec in PROPS:
        name, tex, canvas_h, size, solid = spec[:5]
        pivot = spec[5] if len(spec) > 5 else (0.0, 0.0)
        write(PROP_DIR / ("%s.tscn" % name),
              prop_scene(name, tex, canvas_h, size, solid, pivot).split("\n"))
    build_room()
    build_town()
    print("done")


if __name__ == "__main__":
    main()
