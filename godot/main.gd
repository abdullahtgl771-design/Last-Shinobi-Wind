# ============================================================
#  SAMURAI OPEN WORLD (Godot 4.3)
#  REAL 3D model assets (CC0) downloaded at runtime + cached,
#  primitive fallback if offline. Golden-hour teal/orange art.
#  Genshin-style structure: party swap, skill+burst, stamina,
#  glide/climb/swim, minimap, quests, chests, waypoints.
# ============================================================
extends Node3D

const WORLD := 290.0
const WATER_Y := 0.25
const GRAV := 22.0

var rng := RandomNumberGenerator.new()
var time := 0.0
var day_t := 0.40  # start near golden hour
var weather := 0
var weather_t := 55.0

var heroes: Array = []
var active := 0
var p_pos := Vector3(0, 0, 76)
var p_vel := Vector3.ZERO
var p_yaw := PI
var vy := 0.0
var grounded := true
var gliding := false
var climbing := false
var swimming := false
var stamina := 100.0
var energy := 35.0
var mora := 0
var gems := 0
var kills := 0
var chests_opened := 0
var quest := 0
var dead := false
var dead_t := 0.0
var sprinting := false
var sprint_held := false
var jump_held := false
var atk_step := 0
var atk_t := 0.0
var atk_cd := 0.0
var hurt_t := 0.0
var shake := 0.0
var swap_flash := 0.0
var zone_name := ""
var zone_t := 0.0
var dialog_t := 0.0
var run_phase := 0.0

var cam_yaw := PI
var cam_pitch := 0.34
var cam_dist := 8.5
var camera: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var hemi: WorldEnvironment

var enemies: Array = []
var npcs: Array = []
var chests: Array = []
var shrines: Array = []
var colliders: Array = []
var projectiles: Array = []
var floaters: Array = []
var rings: Array = []
var orbs: Array = []
var clouds: Array = []
var birds: Array = []
var rain: GPUParticles3D
var waterfall_mats: Array = []
var boss = null
var near_interact = null

var joy_id := -1
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO
var cam_touch_id := -1
var touches := {}
var pinch_dist := 0.0
var mouse_drag := false
var paused_game := false

var ui := {}
var mat_cache := {}
var tex_cache := {}

# ---------- real CC0 model assets (runtime download + cache) ----------
# Characters: KayKit Adventurers by Kay Lousberg (CC0 1.0)
# Buildings/trees: Mint free library (CC0 1.0)
const KAYKIT := "https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/Characters/gltf/"
const KAYKIT_CDN := "https://cdn.jsdelivr.net/gh/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0@672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/Characters/gltf/"
const MINT := "https://mint.gg/free-3d-models/download/"
const ASSETS := {
    "knight": {"file": "Knight.glb", "urls": [KAYKIT + "Knight.glb", KAYKIT_CDN + "Knight.glb"], "label": "Ren (samurai knight)"},
    "rogue": {"file": "Rogue_Hooded.glb", "urls": [KAYKIT + "Rogue_Hooded.glb", KAYKIT_CDN + "Rogue_Hooded.glb"], "label": "Yuna (hooded rogue)"},
    "barbarian": {"file": "Barbarian.glb", "urls": [KAYKIT + "Barbarian.glb", KAYKIT_CDN + "Barbarian.glb"], "label": "Oni / bandits"},
    "torii": {"file": "red-japanese-torii-gate.glb", "urls": [MINT + "red-japanese-torii-gate.glb"], "label": "Torii gates"},
    "house": {"file": "japanese-wooden-house.glb", "urls": [MINT + "japanese-wooden-house.glb"], "label": "Village houses"},
    "castle": {"file": "japanese-castle.glb", "urls": [MINT + "japanese-castle.glb"], "label": "Castle keep"},
    "pagoda": {"file": "chinese-pagoda.glb", "urls": [MINT + "chinese-pagoda.glb"], "label": "Pagoda"},
    "sakura_tree": {"file": "cherry-blossom-tree.glb", "urls": [MINT + "cherry-blossom-tree.glb"], "label": "Sakura trees"},
}
# mint models are normalised: bounds approx x[-0.96,0.96] y[-0.77,0.77] (house/torii),
# castle x[-0.69,0.69] y[-0.94,0.93], pagoda x[-0.34,0.34] y[-0.96,0.93], tree x[-0.84,0.84] y[-0.94,0.94]
const ASSET_BOUNDS := {
    "torii": Vector3(1.9, 1.54, 0.28), "house": Vector3(1.92, 1.52, 1.82),
    "castle": Vector3(1.38, 1.87, 1.46), "pagoda": Vector3(0.68, 1.89, 0.68),
    "sakura_tree": Vector3(1.68, 1.88, 1.64),
}
var asset_templates := {}   # key -> Node3D template (not in tree)
var asset_done := 0
var asset_total := 0
var load_t := 0.0
var load_layer: CanvasLayer
var load_label: Label
var load_bar_fg: ColorRect
var model_slots: Array = []  # {type,pos,yaw,size:Vector3,prim:Node3D,applied:bool}
var slot_caps := {"house": 16, "sakura_tree": 26, "torii": 8, "castle": 1, "pagoda": 1}
var slot_counts := {}
var petals: GPUParticles3D
var fireflies: GPUParticles3D
var banners: Array = []
var lantern_glow_mats: Array = []

# ---------- terrain height: single source of truth ----------
func _gauss(x: float, z: float, cx: float, cz: float, r: float, h: float) -> float:
    var d2 = (x - cx) * (x - cx) + (z - cz) * (z - cz)
    return h * exp(-d2 / (r * r))

func _flat(x: float, z: float, cx: float, cz: float, r: float) -> float:
    var d = Vector2(x - cx, z - cz).length()
    return clamp((d - r * 0.55) / (r * 0.75), 0.0, 1.0)

func ground_h(x: float, z: float) -> float:
    var h = 2.4 * sin(x * 0.016) * cos(z * 0.013) + 1.5 * sin(x * 0.045 + 1.7) * sin(z * 0.038)
    h += _gauss(x, z, -205, -185, 95, 58)
    h += _gauss(x, z, -150, -120, 70, 22)
    h += _gauss(x, z, 215, -190, 85, 34)
    h += _gauss(x, z, -235, 60, 80, 20)
    h += _gauss(x, z, 230, 150, 75, 16)
    h += _gauss(x, z, 60, -235, 70, 18)
    var f = _flat(x, z, 0, 45, 80)
    f = min(f, _flat(x, z, 0, -185, 64))
    f = min(f, _flat(x, z, -120, 155, 55))
    h = lerpf(1.2, h, f)
    var rd = abs(x - 108.0 - 14.0 * sin(z * 0.012))
    if z > -150.0 and z < 190.0:
        h = lerpf(-2.6, h, clamp((rd - 7.0) / 10.0, 0.0, 1.0))
    var ld = Vector2(x - 128, z - 208).length()
    h = lerpf(-3.2, h, clamp((ld - 34.0) / 22.0, 0.0, 1.0))
    if z > 240.0:
        h = lerpf(h, -3.5, clamp((z - 240.0) / 30.0, 0.0, 1.0))
    return h

func slope_at(x: float, z: float) -> float:
    var e = 1.2
    var dx = ground_h(x + e, z) - ground_h(x - e, z)
    var dz = ground_h(x, z + e) - ground_h(x, z - e)
    return sqrt(dx * dx + dz * dz) / (2.0 * e)

# ---------- procedural textures ----------
func make_tex(kind: String) -> ImageTexture:
    if tex_cache.has(kind):
        return tex_cache[kind]
    var s := 512
    var img := Image.create(s, s, false, Image.FORMAT_RGB8)
    var n := FastNoiseLite.new()
    n.seed = abs(hash(kind)) % 100000
    n.frequency = 0.045
    var n2 := FastNoiseLite.new()
    n2.seed = n.seed + 7
    n2.frequency = 0.22
    for y in s:
        for x in s:
            var v = n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
            var w = n2.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
            var c := Color(0.5, 0.5, 0.5)
            if kind == "wood":
                var grain = 0.5 + 0.5 * sin((float(x) + v * 26.0) * 0.55)
                var plank = 0.8 if (y % 128) < 5 else 1.0
                var b = (0.34 + grain * 0.15 + w * 0.07) * plank
                c = Color(b * 1.22, b * 0.92, b * 0.62)
            elif kind == "wood_dark":
                var g2 = 0.5 + 0.5 * sin((float(x) + v * 30.0) * 0.6)
                var b2 = 0.17 + g2 * 0.09 + w * 0.05
                c = Color(b2 * 1.28, b2 * 0.95, b2 * 0.66)
            elif kind == "stone":
                var off = 128 if (y / 128) % 2 == 0 else 0
                var block = 0.76 if ((x + off) % 256) < 7 or (y % 128) < 7 else 1.0
                var b3 = (0.36 + v * 0.15 + w * 0.1) * block
                c = Color(b3 * 1.02, b3, b3 * 0.94)
            elif kind == "roof":
                var tile = 0.5 + 0.5 * sin(float(x) * 0.42)
                var row = 0.78 if (y % 84) < 9 else 1.0
                var b4 = (0.16 + tile * 0.1 + w * 0.05) * row
                c = Color(b4 * 0.92, b4 * 1.02, b4 * 1.2)
            elif kind == "roof_red":
                var t2 = 0.5 + 0.5 * sin(float(x) * 0.42)
                var r2 = 0.78 if (y % 84) < 9 else 1.0
                var b5 = (0.22 + t2 * 0.11 + w * 0.05) * r2
                c = Color(b5 * 1.4, b5 * 0.74, b5 * 0.58)
            elif kind == "plaster":
                var b6 = 0.64 + v * 0.12 + w * 0.06 - (0.13 if y > 424 else 0.0)
                c = Color(b6 * 1.05, b6 * 0.99, b6 * 0.88)
            elif kind == "fabric":
                var weave = 0.93 + 0.07 * sin(float(x) * 1.6) * sin(float(y) * 1.6)
                var b7 = (0.58 + v * 0.18) * weave
                c = Color(b7, b7, b7)
            elif kind == "ground":
                var b8 = 0.45 + v * 0.28 + w * 0.2
                c = Color(b8, b8, b8)
            elif kind == "paper":
                var b9 = 0.8 + v * 0.07
                c = Color(b9 * 1.04, b9 * 0.98, b9 * 0.85)
            img.set_pixel(x, y, Color(min(c.r * 1.5, 1.0), min(c.g * 1.5, 1.0), min(c.b * 1.5, 1.0)))
    img.generate_mipmaps()
    var t := ImageTexture.create_from_image(img)
    tex_cache[kind] = t
    return t

func mat(color: Color, tex := "", rough := 0.92, metallic := 0.0) -> StandardMaterial3D:
    var key = str(color) + tex + str(rough) + str(metallic)
    if mat_cache.has(key):
        return mat_cache[key]
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = rough
    m.metallic = metallic
    m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    m.metallic_specular = 0.62
    if tex != "":
        m.albedo_texture = make_tex(tex)
        m.uv1_scale = Vector3(2, 2, 2)
        m.roughness_texture = make_tex(tex)
        m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
        m.normal_enabled = true
        m.normal_texture = make_tex(tex)
        m.normal_scale = 0.32
    mat_cache[key] = m
    return m

func glow_mat(color: Color, e := 1.5) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.emission_enabled = true
    m.emission = color
    m.emission_energy_multiplier = e
    m.roughness = 0.45
    return m

func alpha_mat(color: Color, rough := 0.3) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.roughness = rough
    m.metallic = 0.08
    return m

const C_WOOD := Color(0.46, 0.35, 0.23)
const C_WOOD_D := Color(0.3, 0.22, 0.15)
const C_PLASTER := Color(0.82, 0.77, 0.68)
const C_STONE := Color(0.5, 0.49, 0.46)
const C_ROOF := Color(0.3, 0.34, 0.4)
const C_ROOF_R := Color(0.5, 0.28, 0.2)
const C_VERM := Color(0.58, 0.22, 0.14)
const C_GOLD := Color(0.64, 0.52, 0.3)

