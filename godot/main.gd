extends Node3D
## Shinobi Godot - anime open world, built procedurally in code.
## Zones: village, forest, mountain, river, city, masjid, temple, church.

const WORLD_LIMIT := 238.0
var rng := RandomNumberGenerator.new()

var player: CharacterBody3D
var visuals: Array = [] # [boy dict, girl dict]
var active_char := 0
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := 0.32
var cam_dist := 6.0
var vel_y := 0.0
var grounded := true
var run_held := false
var attack_timer := 0.0
var attack_hit_done := true
var anim_phase := 0.0
var hp := 200.0
var dead := false
var death_timer := 0.0

var joy_active := false
var joy_id := -1
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO
var cam_touch_id := -1
var pinch_dist := 0.0
var touches := {}

var enemies: Array = []
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var hour := 10.0
var weather := 0 # 0 clear 1 rain 2 snow 3 fog
var weather_timer := 45.0
var rain_fx: GPUParticles3D
var snow_fx: GPUParticles3D

var hp_bar: ProgressBar
var zone_label: Label
var zone_timer := 0.0
var current_zone := ""
var death_panel: PanelContainer
var joy_base: Panel
var joy_knob: Panel
var msg_label: Label

# ---------- helpers ----------
func mat(c: Color, rough := 0.85, metallic := 0.0, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	return m

func add_mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if material:
		mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return add_mesh(parent, b, material, pos, rot)

func sphere(parent: Node3D, radius: float, pos: Vector3, material: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 18
	s.rings = 12
	return add_mesh(parent, s, material, pos, Vector3.ZERO, scl)

func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, material: Material, rot := Vector3.ZERO, sides := 14) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = sides
	return add_mesh(parent, c, material, pos, rot)

func cone(parent: Node3D, r: float, h: float, pos: Vector3, material: Material, sides := 14) -> MeshInstance3D:
	return cyl(parent, 0.02, r, h, pos, material, Vector3.ZERO, sides)

func hip_roof(parent: Node3D, w: float, d: float, h: float, y: float, material: Material) -> MeshInstance3D:
	# 4-sided tapered cylinder = pyramid hip roof
	var c := CylinderMesh.new()
	c.top_radius = 0.22
	c.bottom_radius = 1.0
	c.height = h
	c.radial_segments = 4
	var mi := add_mesh(parent, c, material, Vector3(0, y + h * 0.5, 0), Vector3(0, PI / 4.0, 0))
	mi.scale = Vector3(w * 0.72, 1.0, d * 0.72)
	return mi

func static_box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.position = pos
	body.add_child(shape)
	add_child(body)

func node3d(parent: Node3D, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

# shared materials
var M := {}
func make_materials() -> void:
	M["white"] = mat(Color(0.92, 0.89, 0.82))
	M["cream"] = mat(Color(0.85, 0.78, 0.64))
	M["wood"] = mat(Color(0.32, 0.19, 0.11))
	M["wood_dark"] = mat(Color(0.2, 0.12, 0.07))
	M["roof"] = mat(Color(0.16, 0.19, 0.26), 0.55)
	M["roof_red"] = mat(Color(0.45, 0.16, 0.12), 0.6)
	M["thatch"] = mat(Color(0.55, 0.42, 0.22))
	M["stone"] = mat(Color(0.5, 0.5, 0.52))
	M["stone_dark"] = mat(Color(0.34, 0.35, 0.38))
	M["red"] = mat(Color(0.6, 0.15, 0.1))
	M["gold"] = mat(Color(0.85, 0.65, 0.25), 0.35, 0.7)
	M["paper"] = mat(Color(1.0, 0.75, 0.42), 0.6, 0.0, 1.6)
	M["lamp"] = mat(Color(1.0, 0.5, 0.18), 0.5, 0.0, 2.2)
	M["grass"] = mat(Color(0.32, 0.45, 0.24))
	M["dirt"] = mat(Color(0.42, 0.34, 0.24))
	M["road"] = mat(Color(0.42, 0.42, 0.45), 0.7)
	M["sand"] = mat(Color(0.78, 0.7, 0.52))
	M["trunk"] = mat(Color(0.26, 0.16, 0.1))
	M["pine"] = mat(Color(0.13, 0.32, 0.18))
	M["pine2"] = mat(Color(0.18, 0.42, 0.22))
	M["sakura"] = mat(Color(0.95, 0.62, 0.72))
	M["sakura2"] = mat(Color(0.98, 0.74, 0.8))
	M["rock"] = mat(Color(0.42, 0.44, 0.5))
	M["snow"] = mat(Color(0.94, 0.96, 1.0), 0.5)
	M["water"] = mat(Color(0.16, 0.42, 0.62, 0.78), 0.15, 0.1)
	M["water"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M["teal"] = mat(Color(0.1, 0.55, 0.55), 0.4, 0.2)
	M["navy"] = mat(Color(0.1, 0.13, 0.3))
	M["skin"] = mat(Color(0.98, 0.8, 0.66), 0.6)
	M["cyan_gem"] = mat(Color(0.3, 0.95, 1.0), 0.2, 0.1, 2.4)
	M["steel"] = mat(Color(0.75, 0.8, 0.88), 0.25, 0.85)
	M["black"] = mat(Color(0.08, 0.08, 0.1))

func starry_material() -> StandardMaterial3D:
	# deep blue with painted stars, for coat panels
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	img.fill(Color(0.07, 0.1, 0.32))
	for i in 260:
		var x := rng.randi_range(0, 127)
		var y := rng.randi_range(0, 127)
		img.set_pixel(x, y, Color(1, 1, 1) if i % 5 else Color(0.6, 0.9, 1))
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.7
	m.uv1_scale = Vector3(2, 2, 2)
	return m

# ---------- environment ----------
func build_environment() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.45, 0.8)
	sky_mat.sky_horizon_color = Color(0.75, 0.82, 0.92)
	sky_mat.ground_bottom_color = Color(0.16, 0.14, 0.1)
	sky_mat.ground_horizon_color = Color(0.7, 0.72, 0.75)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.76, 0.85)
	env.fog_density = 0.0035
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.15
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)

func make_particles(amount: int, color: Color, speed: float, size: float, spread: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.4
	p.preprocess = 1.4
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.12, -1, 0)
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.85
	pm.initial_velocity_max = speed * 1.15
	pm.gravity = Vector3.ZERO
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size * 3.0)
	var qm := StandardMaterial3D.new()
	qm.albedo_color = color
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	p.draw_pass_1 = quad
	p.emitting = false
	add_child(p)
	return p