# ---------- primitive builders ----------
func _add(parent: Node, mesh: Mesh, material: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    if material:
        mi.material_override = material
    mi.position = pos
    mi.rotation = rot
    mi.scale = scl
    parent.add_child(mi)
    return mi

func box(parent: Node, size: Vector3, material: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
    var m := BoxMesh.new()
    m.size = size
    return _add(parent, m, material, pos, rot)

func sph(parent: Node, r: float, material: Material, pos: Vector3, scl := Vector3.ONE) -> MeshInstance3D:
    var m := SphereMesh.new()
    m.radius = r
    m.height = r * 2.0
    m.radial_segments = 18
    m.rings = 12
    return _add(parent, m, material, pos, Vector3.ZERO, scl)

func cyl(parent: Node, r_top: float, r_bot: float, h: float, material: Material, pos: Vector3, rot := Vector3.ZERO, seg := 14) -> MeshInstance3D:
    var m := CylinderMesh.new()
    m.top_radius = r_top
    m.bottom_radius = r_bot
    m.height = h
    m.radial_segments = seg
    return _add(parent, m, material, pos, rot)

func cone(parent: Node, r: float, h: float, material: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
    return cyl(parent, 0.02, r, h, material, pos, rot, 12)

func prism(parent: Node, size: Vector3, material: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
    var m := PrismMesh.new()
    m.size = size
    m.left_to_right = 0.5
    return _add(parent, m, material, pos, rot)

func node3(parent: Node, pos: Vector3, yaw := 0.0) -> Node3D:
    var n := Node3D.new()
    n.position = pos
    n.rotation.y = yaw
    parent.add_child(n)
    return n

func add_collider(x: float, z: float, r: float) -> void:
    colliders.append({"p": Vector2(x, z), "r": r})

func burst(pos: Vector3, color: Color, amount := 26, speed := 4.5) -> void:
    var p := GPUParticles3D.new()
    p.amount = amount
    p.one_shot = true
    p.explosiveness = 0.92
    p.lifetime = 0.85
    var pm := ParticleProcessMaterial.new()
    pm.direction = Vector3(0, 1, 0)
    pm.spread = 62.0
    pm.initial_velocity_min = speed * 0.5
    pm.initial_velocity_max = speed
    pm.gravity = Vector3(0, -6, 0)
    pm.scale_min = 0.05
    pm.scale_max = 0.13
    pm.color = color
    p.process_material = pm
    var sm := SphereMesh.new()
    sm.radius = 0.09
    sm.height = 0.18
    sm.radial_segments = 8
    sm.rings = 6
    sm.material = glow_mat(color, 1.2)
    p.draw_pass_1 = sm
    p.position = pos
    add_child(p)
    p.emitting = true
    var tw := create_tween()
    tw.tween_interval(1.4)
    tw.tween_callback(p.queue_free)

# ============================================================
#  WORLD
# ============================================================
func build_environment() -> void:
    hemi = WorldEnvironment.new()
    env = Environment.new()
    sky_mat = ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.1, 0.38, 0.58)
    sky_mat.sky_horizon_color = Color(0.98, 0.62, 0.34)
    sky_mat.sky_curve = 0.14
    sky_mat.sky_energy_multiplier = 1.25
    sky_mat.ground_bottom_color = Color(0.16, 0.2, 0.16)
    sky_mat.ground_horizon_color = Color(0.85, 0.55, 0.36)
    sky_mat.sun_angle_max = 26.0
    sky_mat.sun_curve = 0.06
    var sky := Sky.new()
    sky.sky_material = sky_mat
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    env.ambient_light_energy = 0.62
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.12
    env.tonemap_white = 1.05
    env.fog_enabled = true
    env.fog_light_color = Color(0.92, 0.66, 0.46)
    env.fog_sun_scatter = 0.65
    env.fog_density = 0.0021
    env.fog_sky_affect = 0.4
    env.glow_enabled = true
    env.glow_intensity = 0.55
    env.glow_strength = 0.9
    env.glow_bloom = 0.08
    env.adjustment_enabled = true
    env.adjustment_brightness = 1.04
    env.adjustment_contrast = 1.14
    env.adjustment_saturation = 1.32
    hemi.environment = env
    add_child(hemi)
    sun = DirectionalLight3D.new()
    sun.shadow_enabled = true
    sun.light_energy = 1.55
    sun.light_color = Color(1.0, 0.72, 0.45)
    sun.directional_shadow_max_distance = 300.0
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
    sun.directional_shadow_split_1 = 0.08
    sun.directional_shadow_split_2 = 0.22
    sun.directional_shadow_split_3 = 0.5
    sun.shadow_blur = 1.35
    sun.shadow_normal_bias = 0.85
    sun.shadow_bias = 0.04
    add_child(sun)
    camera = Camera3D.new()
    camera.fov = 62.0
    camera.far = 900.0
    add_child(camera)

func terrain_color(x: float, z: float, h: float, slope: float) -> Color:
    var n = 0.5 + 0.5 * sin(x * 0.35 + sin(z * 0.3) * 3.0) * cos(z * 0.28)
    var grass = Color(0.2, 0.5, 0.26).lerp(Color(0.42, 0.66, 0.26), n)
    var dry = Color(0.58, 0.52, 0.26)
    var c = grass.lerp(dry, clamp((h - 6.0) / 18.0, 0.0, 1.0) * 0.6)
    # dirt paths: main road N-S and village street E-W
    var road = 0.0
    if abs(x) < 3.4 and z > -200.0 and z < 130.0:
        road = 1.0 - abs(x) / 3.4
    if abs(z - 45.0) < 3.2 and abs(x) < 62.0:
        road = max(road, 1.0 - abs(z - 45.0) / 3.2)
    if abs(z + 120.0) < 3.0 and x > -10.0 and x < 112.0:
        road = max(road, 1.0 - abs(z + 120.0) / 3.0)
    c = c.lerp(Color(0.55, 0.5, 0.46), clamp(road, 0.0, 1.0) * 0.95)  # pale stone road
    if h < 0.75:
        c = c.lerp(Color(0.85, 0.72, 0.48), clamp((0.75 - h) / 1.2, 0.0, 1.0))  # warm sand banks
    if h < -0.6:
        c = Color(0.32, 0.34, 0.27)
    c = c.lerp(Color(0.42, 0.4, 0.38), clamp((slope - 0.55) / 0.9, 0.0, 1.0))   # rock on steep
    c = c.lerp(Color(0.88, 0.9, 0.92), clamp((h - 30.0) / 14.0, 0.0, 1.0))       # snow
    return c

func build_terrain() -> void:
    var res := 150
    var size := 640.0
    var verts := PackedVector3Array()
    var norms := PackedVector3Array()
    var cols := PackedColorArray()
    var uvs := PackedVector2Array()
    var idx := PackedInt32Array()
    for j in res + 1:
        for i in res + 1:
            var x = -size / 2.0 + size * float(i) / float(res)
            var z = -size / 2.0 + size * float(j) / float(res)
            var h = ground_h(x, z)
            verts.append(Vector3(x, h, z))
            var e = 2.0
            var nrm = Vector3(ground_h(x - e, z) - ground_h(x + e, z), 2.0 * e, ground_h(x, z - e) - ground_h(x, z + e)).normalized()
            norms.append(nrm)
            cols.append(terrain_color(x, z, h, slope_at(x, z)))
            uvs.append(Vector2(x * 0.14, z * 0.14))
    for j in res:
        for i in res:
            var a = j * (res + 1) + i
            var b = a + 1
            var cc = a + res + 1
            var d = cc + 1
            idx.append_array([a, cc, b, b, cc, d])
    var arr := []
    arr.resize(Mesh.ARRAY_MAX)
    arr[Mesh.ARRAY_VERTEX] = verts
    arr[Mesh.ARRAY_NORMAL] = norms
    arr[Mesh.ARRAY_COLOR] = cols
    arr[Mesh.ARRAY_TEX_UV] = uvs
    arr[Mesh.ARRAY_INDEX] = idx
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
    var m := StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.albedo_texture = make_tex("ground")
    m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    m.normal_enabled = true
    m.normal_texture = make_tex("ground")
    m.normal_scale = 0.45
    m.roughness = 0.94
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = m
    add_child(mi)
    # water: river strip, lake, sea (animated shader)
    var wm := ShaderMaterial.new()
    var wsh := Shader.new()
    wsh.code = "shader_type spatial;\nrender_mode blend_mix, depth_prepass_alpha, specular_schlick_ggx;\nuniform vec4 deep : source_color = vec4(0.02, 0.3, 0.42, 0.82);\nuniform vec4 shallow : source_color = vec4(0.25, 0.75, 0.78, 0.82);\nvoid vertex() { VERTEX.y += sin(TIME * 1.6 + VERTEX.x * 0.35 + VERTEX.z * 0.22) * 0.045; }\nvoid fragment() { float w = sin(UV.x * 90.0 + TIME * 1.4) * sin(UV.y * 70.0 - TIME * 1.1); float fres = pow(1.0 - dot(NORMAL, VIEW), 2.0); ALBEDO = mix(deep.rgb, shallow.rgb, clamp(0.35 + w * 0.25 + fres * 0.7, 0.0, 1.0)); ALPHA = deep.a; ROUGHNESS = 0.08; SPECULAR = 0.9; EMISSION = shallow.rgb * fres * 0.35; }"
    wm.shader = wsh
    var river := box(self, Vector3(21, 0.12, 345), wm, Vector3(108, WATER_Y, 18))
    river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var lake_m := CylinderMesh.new()
    lake_m.top_radius = 46
    lake_m.bottom_radius = 46
    lake_m.height = 0.12
    lake_m.radial_segments = 36
    _add(self, lake_m, wm, Vector3(128, WATER_Y, 208))
    var sea = box(self, Vector3(640, 0.12, 90), wm, Vector3(0, WATER_Y, 285))
    sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # waterfall off NE ridge into river head
    var wf_mat = alpha_mat(Color(0.75, 0.85, 0.88, 0.55), 0.1)
    waterfall_mats.append(wf_mat)
    var wf = box(self, Vector3(7, 26, 0.5), wf_mat, Vector3(112, 12.5, -152), Vector3(0.12, 0, 0))
    wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for k in 7:
        sph(self, rng.randf_range(0.8, 1.7), alpha_mat(Color(0.9, 0.93, 0.94, 0.5)), Vector3(112 + rng.randf_range(-3, 3), 0.5, -146 + rng.randf_range(-2, 2)), Vector3(1, 0.45, 1))

func scatter_multimesh(mesh: Mesh, material: Material, transforms: Array) -> void:
    if transforms.is_empty():
        return
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = transforms.size()
    for i in transforms.size():
        mm.set_instance_transform(i, transforms[i])
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    mmi.material_override = material
    mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mmi)

func build_scatter() -> void:
    # grass tufts
    var gm := CylinderMesh.new()
    gm.top_radius = 0.02
    gm.bottom_radius = 0.2
    gm.height = 0.62
    gm.radial_segments = 6
    var gt: Array = []
    var tries := 0
    while gt.size() < 7500 and tries < 30000:
        tries += 1
        var x = rng.randf_range(-280, 280)
        var z = rng.randf_range(-280, 260)
        var h = ground_h(x, z)
        if h < 0.6 or h > 26.0 or slope_at(x, z) > 0.8:
            continue
        if abs(x) < 4.5 and z > -205 and z < 135:
            continue
        var s = rng.randf_range(0.45, 0.95)
        gt.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.5), s)), Vector3(x, h + 0.26, z)))
    scatter_multimesh(gm, mat(Color(0.24, 0.5, 0.22), "fabric"), gt)
    # wildflowers (muted)
    var fm := SphereMesh.new()
    fm.radius = 0.09
    fm.height = 0.18
    fm.radial_segments = 7
    fm.rings = 5
    for fc in [Color(0.72, 0.62, 0.4), Color(0.66, 0.5, 0.52), Color(0.78, 0.76, 0.7)]:
        var ft: Array = []
        tries = 0
        while ft.size() < 520 and tries < 6000:
            tries += 1
            var x = rng.randf_range(-240, 240)
            var z = rng.randf_range(-220, 240)
            var h = ground_h(x, z)
            if h < 0.7 or h > 14.0:
                continue
            ft.append(Transform3D(Basis(), Vector3(x, h + 0.34, z)))
        scatter_multimesh(fm, mat(fc), ft)
    # dense bushes
    var bush_m := SphereMesh.new()
    bush_m.radius = 1.0
    bush_m.height = 2.0
    bush_m.radial_segments = 10
    bush_m.rings = 7
    for bush_c in [Color(0.14, 0.4, 0.2), Color(0.2, 0.48, 0.22), Color(0.55, 0.34, 0.4)]:
        var bt2: Array = []
        tries = 0
        while bt2.size() < 420 and tries < 6000:
            tries += 1
            var bx = rng.randf_range(-275, 275)
            var bz = rng.randf_range(-275, 255)
            var bh2 = ground_h(bx, bz)
            if bh2 < 0.6 or bh2 > 20.0 or slope_at(bx, bz) > 0.9:
                continue
            if abs(bx) < 6.0 and bz > -205 and bz < 135:
                continue
            var bs = rng.randf_range(0.5, 1.35)
            bt2.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(bs, bs * 0.68, bs)), Vector3(bx, bh2 + bs * 0.42, bz)))
        scatter_multimesh(bush_m, mat(bush_c, "fabric"), bt2)
    # rocks
    var rm := SphereMesh.new()
    rm.radius = 1.0
    rm.height = 2.0
    rm.radial_segments = 9
    rm.rings = 7
    var rt: Array = []
    for k in 220:
        var x = rng.randf_range(-285, 285)
        var z = rng.randf_range(-285, 265)
        var h = ground_h(x, z)
        if h < -0.5:
            continue
        var s = rng.randf_range(0.35, 2.4)
        rt.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.72, s * rng.randf_range(0.7, 1.1))), Vector3(x, h + s * 0.25, z)))
        if s > 1.3:
            add_collider(x, z, s * 0.9)
    scatter_multimesh(rm, mat(C_STONE, "stone"), rt)

func tree_pine(x: float, z: float, s := 1.0) -> void:
    var h = ground_h(x, z)
    var n = node3(self, Vector3(x, h, z), rng.randf() * TAU)
    cyl(n, 0.16 * s, 0.3 * s, 2.6 * s, mat(C_WOOD_D, "wood_dark"), Vector3(0, 1.3 * s, 0))
    var green = mat(Color(0.16, 0.28, 0.17).lerp(Color(0.24, 0.36, 0.2), rng.randf()), "fabric")
    cone(n, 1.9 * s, 3.4 * s, green, Vector3(0, 3.6 * s, 0))
    cone(n, 1.45 * s, 2.9 * s, green, Vector3(0, 5.3 * s, 0))
    cone(n, 0.95 * s, 2.3 * s, green, Vector3(0, 6.9 * s, 0))
    add_collider(x, z, 0.55 * s)

func tree_sakura(x: float, z: float, s := 1.0) -> void:
    var h = ground_h(x, z)
    var n = node3(self, Vector3(x, h, z), rng.randf() * TAU)
    register_slot("sakura_tree", Vector3(x, h, z), n.rotation.y, Vector3(5.6 * s, 6.8 * s, 5.6 * s), n)
    cyl(n, 0.2 * s, 0.42 * s, 3.0 * s, mat(Color(0.3, 0.23, 0.18), "wood_dark"), Vector3(0, 1.5 * s, 0), Vector3(0.08, 0, 0.12))
    cyl(n, 0.1 * s, 0.2 * s, 2.0 * s, mat(Color(0.3, 0.23, 0.18), "wood_dark"), Vector3(0.7 * s, 3.2 * s, 0), Vector3(0, 0, -0.7))
    var pink = mat(Color(0.72, 0.56, 0.58).lerp(Color(0.78, 0.64, 0.62), rng.randf()), "fabric")
    for k in 6:
        var a = TAU * float(k) / 6.0
        sph(n, rng.randf_range(1.1, 1.6) * s, pink, Vector3(cos(a) * 1.25 * s, (4.1 + rng.randf_range(-0.3, 0.6)) * s, sin(a) * 1.25 * s), Vector3(1, 0.72, 1))
    sph(n, 1.7 * s, pink, Vector3(0, 4.8 * s, 0), Vector3(1, 0.75, 1))
    add_collider(x, z, 0.6 * s)

func bamboo_grove(cx: float, cz: float, count: int, radius: float) -> void:
    var bm := CylinderMesh.new()
    bm.top_radius = 0.07
    bm.bottom_radius = 0.1
    bm.height = 7.5
    bm.radial_segments = 7
    var bt: Array = []
    var lm := SphereMesh.new()
    lm.radius = 1.0
    lm.height = 2.0
    lm.radial_segments = 8
    lm.rings = 6
    var lt: Array = []
    for k in count:
        var a = rng.randf() * TAU
        var r = sqrt(rng.randf()) * radius
        var x = cx + cos(a) * r
        var z = cz + sin(a) * r
        var h = ground_h(x, z)
        if h < 0.5:
            continue
        var s = rng.randf_range(0.75, 1.3)
        bt.append(Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)).scaled(Vector3(1, s, 1)), Vector3(x, h + 3.75 * s, z)))
        lt.append(Transform3D(Basis().scaled(Vector3(0.85, 1.5, 0.85) * s), Vector3(x, h + 7.0 * s, z)))
        if k % 6 == 0:
            add_collider(x, z, 0.4)
    scatter_multimesh(bm, mat(Color(0.36, 0.46, 0.26), "wood"), bt)
    scatter_multimesh(lm, mat(Color(0.24, 0.38, 0.2), "fabric"), lt)

func house(x: float, z: float, yaw: float, w := 7.0, d := 6.0, floors := 1, roof_c := C_ROOF) -> void:
    var h = ground_h(x, z)
    var n = node3(self, Vector3(x, h, z), yaw)
    register_slot("house", Vector3(x, h, z), yaw, Vector3(w + 1.6, 3.4 + floors * 2.6, d + 1.6), n)
    var fh = 3.0
    box(n, Vector3(w + 0.7, 0.7, d + 0.7), mat(C_STONE, "stone"), Vector3(0, 0.3, 0))
    for f in floors:
        var y = 0.65 + fh * float(f)
        box(n, Vector3(w, fh, d), mat(C_PLASTER, "plaster"), Vector3(0, y + fh / 2.0, 0))
        # timber frame
        for sx in [-1.0, 1.0]:
            for sz in [-1.0, 1.0]:
                box(n, Vector3(0.28, fh, 0.28), mat(C_WOOD_D, "wood_dark"), Vector3(sx * (w / 2.0 - 0.1), y + fh / 2.0, sz * (d / 2.0 - 0.1)))
        box(n, Vector3(w + 0.15, 0.3, d + 0.15), mat(C_WOOD_D, "wood_dark"), Vector3(0, y + fh - 0.12, 0))
        # shoji windows (warm paper glow)
        var win = glow_mat(Color(0.92, 0.78, 0.55), 0.85)
        for wx in [-w * 0.28, w * 0.28]:
            box(n, Vector3(1.25, 1.35, 0.08), win, Vector3(wx, y + 1.75, d / 2.0 + 0.03))
            box(n, Vector3(1.35, 0.09, 0.1), mat(C_WOOD_D, "wood_dark"), Vector3(wx, y + 1.75, d / 2.0 + 0.05))
            box(n, Vector3(0.09, 1.45, 0.1), mat(C_WOOD_D, "wood_dark"), Vector3(wx, y + 1.75, d / 2.0 + 0.05))
    var top = 0.65 + fh * float(floors)
    var roof_tex = "roof_red" if roof_c == C_ROOF_R else "roof"
    prism(n, Vector3(w + 1.9, 2.1, d + 1.7), mat(roof_c, roof_tex), Vector3(0, top + 1.05, 0))
    box(n, Vector3(w + 1.2, 0.22, 0.4), mat(C_WOOD_D, "wood_dark"), Vector3(0, top + 2.14, 0))
    # door + step + lantern
    box(n, Vector3(1.15, 2.15, 0.1), mat(C_WOOD, "wood"), Vector3(0, 1.72, d / 2.0 + 0.04))
    box(n, Vector3(1.7, 0.28, 0.9), mat(C_STONE, "stone"), Vector3(0, 0.5, d / 2.0 + 0.55))
    var lamp = sph(n, 0.17, glow_mat(Color(1.0, 0.72, 0.42), 2.0), Vector3(w / 2.0 - 0.4, 2.5, d / 2.0 + 0.35), Vector3(1, 1.25, 1))
    lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_collider(x, z, max(w, d) * 0.62)

func torii(x: float, z: float, yaw: float, s := 1.0) -> void:
    var h = ground_h(x, z)
    var n = node3(self, Vector3(x, h, z), yaw)
    register_slot("torii", Vector3(x, h, z), yaw, Vector3(8.6 * s, 7.0 * s, 1.4 * s), n)
    var m = mat(C_VERM, "wood")
    for sx in [-1.0, 1.0]:
        cyl(n, 0.3 * s, 0.36 * s, 6.4 * s, m, Vector3(sx * 2.6 * s, 3.2 * s, 0))
        add_collider(x + cos(yaw) * sx * 2.6 * s, z - sin(yaw) * sx * 2.6 * s, 0.55 * s)
    box(n, Vector3(8.4 * s, 0.55 * s, 0.7 * s), m, Vector3(0, 6.55 * s, 0))
    box(n, Vector3(7.0 * s, 0.4 * s, 0.55 * s), m, Vector3(0, 5.35 * s, 0))
    box(n, Vector3(0.45 * s, 1.5 * s, 0.5 * s), m, Vector3(0, 5.9 * s, 0))

func stone_lantern(x: float, z: float, with_light := false) -> void:
    var h = ground_h(x, z)
    var n = node3(self, Vector3(x, h, z))
    var m = mat(C_STONE, "stone")
    cyl(n, 0.34, 0.44, 0.4, m, Vector3(0, 0.2, 0))
    cyl(n, 0.13, 0.16, 1.0, m, Vector3(0, 0.9, 0))
    box(n, Vector3(0.62, 0.55, 0.62), m, Vector3(0, 1.65, 0))
    var lg = glow_mat(Color(1.0, 0.66, 0.34), 2.2)
    lantern_glow_mats.append(lg)
    sph(n, 0.17, lg, Vector3(0, 1.65, 0))
    cone(n, 0.62, 0.5, m, Vector3(0, 2.18, 0))
    if with_light:
        var o := OmniLight3D.new()
        o.light_color = Color(1.0, 0.72, 0.45)
        o.light_energy = 0.9
        o.omni_range = 11.0
        o.position = Vector3(0, 1.8, 0)
        n.add_child(o)
    add_collider(x, z, 0.45)

func shrine_waypoint(x: float, z: float, label: String) -> void:
    var h = ground_h(x, z)
    var n = node3(self, Vector3(x, h, z))
    box(n, Vector3(3.4, 0.5, 3.4), mat(C_STONE, "stone"), Vector3(0, 0.25, 0))
    box(n, Vector3(2.4, 2.5, 2.0), mat(C_WOOD, "wood"), Vector3(0, 1.75, 0))
    prism(n, Vector3(3.6, 1.3, 3.0), mat(C_ROOF_R, "roof_red"), Vector3(0, 3.65, 0))
    var orb = sph(n, 0.34, glow_mat(Color(0.55, 0.75, 0.85), 1.4), Vector3(0, 2.1, 1.35))
    orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var o := OmniLight3D.new()
    o.light_color = Color(0.6, 0.8, 0.95)
    o.light_energy = 0.0
    o.omni_range = 13.0
    o.position = Vector3(0, 2.4, 1.4)
    n.add_child(o)
    shrines.append({"pos": Vector3(x, h, z), "label": label, "unlocked": false, "orb": orb, "light": o, "node": n})
    add_collider(x, z, 1.9)

func build_settlements() -> void:
    # village around (0,45)
    var spots = [
        [-16, 30, 0.2], [-26, 48, 1.57], [-15, 62, -0.15], [16, 30, -0.2], [27, 50, -1.57],
        [16, 64, 0.1], [-38, 32, 0.5], [40, 34, -0.4], [-40, 64, 1.2], [42, 66, -1.1],
        [-9, 16, 0.0], [11, 15, 0.15], [-52, 48, 1.57], [54, 50, -1.57]]
    var i := 0
    for s in spots:
        house(s[0], s[1], s[2], rng.randf_range(6, 8.5), rng.randf_range(5.5, 7), 2 if i % 4 == 0 else 1, C_ROOF_R if i % 5 == 0 else C_ROOF)
        i += 1
    # market stalls
    for k in 5:
        var x = -20.0 + k * 10.0
        var n = node3(self, Vector3(x, ground_h(x, 54), 54), rng.randf_range(-0.15, 0.15))
        box(n, Vector3(3.4, 1.05, 1.8), mat(C_WOOD, "wood"), Vector3(0, 0.75, 0))
        for sx in [-1.5, 1.5]:
            cyl(n, 0.07, 0.07, 2.6, mat(C_WOOD_D, "wood_dark"), Vector3(sx, 1.3, 0.8))
            cyl(n, 0.07, 0.07, 2.6, mat(C_WOOD_D, "wood_dark"), Vector3(sx, 1.3, -0.8))
        box(n, Vector3(4.0, 0.12, 2.7), mat(Color(0.5, 0.42, 0.3), "fabric"), Vector3(0, 2.65, 0), Vector3(0.1, 0, 0))
        for b in 4:
            sph(n, 0.26, mat([Color(0.62, 0.45, 0.25), Color(0.5, 0.55, 0.3), Color(0.6, 0.35, 0.28)][b % 3], "fabric"), Vector3(-1.2 + b * 0.8, 1.45, rng.randf_range(-0.4, 0.4)))
        add_collider(x, 54, 2.0)
    torii(0, 86, 0, 1.15)
    torii(0, -8, 0, 1.0)
    for k in 9:
        stone_lantern(-4.6, 78 - k * 11, k % 3 == 0)
        stone_lantern(4.6, 72 - k * 11, false)
    shrine_waypoint(9, 40, "Village Shrine")
    # pagoda east of village
    var pg = node3(self, Vector3(72, ground_h(72, 8), 8))
    for f in 5:
        var w = 9.0 - f * 1.25
        box(pg, Vector3(w, 3.1, w), mat(C_PLASTER if f % 2 == 0 else C_VERM, "plaster" if f % 2 == 0 else "wood"), Vector3(0, 1.55 + f * 3.55, 0))
        prism(pg, Vector3(w + 2.6, 1.5, w + 2.6), mat(C_ROOF, "roof"), Vector3(0, 3.85 + f * 3.55, 0))
    register_slot("pagoda", Vector3(72, ground_h(72, 8), 8), 0.0, Vector3(13, 23, 13), pg)
    cyl(pg, 0.09, 0.14, 3.4, mat(C_GOLD, "", 0.4, 0.7), Vector3(0, 20.4, 0))
    sph(pg, 0.34, mat(C_GOLD, "", 0.35, 0.8), Vector3(0, 22.2, 0))
    add_collider(72, 8, 6.5)
    # castle keep north (boss arena)
    var cx = 0.0
    var cz = -192.0
    var ch = ground_h(cx, cz)
    var castle = node3(self, Vector3(cx, ch, cz))
    box(castle, Vector3(46, 7, 40), mat(C_STONE, "stone"), Vector3(0, 3.5, 0))
    for f in 4:
        var w = 26.0 - f * 3.6
        box(castle, Vector3(w, 4.6, w * 0.85), mat(C_PLASTER, "plaster"), Vector3(0, 9.3 + f * 5.6, 0))
        prism(castle, Vector3(w + 4.5, 2.4, w * 0.85 + 4.0), mat(C_ROOF, "roof"), Vector3(0, 12.8 + f * 5.6, 0))
        for wx in [-w * 0.3, 0.0, w * 0.3]:
            box(castle, Vector3(1.1, 1.5, 0.1), glow_mat(Color(0.9, 0.74, 0.5), 0.8), Vector3(wx, 9.6 + f * 5.6, w * 0.425 + 0.05))
    register_slot("castle", Vector3(cx, ch, cz), 0.0, Vector3(42, 34, 38), castle)
    cyl(castle, 0.1, 0.16, 4.0, mat(C_GOLD, "", 0.4, 0.7), Vector3(0, 33.5, 0))
    add_collider(cx, cz, 17.0)
    torii(0, -148, 0, 1.5)
    shrine_waypoint(13, -142, "Castle Gate Shrine")
    for k in 6:
        stone_lantern(-5, -60 - k * 16, k == 2)
        stone_lantern(5, -68 - k * 16, false)
    # south hamlet + beach camp
    house(-118, 148, 0.4, 7, 6, 1)
    house(-132, 162, 1.2, 6.5, 6, 1, C_ROOF_R)
    house(-106, 166, -0.5, 7.5, 6, 2)
    house(-124, 132, 0.1, 6, 5.5, 1)
    shrine_waypoint(-112, 150, "South Hamlet Shrine")
    torii(-96, 196, 0.5, 0.95)
    # fishing hut by lake + dock
    house(88, 196, 2.4, 6, 5.5, 1)
    var dock = node3(self, Vector3(96, 0.35, 206), 0.5)
    box(dock, Vector3(2.2, 0.22, 15), mat(C_WOOD, "wood"), Vector3(0, 0, 0))
    for k in 5:
        cyl(dock, 0.12, 0.12, 1.6, mat(C_WOOD_D, "wood_dark"), Vector3(-0.9, -0.7, -6 + k * 3))
        cyl(dock, 0.12, 0.12, 1.6, mat(C_WOOD_D, "wood_dark"), Vector3(0.9, -0.7, -6 + k * 3))
    # bridge over river at z=-120 (road) and z=60
    for bz in [-120.0, 60.0]:
        var br = node3(self, Vector3(108, 1.15, bz))
        for k in 13:
            var t = -1.0 + k / 6.0
            box(br, Vector3(2.1, 0.22, 4.6), mat(C_WOOD, "wood"), Vector3(t * 13.0, 1.5 * (1.0 - t * t), 0), Vector3(0, 0, -t * 0.32))
        for sz in [-2.1, 2.1]:
            for k in 7:
                var t2 = -1.0 + k / 3.0
                cyl(br, 0.09, 0.09, 1.15, mat(C_VERM, "wood"), Vector3(t2 * 13.0, 1.5 * (1.0 - t2 * t2) + 0.55, sz))
            box(br, Vector3(27, 0.14, 0.14), mat(C_VERM, "wood"), Vector3(0, 1.85, sz))
    shrine_waypoint(126, 52, "River Shrine")
    shrine_waypoint(-168, 74, "Sakura Shrine")
    shrine_waypoint(178, -96, "Pine Forest Shrine")

func build_nature() -> void:
    bamboo_grove(185, 70, 340, 62)
    bamboo_grove(150, 130, 160, 38)
    for k in 46:
        var a = rng.randf() * TAU
        var r = sqrt(rng.randf()) * 58.0
        tree_sakura(-168 + cos(a) * r, 82 + sin(a) * r * 0.8, rng.randf_range(0.85, 1.35))
    for k in 120:
        var x = rng.randf_range(120, 272)
        var z = rng.randf_range(-235, -30)
        if ground_h(x, z) > 0.6 and slope_at(x, z) < 1.1:
            tree_pine(x, z, rng.randf_range(0.8, 1.5))
    for k in 70:
        var x = rng.randf_range(-275, -90)
        var z = rng.randf_range(-240, -40)
        var h = ground_h(x, z)
        if h > 0.6 and h < 30.0 and slope_at(x, z) < 1.2:
            tree_pine(x, z, rng.randf_range(0.8, 1.4))
    for k in 36:
        var x = rng.randf_range(-260, 260)
        var z = rng.randf_range(-260, 250)
        var h = ground_h(x, z)
        if h > 0.8 and h < 16.0 and Vector2(x, z - 45).length() > 58.0:
            if k % 3 == 0:
                tree_sakura(x, z, rng.randf_range(0.8, 1.2))
            else:
                tree_pine(x, z, rng.randf_range(0.8, 1.3))
    # rice terraces west
    for t in 6:
        var x = -196.0 + t * 3.0
        var z = 96.0 + t * 13.0
        var h = ground_h(x, z)
        var terr = box(self, Vector3(52 - t * 4, 1.1, 11), mat(Color(0.42, 0.5, 0.3), "fabric"), Vector3(x, h + 0.4, z), Vector3(0, 0.22, 0))
        terr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        box(self, Vector3(52 - t * 4, 0.14, 9.5), alpha_mat(Color(0.4, 0.52, 0.5, 0.55), 0.15), Vector3(x, h + 1.0, z), Vector3(0, 0.22, 0))
    # clouds + birds
    var cm = alpha_mat(Color(0.94, 0.95, 0.96, 0.82), 1.0)
    for k in 16:
        var cn = node3(self, Vector3(rng.randf_range(-320, 320), rng.randf_range(78, 118), rng.randf_range(-320, 320)))
        for b in 5:
            var s = sph(cn, rng.randf_range(5, 11), cm, Vector3(b * 6.5 - 13, rng.randf_range(-1, 1.5), rng.randf_range(-4, 4)), Vector3(1.5, 0.42, 1))
            s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        clouds.append(cn)
    for k in 9:
        var bn = node3(self, Vector3(rng.randf_range(-160, 160), rng.randf_range(38, 58), rng.randf_range(-160, 160)))
        var bm2 = mat(Color(0.16, 0.16, 0.18))
        box(bn, Vector3(1.5, 0.07, 0.4), bm2, Vector3(-0.75, 0, 0), Vector3(0, 0, 0.35))
        box(bn, Vector3(1.5, 0.07, 0.4), bm2, Vector3(0.75, 0, 0), Vector3(0, 0, -0.35))
        birds.append({"n": bn, "a": rng.randf() * TAU, "r": rng.randf_range(60, 170), "h": bn.position.y, "sp": rng.randf_range(0.02, 0.045)})
    # rain particles (follow player)
    rain = GPUParticles3D.new()
    rain.amount = 900
    rain.lifetime = 0.75
    rain.emitting = false
    var pm := ParticleProcessMaterial.new()
    pm.direction = Vector3(0.12, -1, 0)
    pm.spread = 3.0
    pm.initial_velocity_min = 26.0
    pm.initial_velocity_max = 32.0
    pm.gravity = Vector3.ZERO
    pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
    pm.emission_box_extents = Vector3(26, 1, 26)
    pm.scale_min = 0.7
    pm.scale_max = 1.1
    pm.color = Color(0.75, 0.82, 0.88, 0.55)
    rain.process_material = pm
    var drop := CylinderMesh.new()
    drop.top_radius = 0.012
    drop.bottom_radius = 0.012
    drop.height = 0.85
    drop.radial_segments = 4
    drop.material = alpha_mat(Color(0.75, 0.82, 0.88, 0.5))
    rain.draw_pass_1 = drop
    add_child(rain)

func build_chests() -> void:
    var spots = [[-30, 20], [58, 78], [-88, 118], [140, 20], [196, 96], [-150, -58], [86, -96], [-58, 214], [168, -160], [-196, 30]]
    for s in spots:
        var x = float(s[0])
        var z = float(s[1])
        var h = ground_h(x, z)
        var n = node3(self, Vector3(x, h, z), rng.randf() * TAU)
        box(n, Vector3(1.25, 0.72, 0.85), mat(Color(0.4, 0.28, 0.17), "wood"), Vector3(0, 0.4, 0))
        var lid = node3(n, Vector3(0, 0.76, -0.42))
        box(lid, Vector3(1.25, 0.3, 0.85), mat(Color(0.46, 0.32, 0.2), "wood"), Vector3(0, 0.15, 0.42))
        box(n, Vector3(0.24, 0.34, 0.1), mat(C_GOLD, "", 0.35, 0.8), Vector3(0, 0.62, 0.46))
        box(n, Vector3(1.3, 0.12, 0.9), mat(C_GOLD, "", 0.4, 0.7), Vector3(0, 0.78, 0))
        chests.append({"pos": Vector3(x, h, z), "node": n, "lid": lid, "opened": false})
        add_collider(x, z, 0.85)

# ============================================================
#  CHARACTERS  (adult proportions ~7.5 heads, realistic palette)
# ============================================================
func katana(parent: Node, blade_len := 0.92) -> Node3D:
    var n = node3(parent, Vector3.ZERO)
    cyl(n, 0.021, 0.024, 0.3, mat(Color(0.14, 0.13, 0.16), "fabric"), Vector3(0, -0.13, 0), Vector3.ZERO, 10)
    cyl(n, 0.055, 0.055, 0.025, mat(C_GOLD, "", 0.35, 0.8), Vector3(0, 0.03, 0), Vector3.ZERO, 14)
    var blade = box(n, Vector3(0.012, blade_len, 0.045), mat(Color(0.78, 0.8, 0.83), "", 0.22, 0.92), Vector3(0, 0.05 + blade_len / 2.0, 0.012))
    blade.rotation.x = 0.03
    return n