# ---------- world ----------
func build_ground() -> void:
	var g := box(self, Vector3(520, 1, 520), Vector3(0, -0.5, 0), M["grass"])
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	static_box(Vector3(0, -0.5, 0), Vector3(520, 1, 520))
	# zone ground tints
	var forest_floor := box(self, Vector3(105, 0.06, 240), Vector3(182, 0.03, 0), mat(Color(0.2, 0.36, 0.18)))
	forest_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var city_floor := box(self, Vector3(200, 0.06, 105), Vector3(0, 0.03, 190), mat(Color(0.55, 0.53, 0.5)))
	city_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mount_floor := box(self, Vector3(240, 0.06, 105), Vector3(0, 0.03, -190), mat(Color(0.45, 0.46, 0.48)))
	mount_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# roads: main north-south + east-west
	box(self, Vector3(8, 0.08, 490), Vector3(0, 0.04, 0), M["road"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(self, Vector3(470, 0.08, 7), Vector3(0, 0.05, 0), M["road"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(self, Vector3(220, 0.08, 7), Vector3(0, 0.05, -70), M["road"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(self, Vector3(220, 0.08, 7), Vector3(0, 0.05, 60), M["road"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# boundary mountains ring (visual)
	for i in 28:
		var a := TAU * float(i) / 28.0
		var r := 272.0 + rng.randf_range(-14, 14)
		var h := rng.randf_range(34, 58)
		cone(self, rng.randf_range(38, 55), h, Vector3(sin(a) * r, h * 0.5 - 2, cos(a) * r), M["rock"], 7)

func windows_front(g: Node3D, w: float, y: float, z: float, n: int) -> void:
	for i in n:
		var x := (float(i) - float(n - 1) * 0.5) * w / float(n)
		box(g, Vector3(w / n * 0.52, 1.0, 0.07), Vector3(x, y, z), M["paper"])
		box(g, Vector3(0.06, 1.06, 0.1), Vector3(x, y, z + 0.02), M["wood_dark"])
		box(g, Vector3(w / n * 0.56, 0.06, 0.1), Vector3(x, y, z + 0.02), M["wood_dark"])

func house(x: float, z: float, face: float, style: int) -> void:
	var g := node3d(self, Vector3(x, 0, z))
	g.rotation.y = face
	var w := 7.0
	var d := 6.0
	var wall_m: Material = M["white"] if style % 2 == 0 else M["cream"]
	if style == 2:
		w = 9.0
		d = 7.0
	box(g, Vector3(w + 0.6, 0.45, d + 0.6), Vector3(0, 0.22, 0), M["stone"])
	box(g, Vector3(w, 2.7, d), Vector3(0, 1.8, 0), wall_m)
	# corner posts + beams
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(g, Vector3(0.24, 2.9, 0.24), Vector3(sx * w * 0.5, 1.85, sz * d * 0.5), M["wood"])
	box(g, Vector3(w + 0.3, 0.22, d + 0.3), Vector3(0, 3.2, 0), M["wood"])
	windows_front(g, w * 0.85, 1.95, d * 0.5 + 0.04, 3)
	# door + step + path
	box(g, Vector3(1.05, 2.0, 0.1), Vector3(0, 1.35, d * 0.5 + 0.05), M["wood_dark"])
	sphere(g, 0.06, Vector3(0.36, 1.35, d * 0.5 + 0.14), M["gold"])
	box(g, Vector3(1.5, 0.22, 0.8), Vector3(0, 0.11, d * 0.5 + 0.55), M["stone"])
	for i in 3:
		cyl(g, 0.42, 0.48, 0.09, Vector3(rng.randf_range(-0.2, 0.2), 0.05, d * 0.5 + 1.4 + i * 0.85), M["stone"], Vector3.ZERO, 9)
	var roof_m: Material = M["thatch"] if style == 1 else M["roof"]
	hip_roof(g, w + 2.2, d + 2.2, 2.0, 3.3, roof_m)
	box(g, Vector3(w * 0.42, 0.22, 0.34), Vector3(0, 5.42, 0), M["wood_dark"]) # ridge
	if style == 2:
		box(g, Vector3(w * 0.55, 1.7, d * 0.6), Vector3(0, 4.6, 0), wall_m)
		windows_front(g, w * 0.45, 4.7, d * 0.3 + 0.04, 2)
		hip_roof(g, w * 0.75, d * 0.85, 1.5, 5.45, M["roof"])
	if style % 2 == 0:
		box(g, Vector3(0.55, 1.3, 0.55), Vector3(w * 0.3, 4.6, -d * 0.18), M["stone_dark"])
	# hedge + fence stubs
	sphere(g, 0.75, Vector3(-w * 0.62, 0.55, d * 0.42), M["pine2"], Vector3(1.3, 0.75, 1))
	sphere(g, 0.65, Vector3(w * 0.62, 0.5, d * 0.42), M["pine"], Vector3(1.2, 0.7, 1))
	for i in 5:
		box(g, Vector3(0.1, 0.85, 0.1), Vector3(-w * 0.7 + i * 0.55, 0.42, d * 0.72), M["wood"])
	static_box(Vector3(x, 1.6, z), Vector3(w + 0.4, 3.2, d + 0.4) if abs(sin(face)) < 0.5 else Vector3(d + 0.4, 3.2, w + 0.4))

func torii(x: float, z: float, face: float) -> void:
	var g := node3d(self, Vector3(x, 0, z))
	g.rotation.y = face
	for sx in [-2.6, 2.6]:
		cyl(g, 0.3, 0.36, 5.6, Vector3(sx, 2.8, 0), M["red"], Vector3.ZERO, 12)
	box(g, Vector3(7.6, 0.55, 0.7), Vector3(0, 5.85, 0), M["red"])
	box(g, Vector3(6.6, 0.4, 0.5), Vector3(0, 4.7, 0), M["red"])
	box(g, Vector3(0.4, 1.2, 0.45), Vector3(0, 5.25, 0), M["red"])

func lantern(x: float, z: float, with_light: bool) -> void:
	var g := node3d(self, Vector3(x, 0, z))
	box(g, Vector3(0.16, 2.7, 0.16), Vector3(0, 1.35, 0), M["wood_dark"])
	sphere(g, 0.34, Vector3(0, 2.95, 0), M["lamp"], Vector3(1, 1.15, 1))
	cone(g, 0.55, 0.4, Vector3(0, 3.45, 0), M["roof"], 10)
	if with_light:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.62, 0.3)
		l.light_energy = 0.9
		l.omni_range = 11.0
		l.position = Vector3(0, 3.0, 0)
		g.add_child(l)

func sakura_tree(x: float, z: float, s := 1.0) -> void:
	var g := node3d(self, Vector3(x, 0, z))
	g.scale = Vector3.ONE * s
	cyl(g, 0.17, 0.36, 3.1, Vector3(0, 1.55, 0), M["trunk"], Vector3(0.06, 0, 0.08), 8)
	for i in 4:
		var a := float(i) * 1.65 + rng.randf_range(-0.3, 0.3)
		cyl(g, 0.05, 0.13, 2.1, Vector3(cos(a) * 0.75, 3.6, sin(a) * 0.75), M["trunk"], Vector3(sin(a) * 0.75, 0, -cos(a) * 0.75), 6)
	for i in 8:
		var a := TAU * float(i) / 8.0
		sphere(g, rng.randf_range(0.75, 1.05), Vector3(cos(a) * 0.95, 4.35 + rng.randf_range(-0.25, 0.4), sin(a) * 0.95), M["sakura"] if i % 2 else M["sakura2"], Vector3(1, 0.78, 1))
	sphere(g, 1.15, Vector3(0, 4.9, 0), M["sakura"], Vector3(1, 0.8, 1))
	static_box(Vector3(x, 1.4, z), Vector3(0.7, 2.8, 0.7))

func pine_tree(parent: Node3D, x: float, z: float, s: float) -> void:
	var g := node3d(parent, Vector3(x, 0, z))
	g.scale = Vector3.ONE * s
	g.rotation.y = rng.randf_range(0, TAU)
	cyl(g, 0.13, 0.3, 2.4, Vector3(0, 1.2, 0), M["trunk"], Vector3.ZERO, 7)
	cone(g, 1.65, 2.6, Vector3(0, 3.1, 0), M["pine"], 10)
	cone(g, 1.25, 2.3, Vector3(0, 4.5, 0), M["pine2"], 10)
	cone(g, 0.8, 1.9, Vector3(0, 5.8, 0), M["pine"], 10)

func build_village() -> void:
	var style := 0
	for z in range(-104, 105, 16):
		if abs(z) < 13 or abs(z + 70) < 13 or abs(z - 60) < 13:
			continue
		for d in [-1.0, 1.0]:
			house(d * 14.0, float(z), -d * PI / 2.0, style % 3)
			style += 1
			if rng.randf() < 0.65:
				house(d * 36.0, float(z) + rng.randf_range(-3, 3), -d * PI / 2.0, style % 3)
				style += 1
	for q in [-70.0, 60.0]:
		for x in range(56, 104, 16):
			for d in [-1.0, 1.0]:
				house(d * float(x), q - 12.0, 0.0, style % 3)
				style += 1
				house(d * float(x), q + 12.0, PI, style % 3)
				style += 1
	torii(0, -34, 0)
	torii(0, 104, 0)
	var li := 0
	for z in range(-112, 113, 14):
		lantern(4.8 if li % 2 else -4.8, float(z), li % 4 == 0)
		li += 1
	for i in 46:
		var x := rng.randf_range(-105, 105)
		var z := rng.randf_range(-112, 112)
		if abs(x) < 8 or abs(z) < 7 or abs(z + 70) < 7 or abs(z - 60) < 7:
			continue
		sakura_tree(x, z, rng.randf_range(0.85, 1.25))
	# market stalls
	for spec in [[-7.0, -52.0], [7.0, -52.0], [-7.0, -42.0], [7.0, 42.0]]:
		var g := node3d(self, Vector3(spec[0], 0, spec[1]))
		box(g, Vector3(3.8, 0.18, 2.8), Vector3(0, 0.95, 0), M["wood"])
		for sx in [-1.65, 1.65]:
			for sz in [-1.1, 1.1]:
				box(g, Vector3(0.13, 2.3, 0.13), Vector3(sx, 1.15, sz), M["wood"])
		box(g, Vector3(4.4, 0.16, 3.3), Vector3(0, 2.45, 0), M["roof_red"], Vector3(0.1, 0, 0))
		box(g, Vector3(4.2, 0.55, 0.1), Vector3(0, 2.05, 1.55), M["red"])
		cyl(g, 0.36, 0.42, 0.5, Vector3(-0.8, 1.3, 0), M["stone"], Vector3.ZERO, 10)
		sphere(g, 0.3, Vector3(0.8, 1.25, 0.2), mat(Color(0.9, 0.55, 0.2)))
		static_box(Vector3(spec[0], 1.0, spec[1]), Vector3(4.0, 2.0, 3.0))
	# farm plots
	for row in 5:
		box(self, Vector3(17, 0.14, 1.1), Vector3(-52, 0.1, 24 + row * 2.6), M["dirt"])
		for col in 9:
			cone(self, 0.3, 0.7, Vector3(-59.5 + col * 1.9, 0.5, 24 + row * 2.6), mat(Color(0.4, 0.6, 0.25)), 7)
	# pond
	var pond := cyl(self, 6.2, 6.2, 0.12, Vector3(44, 0.06, 88), M["water"], Vector3.ZERO, 28)
	pond.scale = Vector3(1.35, 1, 0.8)
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build_forest() -> void:
	torii(128, 0, PI / 2.0)
	var forest := node3d(self)
	var placed := 0
	var guard := 0
	while placed < 170 and guard < 900:
		guard += 1
		var x := rng.randf_range(140, 228)
		var z := rng.randf_range(-112, 112)
		if abs(z) < 7.0:
			continue
		pine_tree(forest, x, z, rng.randf_range(0.85, 1.5))
		placed += 1
	for i in 60:
		var x := rng.randf_range(138, 230)
		var z := rng.randf_range(-114, 114)
		if abs(z) < 6.0:
			continue
		sphere(forest, rng.randf_range(0.5, 1.0), Vector3(x, 0.4, z), M["pine2"], Vector3(1.25, 0.7, 1.1))
	for i in 34:
		var r := sphere(forest, rng.randf_range(0.4, 1.1), Vector3(rng.randf_range(138, 230), 0.3, rng.randf_range(-114, 114)), M["rock"], Vector3(1.2, 0.75, 1))
		r.rotation.y = rng.randf_range(0, TAU)
	for i in 16: # fallen logs
		cyl(forest, 0.24, 0.3, rng.randf_range(2.4, 4.2), Vector3(rng.randf_range(145, 225), 0.28, rng.randf_range(-105, 105)), M["trunk"], Vector3(PI / 2.0, 0, rng.randf_range(0, TAU)), 8)
	lantern(136, 5.5, true)
	lantern(136, -5.5, false)

func build_mountain() -> void:
	torii(0, -136, 0)
	var peaks := [[-70.0, -205.0, 46.0, 52.0], [-25.0, -222.0, 55.0, 66.0], [28.0, -218.0, 50.0, 60.0], [78.0, -200.0, 42.0, 48.0], [-105.0, -180.0, 36.0, 40.0], [112.0, -178.0, 34.0, 38.0], [0.0, -238.0, 62.0, 74.0]]
	for p in peaks:
		var m := cone(self, p[2], p[3], Vector3(p[0], p[3] * 0.5 - 1.5, p[1]), M["rock"], 8)
		m.rotation.y = rng.randf_range(0, TAU)
		cone(self, p[2] * 0.38, p[3] * 0.36, Vector3(p[0], p[3] * 0.82 - 1.5, p[1]), M["snow"], 8)
		cone(self, p[2] * 0.55, p[3] * 0.5, Vector3(p[0] + p[2] * 0.45, p[3] * 0.25 - 1.5, p[1] + 8), M["stone_dark"], 7)
		static_box(Vector3(p[0], p[3] * 0.3, p[1]), Vector3(p[2] * 1.15, p[3] * 0.6, p[2] * 1.15))
	# shrine at base
	var g := node3d(self, Vector3(16, 0, -150))
	box(g, Vector3(9, 0.5, 8), Vector3(0, 0.25, 0), M["stone"])
	box(g, Vector3(6.4, 3.0, 5.2), Vector3(0, 2.0, 0), M["red"])
	windows_front(g, 5.2, 2.2, 2.64, 3)
	hip_roof(g, 9.4, 8.2, 2.2, 3.5, M["roof"])
	box(g, Vector3(3.4, 0.24, 0.4), Vector3(0, 5.85, 0), M["gold"])
	static_box(Vector3(16, 1.8, -150), Vector3(7, 3.6, 6))
	for i in 7:
		lantern(5.2 if i % 2 else -5.2, -142.0 - i * 3.0, i == 3)
	for i in 70:
		var x := rng.randf_range(-125, 125)
		var z := rng.randf_range(-185, -142)
		if abs(x) < 8:
			continue
		pine_tree(self, x, z, rng.randf_range(0.7, 1.15))

func build_river() -> void:
	torii(-128, 0, PI / 2.0)
	var water := box(self, Vector3(34, 0.14, 470), Vector3(-188, 0.07, 0), M["water"])
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(self, Vector3(7, 0.1, 470), Vector3(-167.5, 0.05, 0), M["sand"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(self, Vector3(7, 0.1, 470), Vector3(-208.5, 0.05, 0), M["sand"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# arched bridge at z=0
	var bridge := node3d(self, Vector3(-188, 0, 0))
	for i in 17:
		var t := float(i) / 16.0
		var x := lerpf(-21.0, 21.0, t)
		var y := 0.35 + sin(t * PI) * 1.5
		box(bridge, Vector3(2.7, 0.22, 5.4), Vector3(x, y, 0), M["wood"], Vector3(0, 0, cos(t * PI) * 0.24))
		for sz in [-2.55, 2.55]:
			box(bridge, Vector3(0.16, 1.0, 0.16), Vector3(x, y + 0.55, sz), M["red"])
	for sz in [-2.55, 2.55]:
		for i in 16:
			var t0 := float(i) / 16.0
			var t1 := float(i + 1) / 16.0
			var x0 := lerpf(-21.0, 21.0, t0)
			var x1 := lerpf(-21.0, 21.0, t1)
			var y0 := 1.45 + sin(t0 * PI) * 1.5
			var y1 := 1.45 + sin(t1 * PI) * 1.5
			var seg := box(bridge, Vector3(2.85, 0.14, 0.14), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, sz), M["red"])
			seg.rotation.z = atan2(y1 - y0, x1 - x0)
	# fishing hut
	house(-158, 28, PI / 2.0, 1)
	# reeds + rocks
	for i in 130:
		var side := -1.0 if i % 2 else 1.0
		var x := -188.0 + side * rng.randf_range(14.5, 17.5)
		var z := rng.randf_range(-225, 225)
		if abs(z) < 6:
			continue
		cone(self, 0.09, rng.randf_range(0.9, 1.6), Vector3(x, 0.55, z), mat(Color(0.35, 0.55, 0.3)), 5)
	for i in 36:
		sphere(self, rng.randf_range(0.4, 1.0), Vector3(-188 + rng.randf_range(-19, 19), 0.22, rng.randf_range(-220, 220)), M["rock"], Vector3(1.2, 0.7, 1))
	lantern(-160, 5.5, true)
	lantern(-216, -5.5, false)

func city_building(x: float, z: float, face: float, floors: int) -> void:
	var g := node3d(self, Vector3(x, 0, z))
	g.rotation.y = face
	var w := rng.randf_range(8.5, 11.0)
	var d := rng.randf_range(8.0, 10.0)
	var h := floors * 3.0
	box(g, Vector3(w + 0.6, 0.5, d + 0.6), Vector3(0, 0.25, 0), M["stone"])
	box(g, Vector3(w, h, d), Vector3(0, h * 0.5 + 0.4, 0), M["white"] if floors % 2 else M["cream"])
	for f in floors:
		var y := 2.0 + f * 3.0
		windows_front(g, w * 0.85, y, d * 0.5 + 0.04, 4)
		box(g, Vector3(w + 0.35, 0.2, d + 0.35), Vector3(0, y + 1.15, 0), M["wood"])
	for sx in [-1.0, 1.0]:
		box(g, Vector3(0.3, h, 0.3), Vector3(sx * w * 0.5, h * 0.5 + 0.4, d * 0.5), M["wood"])
	box(g, Vector3(1.3, 2.3, 0.12), Vector3(0, 1.55, d * 0.5 + 0.06), M["wood_dark"])
	box(g, Vector3(1.9, 0.24, 0.9), Vector3(0, 0.12, d * 0.5 + 0.6), M["stone"])
	hip_roof(g, w + 2.4, d + 2.4, 2.3, h + 0.4, M["roof"])
	box(g, Vector3(w * 0.45, 0.24, 0.38), Vector3(0, h + 2.85, 0), M["wood_dark"])
	if rng.randf() < 0.55:
		box(g, Vector3(0.6, 1.5, 0.6), Vector3(w * 0.3, h + 1.6, -d * 0.2), M["stone_dark"])
	sphere(g, 0.8, Vector3(-w * 0.62, 0.55, d * 0.45), M["pine2"], Vector3(1.3, 0.75, 1))
	static_box(Vector3(x, h * 0.5, z), Vector3(w + 0.4, h + 1.0, d + 0.4) if abs(sin(face)) < 0.5 else Vector3(d + 0.4, h + 1.0, w + 0.4))

func build_city() -> void:
	torii(0, 138, 0)
	var floors_cycle := [2, 3, 4, 3, 2, 4]
	var idx := 0
	for z in [158.0, 176.0, 194.0, 212.0]:
		for x in [-88.0, -40.0, -16.0, 16.0, 40.0, 88.0]:
			if (abs(x + 63.0) < 20.0 or abs(x - 63.0) < 20.0) and abs(z - 185.0) < 22.0:
				continue
			city_building(x, z, PI if x < 0 else -PI / 2.0, floors_cycle[idx % floors_cycle.size()])
			idx += 1
	for z in range(148, 237, 14):
		lantern(5.2 if (z / 14) % 2 else -5.2, float(z), z % 42 == 0)
	for i in 22:
		var x := rng.randf_range(-100, 100)
		var z := rng.randf_range(146, 232)
		if abs(x) < 9:
			continue
		sakura_tree(x, z, rng.randf_range(0.8, 1.1))

func build_landmarks() -> void:
	# Masjid (-63,185): white hall, teal dome, minarets, crescent, Japanese porch
	var g := node3d(self, Vector3(-63, 0, 185))
	box(g, Vector3(22, 0.6, 18), Vector3(0, 0.3, 0), M["stone"])
	box(g, Vector3(17, 6.5, 14), Vector3(0, 3.85, 0), M["white"])
	for i in 5:
		var x := (float(i) - 2.0) * 3.1
		box(g, Vector3(1.5, 3.4, 0.12), Vector3(x, 3.6, 7.05), mat(Color(0.35, 0.75, 0.8), 0.3, 0.1, 0.9))
		cyl(g, 0.75, 0.75, 0.12, Vector3(x, 5.3, 7.05), mat(Color(0.35, 0.75, 0.8), 0.3, 0.1, 0.9), Vector3(PI / 2.0, 0, 0), 16)
	box(g, Vector3(2.4, 3.8, 0.16), Vector3(0, 2.4, 7.08), M["wood_dark"])
	hip_roof(g, 13, 8, 1.4, 6.2, M["roof"]) # porch roof blend
	var dome := sphere(g, 5.6, Vector3(0, 7.6, 0), M["teal"], Vector3(1, 0.92, 1))
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cyl(g, 5.9, 6.2, 1.1, Vector3(0, 6.9, 0), M["white"], Vector3.ZERO, 24)
	cyl(g, 0.09, 0.09, 2.2, Vector3(0, 13.6, 0), M["gold"], Vector3.ZERO, 8)
	var cres_mesh := TorusMesh.new()
	cres_mesh.inner_radius = 0.55
	cres_mesh.outer_radius = 0.78
	add_mesh(g, cres_mesh, M["gold"], Vector3(0, 15.1, 0))
	for sx in [-10.5, 10.5]:
		cyl(g, 1.05, 1.35, 15.0, Vector3(sx, 7.5, 5.5), M["white"], Vector3.ZERO, 14)
		cyl(g, 1.55, 1.55, 0.5, Vector3(sx, 11.6, 5.5), M["teal"], Vector3.ZERO, 14)
		cone(g, 1.5, 3.6, Vector3(sx, 16.6, 5.5), M["teal"], 14)
		sphere(g, 0.3, Vector3(sx, 18.7, 5.5), M["gold"])
	static_box(Vector3(-63, 3.5, 185), Vector3(18, 7, 15))
	# Temple pagoda (63,185): 5 tiers
	var t := node3d(self, Vector3(63, 0, 185))
	box(t, Vector3(13, 0.7, 13), Vector3(0, 0.35, 0), M["stone"])
	var y := 0.7
	var w := 8.6
	for i in 5:
		box(t, Vector3(w, 2.5, w), Vector3(0, y + 1.25, 0), M["red"] if i % 2 == 0 else M["white"])
		windows_front(t, w * 0.7, y + 1.35, w * 0.5 + 0.04, 2)
		hip_roof(t, w + 3.6, w + 3.6, 1.5, y + 2.5, M["roof"])
		y += 3.55
		w *= 0.82
	cyl(t, 0.1, 0.16, 3.2, Vector3(0, y + 1.2, 0), M["gold"], Vector3.ZERO, 8)
	sphere(t, 0.42, Vector3(0, y + 3.0, 0), M["gold"])
	static_box(Vector3(63, 3, 185), Vector3(10, 6, 10))
	# Church (0,232): white hall, steep roof, steeple, cross, stained glass
	var c := node3d(self, Vector3(0, 0, 232))
	box(c, Vector3(15, 0.6, 20), Vector3(0, 0.3, 0), M["stone"])
	box(c, Vector3(11, 7, 16), Vector3(0, 3.9, 0), M["white"])
	for sx in [-5.5, 5.5]:
		for i in 3:
			box(c, Vector3(0.14, 3.6, 1.7), Vector3(sx + sign(sx) * 0.05, 4.2, -4.5 + i * 4.5), mat(Color(0.55, 0.35, 0.95), 0.3, 0.1, 1.1))
	var roof := hip_roof(c, 13.5, 18.5, 4.6, 7.4, M["roof"])
	roof.scale.x *= 0.82
	box(c, Vector3(0.4, 0.3, 9), Vector3(0, 12.15, 0), M["wood_dark"])
	box(c, Vector3(2.6, 4.2, 0.16), Vector3(0, 2.5, -8.06), M["wood_dark"])
	cyl(c, 1.5, 1.5, 0.16, Vector3(0, 6.2, -8.06), mat(Color(0.95, 0.6, 0.25), 0.3, 0.1, 1.2), Vector3(PI / 2.0, 0, 0), 20)
	# steeple
	box(c, Vector3(3.6, 11, 3.6), Vector3(0, 5.5, -9.5), M["white"])
	box(c, Vector3(1.6, 2.6, 0.14), Vector3(0, 8.6, -11.36), M["paper"])
	cone(c, 2.9, 5.2, Vector3(0, 13.6, -9.5), M["roof"], 4).rotation.y = PI / 4.0
	box(c, Vector3(0.18, 1.9, 0.18), Vector3(0, 17.1, -9.5), M["gold"])
	box(c, Vector3(1.15, 0.18, 0.18), Vector3(0, 17.45, -9.5), M["gold"])
	static_box(Vector3(0, 4, 232), Vector3(12, 8, 17))
	static_box(Vector3(0, 5, 222.5), Vector3(4.2, 10, 4.2))

func build_scatter() -> void:
	# grass tufts (instanced cross cones) + stones
	var tuft := CylinderMesh.new()
	tuft.top_radius = 0.02
	tuft.bottom_radius = 0.16
	tuft.height = 0.55
	tuft.radial_segments = 6
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tuft
	var count := 2600
	mm.instance_count = count
	var placed := 0
	var guard := 0
	while placed < count and guard < count * 4:
		guard += 1
		var x := rng.randf_range(-232, 232)
		var z := rng.randf_range(-232, 232)
		if abs(x) < 5.5 or abs(z) < 5.0 or (x < -168 and x > -208):
			continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.8, 1.7)), Vector3(x, 0.26, z))
		mm.set_instance_transform(placed, xf)
		placed += 1
	mm.instance_count = placed
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat(Color(0.3, 0.52, 0.24))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	for i in 90:
		var x := rng.randf_range(-225, 225)
		var z := rng.randf_range(-225, 225)
		if abs(x) < 6 or abs(z) < 6:
			continue
		sphere(self, rng.randf_range(0.25, 0.8), Vector3(x, 0.18, z), M["rock"], Vector3(1.25, 0.7, 1))

# ---------- characters ----------
func build_character(girl: bool) -> Dictionary:
	var root := Node3D.new()
	var starry := starry_material()
	var coat := mat(Color(0.94, 0.93, 0.9), 0.65)
	var navy := mat(Color(0.1, 0.13, 0.32), 0.7)
	var gold: Material = M["gold"]
	var brown := mat(Color(0.36, 0.22, 0.12))
	var hair_c := mat(Color(0.16, 0.2, 0.45), 0.55) if girl else mat(Color(0.32, 0.19, 0.11), 0.6)
	var skin: Material = M["skin"]
	var hips := node3d(root, Vector3(0, 0.98, 0))
	# torso / coat
	var torso := node3d(hips, Vector3(0, 0.08, 0))
	cyl(torso, 0.21, 0.27, 0.62, Vector3(0, 0.3, 0), navy if girl else coat, Vector3.ZERO, 14).scale.z = 0.72
	if not girl:
		box(torso, Vector3(0.34, 0.5, 0.06), Vector3(0, 0.32, 0.17), starry) # chest panel
		var strap := box(torso, Vector3(0.13, 0.78, 0.05), Vector3(0, 0.34, 0.21), brown)
		strap.rotation.z = 0.7
	else:
		box(torso, Vector3(0.3, 0.44, 0.06), Vector3(0, 0.3, 0.16), starry)
	# cyan gem
	sphere(torso, 0.085, Vector3(0.1 if not girl else 0.0, 0.48, 0.22), M["cyan_gem"])
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.1
	ring_mesh.outer_radius = 0.13
	add_mesh(torso, ring_mesh, gold, Vector3(0.1 if not girl else 0.0, 0.48, 0.22))
	# belt + pouches + compass
	cyl(hips, 0.28, 0.3, 0.16, Vector3(0, 0.02, 0), brown, Vector3.ZERO, 14).scale.z = 0.75
	box(hips, Vector3(0.2, 0.26, 0.14), Vector3(0.3, -0.12, 0.08), brown)
	box(hips, Vector3(0.18, 0.22, 0.13), Vector3(-0.3, -0.1, -0.05), brown)
	if not girl:
		cyl(hips, 0.14, 0.14, 0.06, Vector3(-0.3, -0.28, 0.16), gold, Vector3(PI / 2.0, 0, 0), 18)
		sphere(hips, 0.07, Vector3(-0.3, -0.28, 0.2), M["cyan_gem"])
	# coat tails / skirt panels
	var panels := 8 if girl else 5
	for i in panels:
		var a := TAU * float(i) / float(panels)
		if not girl and abs(sin(a)) < 0.4 and cos(a) > 0.5:
			continue # open front for boy coat
		var len := rng.randf_range(0.75, 0.95) if girl else 0.95
		var panel := cone(hips, 0.24, len, Vector3(sin(a) * 0.3, -len * 0.42, cos(a) * 0.24), starry if i % 2 else coat, 8)
		panel.rotation = Vector3(cos(a) * 0.32, 0, -sin(a) * 0.32)
		panel.scale.z = 0.45
	if girl:
		var back := cone(hips, 0.34, 1.15, Vector3(0, -0.5, -0.3), starry, 10)
		back.rotation.x = -0.28
		back.scale.z = 0.4
	# hood on back
	sphere(torso, 0.24, Vector3(0, 0.58, -0.2), coat, Vector3(1.1, 0.8, 0.8))
	# head
	var head := node3d(torso, Vector3(0, 0.72, 0))
	sphere(head, 0.21, Vector3(0, 0.14, 0), skin, Vector3(0.92, 1.05, 0.95))
	# eyes
	var eye_c := mat(Color(0.35, 0.2, 0.55), 0.3) if girl else mat(Color(0.25, 0.14, 0.07), 0.3)
	for sx in [-0.075, 0.075]:
		sphere(head, 0.032, Vector3(sx, 0.16, 0.185), eye_c, Vector3(0.8, 1.35, 0.5))
		box(head, Vector3(0.07, 0.014, 0.02), Vector3(sx, 0.245, 0.19), hair_c)
	sphere(head, 0.025, Vector3(0, 0.09, 0.2), skin)
	box(head, Vector3(0.06, 0.014, 0.02), Vector3(0, 0.02, 0.19), mat(Color(0.75, 0.4, 0.4)))
	if girl:
		for sx in [-0.13, 0.13]:
			sphere(head, 0.045, Vector3(sx, 0.07, 0.15), mat(Color(0.98, 0.62, 0.62), 0.7), Vector3(1, 0.6, 0.5))
	# hair: cap + spikes / fringe
	sphere(head, 0.23, Vector3(0, 0.24, -0.03), hair_c, Vector3(1, 0.92, 1))
	for i in 7:
		var a := lerpf(-1.15, 1.15, float(i) / 6.0)
		var spike := cone(head, 0.085, 0.34, Vector3(sin(a) * 0.17, 0.3, cos(a) * 0.13), hair_c, 7)
		spike.rotation = Vector3(cos(a) * 0.85, 0, -sin(a) * 0.85)
	for i in 5:
		var a := lerpf(-0.9, 0.9, float(i) / 4.0)
		var spike2 := cone(head, 0.09, 0.4, Vector3(sin(a) * 0.15, 0.44, -0.06), hair_c, 7)
		spike2.rotation.z = -sin(a) * 0.7
		spike2.rotation.x = -0.35
	# gold star pin (small octahedron-ish sphere)
	sphere(head, 0.05, Vector3(0.17, 0.34, 0.13), gold, Vector3(1, 1, 0.4))
	if girl:
		# side locks + long ponytail
		for sx in [-0.21, 0.21]:
			cyl(head, 0.055, 0.085, 0.62, Vector3(sx, -0.18, 0.02), hair_c, Vector3(0.08, 0, sign(sx) * 0.1), 8)
		var pony := node3d(head, Vector3(0.14, 0.38, -0.14))
		sphere(pony, 0.09, Vector3(0, 0.02, 0), mat(Color(0.5, 0.35, 0.85)))
		for i in 6:
			var t := float(i) / 5.0
			sphere(pony, lerpf(0.14, 0.05, t), Vector3(sin(t * 2.2) * 0.08, -0.18 - t * 1.05, -0.08 - t * 0.22), hair_c, Vector3(0.9, 1.5, 0.9))
		sphere(head, 0.045, Vector3(-0.16, 0.3, 0.14), gold, Vector3(1, 1, 0.4))
	# arms
	var arms := {}
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var shoulder := node3d(torso, Vector3(sx * 0.27, 0.52, 0))
		sphere(shoulder, 0.14, Vector3(sx * 0.03, 0.02, 0), navy, Vector3(1, 0.85, 1))
		sphere(shoulder, 0.145, Vector3(sx * 0.03, 0.07, 0), gold, Vector3(1, 0.4, 1))
		cyl(shoulder, 0.085, 0.1, 0.34, Vector3(sx * 0.04, -0.18, 0), coat if not girl else navy, Vector3.ZERO, 10)
		var elbow := node3d(shoulder, Vector3(sx * 0.05, -0.36, 0))
		cyl(elbow, 0.07, 0.085, 0.32, Vector3(0, -0.15, 0), coat if not girl else skin, Vector3.ZERO, 10)
		cyl(elbow, 0.095, 0.1, 0.14, Vector3(0, -0.3, 0), navy, Vector3.ZERO, 10)
		sphere(elbow, 0.075, Vector3(0, -0.42, 0.01), skin, Vector3(0.85, 1.15, 0.9))
		if side == "R":
			# katana in right hand
			var kat := node3d(elbow, Vector3(0, -0.44, 0.03))
			kat.rotation.x = PI / 2.0
			cyl(kat, 0.028, 0.028, 0.26, Vector3(0, 0.05, 0), M["black"], Vector3.ZERO, 8)
			cyl(kat, 0.075, 0.075, 0.025, Vector3(0, 0.2, 0), gold, Vector3.ZERO, 14)
			box(kat, Vector3(0.016, 0.92, 0.055), Vector3(0, 0.68, 0), M["steel"])
			arms["katana"] = kat
		arms[side] = [shoulder, elbow]
	# legs
	var legs := {}
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var hip := node3d(hips, Vector3(sx * 0.13, -0.05, 0))
		if girl:
			cyl(hip, 0.105, 0.09, 0.42, Vector3(0, -0.2, 0), skin, Vector3.ZERO, 10)
		else:
			cyl(hip, 0.12, 0.1, 0.46, Vector3(0, -0.22, 0), navy, Vector3.ZERO, 10)
			box(hip, Vector3(0.17, 0.2, 0.06), Vector3(0, -0.42, 0.1), gold) # knee guard
		var knee := node3d(hip, Vector3(0, -0.46, 0))
		if girl:
			cyl(knee, 0.085, 0.07, 0.44, Vector3(0, -0.2, 0), mat(Color(0.09, 0.09, 0.14)), Vector3.ZERO, 10)
			cyl(knee, 0.095, 0.095, 0.09, Vector3(0, -0.02, 0), gold, Vector3.ZERO, 10)
		else:
			cyl(knee, 0.095, 0.08, 0.44, Vector3(0, -0.2, 0), brown, Vector3.ZERO, 10)
		# boot
		box(knee, Vector3(0.15, 0.11, 0.3), Vector3(0, -0.46, 0.06), brown)
		sphere(knee, 0.045, Vector3(0, -0.4, 0.16), M["cyan_gem"])
		if girl:
			box(knee, Vector3(0.09, 0.14, 0.09), Vector3(0, -0.55, -0.06), brown) # heel
		legs[side] = [hip, knee]
	return {"root": root, "hips": hips, "torso": torso, "head": head, "arms": arms, "legs": legs, "girl": girl}

func animate_character(v: Dictionary, dt: float, speed: float, fast: bool, attacking: bool, t: float) -> void:
	var hips: Node3D = v["hips"]
	var torso: Node3D = v["torso"]
	var head: Node3D = v["head"]
	var arms: Dictionary = v["arms"]
	var legs: Dictionary = v["legs"]
	var move_k := clampf(speed / 4.2, 0.0, 1.0)
	if speed > 0.3:
		anim_phase += dt * (2.4 + speed * (1.55 if fast else 1.35))
	var s := sin(anim_phase)
	var c := cos(anim_phase)
	var swing := (0.95 if fast else 0.68) * move_k
	(legs["L"][0] as Node3D).rotation.x = s * swing
	(legs["R"][0] as Node3D).rotation.x = -s * swing
	(legs["L"][1] as Node3D).rotation.x = -(maxf(0.0, -c) * (1.25 if fast else 0.95) + 0.08) * move_k - 0.03
	(legs["R"][1] as Node3D).rotation.x = -(maxf(0.0, c) * (1.25 if fast else 0.95) + 0.08) * move_k - 0.03
	(arms["L"][0] as Node3D).rotation.x = -s * swing * 0.85
	(arms["L"][1] as Node3D).rotation.x = -0.35 - move_k * 0.55
	(arms["L"][0] as Node3D).rotation.z = 0.14
	(arms["R"][0] as Node3D).rotation.z = -0.14
	if attacking:
		var p := 1.0 - clampf(attack_timer / 0.42, 0.0, 1.0)
		var slash := sin(p * PI)
		(arms["R"][0] as Node3D).rotation.x = -2.5 + p * 2.9
		(arms["R"][0] as Node3D).rotation.z = -0.2 - slash * 0.7
		(arms["R"][1] as Node3D).rotation.x = -0.25 - slash * 0.5
		torso.rotation.y = slash * 0.65
	else:
		(arms["R"][0] as Node3D).rotation.x = s * swing * 0.85 - 0.12
		(arms["R"][1] as Node3D).rotation.x = -0.55 - move_k * 0.4
		torso.rotation.y = -s * 0.16 * move_k
	torso.rotation.x = (0.3 if fast else 0.14) * move_k + sin(t * 2.0) * 0.016 * (1.0 - move_k)
	head.rotation.x = -0.08 * move_k
	head.rotation.y = s * 0.07 * move_k
	hips.position.y = 0.98 + absf(s) * (0.075 if fast else 0.05) * move_k + sin(t * 2.0) * 0.008 * (1.0 - move_k)
	hips.rotation.z = c * 0.05 * move_k
	hips.rotation.y = s * 0.1 * move_k

# ---------- enemies ----------
func build_enemy(pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var cloth := mat(Color(0.22, 0.1, 0.13))
	var dark := mat(Color(0.12, 0.12, 0.16))
	var hips := node3d(root, Vector3(0, 0.95, 0))
	cyl(hips, 0.2, 0.26, 0.62, Vector3(0, 0.36, 0), cloth, Vector3.ZERO, 12).scale.z = 0.72
	box(hips, Vector3(0.44, 0.14, 0.3), Vector3(0, 0.06, 0), M["red"])
	var head := node3d(hips, Vector3(0, 0.82, 0))
	sphere(head, 0.2, Vector3(0, 0.12, 0), dark, Vector3(0.92, 1.05, 0.95))
	sphere(head, 0.16, Vector3(0, 0.1, 0.07), M["skin"], Vector3(0.85, 0.55, 0.8))
	for sx in [-0.07, 0.07]:
		sphere(head, 0.028, Vector3(sx, 0.16, 0.19), mat(Color(0.9, 0.15, 0.1), 0.3, 0, 1.5))
	cyl(head, 0.215, 0.215, 0.09, Vector3(0, 0.26, 0), M["red"], Vector3.ZERO, 14)
	box(head, Vector3(0.09, 0.34, 0.03), Vector3(0.16, 0.05, -0.16), M["red"]).rotation.x = 0.5
	var arms := {}
	var legs := {}
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var sh := node3d(hips, Vector3(sx * 0.26, 0.6, 0))
		cyl(sh, 0.085, 0.095, 0.36, Vector3(sx * 0.03, -0.18, 0), cloth, Vector3.ZERO, 9)
		var el := node3d(sh, Vector3(sx * 0.04, -0.37, 0))
		cyl(el, 0.07, 0.08, 0.34, Vector3(0, -0.16, 0), dark, Vector3.ZERO, 9)
		sphere(el, 0.07, Vector3(0, -0.38, 0), M["skin"])
		if side == "R":
			var kat := node3d(el, Vector3(0, -0.4, 0.02))
			kat.rotation.x = PI / 2.0
			cyl(kat, 0.026, 0.026, 0.24, Vector3(0, 0.04, 0), M["black"], Vector3.ZERO, 8)
			box(kat, Vector3(0.015, 0.85, 0.05), Vector3(0, 0.6, 0), M["steel"])
		arms[side] = [sh, el]
		var hip := node3d(hips, Vector3(sx * 0.12, -0.04, 0))
		cyl(hip, 0.11, 0.095, 0.46, Vector3(0, -0.22, 0), dark, Vector3.ZERO, 9)
		var knee := node3d(hip, Vector3(0, -0.46, 0))
		cyl(knee, 0.09, 0.075, 0.44, Vector3(0, -0.2, 0), cloth, Vector3.ZERO, 9)
		box(knee, Vector3(0.14, 0.1, 0.28), Vector3(0, -0.45, 0.05), M["black"])
		legs[side] = [hip, knee]
	# hp bar sprite-ish quad
	var bar_bg := box(root, Vector3(0.66, 0.09, 0.02), Vector3(0, 2.05, 0), mat(Color(0.1, 0.1, 0.1, 0.8)))
	bar_bg.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var bar := box(root, Vector3(0.62, 0.06, 0.03), Vector3(0, 2.05, 0.01), mat(Color(0.9, 0.18, 0.12), 0.4, 0, 0.8))
	return {"root": root, "hips": hips, "arms": arms, "legs": legs, "hp": 3, "phase": rng.randf_range(0, TAU), "cool": 1.0, "die": 0.0, "atk": 0.0, "bar": bar, "bar_bg": bar_bg, "home": pos}

func spawn_enemies() -> void:
	var spots := [Vector3(6, 0, -18), Vector3(-8, 0, -30), Vector3(12, 0, 24), Vector3(-14, 0, 38), Vector3(4, 0, -52), Vector3(150, 0, 10), Vector3(-30, 0, 170)]
	for p in spots:
		enemies.append(build_enemy(p))

# ---------- player + UI ----------
func build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 0.1, 14)
	player.rotation.y = PI
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.7
	shape.shape = cap
	shape.position.y = 0.9
	player.add_child(shape)
	add_child(player)
	var boy := build_character(false)
	var girl := build_character(true)
	player.add_child(boy["root"])
	player.add_child(girl["root"])
	(girl["root"] as Node3D).visible = false
	visuals = [boy, girl]
	cam = Camera3D.new()
	cam.fov = 52.0
	cam.far = 600.0
	add_child(cam)

func style_panel(c: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.border_color = Color(0.95, 0.9, 0.78, 0.65)
	s.set_border_width_all(2)
	return s

func make_button(parent: Control, text: String, anchor: Vector2, offset: Vector2, size: Vector2, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", style_panel(color, int(size.x * 0.5)))
	b.add_theme_stylebox_override("pressed", style_panel(color.lightened(0.25), int(size.x * 0.5)))
	b.add_theme_stylebox_override("hover", style_panel(color, int(size.x * 0.5)))
	b.anchor_left = anchor.x
	b.anchor_right = anchor.x
	b.anchor_top = anchor.y
	b.anchor_bottom = anchor.y
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + size.x
	b.offset_bottom = offset.y + size.y
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	# hp bar
	hp_bar = ProgressBar.new()
	hp_bar.min_value = 0
	hp_bar.max_value = 200
	hp_bar.value = 200
	hp_bar.show_percentage = false
	hp_bar.anchor_left = 0.5
	hp_bar.anchor_right = 0.5
	hp_bar.anchor_top = 1.0
	hp_bar.anchor_bottom = 1.0
	hp_bar.offset_left = -130
	hp_bar.offset_right = 130
	hp_bar.offset_top = -34
	hp_bar.offset_bottom = -20
	hp_bar.add_theme_stylebox_override("background", style_panel(Color(0, 0, 0, 0.45), 7))
	hp_bar.add_theme_stylebox_override("fill", style_panel(Color(0.88, 0.25, 0.16), 7))
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_bar)
	# zone toast
	zone_label = Label.new()
	zone_label.add_theme_font_size_override("font_size", 30)
	zone_label.add_theme_color_override("font_color", Color(1, 0.96, 0.86))
	zone_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	zone_label.add_theme_constant_override("shadow_offset_x", 2)
	zone_label.add_theme_constant_override("shadow_offset_y", 2)
	zone_label.anchor_left = 0.5
	zone_label.anchor_right = 0.5
	zone_label.offset_left = -220
	zone_label.offset_right = 220
	zone_label.offset_top = 54
	zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zone_label.modulate.a = 0.0
	zone_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(zone_label)
	msg_label = Label.new()
	msg_label.add_theme_font_size_override("font_size", 17)
	msg_label.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	msg_label.offset_left = 16
	msg_label.offset_top = 12
	msg_label.text = "Shinobi Godot"
	msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(msg_label)
	# joystick visuals
	joy_base = Panel.new()
	joy_base.add_theme_stylebox_override("panel", style_panel(Color(0.08, 0.1, 0.16, 0.4), 62))
	joy_base.size = Vector2(124, 124)
	joy_base.visible = false
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_base)
	joy_knob = Panel.new()
	joy_knob.add_theme_stylebox_override("panel", style_panel(Color(0.95, 0.9, 0.78, 0.75), 30))
	joy_knob.size = Vector2(60, 60)
	joy_knob.visible = false
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_knob)
	# buttons (right side)
	var atk := make_button(root, "⚔", Vector2(1, 1), Vector2(-128, -158), Vector2(96, 96), Color(0.72, 0.18, 0.15, 0.82))
	atk.button_down.connect(func() -> void: start_attack())
	var jump := make_button(root, "⬆", Vector2(1, 1), Vector2(-232, -128), Vector2(72, 72), Color(0.14, 0.18, 0.3, 0.78))
	jump.button_down.connect(func() -> void: do_jump())
	var run := make_button(root, "🏃", Vector2(1, 1), Vector2(-128, -262), Vector2(72, 72), Color(0.14, 0.3, 0.24, 0.78))
	run.button_down.connect(func() -> void: run_held = true)
	run.button_up.connect(func() -> void: run_held = false)
	var swap := make_button(root, "👥", Vector2(1, 0), Vector2(-84, 16), Vector2(64, 64), Color(0.14, 0.18, 0.3, 0.78))
	swap.button_down.connect(func() -> void: swap_character())
	# death panel
	death_panel = PanelContainer.new()
	death_panel.add_theme_stylebox_override("panel", style_panel(Color(0.05, 0.05, 0.1, 0.92), 16))
	death_panel.anchor_left = 0.5
	death_panel.anchor_right = 0.5
	death_panel.anchor_top = 0.5
	death_panel.anchor_bottom = 0.5
	death_panel.offset_left = -190
	death_panel.offset_right = 190
	death_panel.offset_top = -110
	death_panel.offset_bottom = 110
	death_panel.visible = false
	root.add_child(death_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 22)
	death_panel.add_child(vb)
	var title := Label.new()
	title.text = "You Died"
	title.add_theme_font_size_override("font_size", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var respawn := Button.new()
	respawn.text = "Respawn"
	respawn.add_theme_font_size_override("font_size", 24)
	respawn.custom_minimum_size = Vector2(220, 58)
	respawn.pressed.connect(func() -> void: respawn_player())
	vb.add_child(respawn)

func swap_character() -> void:
	if dead:
		return
	active_char = 1 - active_char
	(visuals[0]["root"] as Node3D).visible = active_char == 0
	(visuals[1]["root"] as Node3D).visible = active_char == 1
	show_zone("Girl — Celestial Navigator" if active_char == 1 else "Boy — Astronomer Explorer")

func show_zone(text: String) -> void:
	zone_label.text = text
	zone_label.modulate.a = 1.0
	zone_timer = 2.6

func start_attack() -> void:
	if dead or attack_timer > 0.0:
		return
	attack_timer = 0.42
	attack_hit_done = false

func do_jump() -> void:
	if dead:
		return
	if grounded:
		vel_y = 5.4
		grounded = false

func respawn_player() -> void:
	hp = 200.0
	dead = false
	death_timer = 0.0
	player.position = Vector3(0, 0.1, 14)
	player.rotation = Vector3(0, PI, 0)
	vel_y = 0.0
	for v in visuals:
		(v["root"] as Node3D).rotation = Vector3.ZERO
		(v["root"] as Node3D).position = Vector3.ZERO
	death_panel.visible = false
	hp_bar.value = hp

func damage_player(amount: float) -> void:
	if dead:
		return
	hp = maxf(0.0, hp - amount)
	hp_bar.value = hp
	if hp <= 0.0:
		dead = true
		death_timer = 0.0

# ---------- input ----------
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		var vp := get_viewport().get_visible_rect().size
		if e.pressed:
			touches[e.index] = e.position
			if e.position.x < vp.x * 0.45 and joy_id == -1 and not dead:
				joy_id = e.index
				joy_active = true
				joy_origin = e.position
				joy_vec = Vector2.ZERO
				joy_base.visible = true
				joy_knob.visible = true
				joy_base.position = joy_origin - Vector2(62, 62)
				joy_knob.position = joy_origin - Vector2(30, 30)
			elif cam_touch_id == -1:
				cam_touch_id = e.index
		else:
			touches.erase(e.index)
			if e.index == joy_id:
				joy_id = -1
				joy_active = false
				joy_vec = Vector2.ZERO
				joy_base.visible = false
				joy_knob.visible = false
			if e.index == cam_touch_id:
				cam_touch_id = -1
			pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		touches[e.index] = e.position
		if touches.size() >= 2:
			var pts := touches.values()
			var d: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if pinch_dist > 0.0:
				cam_dist = clampf(cam_dist - (d - pinch_dist) * 0.02, 3.4, 11.0)
			pinch_dist = d
		elif e.index == joy_id:
			var delta := e.position - joy_origin
			if delta.length() > 52.0:
				delta = delta.normalized() * 52.0
			joy_vec = delta / 52.0
			joy_knob.position = joy_origin + delta - Vector2(30, 30)
		elif e.index == cam_touch_id:
			cam_yaw -= e.relative.x * 0.006
			cam_pitch = clampf(cam_pitch + e.relative.y * 0.004, -0.25, 1.15)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_SPACE:
			do_jump()
		elif k.keycode == KEY_F or k.keycode == KEY_J:
			start_attack()
		elif k.keycode == KEY_C:
			swap_character()

func input_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	if joy_active:
		v += joy_vec
	if v.length() > 1.0:
		v = v.normalized()
	return v

# ---------- main ----------
func _ready() -> void:
	rng.seed = 7
	make_materials()
	build_environment()
	build_ground()
	build_village()
	build_forest()
	build_mountain()
	build_river()
	build_city()
	build_landmarks()
	build_scatter()
	build_player()
	build_ui()
	spawn_enemies()
	rain_fx = make_particles(900, Color(0.75, 0.85, 1, 0.55), 17.0, 0.035, 4.0)
	snow_fx = make_particles(700, Color(1, 1, 1, 0.9), 2.6, 0.07, 22.0)
	show_zone("🏡 Gram — Village")

func zone_at(p: Vector3) -> String:
	if p.x < -150.0:
		return "🌊 Nodi — River"
	if p.x > 132.0:
		return "🌲 Bon — Forest"
	if p.z < -138.0:
		return "⛰ Pahar — Mountain"
	if p.z > 140.0:
		if p.distance_to(Vector3(-63, 0, 185)) < 30.0:
			return "🕌 Masjid"
		if p.distance_to(Vector3(63, 0, 185)) < 30.0:
			return "⛩ Temple"
		if p.distance_to(Vector3(0, 0, 232)) < 30.0:
			return "⛪ Church"
		return "🏙 City"
	return "🏡 Gram — Village"

func _physics_process(delta: float) -> void:
	if dead:
		player.velocity = Vector3.ZERO
		return
	var iv := input_vector()
	var fast := run_held or Input.is_key_pressed(KEY_SHIFT)
	var speed := 8.5 if fast else 4.2
	var dir := Vector3.ZERO
	if iv.length() > 0.06:
		var basis_yaw := Basis(Vector3.UP, cam_yaw)
		dir = (basis_yaw * Vector3(iv.x, 0, iv.y)).normalized()
		var target_yaw := atan2(dir.x, dir.z)
		player.rotation.y = lerp_angle(player.rotation.y, target_yaw, minf(1.0, delta * 11.0))
	if not grounded or vel_y > 0.0:
		vel_y -= 13.5 * delta
	else:
		vel_y = -1.5
	player.velocity = Vector3(dir.x * speed * minf(1.0, iv.length()), vel_y, dir.z * speed * minf(1.0, iv.length()))
	player.move_and_slide()
	grounded = player.is_on_floor()
	if grounded and vel_y < 0.0:
		vel_y = 0.0
	player.position.x = clampf(player.position.x, -WORLD_LIMIT, WORLD_LIMIT)
	player.position.z = clampf(player.position.z, -WORLD_LIMIT, WORLD_LIMIT)
	if player.position.y < -4.0:
		player.position.y = 0.2
		vel_y = 0.0

func update_enemies(delta: float, t: float) -> void:
	var pp := player.position
	for e in enemies:
		var root: Node3D = e["root"]
		# hp bar faces camera
		(e["bar"] as Node3D).global_rotation = Vector3(0, cam_yaw + PI, 0)
		(e["bar_bg"] as Node3D).global_rotation = Vector3(0, cam_yaw + PI, 0)
		if float(e["die"]) > 0.0:
			e["die"] = float(e["die"]) + delta
			var k := clampf(float(e["die"]) / 0.7, 0.0, 1.0)
			root.rotation.x = -k * PI * 0.48
			root.position.y = sin(k * PI) * 0.25
			if float(e["die"]) > 4.4:
				e["die"] = 0.0
				e["hp"] = 3
				root.rotation = Vector3.ZERO
				root.position = (e["home"] as Vector3) + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
				(e["bar"] as MeshInstance3D).scale.x = 1.0
				(e["bar"] as Node3D).visible = true
				(e["bar_bg"] as Node3D).visible = true
			continue
		var to_p := pp - root.position
		to_p.y = 0.0
		var dist := to_p.length()
		var moving := 0.0
		e["cool"] = float(e["cool"]) - delta
		e["atk"] = maxf(0.0, float(e["atk"]) - delta * 2.4)
		if dist < 34.0 and not dead:
			root.rotation.y = lerp_angle(root.rotation.y, atan2(to_p.x, to_p.z), minf(1.0, delta * 6.0))
			if dist > 1.7:
				root.position += to_p.normalized() * 2.5 * delta
				moving = 2.5
			elif float(e["cool"]) <= 0.0:
				e["cool"] = 1.35
				e["atk"] = 1.0
				damage_player(9.0)
		e["phase"] = float(e["phase"]) + delta * (2.0 + moving * 1.7)
		var s := sin(float(e["phase"]))
		var arms: Dictionary = e["arms"]
		var legs: Dictionary = e["legs"]
		var mk := clampf(moving / 2.5, 0.0, 1.0)
		(legs["L"][0] as Node3D).rotation.x = s * 0.7 * mk
		(legs["R"][0] as Node3D).rotation.x = -s * 0.7 * mk
		(legs["L"][1] as Node3D).rotation.x = -maxf(0.0, -cos(float(e["phase"]))) * 0.9 * mk
		(legs["R"][1] as Node3D).rotation.x = -maxf(0.0, cos(float(e["phase"]))) * 0.9 * mk
		(arms["L"][0] as Node3D).rotation.x = -s * 0.6 * mk
		if float(e["atk"]) > 0.0:
			(arms["R"][0] as Node3D).rotation.x = -2.4 + (1.0 - float(e["atk"])) * 2.8
		else:
			(arms["R"][0] as Node3D).rotation.x = s * 0.6 * mk - 0.15
		(e["hips"] as Node3D).position.y = 0.95 + absf(s) * 0.05 * mk

func do_attack_hits() -> void:
	var forward := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	for e in enemies:
		if float(e["die"]) > 0.0:
			continue
		var to_e: Vector3 = (e["root"] as Node3D).position - player.position
		to_e.y = 0.0
		if to_e.length() < 2.6 and to_e.normalized().dot(forward) > 0.25:
			e["hp"] = int(e["hp"]) - 1
			(e["root"] as Node3D).position += to_e.normalized() * 0.9
			(e["bar"] as MeshInstance3D).scale.x = maxf(0.01, float(e["hp"]) / 3.0)
			if int(e["hp"]) <= 0:
				e["die"] = 0.01
				(e["bar"] as Node3D).visible = false
				(e["bar_bg"] as Node3D).visible = false

func update_sky_weather(delta: float) -> void:
	hour += delta * 24.0 / 260.0
	if hour >= 24.0:
		hour -= 24.0
	var day_k := clampf(sin((hour - 6.0) / 12.0 * PI), 0.0, 1.0)
	var dusk_k := clampf(1.0 - absf(hour - 18.2) / 1.8, 0.0, 1.0) + clampf(1.0 - absf(hour - 6.2) / 1.8, 0.0, 1.0)
	sun.rotation_degrees = Vector3(-lerpf(8.0, 68.0, day_k), -38.0 + hour * 4.0, 0)
	sun.light_energy = lerpf(0.14, 1.2, day_k)
	sun.light_color = Color(1, 0.95, 0.86).lerp(Color(1, 0.5, 0.26), clampf(dusk_k, 0.0, 1.0))
	sky_mat.sky_top_color = Color(0.03, 0.05, 0.14).lerp(Color(0.25, 0.48, 0.85), day_k)
	sky_mat.sky_horizon_color = Color(0.1, 0.12, 0.24).lerp(Color(0.78, 0.84, 0.92), day_k).lerp(Color(0.98, 0.55, 0.3), clampf(dusk_k, 0.0, 1.0) * 0.65)
	env.ambient_light_energy = lerpf(0.32, 0.75, day_k)
	weather_timer -= delta
	if weather_timer <= 0.0:
		weather_timer = rng.randf_range(50.0, 95.0)
		var next := rng.randi_range(0, 3)
		if next == weather:
			next = (next + 1) % 4
		weather = next
	rain_fx.emitting = weather == 1
	snow_fx.emitting = weather == 2
	var fx_pos := player.position + Vector3(0, 15, 0)
	rain_fx.position = fx_pos
	snow_fx.position = fx_pos
	env.fog_density = 0.016 if weather == 3 else (0.006 if weather > 0 else 0.0035)
	var hh := int(hour)
	var mm := int((hour - hh) * 60.0)
	var wname: String = ["Clear", "Rain", "Snow", "Fog"][weather]
	msg_label.text = "Shinobi Godot   %02d:%02d   %s" % [hh, mm, wname]

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var iv := input_vector()
	var fast := run_held or Input.is_key_pressed(KEY_SHIFT)
	var h_speed := Vector2(player.velocity.x, player.velocity.z).length()
	if attack_timer > 0.0:
		attack_timer -= delta
		if not attack_hit_done and attack_timer < 0.24:
			attack_hit_done = true
			do_attack_hits()
	var v: Dictionary = visuals[active_char]
	if dead:
		death_timer += delta
		var k := clampf(death_timer / 1.1, 0.0, 1.0)
		var root: Node3D = v["root"]
		root.rotation.x = -k * PI * 0.48
		root.position.y = sin(k * PI) * 0.3
		if death_timer > 2.6 and not death_panel.visible:
			death_panel.visible = true
	else:
		animate_character(v, delta, h_speed if iv.length() > 0.06 else 0.0, fast, attack_timer > 0.0, t)
		if not grounded:
			(v["legs"]["L"][0] as Node3D).rotation.x = 0.55
			(v["legs"]["R"][0] as Node3D).rotation.x = -0.35
			(v["arms"]["L"][0] as Node3D).rotation.z = 0.85
			(v["arms"]["R"][0] as Node3D).rotation.z = -0.85
	update_enemies(delta, t)
	update_sky_weather(delta)
	# zone toast
	if zone_timer > 0.0:
		zone_timer -= delta
		if zone_timer <= 0.0:
			zone_label.modulate.a = 0.0
	var zn := zone_at(player.position)
	if zn != current_zone:
		var first := current_zone == ""
		current_zone = zn
		if not first:
			show_zone(zn)
	# camera follow (always runs)
	var target := player.position + Vector3(0, 1.55, 0)
	var offset := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * cam_dist
	var want := target + offset
	want.y = maxf(want.y, 0.7)
	cam.position = cam.position.lerp(want, minf(1.0, delta * 7.0)) if cam.position.length() > 0.01 else want
	cam.look_at(target, Vector3.UP)