func build_samurai(female: bool) -> Dictionary:
    var root = node3(self, p_pos)
    var skin = mat(Color(0.76, 0.58, 0.45), "fabric", 0.72)
    var hair_c = Color(0.1, 0.08, 0.07) if not female else Color(0.13, 0.1, 0.1)
    var hair = mat(hair_c, "fabric", 0.85)
    var top_c = Color(0.2, 0.26, 0.38) if not female else Color(0.62, 0.6, 0.55)
    var accent = Color(0.55, 0.48, 0.34) if not female else Color(0.55, 0.2, 0.16)
    var hakama_c = Color(0.16, 0.18, 0.24) if not female else Color(0.48, 0.18, 0.15)
    var top = mat(top_c, "fabric")
    var acc = mat(accent, "fabric")
    var hak = mat(hakama_c, "fabric")
    var H = 1.78 if not female else 1.68
    var body = node3(root, Vector3.ZERO)  # primitive fallback, hidden when real model loads
    var hips = node3(body, Vector3(0, H * 0.52, 0))
    # hakama (wide trousers) as tapered cylinders on leg pivots
    var legs: Array = []
    for side in [-1.0, 1.0]:
        var hip = node3(hips, Vector3(side * 0.11, -0.02, 0))
        cyl(hip, 0.13, 0.19, H * 0.3, hak, Vector3(0, -H * 0.15, 0), Vector3.ZERO, 12)
        var knee = node3(hip, Vector3(0, -H * 0.3, 0))
        cyl(knee, 0.085, 0.13, H * 0.2, hak, Vector3(0, -H * 0.1, 0), Vector3.ZERO, 12)
        box(knee, Vector3(0.1, 0.06, 0.27), mat(Color(0.32, 0.26, 0.18), "fabric"), Vector3(0, -H * 0.2 + 0.03, 0.05))  # tabi / sandal
        legs.append({"hip": hip, "knee": knee})
    # torso: kimono wrap
    var spine = node3(hips, Vector3(0, 0.06, 0))
    cyl(spine, 0.21, 0.17, H * 0.3, top, Vector3(0, H * 0.15, 0), Vector3.ZERO, 16).scale = Vector3(1.18, 1, 0.82)
    box(spine, Vector3(0.3, H * 0.26, 0.05), mat(top_c.lightened(0.12), "fabric"), Vector3(0.02, H * 0.16, 0.155), Vector3(0, 0, 0.5))   # wrap overlap
    box(spine, Vector3(0.3, H * 0.26, 0.05), acc, Vector3(-0.03, H * 0.16, 0.16), Vector3(0, 0, -0.5))
    cyl(spine, 0.2, 0.21, 0.13, acc, Vector3(0, 0.02, 0), Vector3.ZERO, 16).scale = Vector3(1.15, 1, 0.85)  # obi belt
    box(spine, Vector3(0.2, 0.16, 0.09), acc, Vector3(0, 0.03, -0.2))  # obi knot
    # shoulder guards (sode) small
    for side in [-1.0, 1.0]:
        box(spine, Vector3(0.2, 0.24, 0.26), mat(Color(0.24, 0.22, 0.26), "fabric", 0.6, 0.25), Vector3(side * 0.31, H * 0.27, 0), Vector3(0, 0, side * 0.16))
    # arms
    var arms: Array = []
    for side in [-1.0, 1.0]:
        var sh = node3(spine, Vector3(side * 0.27, H * 0.28, 0))
        cyl(sh, 0.075, 0.095, H * 0.17, top, Vector3(side * 0.02, -H * 0.085, 0), Vector3.ZERO, 12)  # sleeve
        var el = node3(sh, Vector3(side * 0.035, -H * 0.17, 0))
        cyl(el, 0.052, 0.068, H * 0.16, skin, Vector3(0, -H * 0.08, 0), Vector3.ZERO, 12)
        sph(el, 0.055, skin, Vector3(0, -H * 0.17, 0), Vector3(0.85, 1.25, 0.9))  # hand
        arms.append({"sh": sh, "el": el})
    # katana in right hand (hidden until attack) + sheathed at waist
    var hand_kat = katana(arms[1]["el"])
    hand_kat.position = Vector3(0, -H * 0.17, 0.02)
    hand_kat.rotation = Vector3(1.35, 0, 0)
    hand_kat.visible = false
    var sheath = node3(hips, Vector3(-0.24, 0.1, -0.05))
    sheath.rotation = Vector3(0.15, 0.35, 1.25)
    cyl(sheath, 0.032, 0.036, 0.95, mat(Color(0.12, 0.11, 0.13), "", 0.4), Vector3(0, -0.42, 0), Vector3.ZERO, 10)
    cyl(sheath, 0.022, 0.025, 0.28, mat(Color(0.14, 0.13, 0.16), "fabric"), Vector3(0, 0.2, 0), Vector3.ZERO, 10)
    # head (adult proportion: head ~ H/7.5)
    var neck = node3(spine, Vector3(0, H * 0.32, 0))
    cyl(neck, 0.055, 0.065, 0.12, skin, Vector3(0, 0.03, 0), Vector3.ZERO, 12)
    var head = node3(neck, Vector3(0, 0.1, 0))
    var hr = H / 15.0
    sph(head, hr, skin, Vector3(0, hr * 0.85, 0), Vector3(0.88, 1.12, 0.94))
    sph(head, hr * 0.72, skin, Vector3(0, hr * 0.32, hr * 0.28), Vector3(0.78, 0.8, 0.8))  # jaw
    for side in [-1.0, 1.0]:
        sph(head, 0.016, mat(Color(0.08, 0.06, 0.05), "", 0.3), Vector3(side * hr * 0.36, hr * 0.92, hr * 0.86))
        box(head, Vector3(0.05, 0.012, 0.012), hair, Vector3(side * hr * 0.36, hr * 1.14, hr * 0.88), Vector3(0, 0, -side * 0.12))
    box(head, Vector3(0.045, 0.014, 0.014), mat(Color(0.45, 0.3, 0.26)), Vector3(0, hr * 0.42, hr * 0.92))
    var hair_parts: Array = []
    if not female:
        sph(head, hr * 1.04, hair, Vector3(0, hr * 1.12, -hr * 0.16), Vector3(0.94, 0.92, 0.98))
        sph(head, hr * 0.62, hair, Vector3(0, hr * 1.5, -hr * 0.3), Vector3(0.8, 0.75, 0.9))
        cyl(head, 0.035, 0.045, 0.16, hair, Vector3(0, hr * 1.95, -hr * 0.42), Vector3(0.7, 0, 0), 10)  # topknot
        box(head, Vector3(0.2, 0.045, 0.02), acc, Vector3(0, hr * 1.32, hr * 0.8))  # hachimaki band
    else:
        sph(head, hr * 1.06, hair, Vector3(0, hr * 1.1, -hr * 0.18), Vector3(0.96, 1.0, 1.0))
        for side in [-1.0, 1.0]:
            cyl(head, 0.035, 0.055, H * 0.24, hair, Vector3(side * hr * 0.92, -H * 0.08, hr * 0.3), Vector3(0.06, 0, side * 0.08), 10)
        var pony = node3(head, Vector3(0, hr * 1.75, -hr * 0.75))
        cyl(pony, 0.045, 0.085, H * 0.42, hair, Vector3(0, -H * 0.2, -0.05), Vector3(0.14, 0, 0), 12)
        sph(pony, 0.05, acc, Vector3(0, 0.02, 0))
        hair_parts.append(pony)
        box(head, Vector3(0.16, 0.03, 0.03), mat(C_GOLD, "", 0.4, 0.6), Vector3(hr * 0.7, hr * 1.55, hr * 0.3), Vector3(0, 0, 0.5))  # kanzashi
    # glider wings (hidden)
    var glider = node3(root, Vector3(0, H * 0.82, -0.16))
    var wing_m = mat(Color(0.55, 0.48, 0.36), "fabric")
    for side in [-1.0, 1.0]:
        var wing = box(glider, Vector3(1.55, 0.03, 0.62), wing_m, Vector3(side * 0.85, 0.06, -0.12), Vector3(0, side * -0.22, side * 0.14))
        wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        cyl(glider, 0.025, 0.025, 1.6, mat(C_WOOD_D, "wood_dark"), Vector3(side * 0.8, 0.02, 0.14), Vector3(0, side * -0.22, PI / 2.0), 8)
    glider.visible = false
    return {"root": root, "body": body, "hips": hips, "spine": spine, "head": head, "arms": arms, "legs": legs,
        "katana": hand_kat, "glider": glider, "hair": hair_parts, "female": female, "anim": null, "clips": {}, "cur_clip": "",
        "name": "Yuna" if female else "Ren", "title": "Crimson Miko" if female else "Wandering Ronin",
        "hp": 120.0, "maxhp": 120.0, "skill_cd": 0.0, "level": 20}

func build_enemy(kind: String, x: float, z: float) -> Dictionary:
    var oni = kind == "oni"
    var boss_e = kind == "boss"
    var scale_v = 1.65 if boss_e else (1.28 if oni else 1.0)
    var root = node3(self, Vector3(x, ground_h(x, z), z))
    root.scale = Vector3.ONE * scale_v
    var skin = mat(Color(0.62, 0.42, 0.34) if oni or boss_e else Color(0.72, 0.55, 0.43), "fabric", 0.75)
    var cloth = mat(Color(0.3, 0.16, 0.14) if oni or boss_e else Color(0.24, 0.22, 0.2), "fabric")
    var dark = mat(Color(0.16, 0.15, 0.17), "fabric")
    var H = 1.76
    var body = node3(root, Vector3.ZERO)
    var hips = node3(body, Vector3(0, H * 0.52, 0))
    var legs: Array = []
    for side in [-1.0, 1.0]:
        var hip = node3(hips, Vector3(side * 0.11, -0.02, 0))
        cyl(hip, 0.12, 0.16, H * 0.3, dark, Vector3(0, -H * 0.15, 0), Vector3.ZERO, 12)
        var knee = node3(hip, Vector3(0, -H * 0.3, 0))
        cyl(knee, 0.075, 0.11, H * 0.2, skin if oni else dark, Vector3(0, -H * 0.1, 0), Vector3.ZERO, 12)
        box(knee, Vector3(0.1, 0.06, 0.26), mat(Color(0.3, 0.24, 0.17), "fabric"), Vector3(0, -H * 0.2 + 0.03, 0.05))
        legs.append({"hip": hip, "knee": knee})
    var spine = node3(hips, Vector3(0, 0.06, 0))
    cyl(spine, 0.23, 0.18, H * 0.3, cloth, Vector3(0, H * 0.15, 0), Vector3.ZERO, 16).scale = Vector3(1.2, 1, 0.85)
    if oni or boss_e:
        box(spine, Vector3(0.52, 0.34, 0.1), mat(Color(0.32, 0.2, 0.16), "fabric", 0.6, 0.2), Vector3(0, H * 0.2, 0.17))
        for sx in [-0.16, 0.0, 0.16]:
            sph(spine, 0.045, mat(C_GOLD, "", 0.4, 0.6), Vector3(sx, H * 0.2, 0.23))
    cyl(spine, 0.2, 0.21, 0.12, dark, Vector3(0, 0.02, 0), Vector3.ZERO, 16).scale = Vector3(1.15, 1, 0.85)
    var arms: Array = []
    for side in [-1.0, 1.0]:
        var sh = node3(spine, Vector3(side * 0.28, H * 0.28, 0))
        cyl(sh, 0.085, 0.105, H * 0.17, cloth, Vector3(side * 0.02, -H * 0.085, 0), Vector3.ZERO, 12)
        var el = node3(sh, Vector3(side * 0.035, -H * 0.17, 0))
        cyl(el, 0.058, 0.075, H * 0.16, skin, Vector3(0, -H * 0.08, 0), Vector3.ZERO, 12)
        sph(el, 0.058, skin, Vector3(0, -H * 0.17, 0), Vector3(0.85, 1.25, 0.9))
        arms.append({"sh": sh, "el": el})
    var weapon: Node3D
    if oni or boss_e:
        weapon = node3(arms[1]["el"], Vector3(0, -H * 0.17, 0.02))
        cyl(weapon, 0.035, 0.05, 1.05, mat(C_WOOD_D, "wood_dark"), Vector3(0, 0.42, 0), Vector3.ZERO, 10)
        for k in 7:
            cone(weapon, 0.045, 0.16, mat(Color(0.6, 0.58, 0.55), "stone"), Vector3(sin(k * 2.4) * 0.09, 0.55 + k * 0.06, cos(k * 2.4) * 0.09), Vector3(cos(k * 2.4), 0, sin(k * 2.4)))
        weapon.rotation = Vector3(1.2, 0, 0)
    else:
        weapon = katana(arms[1]["el"], 0.85)
        weapon.position = Vector3(0, -H * 0.17, 0.02)
        weapon.rotation = Vector3(1.35, 0, 0)
    var head = node3(spine, Vector3(0, H * 0.42, 0))
    var hr = H / 15.0
    sph(head, hr, skin, Vector3(0, hr * 0.8, 0), Vector3(0.9, 1.1, 0.95))
    if oni or boss_e:
        for side in [-1.0, 1.0]:
            cone(head, 0.045, 0.3, mat(Color(0.82, 0.78, 0.68), "stone"), Vector3(side * hr * 0.62, hr * 1.75, 0), Vector3(0, 0, -side * 0.35))
            sph(head, 0.022, glow_mat(Color(0.85, 0.25, 0.15), 2.2), Vector3(side * hr * 0.36, hr * 0.9, hr * 0.86))
        sph(head, hr * 1.02, mat(Color(0.16, 0.12, 0.1), "fabric"), Vector3(0, hr * 1.25, -hr * 0.3), Vector3(0.95, 0.8, 0.95))
        box(head, Vector3(0.16, 0.05, 0.04), mat(Color(0.85, 0.8, 0.7)), Vector3(0, hr * 0.38, hr * 0.88))
    else:
        sph(head, hr * 1.03, mat(Color(0.12, 0.1, 0.09), "fabric"), Vector3(0, hr * 1.1, -hr * 0.16), Vector3(0.94, 0.9, 0.98))
        box(head, Vector3(0.21, 0.09, 0.03), mat(Color(0.2, 0.18, 0.2), "fabric"), Vector3(0, hr * 0.72, hr * 0.82))  # mask
        for side in [-1.0, 1.0]:
            sph(head, 0.016, mat(Color(0.08, 0.06, 0.05)), Vector3(side * hr * 0.36, hr * 0.95, hr * 0.86))
    # floating HP bar
    var bar_bg = box(root, Vector3(1.05, 0.11, 0.03), alpha_mat(Color(0.08, 0.08, 0.09, 0.75)), Vector3(0, H + 0.42, 0))
    bar_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var bar = box(root, Vector3(1.0, 0.075, 0.04), glow_mat(Color(0.72, 0.24, 0.18), 0.7), Vector3(0, H + 0.42, 0.01))
    bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var hp = 900.0 if boss_e else (260.0 if oni else 110.0)
    return {"root": root, "body": body, "hips": hips, "spine": spine, "arms": arms, "legs": legs, "kind": kind,
        "anim": null, "clips": {}, "cur_clip": "", "atk_anim_t": 0.0,
        "pos": Vector3(x, ground_h(x, z), z), "home": Vector3(x, 0, z), "yaw": rng.randf() * TAU,
        "hp": hp, "maxhp": hp, "state": "idle", "t": rng.randf() * 2.0, "atk_t": 0.0, "hurt_t": 0.0,
        "dead_t": 0.0, "phase": rng.randf() * TAU, "bar": bar, "bar_bg": bar_bg, "scale": scale_v,
        "dmg": 26.0 if boss_e else (17.0 if oni else 10.0), "speed": 3.4 if boss_e else (3.0 if oni else 3.9)}

func spawn_enemies() -> void:
    var camps = [
        ["bandit", -58, -30], ["bandit", -52, -38], ["bandit", -64, -40],
        ["bandit", 66, 118], ["bandit", 74, 108], ["oni", 70, 126],
        ["bandit", -96, 196], ["bandit", -104, 204],
        ["bandit", 152, -58], ["bandit", 160, -70], ["oni", 156, -44],
        ["bandit", -142, 30], ["bandit", -150, 42],
        ["bandit", 34, -96], ["bandit", 42, -104],
        ["oni", -120, -96], ["bandit", -112, -88],
        ["bandit", 196, 150], ["oni", 204, 140],
        ["bandit", -40, 150], ["bandit", -32, 160]]
    for c in camps:
        enemies.append(build_enemy(c[0], float(c[1]), float(c[2])))
    boss = build_enemy("boss", 0, -158)
    enemies.append(boss)

func build_npcs() -> void:
    var defs = [
        ["Elder Genji", -6, 52, Color(0.42, 0.4, 0.36), "The castle oni grows bold, traveller. Sharpen your blade."],
        ["Miko Sayo", 12, 36, Color(0.6, 0.58, 0.52), "Pray at the shrines and the wind will carry you home."],
        ["Merchant Taro", -18, 56, Color(0.36, 0.4, 0.34), "Chests hide in bamboo and pine. Mora for the keen-eyed!"],
        ["Fisher Umi", 92, 192, Color(0.34, 0.42, 0.48), "The lake is calm today. Swim, but mind your stamina."],
        ["Child Renji", 20, 58, Color(0.5, 0.42, 0.3), "Hold jump while falling - you can glide like a crane!"]]
    for d in defs:
        var e = build_enemy("bandit", float(d[1]), float(d[2]))
        e["kind"] = "npc"
        e["name"] = d[0]
        e["line"] = d[4]
        e["bar"].visible = false
        e["bar_bg"].visible = false
        npcs.append(e)

# ============================================================
#  UI  (Genshin-style layout, muted realistic palette)
# ============================================================
func style(bg: Color, radius := 14, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.set_corner_radius_all(radius)
    if border.a > 0.0:
        s.set_border_width_all(2)
        s.border_color = border
    return s

func lbl(parent: Node, text: String, pos: Vector2, size := 20, color := Color(0.96, 0.94, 0.9), align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var l := Label.new()
    l.text = text
    l.position = pos
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
    l.add_theme_constant_override("shadow_offset_x", 2)
    l.add_theme_constant_override("shadow_offset_y", 2)
    l.horizontal_alignment = align
    parent.add_child(l)
    return l

func bar_ui(parent: Node, pos: Vector2, size: Vector2, fill: Color) -> Dictionary:
    var bg := Panel.new()
    bg.position = pos
    bg.size = size
    bg.add_theme_stylebox_override("panel", style(Color(0.05, 0.06, 0.07, 0.72), int(size.y / 2.0)))
    parent.add_child(bg)
    var fg := Panel.new()
    fg.position = Vector2(2, 2)
    fg.size = size - Vector2(4, 4)
    fg.add_theme_stylebox_override("panel", style(fill, int(size.y / 2.0)))
    bg.add_child(fg)
    return {"bg": bg, "fg": fg, "w": size.x - 4.0}

func set_bar(b: Dictionary, frac: float) -> void:
    b["fg"].size.x = max(2.0, b["w"] * clamp(frac, 0.0, 1.0))
    b["fg"].visible = frac > 0.005

func round_btn(parent: Node, text: String, center: Vector2, r: float, bg: Color, font := 17) -> Button:
    var b := Button.new()
    b.text = text
    b.position = center - Vector2(r, r)
    b.size = Vector2(r * 2, r * 2)
    b.add_theme_font_size_override("font_size", font)
    b.add_theme_color_override("font_color", Color(0.97, 0.95, 0.92))
    b.add_theme_stylebox_override("normal", style(bg, int(r), Color(1, 1, 1, 0.28)))
    b.add_theme_stylebox_override("hover", style(bg.lightened(0.12), int(r), Color(1, 1, 1, 0.4)))
    b.add_theme_stylebox_override("pressed", style(bg.darkened(0.18), int(r), Color(1, 1, 1, 0.55)))
    b.focus_mode = Control.FOCUS_NONE
    parent.add_child(b)
    return b

func anchor(c: Control, left: float, top: float, right: float, bottom: float, off := Vector4.ZERO) -> void:
    c.anchor_left = left
    c.anchor_top = top
    c.anchor_right = right
    c.anchor_bottom = bottom
    c.offset_left = off.x
    c.offset_top = off.y
    c.offset_right = off.z
    c.offset_bottom = off.w

func build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    ui["layer"] = layer
    # hurt vignette + swap flash
    var hurt := ColorRect.new()
    hurt.color = Color(0.55, 0.08, 0.05, 0)
    anchor(hurt, 0, 0, 1, 1)
    hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(hurt)
    ui["hurt"] = hurt
    var flash := ColorRect.new()
    flash.color = Color(1, 0.98, 0.92, 0)
    anchor(flash, 0, 0, 1, 1)
    flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(flash)
    ui["flash"] = flash
    # minimap top-left
    var mm := Panel.new()
    mm.position = Vector2(18, 16)
    mm.size = Vector2(168, 168)
    mm.add_theme_stylebox_override("panel", style(Color(0.1, 0.14, 0.12, 0.82), 84, Color(0.85, 0.8, 0.68, 0.75)))
    mm.clip_contents = true
    layer.add_child(mm)
    ui["minimap"] = mm
    var dots: Array = []
    var marks = [[0, 45, Color(0.9, 0.82, 0.6)], [0, -192, Color(0.8, 0.3, 0.22)], [72, 8, Color(0.75, 0.6, 0.45)],
        [128, 208, Color(0.45, 0.65, 0.8)], [-168, 82, Color(0.78, 0.6, 0.62)], [185, 70, Color(0.45, 0.62, 0.4)],
        [-205, -185, Color(0.9, 0.92, 0.94)], [-120, 155, Color(0.85, 0.75, 0.55)]]
    for mk in marks:
        var d := Panel.new()
        d.size = Vector2(9, 9)
        d.add_theme_stylebox_override("panel", style(mk[2], 5))
        mm.add_child(d)
        dots.append({"c": d, "x": float(mk[0]), "z": float(mk[1])})
    ui["mm_dots"] = dots
    var arrow = lbl(mm, "▲", Vector2(76, 68), 22, Color(1, 0.95, 0.8))
    arrow.pivot_offset = Vector2(11, 14)
    ui["mm_arrow"] = arrow
    lbl(mm, "N", Vector2(78, 4), 15, Color(0.92, 0.88, 0.76))
    # quest tracker under minimap
    var qp := Panel.new()
    qp.position = Vector2(18, 196)
    qp.size = Vector2(300, 64)
    qp.add_theme_stylebox_override("panel", style(Color(0.06, 0.07, 0.08, 0.62), 12))
    layer.add_child(qp)
    ui["quest_title"] = lbl(qp, "◆ Quest", Vector2(14, 6), 16, Color(0.92, 0.82, 0.58))
    ui["quest_text"] = lbl(qp, "", Vector2(14, 30), 17)
    # currency top-right
    var cur = lbl(layer, "", Vector2(-330, 16), 19, Color(0.95, 0.9, 0.78), HORIZONTAL_ALIGNMENT_RIGHT)
    anchor(cur, 1, 0, 1, 0, Vector4(-350, 14, -20, 44))
    ui["currency"] = cur
    # party icons top-right (Genshin style)
    ui["party"] = []
    for i in 2:
        var holder := Control.new()
        anchor(holder, 1, 0, 1, 0, Vector4(-118, 58 + i * 92, -18, 146 + i * 92))
        layer.add_child(holder)
        var nm = "REN\nRonin" if i == 0 else "YUNA\nMiko"
        var b = round_btn(holder, nm, Vector2(58, 40), 38, Color(0.16, 0.22, 0.34, 0.88) if i == 0 else Color(0.42, 0.18, 0.16, 0.88), 14)
        var idx = i
        b.pressed.connect(func() -> void: swap_hero(idx))
        var hb = bar_ui(holder, Vector2(14, 80), Vector2(76, 8), Color(0.45, 0.72, 0.38))
        ui["party"].append({"btn": b, "hp": hb, "holder": holder})
    # pause button
    var pause_b = round_btn(layer, "II", Vector2(0, 0), 24, Color(0.08, 0.09, 0.1, 0.7), 16)
    anchor(pause_b, 1, 0, 1, 0, Vector4(-64, 252, -16, 300))
    pause_b.pressed.connect(toggle_pause)
    # boss bar top-center
    var boss_holder := Control.new()
    anchor(boss_holder, 0.5, 0, 0.5, 0, Vector4(-260, 26, 260, 86))
    layer.add_child(boss_holder)
    boss_holder.visible = false
    ui["boss_holder"] = boss_holder
    ui["boss_name"] = lbl(boss_holder, "ONI OF THE CASTLE  Lv.30", Vector2(0, 0), 20, Color(0.96, 0.88, 0.76), HORIZONTAL_ALIGNMENT_CENTER)
    ui["boss_name"].size = Vector2(520, 28)
    ui["boss_bar"] = bar_ui(boss_holder, Vector2(10, 34), Vector2(500, 15), Color(0.72, 0.24, 0.18))
    # zone toast + dialog + interact prompt
    var zone = lbl(layer, "", Vector2.ZERO, 30, Color(0.97, 0.93, 0.84), HORIZONTAL_ALIGNMENT_CENTER)
    anchor(zone, 0.25, 0.16, 0.75, 0.16, Vector4(0, 0, 0, 44))
    ui["zone"] = zone
    var dlg = lbl(layer, "", Vector2.ZERO, 19, Color(0.96, 0.93, 0.86), HORIZONTAL_ALIGNMENT_CENTER)
    anchor(dlg, 0.2, 0.78, 0.8, 0.78, Vector4(0, 0, 0, 60))
    dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    ui["dialog"] = dlg
    var prompt = lbl(layer, "", Vector2.ZERO, 19, Color(1, 0.94, 0.78), HORIZONTAL_ALIGNMENT_CENTER)
    anchor(prompt, 0.3, 0.68, 0.7, 0.68, Vector4(0, 0, 0, 34))
    ui["prompt"] = prompt
    # bottom-center: name/level + HP + stamina
    var info := Control.new()
    anchor(info, 0.5, 1, 0.5, 1, Vector4(-190, -104, 190, -14))
    layer.add_child(info)
    ui["hero_name"] = lbl(info, "", Vector2(0, 0), 19, Color(0.97, 0.94, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
    ui["hero_name"].size = Vector2(380, 26)
    ui["hp_bar"] = bar_ui(info, Vector2(40, 30), Vector2(300, 16), Color(0.45, 0.72, 0.38))
    ui["hp_text"] = lbl(info, "", Vector2(0, 28), 15, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
    ui["hp_text"].size = Vector2(380, 20)
    ui["stam_bar"] = bar_ui(info, Vector2(90, 54), Vector2(200, 10), Color(0.85, 0.78, 0.45))
    # joystick visuals
    var joy_base := Panel.new()
    joy_base.size = Vector2(150, 150)
    joy_base.add_theme_stylebox_override("panel", style(Color(1, 1, 1, 0.1), 75, Color(1, 1, 1, 0.3)))
    joy_base.visible = false
    joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(joy_base)
    var joy_knob := Panel.new()
    joy_knob.size = Vector2(64, 64)
    joy_knob.add_theme_stylebox_override("panel", style(Color(1, 1, 1, 0.34), 32, Color(1, 1, 1, 0.5)))
    joy_knob.visible = false
    joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(joy_knob)
    ui["joy_base"] = joy_base
    ui["joy_knob"] = joy_knob
    # right-side action buttons (Genshin layout)
    var vp = get_viewport().get_visible_rect().size
    var atk = round_btn(layer, "⚔", Vector2(vp.x - 105, vp.y - 118), 52, Color(0.2, 0.2, 0.22, 0.78), 34)
    anchor(atk, 1, 1, 1, 1, Vector4(-157, -170, -53, -66))
    atk.button_down.connect(func() -> void: do_attack())
    ui["atk_btn"] = atk
    var skill = round_btn(layer, "SKILL", Vector2.ZERO, 40, Color(0.2, 0.34, 0.42, 0.85), 15)
    anchor(skill, 1, 1, 1, 1, Vector4(-252, -128, -172, -48))
    skill.button_down.connect(func() -> void: do_skill())
    ui["skill_btn"] = skill
    var burst_b = round_btn(layer, "BURST", Vector2.ZERO, 40, Color(0.42, 0.3, 0.16, 0.85), 15)
    anchor(burst_b, 1, 1, 1, 1, Vector4(-212, -222, -132, -142))
    burst_b.button_down.connect(func() -> void: do_burst())
    ui["burst_btn"] = burst_b
    var jump_b = round_btn(layer, "JUMP", Vector2.ZERO, 36, Color(0.16, 0.2, 0.18, 0.78), 14)
    anchor(jump_b, 1, 1, 1, 1, Vector4(-132, -262, -60, -190))
    jump_b.button_down.connect(func() -> void: jump_held = true; do_jump())
    jump_b.button_up.connect(func() -> void: jump_held = false)
    var run_b = round_btn(layer, "RUN", Vector2.ZERO, 34, Color(0.18, 0.24, 0.2, 0.78), 14)
    anchor(run_b, 1, 1, 1, 1, Vector4(-316, -104, -248, -36))
    run_b.button_down.connect(func() -> void: sprint_held = true)
    run_b.button_up.connect(func() -> void: sprint_held = false)
    var act_b = round_btn(layer, "F", Vector2.ZERO, 32, Color(0.5, 0.42, 0.24, 0.88), 20)
    anchor(act_b, 1, 1, 1, 1, Vector4(-368, -196, -304, -132))
    act_b.button_down.connect(func() -> void: do_interact())
    ui["act_btn"] = act_b
    # death overlay
    var death := Panel.new()
    anchor(death, 0, 0, 1, 1)
    death.add_theme_stylebox_override("panel", style(Color(0.04, 0.03, 0.03, 0.82), 0))
    death.visible = false
    layer.add_child(death)
    ui["death"] = death
    var dl = lbl(death, "You have fallen...\nThe shrine wind carries you back.", Vector2.ZERO, 30, Color(0.94, 0.88, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
    anchor(dl, 0.2, 0.38, 0.8, 0.38, Vector4(0, 0, 0, 110))
    # pause / travel menu
    var pause := Panel.new()
    anchor(pause, 0.5, 0.5, 0.5, 0.5, Vector4(-250, -280, 250, 280))
    pause.add_theme_stylebox_override("panel", style(Color(0.07, 0.08, 0.09, 0.94), 18, Color(0.8, 0.72, 0.55, 0.6)))
    pause.visible = false
    layer.add_child(pause)
    ui["pause"] = pause
    lbl(pause, "— PAUSED —", Vector2(0, 18), 26, Color(0.94, 0.88, 0.74), HORIZONTAL_ALIGNMENT_CENTER).size = Vector2(500, 36)
    lbl(pause, "Fast travel (unlocked shrines):", Vector2(36, 72), 18)
    ui["travel_box"] = VBoxContainer.new()
    ui["travel_box"].position = Vector2(36, 106)
    ui["travel_box"].size = Vector2(428, 300)
    ui["travel_box"].add_theme_constant_override("separation", 10)
    pause.add_child(ui["travel_box"])
    var resume = round_btn(pause, "RESUME", Vector2(250, 492), 34, Color(0.3, 0.4, 0.3, 0.95), 14)
    resume.size = Vector2(180, 52)
    resume.position = Vector2(160, 466)
    resume.pressed.connect(toggle_pause)
    lbl(pause, "WASD move · LMB/J attack · E skill · Q burst\nSpace jump/glide · Shift sprint · 1/2 swap · F interact", Vector2(36, 410), 15, Color(0.8, 0.78, 0.72))

func toggle_pause() -> void:
    paused_game = not paused_game
    ui["pause"].visible = paused_game
    if paused_game:
        for c in ui["travel_box"].get_children():
            c.queue_free()
        var any := false
        for s in shrines:
            if s["unlocked"]:
                any = true
                var b := Button.new()
                b.text = "⛩  " + s["label"]
                b.custom_minimum_size = Vector2(428, 46)
                b.add_theme_font_size_override("font_size", 18)
                b.add_theme_stylebox_override("normal", style(Color(0.14, 0.17, 0.2, 0.95), 10, Color(1, 1, 1, 0.25)))
                b.focus_mode = Control.FOCUS_NONE
                var target: Vector3 = s["pos"]
                b.pressed.connect(func() -> void:
                    p_pos = target + Vector3(0, 0.2, 4.5)
                    vy = 0.0
                    burst(p_pos + Vector3(0, 1.2, 0), Color(0.7, 0.85, 0.95), 34, 5.0)
                    toggle_pause())
                ui["travel_box"].add_child(b)
        if not any:
            var l = lbl(ui["travel_box"], "No shrines unlocked yet.\nFind a shrine and press F.", Vector2.ZERO, 17, Color(0.82, 0.8, 0.74))
            l.size = Vector2(428, 60)

# ============================================================
#  GAMEPLAY
# ============================================================
func hero() -> Dictionary:
    return heroes[active]

func swap_hero(idx: int) -> void:
    if idx == active or dead or heroes[idx]["hp"] <= 0.0:
        return
    active = idx
    swap_flash = 0.55
    burst(p_pos + Vector3(0, 1.1, 0), Color(0.65, 0.8, 0.9) if idx == 0 else Color(0.95, 0.6, 0.4), 30, 4.2)
    for i in 2:
        heroes[i]["root"].visible = i == active

func do_jump() -> void:
    if dead or paused_game:
        return
    if climbing:
        climbing = false
        vy = 6.5
        p_vel = Vector3(sin(p_yaw), 0, cos(p_yaw)) * -4.0
    elif grounded and not swimming:
        vy = 8.6
        grounded = false

func facing() -> Vector3:
    return Vector3(sin(p_yaw), 0, cos(p_yaw))

func damage_enemy(e: Dictionary, dmg: float, from_pos: Vector3, knock := 2.2) -> void:
    if e["state"] == "dead":
        return
    e["hp"] -= dmg
    e["hurt_t"] = 0.28
    e["state"] = "chase"
    energy = clamp(energy + dmg * 0.045, 0, 100)
    var dir = (e["pos"] - from_pos)
    dir.y = 0
    if dir.length() > 0.01:
        e["pos"] += dir.normalized() * knock * 0.16
    spawn_floater(e["pos"] + Vector3(rng.randf_range(-0.4, 0.4), 2.3 * e["scale"], 0), str(int(dmg)), Color(1, 0.92, 0.7))
    burst(e["pos"] + Vector3(0, 1.3 * e["scale"], 0), Color(0.75, 0.3, 0.22), 10, 3.2)
    if e["hp"] <= 0.0:
        e["hp"] = 0.0
        e["state"] = "dead"
        e["dead_t"] = 0.0
        kills += 1
        var loot = 90 if e["kind"] == "boss" else (38 if e["kind"] == "oni" else 16)
        for k in 3:
            var orb = sph(self, 0.13, glow_mat(Color(0.92, 0.78, 0.42), 1.8), e["pos"] + Vector3(rng.randf_range(-0.6, 0.6), 1.0, rng.randf_range(-0.6, 0.6)))
            orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            orbs.append({"n": orb, "v": Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(2.5, 4.2), rng.randf_range(-1.6, 1.6)), "val": loot / 3})
        if e["kind"] == "boss":
            gems += 160
            show_dialog("The Castle Oni has fallen. The valley breathes again. +160 gems")
        check_quest()

func damage_player(dmg: float) -> void:
    if dead:
        return
    var h = hero()
    h["hp"] = max(0.0, h["hp"] - dmg)
    hurt_t = 0.5
    shake = max(shake, 0.22)
    spawn_floater(p_pos + Vector3(0, 2.2, 0), str(int(dmg)), Color(1, 0.45, 0.38))
    if h["hp"] <= 0.0:
        var other = heroes[1 - active]
        if other["hp"] > 0.0:
            swap_hero(1 - active)
            show_dialog(h["name"] + " is down! " + other["name"] + " takes over.")
        else:
            dead = true
            dead_t = 0.0
            ui["death"].visible = true

func do_attack() -> void:
    if dead or paused_game or atk_cd > 0.0 or swimming or climbing:
        return
    atk_cd = 0.34
    atk_t = 0.34
    atk_step = (atk_step + 1) % 3
    hero()["katana"].visible = true
    p_vel += facing() * 2.4
    var dmg = [26.0, 28.0, 40.0][atk_step]
    for e in enemies:
        if e["state"] == "dead":
            continue
        var to = e["pos"] - p_pos
        to.y = 0
        var dist = to.length()
        if dist < 3.1 * e["scale"] and to.normalized().dot(facing()) > 0.25:
            damage_enemy(e, dmg * rng.randf_range(0.9, 1.12), p_pos, 3.4 if atk_step == 2 else 2.0)

func do_skill() -> void:
    var h = hero()
    if dead or paused_game or h["skill_cd"] > 0.0:
        return
    h["skill_cd"] = 6.0
    h["katana"].visible = true
    atk_t = 0.45
    atk_step = 2
    if active == 0:
        # Ren: wind slash projectile
        var n = node3(self, p_pos + Vector3(0, 1.35, 0) + facing() * 0.8, p_yaw)
        var blade = box(n, Vector3(1.5, 0.5, 0.08), glow_mat(Color(0.55, 0.85, 0.8), 2.0), Vector3.ZERO)
        blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        projectiles.append({"n": n, "v": facing() * 24.0, "t": 1.4, "dmg": 55.0})
    else:
        # Yuna: fire wave cone
        burst(p_pos + facing() * 2.2 + Vector3(0, 1.0, 0), Color(0.95, 0.45, 0.2), 44, 6.5)
        spawn_ring(p_pos, Color(0.95, 0.5, 0.22, 0.8), 6.5)
        for e in enemies:
            if e["state"] == "dead":
                continue
            var to = e["pos"] - p_pos
            to.y = 0
            if to.length() < 7.0 and to.normalized().dot(facing()) > 0.1:
                damage_enemy(e, 62.0, p_pos, 4.5)

func do_burst() -> void:
    if dead or paused_game or energy < 100.0:
        return
    energy = 0.0
    atk_t = 0.6
    atk_step = 2
    hero()["katana"].visible = true
    shake = 0.55
    var col = Color(0.5, 0.9, 0.85) if active == 0 else Color(1.0, 0.55, 0.25)
    burst(p_pos + Vector3(0, 1.4, 0), col, 80, 9.0)
    spawn_ring(p_pos, Color(col.r, col.g, col.b, 0.85), 11.0)
    for e in enemies:
        if e["state"] == "dead":
            continue
        if e["pos"].distance_to(p_pos) < 11.0:
            damage_enemy(e, 150.0, p_pos, 7.0)

func spawn_ring(pos: Vector3, color: Color, max_r: float) -> void:
    var m := TorusMesh.new()
    m.inner_radius = 0.92
    m.outer_radius = 1.0
    m.rings = 40
    m.ring_segments = 8
    var mi := MeshInstance3D.new()
    mi.mesh = m
    mi.material_override = alpha_mat(color, 0.2)
    mi.position = pos + Vector3(0, 0.35, 0)
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    rings.append({"n": mi, "t": 0.0, "max": max_r})

func spawn_floater(pos: Vector3, text: String, color: Color) -> void:
    var l := Label3D.new()
    l.text = text
    l.font_size = 64
    l.pixel_size = 0.011
    l.modulate = color
    l.outline_size = 10
    l.outline_modulate = Color(0.08, 0.06, 0.05, 0.9)
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.no_depth_test = true
    l.position = pos
    add_child(l)
    floaters.append({"n": l, "t": 0.0})

func show_dialog(text: String) -> void:
    ui["dialog"].text = text
    dialog_t = 4.2

func do_interact() -> void:
    if near_interact == null or dead or paused_game:
        return
    var kind = near_interact["kind"]
    var ref = near_interact["ref"]
    if kind == "chest" and not ref["opened"]:
        ref["opened"] = true
        chests_opened += 1
        var tw := create_tween()
        tw.tween_property(ref["lid"], "rotation:x", -1.85, 0.55).set_trans(Tween.TRANS_BACK)
        var gain_m = rng.randi_range(60, 140)
        var gain_g = rng.randi_range(5, 20)
        mora += gain_m
        gems += gain_g
        burst(ref["pos"] + Vector3(0, 1.2, 0), Color(0.95, 0.8, 0.4), 46, 5.5)
        show_dialog("Chest opened!  +%d Mora   +%d gems" % [gain_m, gain_g])
        check_quest()
    elif kind == "shrine":
        if not ref["unlocked"]:
            ref["unlocked"] = true
            ref["light"].light_energy = 1.1
            ref["orb"].material_override = glow_mat(Color(0.6, 0.9, 1.0), 2.6)
            gems += 20
            burst(ref["pos"] + Vector3(0, 2.2, 0), Color(0.6, 0.85, 1.0), 50, 5.0)
            show_dialog(ref["label"] + " unlocked! Fast travel from pause menu. +20 gems")
            check_quest()
        for h in heroes:
            h["hp"] = h["maxhp"]
        stamina = 100.0
        show_dialog("Party healed at the shrine.")
    elif kind == "npc":
        show_dialog(ref["name"] + ": \"" + ref["line"] + "\"")

func quest_text() -> String:
    match quest:
        0: return "Visit the Village Shrine (east side of village)"
        1: return "Defeat bandits / oni  (%d / 3)" % mini(kills, 3)
        2: return "Open a treasure chest  (%d / 1)" % mini(chests_opened, 1)
        3: return "Unlock another shrine waypoint"
        4: return "Defeat the Oni of the Castle (far north)"
        _: return "Free roam — explore the valley, samurai."
    return ""

func check_quest() -> void:
    var before = quest
    if quest == 1 and kills >= 3:
        quest = 2
    elif quest == 2 and chests_opened >= 1:
        quest = 3
    elif quest == 4 and boss != null and boss["state"] == "dead":
        quest = 5
    if quest != before:
        gems += 30
        show_dialog("Quest complete! +30 gems — " + quest_text())

func zone_at(x: float, z: float) -> String:
    if Vector2(x, z + 192).length() < 58: return "🏯 Castle of the Oni"
    if Vector2(x + 205, z + 185).length() < 95: return "🏔 Snow Mountain"
    if Vector2(x - 185, z - 70).length() < 72: return "🎋 Bamboo Forest"
    if Vector2(x + 168, z - 82).length() < 66: return "🌸 Sakura Grove"
    if x > 120 and z < -30: return "🌲 Pine Forest"
    if Vector2(x - 128, z - 208).length() < 58: return "🌊 Mirror Lake"
    if abs(x - 108) < 26 and z > -150 and z < 190: return "🏞 River"
    if Vector2(x + 120, z - 155).length() < 58: return "🏡 South Hamlet"
    if z > 232: return "🏖 Southern Shore"
    if Vector2(x, z - 45).length() < 72: return "🏡 Village"
    if x < -150 and z > 60: return "🌾 Rice Terraces"
    return "🍃 The Valley"

# ============================================================
#  INPUT
# ============================================================
func _unhandled_input(event: InputEvent) -> void:
    var vp = get_viewport().get_visible_rect().size
    if event is InputEventScreenTouch:
        var t = event as InputEventScreenTouch
        if t.pressed:
            touches[t.index] = t.position
            if t.position.x < vp.x * 0.42 and joy_id == -1:
                joy_id = t.index
                joy_origin = t.position
                ui["joy_base"].visible = true
                ui["joy_knob"].visible = true
                ui["joy_base"].position = joy_origin - Vector2(75, 75)
                ui["joy_knob"].position = joy_origin - Vector2(32, 32)
            elif cam_touch_id == -1:
                cam_touch_id = t.index
        else:
            touches.erase(t.index)
            if t.index == joy_id:
                joy_id = -1
                joy_vec = Vector2.ZERO
                ui["joy_base"].visible = false
                ui["joy_knob"].visible = false
            if t.index == cam_touch_id:
                cam_touch_id = -1
            pinch_dist = 0.0
    elif event is InputEventScreenDrag:
        var d = event as InputEventScreenDrag
        touches[d.index] = d.position
        if touches.size() == 2:
            var pts = touches.values()
            var dist = (pts[0] as Vector2).distance_to(pts[1])
            if pinch_dist > 0.0:
                cam_dist = clamp(cam_dist - (dist - pinch_dist) * 0.035, 4.5, 15.0)
            pinch_dist = dist
        elif d.index == joy_id:
            var off = d.position - joy_origin
            if off.length() > 62.0:
                off = off.normalized() * 62.0
            joy_vec = off / 62.0
            ui["joy_knob"].position = joy_origin + off - Vector2(32, 32)
        elif d.index == cam_touch_id:
            cam_yaw -= d.relative.x * 0.0052
            cam_pitch = clamp(cam_pitch + d.relative.y * 0.004, -0.12, 1.15)
    elif event is InputEventMouseButton:
        var mb = event as InputEventMouseButton
        if mb.button_index == MOUSE_BUTTON_LEFT:
            if mb.pressed and mb.position.x < vp.x * 0.42 and joy_id == -1:
                joy_id = 99
                joy_origin = mb.position
                ui["joy_base"].visible = true
                ui["joy_knob"].visible = true
                ui["joy_base"].position = joy_origin - Vector2(75, 75)
                ui["joy_knob"].position = joy_origin - Vector2(32, 32)
            elif mb.pressed:
                mouse_drag = true
                do_attack()
            else:
                mouse_drag = false
                if joy_id == 99:
                    joy_id = -1
                    joy_vec = Vector2.ZERO
                    ui["joy_base"].visible = false
                    ui["joy_knob"].visible = false
        elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
            cam_dist = clamp(cam_dist - 0.8, 4.5, 15.0)
        elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
            cam_dist = clamp(cam_dist + 0.8, 4.5, 15.0)
    elif event is InputEventMouseMotion and mouse_drag:
        var mm = event as InputEventMouseMotion
        cam_yaw -= mm.relative.x * 0.005
        cam_pitch = clamp(cam_pitch + mm.relative.y * 0.004, -0.12, 1.15)
    elif event is InputEventMouseMotion and joy_id == 99:
        var mm2 = event as InputEventMouseMotion
        var off2 = mm2.position - joy_origin
        if off2.length() > 62.0:
            off2 = off2.normalized() * 62.0
        joy_vec = off2 / 62.0
        ui["joy_knob"].position = joy_origin + off2 - Vector2(32, 32)

func keyboard_input() -> Vector2:
    var v := Vector2.ZERO
    if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
    return v

var key_prev := {}
func key_tapped(code: Key) -> bool:
    var now = Input.is_key_pressed(code)
    var was = bool(key_prev.get(code, false))
    key_prev[code] = now
    return now and not was

# ============================================================
#  ANIMATION (procedural, realistic restraint)
# ============================================================
func animate_figure(f: Dictionary, speed: float, dt: float, mode: String) -> void:
    if f.get("anim") != null:
        animate_model(f, speed, mode)
        return
    var arms: Array = f["arms"]
    var legs: Array = f["legs"]
    var spine: Node3D = f["spine"]
    var hips: Node3D = f["hips"]
    var moving = clamp(speed / 5.0, 0.0, 1.6)
    var swing = sin(run_phase) * 0.85 * moving
    var breathe = sin(time * 1.7) * 0.02
    hips.position.y = (1.78 if not f.get("female", false) else 1.68) * 0.52 + abs(sin(run_phase)) * 0.05 * moving + breathe * 0.4
    spine.rotation.x = 0.06 * moving + breathe
    spine.rotation.y = sin(run_phase) * 0.09 * moving
    if mode == "attack":
        var t = 1.0 - atk_t / 0.45
        var arc = sin(clamp(t, 0.0, 1.0) * PI)
        arms[1]["sh"].rotation = Vector3(-2.3 * arc + 0.4, 0, -0.5 * arc)
        arms[1]["el"].rotation.x = -0.5 * arc
        arms[0]["sh"].rotation = Vector3(0.7 * arc, 0, 0.35)
        spine.rotation.y = (0.75 if atk_step % 2 == 0 else -0.75) * arc
        legs[0]["hip"].rotation.x = -0.35
        legs[1]["hip"].rotation.x = 0.3
        legs[0]["knee"].rotation.x = 0.45
        legs[1]["knee"].rotation.x = 0.25
    elif mode == "glide":
        arms[0]["sh"].rotation = Vector3(-0.4, 0, 1.25)
        arms[1]["sh"].rotation = Vector3(-0.4, 0, -1.25)
        arms[0]["el"].rotation.x = -0.15
        arms[1]["el"].rotation.x = -0.15
        legs[0]["hip"].rotation.x = 0.22
        legs[1]["hip"].rotation.x = 0.3
        legs[0]["knee"].rotation.x = 0.3
        legs[1]["knee"].rotation.x = 0.38
        spine.rotation.x = 0.32
    elif mode == "climb":
        var c = sin(time * 5.2)
        arms[0]["sh"].rotation = Vector3(-2.7 + c * 0.55, 0, 0.25)
        arms[1]["sh"].rotation = Vector3(-2.7 - c * 0.55, 0, -0.25)
        legs[0]["hip"].rotation.x = -0.9 + c * 0.5
        legs[1]["hip"].rotation.x = -0.9 - c * 0.5
        legs[0]["knee"].rotation.x = 1.0
        legs[1]["knee"].rotation.x = 1.0
        spine.rotation.x = 0.18
    elif mode == "swim":
        var s2 = sin(time * 4.4)
        arms[0]["sh"].rotation = Vector3(s2 * 1.6 - 0.6, 0, 0.5)
        arms[1]["sh"].rotation = Vector3(-s2 * 1.6 - 0.6, 0, -0.5)
        legs[0]["hip"].rotation.x = s2 * 0.55
        legs[1]["hip"].rotation.x = -s2 * 0.55
        legs[0]["knee"].rotation.x = 0.4
        legs[1]["knee"].rotation.x = 0.4
        spine.rotation.x = 0.55
    elif mode == "air":
        arms[0]["sh"].rotation = Vector3(-0.7, 0, 0.55)
        arms[1]["sh"].rotation = Vector3(-0.9, 0, -0.55)
        legs[0]["hip"].rotation.x = -0.5
        legs[1]["hip"].rotation.x = 0.35
        legs[0]["knee"].rotation.x = 0.8
        legs[1]["knee"].rotation.x = 0.4
    else:
        arms[0]["sh"].rotation = Vector3(swing, 0, 0.1 + breathe)
        arms[1]["sh"].rotation = Vector3(-swing, 0, -0.1 - breathe)
        arms[0]["el"].rotation.x = -0.35 - 0.4 * moving
        arms[1]["el"].rotation.x = -0.35 - 0.4 * moving
        legs[0]["hip"].rotation.x = -swing * 1.05
        legs[1]["hip"].rotation.x = swing * 1.05
        legs[0]["knee"].rotation.x = max(0.0, -cos(run_phase)) * 1.05 * moving + 0.04
        legs[1]["knee"].rotation.x = max(0.0, cos(run_phase)) * 1.05 * moving + 0.04
    for hp in f.get("hair", []):
        hp.rotation.x = 0.1 + moving * 0.35 + sin(time * 2.3) * 0.05

# ============================================================
#  UPDATE
# ============================================================
func _process(dt: float) -> void:
    dt = min(dt, 0.05)
    time += dt
    if load_layer and load_layer.visible:
        load_t += dt
        if load_t > 15.0:
            load_layer.visible = false  # never block forever; models pop in when ready
    if key_tapped(KEY_ESCAPE) or key_tapped(KEY_P):
        toggle_pause()
    if paused_game:
        return
    if key_tapped(KEY_1): swap_hero(0)
    if key_tapped(KEY_2): swap_hero(1)
    if key_tapped(KEY_J): do_attack()
    if key_tapped(KEY_E): do_skill()
    if key_tapped(KEY_Q): do_burst()
    if key_tapped(KEY_F): do_interact()
    if key_tapped(KEY_SPACE):
        jump_held = true
        do_jump()
    if not Input.is_key_pressed(KEY_SPACE) and joy_id != -2:
        if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
            jump_held = jump_held and false
    atk_cd = max(0.0, atk_cd - dt)
    atk_t = max(0.0, atk_t - dt)
    if atk_t <= 0.0:
        hero()["katana"].visible = false
    for h in heroes:
        h["skill_cd"] = max(0.0, h["skill_cd"] - dt)
        if h["hp"] > 0.0 and h != hero():
            h["hp"] = min(h["maxhp"], h["hp"] + dt * 0.7)
    hurt_t = max(0.0, hurt_t - dt)
    shake = max(0.0, shake - dt * 1.6)
    swap_flash = max(0.0, swap_flash - dt * 1.8)
    if dialog_t > 0.0:
        dialog_t -= dt
        if dialog_t <= 0.0:
            ui["dialog"].text = ""
    if dead:
        dead_t += dt
        if hero().get("anim") != null:
            play_clip(hero(), "death", 1.0)
        else:
            hero()["root"].rotation.x = lerpf(hero()["root"].rotation.x, -PI / 2.0 + 0.12, dt * 3.5)
        if dead_t > 2.6:
            dead = false
            ui["death"].visible = false
            hero()["root"].rotation.x = 0.0
            var best = shrines[0]
            var bd = 1e9
            for s in shrines:
                if s["unlocked"] and s["pos"].distance_to(p_pos) < bd:
                    bd = s["pos"].distance_to(p_pos)
                    best = s
            p_pos = best["pos"] + Vector3(0, 0.2, 4.5)
            for h in heroes:
                h["hp"] = h["maxhp"]
            show_dialog("Revived at " + best["label"])
    else:
        update_player(dt)
    update_enemies(dt)
    update_npcs(dt)
    update_fx(dt)
    update_environment(dt)
    update_camera(dt)
    update_ui(dt)
    # quest 0/3 distance checks
    if quest == 0 and p_pos.distance_to(shrines[0]["pos"]) < 7.0:
        quest = 1
        gems += 30
        show_dialog("Quest complete! +30 gems — " + quest_text())
    if quest == 3:
        var unlocked_count := 0
        for s in shrines:
            if s["unlocked"]:
                unlocked_count += 1
        if unlocked_count >= 2:
            quest = 4
            gems += 30
            show_dialog("Quest complete! +30 gems — " + quest_text())

func update_player(dt: float) -> void:
    var input_v = joy_vec
    var kb = keyboard_input()
    if kb.length() > 0.01:
        input_v = kb.normalized()
    var want_sprint = sprint_held or Input.is_key_pressed(KEY_SHIFT)
    var ground = ground_h(p_pos.x, p_pos.z)
    swimming = ground < -0.75 and p_pos.y <= WATER_Y + 0.35 and not gliding
    # camera-relative move direction
    var fwd = Vector3(sin(cam_yaw), 0, cos(cam_yaw))
    var right = Vector3(fwd.z, 0, -fwd.x)
    var move = (right * input_v.x - fwd * input_v.y)
    var mag = clamp(input_v.length(), 0.0, 1.0)
    if move.length() > 0.01:
        move = move.normalized() * mag
    sprinting = want_sprint and mag > 0.55 and stamina > 1.0 and not swimming and not climbing
    var speed = 3.1 if swimming else (8.6 if sprinting else 5.4)
    if gliding:
        speed = 10.5
    # climbing check: steep ground ahead while pushing forward
    if grounded and mag > 0.5 and not swimming:
        var ahead = p_pos + move.normalized() * 1.3
        if ground_h(ahead.x, ahead.z) - ground > 1.15 and stamina > 2.0:
            climbing = true
    if climbing:
        if stamina <= 0.0 or mag < 0.15:
            climbing = false
        else:
            stamina = max(0.0, stamina - dt * 13.0)
            p_pos.y += dt * 2.3
            p_pos += move.normalized() * dt * 1.1
            p_yaw = lerp_angle(p_yaw, atan2(move.x, move.z), dt * 8.0)
            if slope_at(p_pos.x, p_pos.z) < 0.75 and ground_h(p_pos.x, p_pos.z) >= p_pos.y - 1.2:
                climbing = false
                grounded = true
    if not climbing:
        var accel = 11.0 if grounded else 4.5
        var target = move * speed
        if gliding:
            target = facing() * speed + move * 2.0
        p_vel.x = lerpf(p_vel.x, target.x, clamp(dt * accel, 0, 1))
        p_vel.z = lerpf(p_vel.z, target.z, clamp(dt * accel, 0, 1))
        p_pos.x += p_vel.x * dt
        p_pos.z += p_vel.z * dt
        if mag > 0.12 and not gliding:
            p_yaw = lerp_angle(p_yaw, atan2(move.x, move.z), dt * 11.0)
        elif gliding and mag > 0.12:
            p_yaw = lerp_angle(p_yaw, atan2(move.x, move.z), dt * 2.6)
    p_pos.x = clamp(p_pos.x, -WORLD, WORLD)
    p_pos.z = clamp(p_pos.z, -WORLD, WORLD)
    # building / prop collision (circle push-out)
    for c in colliders:
        var cp: Vector2 = c["p"]
        var d = Vector2(p_pos.x, p_pos.z) - cp
        var rr: float = c["r"]
        if d.length_squared() < rr * rr and d.length_squared() > 0.0001 and p_pos.y < ground_h(cp.x, cp.y) + 6.0:
            var push = cp + d.normalized() * rr
            p_pos.x = push.x
            p_pos.z = push.y
    ground = ground_h(p_pos.x, p_pos.z)
    # vertical
    if swimming:
        gliding = false
        vy = 0.0
        p_pos.y = lerpf(p_pos.y, WATER_Y - 0.55 + sin(time * 2.2) * 0.07, dt * 6.0)
        grounded = false
        if mag > 0.2:
            stamina = max(0.0, stamina - dt * 4.5)
            if stamina <= 0.0:
                damage_player(dt * 3.0)
    elif climbing:
        grounded = false
        vy = 0.0
    else:
        var fall_h = p_pos.y - ground
        gliding = not grounded and vy < 0.5 and jump_held and fall_h > 3.2 and stamina > 0.0
        if gliding:
            vy = lerpf(vy, -1.7, dt * 5.0)
            stamina = max(0.0, stamina - dt * 7.0)
        else:
            vy -= GRAV * dt
        p_pos.y += vy * dt
        if p_pos.y <= ground:
            if vy < -17.0:
                damage_player((-vy - 17.0) * 2.2)
            p_pos.y = ground
            vy = 0.0
            grounded = true
            gliding = false
        else:
            grounded = p_pos.y - ground < 0.08
    if sprinting and mag > 0.2:
        stamina = max(0.0, stamina - dt * 15.0)
    elif grounded and not climbing:
        stamina = min(100.0, stamina + dt * 19.0)
    var h_speed = Vector2(p_vel.x, p_vel.z).length()
    run_phase += dt * (2.2 + h_speed * 1.55)
    var h = hero()
    h["root"].position = p_pos
    h["root"].rotation.y = p_yaw
    h["glider"].visible = gliding
    var mode = "run"
    if atk_t > 0.0: mode = "attack"
    elif gliding: mode = "glide"
    elif climbing: mode = "climb"
    elif swimming: mode = "swim"
    elif not grounded: mode = "air"
    animate_figure(h, h_speed, dt, mode)
    # interact scan
    near_interact = null
    var best_d = 3.6
    for c in chests:
        if not c["opened"]:
            var d = c["pos"].distance_to(p_pos)
            if d < best_d:
                best_d = d
                near_interact = {"kind": "chest", "ref": c, "label": "Open chest"}
    for s in shrines:
        var d2 = s["pos"].distance_to(p_pos)
        if d2 < best_d + 1.2:
            best_d = d2
            near_interact = {"kind": "shrine", "ref": s, "label": ("Pray / heal" if s["unlocked"] else "Unlock waypoint")}
    for n in npcs:
        var d3 = n["pos"].distance_to(p_pos)
        if d3 < best_d:
            best_d = d3
            near_interact = {"kind": "npc", "ref": n, "label": "Talk to " + n["name"]}
    # zone toast
    var z = zone_at(p_pos.x, p_pos.z)
    if z != zone_name:
        zone_name = z
        zone_t = 2.8
        ui["zone"].text = z
    zone_t = max(0.0, zone_t - dt)

func update_enemies(dt: float) -> void:
    for e in enemies:
        var root: Node3D = e["root"]
        if e["state"] == "dead":
            e["dead_t"] += dt
            if e.get("anim") != null:
                play_clip(e, "death", 1.0)
            else:
                root.rotation.x = lerpf(root.rotation.x, -PI / 2.0 + 0.1, dt * 4.0)
            e["bar"].visible = false
            e["bar_bg"].visible = false
            if e["dead_t"] > 26.0 and e["kind"] != "boss":
                e["hp"] = e["maxhp"]
                e["state"] = "idle"
                e["pos"] = Vector3(e["home"].x, ground_h(e["home"].x, e["home"].z), e["home"].z)
                root.rotation.x = 0.0
                e["bar"].visible = true
                e["bar_bg"].visible = true
            continue
        e["hurt_t"] = max(0.0, e["hurt_t"] - dt)
        e["atk_t"] = max(0.0, e["atk_t"] - dt)
        e["atk_anim_t"] = max(0.0, e.get("atk_anim_t", 0.0) - dt)
        var to_p = p_pos - e["pos"]
        to_p.y = 0
        var dist = to_p.length()
        var aggro = 30.0 if e["kind"] == "boss" else 19.0
        var speed_now := 0.0
        if dist < aggro and not dead:
            e["state"] = "chase"
        elif dist > aggro * 1.7:
            e["state"] = "idle"
        if e["state"] == "chase":
            e["yaw"] = lerp_angle(e["yaw"], atan2(to_p.x, to_p.z), dt * 6.0)
            var reach = 2.3 * e["scale"]
            if dist > reach:
                var sp: float = e["speed"]
                if e["kind"] == "boss" and e["hp"] < e["maxhp"] * 0.35:
                    sp *= 1.45
                e["pos"] += to_p.normalized() * sp * dt
                speed_now = sp
            elif e["atk_t"] <= 0.0:
                e["atk_t"] = 1.45 if e["kind"] != "boss" else 1.9
                e["windup"] = 0.42
            if e.get("windup", 0.0) > 0.0:
                e["windup"] -= dt
                e["arms"][1]["sh"].rotation.x = -2.5
                if e["windup"] <= 0.0:
                    e["arms"][1]["sh"].rotation.x = 0.6
                    e["atk_anim_t"] = 0.55
                    if dist < reach + 1.1:
                        damage_player(e["dmg"] * rng.randf_range(0.85, 1.15))
                    if e["kind"] == "boss":
                        spawn_ring(e["pos"], Color(0.85, 0.35, 0.2, 0.8), 7.0)
                        shake = max(shake, 0.3)
                        if dist < 7.0 and grounded:
                            damage_player(12.0)
        else:
            e["t"] -= dt
            if e["t"] <= 0.0:
                e["t"] = rng.randf_range(2.0, 4.5)
                e["yaw"] = rng.randf() * TAU
            var home_d = Vector2(e["pos"].x - e["home"].x, e["pos"].z - e["home"].z).length()
            if home_d < 9.0:
                e["pos"] += Vector3(sin(e["yaw"]), 0, cos(e["yaw"])) * 1.1 * dt
                speed_now = 1.1
            else:
                e["yaw"] = atan2(e["home"].x - e["pos"].x, e["home"].z - e["pos"].z)
        e["pos"].y = ground_h(e["pos"].x, e["pos"].z)
        root.position = e["pos"]
        root.rotation.y = e["yaw"]
        var saved_phase = run_phase
        run_phase = time * (3.0 + speed_now * 1.6) + e["phase"]
        animate_figure(e, speed_now, dt, "run")
        run_phase = saved_phase
        if e["hurt_t"] > 0.0:
            root.position += Vector3(rng.randf_range(-0.05, 0.05), 0.03, rng.randf_range(-0.05, 0.05))
        # hp bar billboard-ish: face camera yaw
        var frac = e["hp"] / e["maxhp"]
        e["bar"].scale.x = max(0.001, frac)
        e["bar"].position.x = -(1.0 - frac) * 0.5
        e["bar"].visible = frac < 0.999 and dist < 42.0
        e["bar_bg"].visible = e["bar"].visible

func update_npcs(dt: float) -> void:
    for n in npcs:
        n["t"] -= dt
        if n["t"] <= 0.0:
            n["t"] = rng.randf_range(3.0, 6.0)
            n["yaw"] = rng.randf() * TAU
        var home_d = Vector2(n["pos"].x - n["home"].x, n["pos"].z - n["home"].z).length()
        var sp := 0.0
        if home_d < 7.0 and n["pos"].distance_to(p_pos) > 3.0:
            n["pos"] += Vector3(sin(n["yaw"]), 0, cos(n["yaw"])) * 0.9 * dt
            sp = 0.9
        elif n["pos"].distance_to(p_pos) <= 3.0:
            n["yaw"] = lerp_angle(n["yaw"], atan2(p_pos.x - n["pos"].x, p_pos.z - n["pos"].z), dt * 5.0)
        n["pos"].y = ground_h(n["pos"].x, n["pos"].z)
        n["root"].position = n["pos"]
        n["root"].rotation.y = n["yaw"]
        var saved = run_phase
        run_phase = time * 4.2 + n["phase"]
        animate_figure(n, sp, dt, "run")
        run_phase = saved

func update_fx(dt: float) -> void:
    for i in range(projectiles.size() - 1, -1, -1):
        var pr = projectiles[i]
        pr["t"] -= dt
        pr["n"].position += pr["v"] * dt
        pr["n"].rotation.z += dt * 9.0
        burst(pr["n"].position, Color(0.55, 0.85, 0.8), 2, 0.8)
        var hit := false
        for e in enemies:
            if e["state"] != "dead" and e["pos"].distance_to(pr["n"].position) < 1.7 * e["scale"]:
                damage_enemy(e, pr["dmg"], p_pos, 4.0)
                hit = true
                break
        if hit or pr["t"] <= 0.0 or pr["n"].position.y < ground_h(pr["n"].position.x, pr["n"].position.z):
            pr["n"].queue_free()
            projectiles.remove_at(i)
    for i in range(floaters.size() - 1, -1, -1):
        var f = floaters[i]
        f["t"] += dt
        f["n"].position.y += dt * 1.35
        f["n"].modulate.a = clamp(1.15 - f["t"], 0.0, 1.0)
        if f["t"] > 1.1:
            f["n"].queue_free()
            floaters.remove_at(i)
    for i in range(rings.size() - 1, -1, -1):
        var r = rings[i]
        r["t"] += dt * 2.1
        var s = lerpf(0.4, r["max"], clamp(r["t"], 0.0, 1.0))
        r["n"].scale = Vector3(s, 1, s)
        r["n"].material_override.albedo_color.a = 0.85 * (1.0 - clamp(r["t"], 0.0, 1.0))
        if r["t"] >= 1.0:
            r["n"].queue_free()
            rings.remove_at(i)
    for i in range(orbs.size() - 1, -1, -1):
        var o = orbs[i]
        var to = (p_pos + Vector3(0, 1.1, 0)) - o["n"].position
        if to.length() < 6.5:
            o["v"] = o["v"].lerp(to.normalized() * 13.0, dt * 6.0)
        else:
            o["v"].y -= 9.0 * dt
        o["n"].position += o["v"] * dt
        if to.length() < 0.85:
            mora += int(o["val"])
            o["n"].queue_free()
            orbs.remove_at(i)
    for c in clouds:
        c.position.x += dt * 1.6
        if c.position.x > 340.0:
            c.position.x = -340.0
    for b in birds:
        b["a"] += dt * b["sp"]
        var bn: Node3D = b["n"]
        bn.position = Vector3(cos(b["a"]) * b["r"], b["h"] + sin(time * 0.9 + b["r"]) * 2.2, sin(b["a"]) * b["r"])
        bn.rotation.y = -b["a"]
        bn.rotation.z = sin(time * 7.0 + b["r"]) * 0.22
    for wm in waterfall_mats:
        wm.albedo_color.a = 0.48 + 0.12 * sin(time * 6.0)
    for s in shrines:
        s["orb"].position.y = 2.1 + sin(time * 2.0 + s["pos"].x) * 0.14
        s["orb"].rotation.y += dt * 1.6

func update_environment(dt: float) -> void:
    day_t = fmod(day_t + dt / 320.0, 1.0)
    var sun_a = (day_t - 0.25) * TAU
    var elev = sin(sun_a)
    sun.rotation = Vector3(-max(elev, -0.25) * 1.15 - 0.18, day_t * TAU * 0.55 + 0.6, 0)
    var day_f = clamp(elev * 1.6 + 0.25, 0.0, 1.0)
    sun.light_energy = lerpf(0.14, 1.55, day_f)
    sun.light_color = Color(0.98, 0.45, 0.22).lerp(Color(1.0, 0.78, 0.5), clamp(elev * 2.2, 0.0, 1.0))
    sky_mat.sky_top_color = Color(0.03, 0.06, 0.16).lerp(Color(0.1, 0.38, 0.58), day_f)
    sky_mat.sky_horizon_color = Color(0.24, 0.16, 0.26).lerp(Color(0.98, 0.62, 0.34), day_f)
    if elev > -0.1 and elev < 0.38:
        sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(Color(1.0, 0.5, 0.24), 0.65)
    env.ambient_light_energy = lerpf(0.24, 0.62, day_f)
    env.glow_intensity = lerpf(0.95, 0.45, day_f)
    var lantern_e = lerpf(3.2, 0.7, day_f)
    for lg in lantern_glow_mats:
        lg.emission_energy_multiplier = lantern_e
    if fireflies:
        fireflies.emitting = day_f < 0.45
        fireflies.position = p_pos + Vector3(0, 1.6, 0)
    if petals:
        petals.position = p_pos + Vector3(0, 7.0, 0)
    for i in banners.size():
        banners[i].rotation.z = sin(time * 1.9 + i * 1.37) * 0.09
        banners[i].rotation.x = sin(time * 1.3 + i * 0.91) * 0.05
    weather_t -= dt
    if weather_t <= 0.0:
        weather_t = rng.randf_range(60.0, 110.0)
        weather = [0, 0, 0, 1, 2][rng.randi_range(0, 4)]
    rain.emitting = weather == 1
    rain.position = p_pos + Vector3(0, 24, 0)
    var target_fog = 0.006 if weather == 2 else (0.0032 if weather == 1 else 0.0021)
    env.fog_density = lerpf(env.fog_density, target_fog, dt * 0.4)
    env.fog_light_color = Color(0.92, 0.66, 0.46).lerp(Color(0.1, 0.14, 0.24), 1.0 - day_f)

func update_camera(dt: float) -> void:
    var target = p_pos + Vector3(0, 1.72, 0)
    var back = Vector3(-sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), -cos(cam_yaw) * cos(cam_pitch))
    var want = target + back * cam_dist
    var min_y = ground_h(want.x, want.z) + 0.55
    want.y = max(want.y, min_y)
    if camera.position == Vector3.ZERO:
        camera.position = want
    camera.position = camera.position.lerp(want, clamp(dt * 9.0, 0, 1))
    if shake > 0.0:
        camera.position += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake * 0.14
    camera.look_at(target + Vector3(sin(cam_yaw), 0, cos(cam_yaw)) * 1.6, Vector3.UP)
    var target_fov = 69.0 if sprinting else (66.0 if gliding else 62.0)
    camera.fov = lerpf(camera.fov, target_fov, dt * 4.0)

func update_ui(dt: float) -> void:
    var h = hero()
    ui["hero_name"].text = "%s · %s   Lv.%d" % [h["name"], h["title"], h["level"]]
    set_bar(ui["hp_bar"], h["hp"] / h["maxhp"])
    ui["hp_bar"]["fg"].add_theme_stylebox_override("panel", style(Color(0.72, 0.3, 0.22) if h["hp"] / h["maxhp"] < 0.3 else Color(0.45, 0.72, 0.38), 8))
    ui["hp_text"].text = "%d / %d" % [int(h["hp"]), int(h["maxhp"])]
    set_bar(ui["stam_bar"], stamina / 100.0)
    ui["stam_bar"]["bg"].visible = stamina < 99.5
    ui["currency"].text = "◉ %d Mora    ✦ %d" % [mora, gems]
    ui["quest_text"].text = quest_text()
    ui["zone"].modulate.a = clamp(zone_t, 0.0, 1.0)
    ui["hurt"].color.a = hurt_t * 0.55
    ui["flash"].color.a = swap_flash * 0.5
    ui["prompt"].text = ("[ F ]  " + near_interact["label"]) if near_interact != null else ""
    ui["act_btn"].visible = near_interact != null
    for i in 2:
        set_bar(ui["party"][i]["hp"], heroes[i]["hp"] / heroes[i]["maxhp"])
        ui["party"][i]["btn"].modulate = Color(1.25, 1.2, 1.05) if i == active else Color(0.72, 0.72, 0.75, 0.9)
    ui["skill_btn"].text = "SKILL" if h["skill_cd"] <= 0.0 else "%.0f" % ceil(h["skill_cd"])
    ui["skill_btn"].modulate = Color(1, 1, 1) if h["skill_cd"] <= 0.0 else Color(0.55, 0.58, 0.62)
    ui["burst_btn"].text = "BURST\n%d%%" % int(energy)
    ui["burst_btn"].modulate = Color(1.3, 1.15, 0.8) if energy >= 100.0 else Color(0.7, 0.68, 0.65)
    # minimap: world -> 168px, range 190m
    var scale_v = 84.0 / 190.0
    for d in ui["mm_dots"]:
        var dx = (d["x"] - p_pos.x) * scale_v
        var dz = (d["z"] - p_pos.z) * scale_v
        var v = Vector2(dx, dz)
        if v.length() > 76.0:
            v = v.normalized() * 76.0
        d["c"].position = Vector2(84, 84) + v - Vector2(4.5, 4.5)
    ui["mm_arrow"].position = Vector2(73, 70)
    ui["mm_arrow"].rotation = -cam_yaw + PI
    # boss bar
    var show_boss = boss != null and boss["state"] != "dead" and boss["pos"].distance_to(p_pos) < 46.0
    ui["boss_holder"].visible = show_boss
    if show_boss:
        set_bar(ui["boss_bar"], boss["hp"] / boss["maxhp"])

# ============================================================
#  REAL MODEL ASSETS: runtime download, cache, fallback
# ============================================================
func register_slot(type: String, pos: Vector3, yaw: float, size: Vector3, prim: Node3D) -> void:
    var c = int(slot_counts.get(type, 0))
    if c >= int(slot_caps.get(type, 0)):
        return
    slot_counts[type] = c + 1
    var slot = {"type": type, "pos": pos, "yaw": yaw, "size": size, "prim": prim, "applied": false}
    model_slots.append(slot)
    if asset_templates.has(type):
        apply_slot(slot)

func start_asset_downloads() -> void:
    # loading overlay (non-blocking, auto-hides, 15s timeout)
    load_layer = CanvasLayer.new()
    load_layer.layer = 20
    add_child(load_layer)
    var bg := ColorRect.new()
    bg.color = Color(0.04, 0.05, 0.09, 0.88)
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    load_layer.add_child(bg)
    var title := Label.new()
    title.text = "⚔  SAMURAI OPEN WORLD"
    title.add_theme_font_size_override("font_size", 40)
    title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.5))
    title.set_anchors_preset(Control.PRESET_CENTER)
    title.position = Vector2(-260, -110)
    load_layer.add_child(title)
    load_label = Label.new()
    load_label.text = "Real 3D model download hocche..."
    load_label.add_theme_font_size_override("font_size", 22)
    load_label.add_theme_color_override("font_color", Color(0.92, 0.9, 0.85))
    load_label.set_anchors_preset(Control.PRESET_CENTER)
    load_label.position = Vector2(-260, -30)
    load_layer.add_child(load_label)
    var bar_bg := ColorRect.new()
    bar_bg.color = Color(0.2, 0.2, 0.24)
    bar_bg.set_anchors_preset(Control.PRESET_CENTER)
    bar_bg.position = Vector2(-260, 20)
    bar_bg.size = Vector2(520, 16)
    load_layer.add_child(bar_bg)
    load_bar_fg = ColorRect.new()
    load_bar_fg.color = Color(0.95, 0.55, 0.25)
    load_bar_fg.set_anchors_preset(Control.PRESET_CENTER)
    load_bar_fg.position = Vector2(-260, 20)
    load_bar_fg.size = Vector2(4, 16)
    load_layer.add_child(load_bar_fg)
    var hint := Label.new()
    hint.text = "Prothom bar internet lagbe, pore cache theke cholbe"
    hint.add_theme_font_size_override("font_size", 17)
    hint.add_theme_color_override("font_color", Color(0.7, 0.72, 0.75))
    hint.set_anchors_preset(Control.PRESET_CENTER)
    hint.position = Vector2(-260, 55)
    load_layer.add_child(hint)
    DirAccess.make_dir_recursive_absolute("user://model_cache")
    asset_total = ASSETS.size()
    asset_done = 0
    for key in ASSETS.keys():
        fetch_asset(key)

func fetch_asset(key: String, url_idx := 0) -> void:
    var info: Dictionary = ASSETS[key]
    var cache_path = "user://model_cache/" + info["file"]
    # 1) bundled with game, 2) cache from earlier download, 3) HTTP
    for path in ["res://assets/" + info["file"], cache_path]:
        if FileAccess.file_exists(path):
            var bytes = FileAccess.get_file_as_bytes(path)
            if bytes.size() > 1000 and parse_asset(key, bytes):
                return
    if url_idx >= info["urls"].size():
        asset_failed(key, "all urls failed")
        return
    var http := HTTPRequest.new()
    http.timeout = 25.0
    add_child(http)
    http.request_completed.connect(_on_asset_downloaded.bind(key, http, url_idx))
    var err = http.request(info["urls"][url_idx])
    if err != OK:
        http.queue_free()
        fetch_asset(key, url_idx + 1)

func _on_asset_downloaded(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, key: String, http: HTTPRequest, url_idx: int) -> void:
    http.queue_free()
    if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() < 1000:
        fetch_asset(key, url_idx + 1)
        return
    var f = FileAccess.open("user://model_cache/" + ASSETS[key]["file"], FileAccess.WRITE)
    if f:
        f.store_buffer(body)
        f.close()
    if not parse_asset(key, body):
        asset_failed(key, "parse error")

func parse_asset(key: String, bytes: PackedByteArray) -> bool:
    if bytes.size() < 4 or bytes.slice(0, 4).get_string_from_ascii() != "glTF":
        return false
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    if doc.append_from_buffer(bytes, "", state) != OK:
        return false
    var node = doc.generate_scene(state)
    if node == null:
        return false
    asset_templates[key] = node
    print("MODEL READY: ", key, " (", bytes.size() / 1024, " KB)")
    asset_done += 1
    update_load_ui(ASSETS[key]["label"] + " ready ✓")
    apply_asset(key)
    return true

func asset_failed(key: String, why: String) -> void:
    asset_done += 1
    print("Asset fallback (primitive): ", key, " ", why)
    update_load_ui(ASSETS[key]["label"] + " — offline, simple model cholbe")

func update_load_ui(msg: String) -> void:
    if load_label:
        load_label.text = msg + "   (%d/%d)" % [asset_done, asset_total]
    if load_bar_fg and asset_total > 0:
        load_bar_fg.size.x = 520.0 * float(asset_done) / float(asset_total)
    if asset_done >= asset_total and load_layer:
        var tw = create_tween()
        tw.tween_interval(0.7)
        tw.tween_callback(func() -> void: load_layer.visible = false)

func apply_asset(key: String) -> void:
    if key == "knight":
        apply_character_model(heroes[0], key, 1.3, Color(0.86, 0.92, 1.06), ["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield", "2H_Sword"])
        for e in enemies:
            if e["kind"] == "bandit":
                apply_character_model(e, key, 1.3, Color(0.42, 0.4, 0.52), ["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield", "2H_Sword", "Round_Shield"])
        for n in npcs:
            apply_character_model(n, key, 1.26, Color(0.95, 0.88, 0.78), ["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield", "2H_Sword", "1H_Sword", "Round_Shield"])
    elif key == "rogue":
        apply_character_model(heroes[1], key, 1.26, Color(1.06, 0.84, 0.8), ["1H_Crossbow", "2H_Crossbow", "Throwable", "Knife_Offhand"])
    elif key == "barbarian":
        for e in enemies:
            if e["kind"] == "oni" or e["kind"] == "boss":
                apply_character_model(e, key, 1.34, Color(0.92, 0.46, 0.4), ["1H_Axe_Offhand", "2H_Axe", "Mug"])
    else:
        for slot in model_slots:
            if slot["type"] == key and not slot["applied"]:
                apply_slot(slot)

func apply_slot(slot: Dictionary) -> void:
    var key: String = slot["type"]
    if not asset_templates.has(key) or slot["applied"]:
        return
    slot["applied"] = true
    var inst: Node3D = asset_templates[key].duplicate()
    var bounds: Vector3 = ASSET_BOUNDS[key]
    var size: Vector3 = slot["size"]
    inst.scale = Vector3(size.x / bounds.x, size.y / bounds.y, size.z / bounds.z)
    inst.position = slot["pos"] + Vector3(0, size.y * 0.5 - 0.15, 0)
    inst.rotation.y = slot["yaw"]
    add_child(inst)
    if is_instance_valid(slot["prim"]):
        slot["prim"].visible = false

func tint_model(node: Node, tint: Color) -> void:
    if node is MeshInstance3D:
        var mi := node as MeshInstance3D
        for i in mi.mesh.get_surface_count():
            var m = mi.get_surface_override_material(i)
            if m == null:
                m = mi.mesh.surface_get_material(i)
            if m is BaseMaterial3D:
                var dup = m.duplicate()
                dup.albedo_color = tint
                dup.roughness = 0.52
                dup.metallic_specular = 0.7
                dup.rim_enabled = true
                dup.rim = 0.42
                dup.rim_tint = 0.72
                dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
                mi.set_surface_override_material(i, dup)
    for c in node.get_children():
        tint_model(c, tint)

func find_anim_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node
    for c in node.get_children():
        var found = find_anim_player(c)
        if found:
            return found
    return null

func pick_clip(player: AnimationPlayer, names: Array) -> String:
    var list = player.get_animation_list()
    for want in names:
        if list.has(want):
            return want
    for want in names:
        for have in list:
            if String(want).to_lower() in String(have).to_lower():
                return have
    return ""

func apply_character_model(f: Dictionary, key: String, model_scale: float, tint: Color, hide_nodes: Array) -> void:
    if not asset_templates.has(key) or f.get("anim") != null:
        return
    var inst: Node3D = asset_templates[key].duplicate()
    inst.scale = Vector3.ONE * model_scale
    var stack: Array = [inst]
    while not stack.is_empty():
        var n = stack.pop_back()
        if n.name in hide_nodes:
            n.visible = false
        for c in n.get_children():
            stack.append(c)
    tint_model(inst, tint)
    f["root"].add_child(inst)
    f["model"] = inst
    if is_instance_valid(f.get("body")):
        f["body"].visible = false
    var player = find_anim_player(inst)
    if player:
        f["anim"] = player
        f["clips"] = {
            "idle": pick_clip(player, ["Idle", "Unarmed_Idle"]),
            "walk": pick_clip(player, ["Walking_A", "Walking"]),
            "run": pick_clip(player, ["Running_A", "Running"]),
            "attack": pick_clip(player, ["1H_Melee_Attack_Chop", "Melee_Attack"]),
            "attack2": pick_clip(player, ["1H_Melee_Attack_Slice_Horizontal", "Melee_Attack"]),
            "attack3": pick_clip(player, ["1H_Melee_Attack_Slice_Diagonal", "2H_Melee_Attack_Spin", "Melee_Attack"]),
            "death": pick_clip(player, ["Death_A", "Death"]),
            "jump": pick_clip(player, ["Jump_Idle", "Jump"]),
            "hit": pick_clip(player, ["Hit_A", "Hit"]),
        }
        for k in ["idle", "walk", "run"]:
            var clip_name: String = f["clips"].get(k, "")
            if clip_name != "" and player.has_animation(clip_name):
                player.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
        play_clip(f, "idle", 1.0)

func play_clip(f: Dictionary, key: String, speed_scale: float) -> void:
    var player: AnimationPlayer = f.get("anim")
    if player == null:
        return
    var clip_name: String = f.get("clips", {}).get(key, "")
    if clip_name == "":
        return
    player.speed_scale = speed_scale
    if f.get("cur_clip", "") != key or not player.is_playing():
        f["cur_clip"] = key
        player.play(clip_name, 0.18)

func animate_model(f: Dictionary, speed: float, mode: String) -> void:
    if mode == "attack" or f.get("atk_anim_t", 0.0) > 0.0:
        var key = ["attack", "attack2", "attack3"][atk_step % 3] if f in heroes else "attack"
        play_clip(f, key, 1.55)
    elif mode == "glide" or mode == "air" or mode == "climb":
        play_clip(f, "jump", 0.7)
    elif mode == "swim":
        play_clip(f, "walk", 1.3)
    elif speed > 6.2:
        play_clip(f, "run", clamp(speed / 7.2, 0.85, 1.35))
    elif speed > 0.4:
        play_clip(f, "walk", clamp(speed / 2.6, 0.8, 1.9))
    else:
        play_clip(f, "idle", 1.0)

# ============================================================
#  ATMOSPHERE: petals, fireflies, light shafts, banners, paths
# ============================================================
func build_atmosphere() -> void:
    # falling sakura petals around player
    petals = GPUParticles3D.new()
    petals.amount = 420
    petals.lifetime = 6.0
    petals.preprocess = 6.0
    var pp := ParticleProcessMaterial.new()
    pp.direction = Vector3(0.35, -1, 0.15)
    pp.spread = 24.0
    pp.initial_velocity_min = 0.7
    pp.initial_velocity_max = 1.5
    pp.gravity = Vector3(0.25, -0.55, 0.1)
    pp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
    pp.emission_box_extents = Vector3(30, 2, 30)
    pp.scale_min = 0.7
    pp.scale_max = 1.4
    pp.color = Color(0.98, 0.72, 0.8, 0.9)
    petals.process_material = pp
    var petal_mesh := SphereMesh.new()
    petal_mesh.radius = 0.07
    petal_mesh.height = 0.05
    petal_mesh.radial_segments = 6
    petal_mesh.rings = 3
    petal_mesh.material = alpha_mat(Color(0.98, 0.7, 0.8, 0.9))
    petals.draw_pass_1 = petal_mesh
    add_child(petals)
    # fireflies (night)
    fireflies = GPUParticles3D.new()
    fireflies.amount = 160
    fireflies.lifetime = 4.5
    fireflies.preprocess = 4.5
    fireflies.emitting = false
    var fp := ParticleProcessMaterial.new()
    fp.direction = Vector3(0, 0.25, 0)
    fp.spread = 180.0
    fp.initial_velocity_min = 0.3
    fp.initial_velocity_max = 0.9
    fp.gravity = Vector3.ZERO
    fp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
    fp.emission_box_extents = Vector3(26, 2.2, 26)
    fp.color = Color(0.75, 1.0, 0.45, 1.0)
    fireflies.process_material = fp
    var ff_mesh := SphereMesh.new()
    ff_mesh.radius = 0.045
    ff_mesh.height = 0.09
    ff_mesh.radial_segments = 6
    ff_mesh.rings = 4
    ff_mesh.material = glow_mat(Color(0.75, 1.0, 0.45), 3.0)
    fireflies.draw_pass_1 = ff_mesh
    add_child(fireflies)
    # fake god-ray shafts in pine forest + bamboo
    var shaft_mat = alpha_mat(Color(1.0, 0.78, 0.45, 0.1), 1.0)
    shaft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    shaft_mat.no_depth_test = false
    for k in 26:
        var x = rng.randf_range(130, 260) if k < 16 else rng.randf_range(140, 230)
        var z = rng.randf_range(-220, -40) if k < 16 else rng.randf_range(30, 120)
        var h = ground_h(x, z)
        if h < 0.5:
            continue
        var shaft = cyl(self, 0.6, 2.6, 26.0, shaft_mat, Vector3(x, h + 11.0, z), Vector3(0.32, 0, 0.18), 10)
        shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # nobori banners along village road + castle approach
    var banner_cols = [Color(0.72, 0.18, 0.14), Color(0.14, 0.3, 0.55), Color(0.9, 0.85, 0.75), Color(0.16, 0.42, 0.3)]
    var banner_spots: Array = []
    for k in 8:
        banner_spots.append(Vector3(-5.6 if k % 2 == 0 else 5.6, 0, 80 - k * 12))
    for k in 5:
        banner_spots.append(Vector3(-6.2 if k % 2 == 0 else 6.2, 0, -96 - k * 13))
    for i in banner_spots.size():
        var bp: Vector3 = banner_spots[i]
        var bh = ground_h(bp.x, bp.z)
        var pole = node3(self, Vector3(bp.x, bh, bp.z))
        cyl(pole, 0.05, 0.07, 4.6, mat(C_WOOD_D, "wood_dark"), Vector3(0, 2.3, 0), Vector3.ZERO, 8)
        var flag = node3(pole, Vector3(0, 4.45, 0))
        var cloth = box(flag, Vector3(0.85, 2.5, 0.04), mat(banner_cols[i % 4], "fabric"), Vector3(0.48 if bp.x < 0 else -0.48, -1.3, 0))
        cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        box(flag, Vector3(0.85, 0.34, 0.05), mat(Color(0.95, 0.92, 0.85), "fabric"), Vector3(0.48 if bp.x < 0 else -0.48, -0.55, 0))
        banners.append(flag)
    # stone path slabs on main road
    var slab_t: Array = []
    for k in 130:
        var z = 92.0 - k * 2.3
        var x = rng.randf_range(-1.7, 1.7)
        slab_t.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.16, 0.16)).scaled(Vector3(rng.randf_range(0.8, 1.25), 1, rng.randf_range(0.8, 1.2))), Vector3(x, ground_h(x, z) + 0.07, z)))
    var slab := CylinderMesh.new()
    slab.top_radius = 0.62
    slab.bottom_radius = 0.72
    slab.height = 0.13
    slab.radial_segments = 7
    scatter_multimesh(slab, mat(Color(0.48, 0.46, 0.44), "stone"), slab_t)
    # wooden fences flanking village street
    for side in [-1.0, 1.0]:
        for k in 22:
            var x = side * 8.5
            var z = 84.0 - k * 4.4
            if abs(z - 45.0) < 5.0:
                continue
            var fh = ground_h(x, z)
            cyl(self, 0.06, 0.08, 1.15, mat(C_WOOD_D, "wood_dark"), Vector3(x, fh + 0.55, z), Vector3.ZERO, 7)
            if k < 21:
                box(self, Vector3(0.07, 0.12, 4.4), mat(C_WOOD, "wood"), Vector3(x, fh + 0.92, z - 2.2))
                box(self, Vector3(0.07, 0.12, 4.4), mat(C_WOOD, "wood"), Vector3(x, fh + 0.5, z - 2.2))


# ============================================================
#  READY
# ============================================================
func _ready() -> void:
    rng.seed = 20270101
    build_environment()
    build_terrain()
    build_scatter()
    build_settlements()
    build_nature()
    build_chests()
    heroes.append(build_samurai(false))
    heroes.append(build_samurai(true))
    heroes[1]["root"].visible = false
    p_pos.y = ground_h(p_pos.x, p_pos.z)
    heroes[0]["root"].position = p_pos
    heroes[0]["root"].rotation.y = p_yaw
    spawn_enemies()
    build_npcs()
    build_atmosphere()
    build_ui()
    start_asset_downloads()
    show_dialog("Ren: The valley of the oni... Yuna, stay close. (Swap with party icons / 1-2)")
