class_name World
extends Node3D
## The lost island: its ground, its woods, its ruins, its sky.

const SIZE := 340.0
const STEP := 2.0
const N := 171

const PLAN := {
	"landing": {"name": "The Wreck", "at": Vector2(6, 128), "r": 12.0, "h": 2.2},
	"village": {"name": "Saint Brendan", "at": Vector2(0, 62), "r": 30.0, "h": 5.0},
	"farm": {"name": "Widow's Farm", "at": Vector2(-78, 74), "r": 20.0, "h": 5.5},
	"rebels": {"name": "Rebel Fort", "at": Vector2(84, 66), "r": 20.0, "h": 8.0},
	"tower": {"name": "Old Watch", "at": Vector2(26, -8), "r": 9.0, "h": 15.0},
	"quarry": {"name": "The Quarry", "at": Vector2(-102, -14), "r": 20.0, "h": 6.0},
	"foundry": {"name": "The Foundry", "at": Vector2(96, -62), "r": 27.0, "h": 7.0},
	"nest": {"name": "The Brood Nest", "at": Vector2(-34, -108), "r": 27.0, "h": 6.0},
}
const TRACKS := [["landing", "village"], ["village", "farm"], ["village", "rebels"], ["village", "tower"], ["tower", "foundry"], ["farm", "quarry"], ["tower", "nest"]]

## The first islands were all alike (way 1).  Now each is turned, mirrored and shuffled from the plan (way 2).
static var PLACES := PLAN.duplicate(true)
static var ROADS := TRACKS.duplicate(true)
static var north := Vector2(0, -1)      # from the village to the nest: the land grows wilder that way

## height in metres, strength, kind of stuff, trunk radius
const GROWTH := {
	"oak": [8.5, 130.0, "tree", 0.45], "pine": [10.5, 130.0, "tree", 0.4], "birch": [8.0, 100.0, "tree", 0.35], "dead_tree": [7.5, 90.0, "tree", 0.4],
	"berry_bush": [1.7, 30.0, "bush", 0.0], "boulder": [2.4, 150.0, "rock", 0.95], "ore_rock": [2.2, 170.0, "ore", 0.95],
}

var seed_no := 7
var way := 2
var nav: Nav
var heights := PackedFloat32Array()
var growth: Array[Dictionary] = []
var crowds := {}             # kind -> MultiMesh
var grass: MultiMeshInstance3D
var sun: DirectionalLight3D
var env: Environment
var sky: MeshInstance3D
var sky_mat: ShaderMaterial
var things: Array[Thing] = []
var lairs: Array[Dictionary] = []     # where creatures live: kind, at, place
var chart: ImageTexture


func build(s: int, w := 2) -> void:
	seed_no = s
	way = w
	_draw_plan()
	seed(s)
	_raise_ground()
	nav = Nav.new(self)
	_lay_ground()
	_sea_and_sky()
	_plant()
	_grass()
	_village()
	_farm()
	_rebels()
	_tower()
	_quarry()
	_foundry()
	_nest()
	_landing()
	randomize()


func _draw_plan() -> void:
	PLACES = PLAN.duplicate(true)
	ROADS = TRACKS.duplicate(true)
	north = Vector2(0, -1)
	if way < 2: return
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_no * 7919 + 13
	# who lives where: the farm and the fort may change places, and so may the quarry and the foundry
	for pair in [["farm", "rebels"], ["quarry", "foundry"]]:
		if dice.randf() < 0.5:
			var a: Vector2 = PLACES[pair[0]].at
			PLACES[pair[0]].at = PLACES[pair[1]].at
			PLACES[pair[1]].at = a
			for r in ROADS:
				for i in 2:
					if r[i] == pair[0]: r[i] = pair[1]
					elif r[i] == pair[1]: r[i] = pair[0]
	var turn := dice.randf() * TAU
	var flip := -1.0 if dice.randf() < 0.5 else 1.0
	for k in PLACES:
		var p: Vector2 = PLACES[k].at
		if k != "landing": p += Vector2(dice.randf_range(-7, 7), dice.randf_range(-7, 7))
		PLACES[k].at = (Vector2(p.x * flip, p.y).rotated(turn)).round()
	north = (PLACES.nest.at - PLACES.village.at).normalized()


## The compass word for a place, as seen from the village.
static func bearing(k: String) -> String:
	var v: Vector2 = PLACES[k].at - PLACES.village.at
	return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(v.angle() / (PI / 4.0)), 8)]


## The neighbour a road leads to.
func _neighbour(k: String) -> Vector2:
	for r in ROADS:
		if r[0] == k: return PLACES[r[1]].at
		if r[1] == k: return PLACES[r[0]].at
	return PLACES.village.at


# --- ground ---------------------------------------------------------------------------------------------------------

func _raise_ground() -> void:
	var a := FastNoiseLite.new()
	a.seed = seed_no
	a.frequency = 0.011
	a.fractal_octaves = 4
	var coast := FastNoiseLite.new()
	coast.seed = seed_no + 5
	coast.frequency = 0.016
	heights.resize(N * N)
	for j in N:
		for i in N:
			var p := Vector2(i * STEP - SIZE * 0.5, j * STEP - SIZE * 0.5)
			var edge := p.length() / (SIZE * 0.5) + coast.get_noise_2dv(p) * 0.16
			var land := 1.0 - smoothstep(0.74, 0.97, edge)
			var hill := 5.5 + a.get_noise_2dv(p) * 13.0 + maxf(0.0, p.dot(north)) * 0.03
			var h := lerpf(-5.0, maxf(hill, 1.6), land)
			for k in PLACES:
				var q: Dictionary = PLACES[k]
				var d := p.distance_to(q.at)
				var f := 1.0 - smoothstep(q.r, q.r * 1.75, d)
				h = lerpf(h, q.h, f)
				# the nest and the quarry lie inside rings of rock, each with one way in
				if k == "nest" or k == "quarry":
					var mouth := Vector2(0.45, 0.9).normalized() if k == "nest" else Vector2(0.3, 0.95).normalized()
					if way >= 2: mouth = (_neighbour(k) - q.at).normalized()
					var open := smoothstep(0.80, 0.93, (p - q.at).normalized().dot(mouth))
					var ring := smoothstep(q.r - 1.0, q.r + 6.0, d) * (1.0 - smoothstep(q.r + 8.0, q.r + 19.0, d))
					h += ring * (1.0 - open) * (13.0 if k == "nest" else 9.0)
			if way >= 2: h = _grade(p, h)
			heights[j * N + i] = h


## Roads are dug and banked, so that every place can be walked to.
func _grade(p: Vector2, h: float) -> float:
	for r in ROADS:
		var a: Dictionary = PLACES[r[0]]
		var b: Dictionary = PLACES[r[1]]
		var bent := p + Vector2(sin(p.y * 0.07), cos(p.x * 0.07)) * 3.0
		var on := Geometry2D.get_closest_point_to_segment(bent, a.at, b.at)
		var d := bent.distance_to(on)
		if d > 10.0: continue
		var long: float = a.at.distance_to(b.at)
		var t := smoothstep(a.r / long, 1.0 - b.r / long, a.at.distance_to(on) / long)
		h = lerpf(h, lerpf(a.h, b.h, t), 1.0 - smoothstep(3.5, 10.0, d))
	return h


func _h(i: int, j: int) -> float:
	return heights[clampi(j, 0, N - 1) * N + clampi(i, 0, N - 1)]


## Height of the ground, exactly as the mesh draws it.
func ground(x: float, z: float) -> float:
	var fx := (x + SIZE * 0.5) / STEP
	var fz := (z + SIZE * 0.5) / STEP
	var i := floori(fx)
	var j := floori(fz)
	fx -= i
	fz -= j
	var a := _h(i, j); var b := _h(i + 1, j); var c := _h(i, j + 1); var d := _h(i + 1, j + 1)
	if fx + fz < 1.0: return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


func slope(x: float, z: float) -> Vector3:
	var e := 0.6
	return Vector3(ground(x - e, z) - ground(x + e, z), e * 2.0, ground(x, z - e) - ground(x, z + e)).normalized()


## Where a ray meets the ground, or its length if it does not.
func ground_ray(from: Vector3, dir: Vector3, far: float) -> float:
	var t := 0.0
	while t < far:
		var p := from + dir * t
		var gap := p.y - ground(p.x, p.z)
		if gap <= 0.02: return t
		t += clampf(gap * 0.5, 0.15, 4.0)
	return far


func _road(p: Vector2) -> float:
	var best := 99.0
	for r in ROADS:
		var bent := p + Vector2(sin(p.y * 0.07), cos(p.x * 0.07)) * 3.0
		best = minf(best, bent.distance_to(Geometry2D.get_closest_point_to_segment(bent, PLACES[r[0]].at, PLACES[r[1]].at)))
	return best


func place_at(p: Vector2, wider := 1.0) -> String:
	for k in PLACES:
		if p.distance_to(PLACES[k].at) < PLACES[k].r * wider: return k
	return ""


func _lay_ground() -> void:
	var wood := FastNoiseLite.new()
	wood.seed = seed_no + 11
	wood.frequency = 0.02
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var cols := PackedColorArray()
	var uv2 := PackedVector2Array()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	cols.resize(N * N); uv2.resize(N * N); verts.resize(N * N); norms.resize(N * N)
	for j in N:
		for i in N:
			var p := Vector2(i * STEP - SIZE * 0.5, j * STEP - SIZE * 0.5)
			var h := _h(i, j)
			var k := j * N + i
			verts[k] = Vector3(p.x, h, p.y)
			norms[k] = Vector3(_h(i - 1, j) - _h(i + 1, j), STEP * 2.0, _h(i, j - 1) - _h(i, j + 1)).normalized()
			var road := 1.0 - smoothstep(1.2, 3.6, _road(p))
			var c := Color(road, 0.0, 0.0)
			c.g = smoothstep(0.02, 0.22, wood.get_noise_2dv(p)) * 0.9
			c.b = 1.0 - smoothstep(1.5, 2.6, h)
			var e := Vector2.ZERO
			var nd := p.distance_to(PLACES.nest.at)
			e.x = 1.0 - smoothstep(PLACES.nest.r * 0.85, PLACES.nest.r * 1.25, nd)
			e.y = 1.0 - smoothstep(7.0, 9.5, p.distance_to(PLACES.village.at))
			for q in ["rebels", "farm", "quarry", "foundry"]:
				c.r = maxf(c.r, 1.0 - smoothstep(PLACES[q].r * 0.55, PLACES[q].r * 0.95, p.distance_to(PLACES[q].at)))
			cols[k] = c
			uv2[k] = e
			var ink := Color(0.33, 0.47, 0.2)
			if c.g > 0.5: ink = Color(0.27, 0.36, 0.18)
			if c.b > 0.5: ink = Color(0.83, 0.74, 0.5)
			if c.r > 0.5: ink = Color(0.55, 0.42, 0.26)
			if e.x > 0.5: ink = Color(0.4, 0.16, 0.14)
			if norms[k].y < 0.8: ink = Color(0.42, 0.4, 0.37)
			ink = ink.darkened(clampf((_h(i + 1, j) - _h(i - 1, j)) * 0.07, -0.25, 0.35)) if h > 0.2 else Color(0.16, 0.3, 0.36)
			img.set_pixel(i, j, ink)
	chart = ImageTexture.create_from_image(img)
	# four by four fields, so that what lies behind the eye is not drawn
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/terrain.gdshader")
	for t in ["grass", "dirt", "forest", "sand", "cobble", "flesh", "cliff"]:
		mat.set_shader_parameter("t_" + t, load("res://assets/textures/%s.png" % t))
	var parts := 5
	var span := (N - 1) / parts
	for pj in parts:
		for pi in parts:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array()
			var idx := PackedInt32Array()
			for j in span + 1:
				for i in span + 1:
					var k := (pj * span + j) * N + pi * span + i
					v.append(verts[k]); n.append(norms[k]); c.append(cols[k]); u.append(uv2[k])
			for j in span:
				for i in span:
					var a := j * (span + 1) + i
					idx.append_array([a, a + 1, a + span + 1, a + 1, a + span + 2, a + span + 1])
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_COLOR] = c
			arr[Mesh.ARRAY_TEX_UV2] = u
			arr[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = mat
			add_child(mi)


func _sea_and_sky() -> void:
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	sea.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = preload("res://shaders/water.gdshader")
	sea.material_override = wm
	sea.position.y = 0.35
	add_child(sea)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = false
	add_child(sun)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 190.0
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sky = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 400.0
	sm.height = 800.0
	sm.radial_segments = 24
	sm.rings = 12
	sky.mesh = sm
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	sky.material_override = sky_mat
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)


## hour: 0 to 24.  blood: the red moon of a night attack.
func light_up(hour: float, blood: float, eye: Vector3) -> void:
	sky.position = eye
	var a := (hour - 6.0) / 24.0 * TAU          # sunrise at six
	var up := sin(a)
	var dir := Vector3(cos(a), up, 0.35).normalized()
	var day := smoothstep(-0.12, 0.25, up)
	var dusk := clampf(1.0 - absf(up) * 4.0, 0.0, 1.0)
	var top := Color(0.035, 0.05, 0.13).lerp(Color(0.18, 0.42, 0.72), day).lerp(Color(0.3, 0.22, 0.42), dusk * 0.6)
	var low := Color(0.09, 0.11, 0.2).lerp(Color(0.66, 0.76, 0.8), day).lerp(Color(0.95, 0.5, 0.25), dusk * 0.8)
	top = top.lerp(Color(0.14, 0.02, 0.04), blood * (1.0 - day) * 0.8)
	low = low.lerp(Color(0.32, 0.06, 0.06), blood * (1.0 - day) * 0.8)
	sky_mat.set_shader_parameter("top", top)
	sky_mat.set_shader_parameter("low", low)
	sky_mat.set_shader_parameter("cloud", Color(0.13, 0.14, 0.2).lerp(Color(0.97, 0.96, 0.92), day).lerp(Color(1.0, 0.62, 0.42), dusk * 0.7))
	sky_mat.set_shader_parameter("sun_dir", dir)
	sky_mat.set_shader_parameter("night", 1.0 - day)
	sky_mat.set_shader_parameter("blood", blood)
	env.fog_light_color = low.lerp(top, 0.15)
	env.background_color = low
	env.fog_depth_begin = lerpf(16.0, 50.0, day)
	env.fog_depth_end = lerpf(95.0, 210.0, day)
	env.ambient_light_color = Color(0.34, 0.40, 0.62).lerp(Color(0.80, 0.86, 0.95), day).lerp(Color(0.62, 0.2, 0.2), blood * (1.0 - day) * 0.6)
	env.ambient_light_energy = lerpf(0.62, 0.72, day)
	var shine := dir if up > 0.0 else -dir
	sun.look_at_from_position(Vector3.ZERO, -shine, Vector3(0, 0, 1))
	sun.light_color = Color(0.5, 0.6, 1.0).lerp(Color(1.0, 0.95, 0.82), day).lerp(Color(1.0, 0.6, 0.35), dusk * 0.7)
	sun.light_energy = lerpf(0.28, 1.15, day)


# --- woods ----------------------------------------------------------------------------------------------------------

func _plant() -> void:
	var wood := FastNoiseLite.new()
	wood.seed = seed_no + 11
	wood.frequency = 0.02
	var list := {}
	for k in GROWTH: list[k] = []
	var cell := 5.4
	var n := int(SIZE / cell)
	for j in n:
		for i in n:
			var p := Vector2(i + randf_range(0.1, 0.9), j + randf_range(0.1, 0.9)) * cell - Vector2.ONE * SIZE * 0.5
			var h := ground(p.x, p.y)
			if h < 2.0 or slope(p.x, p.y).y < 0.84: continue
			if _road(p) < 4.0: continue
			var where := place_at(p, 1.1)
			var thick := wood.get_noise_2dv(p)
			if where in ["village", "landing", "tower", "foundry", "farm"]: continue
			if where == "rebels": continue
			if where == "quarry":
				if randf() < 0.5: list["ore_rock" if randf() < 0.6 else "boulder"].append(p)
				continue
			if where == "nest":
				if randf() < 0.12: list["dead_tree"].append(p)
				continue
			var near_nest: bool = p.distance_to(PLACES.nest.at) < 62.0
			var r := randf()
			if r < 0.28 + thick * 1.3:
				var kind := "oak" if randf() < 0.65 else "birch"
				if -p.dot(north) < 10.0 or h > 12.0: kind = "pine" if randf() < 0.8 else "birch"
				if near_nest: kind = "dead_tree" if randf() < 0.75 else "pine"
				list[kind].append(p)
			elif r > 0.965: list["boulder"].append(p)
			elif r > 0.952 and -p.dot(north) < 40.0: list["ore_rock"].append(p)
			elif r > 0.905: list["berry_bush"].append(p)
	for kind in list:
		var g: Array = GROWTH[kind]
		var tex: Texture2D = load("res://assets/props/%s.png" % kind)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Bill.quad(tex, g[0])
		mm.instance_count = list[kind].size()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Bill.material(tex)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-SIZE, -10, -SIZE), Vector3(SIZE * 2, 70, SIZE * 2))
		add_child(mi)
		crowds[kind] = mm
		for i in list[kind].size():
			var p: Vector2 = list[kind][i]
			var big := randf_range(0.82, 1.22)
			var at := Vector3(p.x, ground(p.x, p.y) - 0.12, p.y)
			var t := Transform3D(Basis().scaled(Vector3(big, big, big)), at)
			mm.set_instance_transform(i, t)
			var body: StaticBody3D = null
			body = StaticBody3D.new()
			body.collision_layer = 1 if g[3] > 0.0 else 8      # bushes stop nothing but can be struck
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = (g[3] if g[3] > 0.0 else 0.7) * big
			cy.height = 1.6 if g[2] in ["rock", "ore", "bush"] else 5.0
			cs.shape = cy
			cs.position.y = cy.height * 0.5
			body.add_child(cs)
			body.position = at
			body.set_meta("growth", growth.size())
			add_child(body)
			if g[3] > 0.0: nav.post(at, g[3] * big)
			growth.append({"kind": kind, "what": g[2], "at": at, "t": t, "i": i, "hp": g[1], "full": g[1], "body": body, "gone": -1.0, "big": big})


func _grass() -> void:
	# tufts drawn here pixel by pixel; they only dress the ground
	var img := Image.create(24, 16, false, Image.FORMAT_RGBA8)
	for b in 11:
		var x := 2.0 + b * 2.0
		var lean := randf_range(-0.35, 0.35)
		var tall := randi_range(6, 15)
		for y in tall:
			var c := Color(0.16, 0.3, 0.08).lerp(Color(0.55, 0.68, 0.18), float(y) / tall)
			img.set_pixel(clampi(int(x + lean * y), 0, 23), 15 - y, c)
			if y < tall * 0.5: img.set_pixel(clampi(int(x + lean * y) + 1, 0, 23), 15 - y, c.darkened(0.25))
	var tex := ImageTexture.create_from_image(img)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Bill.quad(tex, 0.62)
	var at: Array[Transform3D] = []
	for i in 7000:
		var p := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * SIZE * 0.45
		var h := ground(p.x, p.y)
		if h < 2.6 or _road(p) < 3.2 or place_at(p, 0.9) != "" and place_at(p, 0.9) != "village": continue
		if p.distance_to(PLACES.village.at) < 11.0 or slope(p.x, p.y).y < 0.85: continue
		var b := randf_range(0.7, 1.35)
		at.append(Transform3D(Basis().scaled(Vector3(b, b, b)), Vector3(p.x, h - 0.03, p.y)))
	mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i])
	grass = MultiMeshInstance3D.new()
	grass.multimesh = mm
	grass.material_override = Bill.material(tex)
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.custom_aabb = AABB(Vector3(-SIZE, -10, -SIZE), Vector3(SIZE * 2, 70, SIZE * 2))
	add_child(grass)


## Strike something that grows.  Returns what falls out of it.
func strike(id: int, tree: float, rock: float) -> Dictionary:
	var g: Dictionary = growth[id]
	if g.gone >= 0.0: return {}
	var d := tree if g.what in ["tree", "bush"] else rock
	g.hp -= d
	var out := {}
	match g.what:
		"tree":
			out["wood"] = maxi(1, int(tree / 14.0))
			if randf() < 0.1: out["apple"] = 1
		"rock": out["stone"] = maxi(1, int(rock / 14.0))
		"ore":
			out["ore"] = 1 if randf() < rock / 30.0 else 0
			out["stone"] = 1
		"bush":
			out["fibre"] = randi_range(2, 4)
			out["berries"] = randi_range(1, 3)
	if g.hp <= 0.0: fell(id)
	return out


func fell(id: int, day := 0.0) -> void:
	var g: Dictionary = growth[id]
	g.gone = day
	g.hp = g.full
	g.body.collision_layer = 0
	if GROWTH[g.kind][3] > 0.0: nav.post(g.at, GROWTH[g.kind][3] * g.big, -1)
	crowds[g.kind].set_instance_transform(g.i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), g.at - Vector3(0, 50, 0)))
	if g.what == "tree":
		var s := Bill.sprite("res://assets/props/stump.png", 0.9 * g.big)
		s.position = g.at
		add_child(s)
		g["stump"] = s


func regrow(today: float) -> void:
	for g in growth:
		if g.gone >= 0.0 and today - g.gone > 3.0:
			g.gone = -1.0
			if GROWTH[g.kind][3] > 0.0: nav.post(g.at, GROWTH[g.kind][3] * g.big)
			g.body.collision_layer = 1 if GROWTH[g.kind][3] > 0.0 else 8
			crowds[g.kind].set_instance_transform(g.i, g.t)
			if g.has("stump"):
				g.stump.queue_free()
				g.erase("stump")


## Tells the way-finder of every wall that stands at the height of a body.
func _mark(m: Mason, y: float) -> void:
	for cs in m.get_children():
		if not cs is CollisionShape3D: continue
		var z: Vector3 = cs.shape.size
		if cs.position.y - z.y * 0.5 < y + 1.5 and cs.position.y + z.y * 0.5 > y + 0.6:
			nav.wall(Rect2(cs.position.x - z.x * 0.5, cs.position.z - z.z * 0.5, z.x, z.z))


# --- places ---------------------------------------------------------------------------------------------------------

func thing(kind: String, x: float, z: float, loot := {}, y := INF) -> Thing:
	var t := Thing.new()
	for id in loot:
		if id in ["packet", "lead", "bolts"] and G.main: loot[id] = maxi(1, roundi(loot[id] * G.main.rule("ammo")))
	t.setup(kind, loot)
	t.uid = things.size()
	t.position = Vector3(x, ground(x, z) if y == INF else y, z)
	add_child(t)
	things.append(t)
	return t


func prop(path: String, h: float, x: float, z: float, r := 0.0) -> void:
	var s := Bill.sprite("res://assets/props/%s.png" % path, h)
	s.position = Vector3(x, ground(x, z), z)
	add_child(s)
	if r > 0.0:
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = r
		cy.height = 2.5
		cs.shape = cy
		cs.position.y = 1.2
		b.add_child(cs)
		b.position = s.position
		add_child(b)
		nav.post(s.position, r)


func lair(kind: String, x: float, z: float, place: String) -> void:
	lairs.append({"kind": kind, "at": Vector3(x, ground(x, z), z), "place": place, "foe": null, "dead": -1.0})


func lamp(at: Vector3, c: Color, r: float, e: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = r
	l.light_energy = e
	l.position = at
	add_child(l)


func _landing() -> void:
	var c: Vector2 = PLACES.landing.at
	prop("cart", 1.7, c.x + 6, c.y - 3, 1.0)
	prop("banner", 3.6, c.x - 4.5, c.y - 5)
	thing("barrel", c.x - 6, c.y + 1, {"bread": 1, "lead": 8})
	thing("barrel", c.x - 7, c.y + 2, {"waterskin": 1})
	thing("crate", c.x + 4, c.y - 6, {"cloth": 3, "packet": 6})
	thing("crate", c.x + 5.5, c.y - 7, {"wood": 8})
	thing("chest", c.x - 2, c.y - 7, {"packet": 12, "bandage": 2, "bread": 2, "torch": 1})
	var s := thing("signpost", c.x + 1.5, c.y - 12)
	s.text = "SAINT BRENDAN, along the road. The bell tolls when they come."


func _village() -> void:
	var c: Vector2 = PLACES.village.at
	var y: float = PLACES.village.h
	var m := Mason.new()
	m.base = y
	m.house(Vector3(c.x - 16, y, c.y + 10), 8, 6.5, 3.0, "timber", 1)
	m.house(Vector3(c.x + 16, y, c.y + 11), 6.5, 8, 3.0, "timber", 3)
	m.house(Vector3(c.x - 18, y, c.y - 6), 7, 9, 3.0, "timber", 1)
	m.house(Vector3(c.x + 18, y, c.y - 7), 9, 7, 3.0, "planks", 3)
	# the church, its door to the square, and its tower
	m.house(Vector3(c.x, y, c.y - 20), 9, 14, 5.0, "stone", 0)
	var t := Vector3(c.x + 7.2, y, c.y - 17)
	m.block(t + Vector3(0, 5, 0), Vector3(4.6, 12, 4.6), "stone")
	m.block(t + Vector3(0, 11.3, 0), Vector3(5.2, 0.5, 5.2), "planks", false)
	m.gable(t + Vector3(0, 11.5, 0), 5.0, 4.8, "stone", "roof")
	m.finish()
	add_child(m)
	_mark(m, y)
	thing("well", c.x, c.y)
	thing("cross", c.x, c.y - 24.5, {}, y + 0.1)
	lamp(Vector3(c.x, y + 3.4, c.y - 21), Color(1.0, 0.75, 0.4), 11.0, 1.6)
	thing("workbench", c.x + 20, c.y - 8.5, {}, y + 0.1)
	thing("forge", c.x + 11, c.y - 1)
	thing("campfire", c.x - 5, c.y + 5)
	thing("chest", c.x - 18.5, c.y + 11.5, {"cloth": 3, "bread": 2, "packet": 8}, y + 0.1)
	thing("chest", c.x + 16, c.y + 13.5, {"hatchet": 1, "lead": 12, "bandage": 2}, y + 0.1)
	thing("chest", c.x - 19, c.y - 9, {"pickaxe": 1, "fibre": 4, "apple": 3}, y + 0.1)
	thing("chest", c.x - 3, c.y - 25, {"medicine": 2, "blunder": 1, "lead": 24}, y + 0.1)
	thing("barrel", c.x + 20.5, c.y - 5.5, {"fibre": 3, "wood": 6}, y + 0.1)
	thing("barrel", c.x - 11, c.y + 14, {"berries": 4})
	thing("crate", c.x + 9, c.y + 12, {"stone": 8})
	thing("crate", c.x - 12, c.y - 12, {"wood": 10})
	thing("crate", c.x + 10.5, c.y - 12, {"lead": 10, "cloth": 1})
	prop("signpost", 2.2, c.x + 3, c.y + 24)
	lair("raptor", c.x - 10, c.y + 2, "village")
	lair("raptor", c.x + 9, c.y - 4, "village")
	lair("raptor", c.x - 3, c.y - 11, "village")


func _farm() -> void:
	var c: Vector2 = PLACES.farm.at
	var y: float = PLACES.farm.h
	var m := Mason.new()
	m.base = y
	m.house(Vector3(c.x - 8, y, c.y - 6), 11, 8, 3.6, "planks", 0)
	m.house(Vector3(c.x + 9, y, c.y - 8), 6.5, 6.5, 3.0, "timber", 0)
	for i in 7:     # the paddock fence
		m.block(Vector3(c.x - 12 + i * 4, y + 0.9, c.y + 14), Vector3(4, 0.18, 0.12), "planks", false)
		m.block(Vector3(c.x - 12 + i * 4, y + 0.45, c.y + 14), Vector3(4, 0.18, 0.12), "planks", false)
		m.block(Vector3(c.x - 14 + i * 4, y + 0.5, c.y + 14), Vector3(0.18, 1.3, 0.18), "planks")
	m.finish()
	add_child(m)
	_mark(m, y)
	for p in [[-3, 4], [2, 6], [6, 3], [-9, 5]]: prop("haystack", 2.0, c.x + p[0], c.y + p[1], 0.8)
	thing("well", c.x + 2, c.y - 2)
	thing("chest", c.x - 11, c.y - 8, {"apple": 6, "bread": 3, "fibre": 6}, y + 0.1)
	thing("chest", c.x + 10, c.y - 10, {"cloth": 5, "medicine": 1}, y + 0.1)
	for p in [[-5, -8], [-12, -4], [12, 2], [13, 3]]: thing("crate", c.x + p[0], c.y + p[1], {"apple": 2, "wood": 3})
	for p in [[-4, -4], [8, 0]]: thing("barrel", c.x + p[0], c.y + p[1], {"apple": 3})
	lair("raptor", c.x, c.y + 9, "farm")
	lair("raptor", c.x + 5, c.y + 10, "farm")
	lair("spitter", c.x - 5, c.y + 11, "farm")
	lair("brute", c.x + 1, c.y + 16, "farm")


func _rebels() -> void:
	var c: Vector2 = PLACES.rebels.at
	var y: float = PLACES.rebels.h
	var r := 15.0
	var m := Mason.new()
	m.base = y
	# the gate looks to where the road comes from
	var to := _neighbour("rebels") - c
	var gate := (0 if to.x < 0.0 else 1) if absf(to.x) > absf(to.y) else (2 if to.y < 0.0 else 3)
	var k0 := 0
	for w in [[Vector2(-r, -r), Vector2(-r, r)], [Vector2(r, -r), Vector2(r, r)], [Vector2(-r, -r), Vector2(r, -r)], [Vector2(-r, r), Vector2(r, r)]]:
		if k0 == gate:
			var mid: Vector2 = (w[0] + w[1]) * 0.5
			var u: Vector2 = (w[1] - w[0]).normalized() * 2.5
			m.side(c + w[0], c + mid - u, y, 3.0, "palisade", "", 0.4)
			m.side(c + mid + u, c + w[1], y, 3.0, "palisade", "", 0.4)
		else: m.side(c + w[0], c + w[1], y, 3.0, "palisade", "", 0.4)
		k0 += 1
	for k in [-1, 1]:    # two watch platforms
		var q := Vector3(c.x + 11.5 * k, y, c.y - 11.5)
		m.block(q + Vector3(0, 2.2, 0), Vector3(5, 0.25, 5), "floor")
		for a in [[-2.2, -2.2], [2.2, -2.2], [-2.2, 2.2], [2.2, 2.2]]: m.block(q + Vector3(a[0], 0.8, a[1]), Vector3(0.3, 2.8, 0.3), "palisade")
		for s in 6: m.block(q + Vector3(-k * (2.7 + s * 0.5), 1.05 - s * 0.2, 0), Vector3(0.5, 2.3 - s * 0.4, 1.8), "planks")
	m.finish()
	add_child(m)
	_mark(m, y)
	prop("tent_white", 3.2, c.x + 8, c.y + 7, 1.2)
	prop("tent_white", 3.2, c.x + 3, c.y + 10, 1.2)
	prop("tent_red", 3.6, c.x + 9, c.y - 2, 1.3)
	thing("campfire", c.x, c.y + 2)
	thing("chest", c.x + 11, c.y - 4.5, {"sabre": 1, "packet": 20, "medicine": 1})
	thing("chest", c.x + 11.5, c.y - 12, {"keg": 5, "lead": 20}, y + 2.35)
	for p in [[-10, 10], [-11, 9], [5, -12], [6, 5]]: thing("crate", c.x + p[0], c.y + p[1], {"lead": 6, "bread": 1})
	for p in [[-12, -10], [-11, -12], [12, 10]]: thing("barrel", c.x + p[0], c.y + p[1], {"keg": 1})
	for p in [[-4, 3], [3, 4], [4, -5], [-8, -6], [0, 9], [9, 2], [-12, 1]]: lair("rebel", c.x + p[0], c.y + p[1], "rebels")


func _tower() -> void:
	var c: Vector2 = PLACES.tower.at
	var y: float = PLACES.tower.h
	var m := Mason.new()
	m.base = y
	var w := 3.6
	m.side(Vector2(c.x - w, c.y + w), Vector2(c.x + w, c.y + w), y, 6.0, "stone", "door", 0.5)
	m.side(Vector2(c.x + w, c.y - w), Vector2(c.x + w, c.y + w), y, 7.0, "stone", "", 0.5)
	m.side(Vector2(c.x - w, c.y - w), Vector2(c.x + w, c.y - w), y, 8.5, "stone", "", 0.5)
	m.side(Vector2(c.x - w, c.y - w), Vector2(c.x - w, c.y + w), y, 7.5, "stone", "", 0.5)
	for i in 9: m.block(Vector3(c.x - 2.9 + i * 0.6, y + 0.15 + i * 0.17, c.y - 2.9), Vector3(0.62, 0.35 + i * 0.35, 1.1), "stone")
	m.block(Vector3(c.x + 1.2, y + 3.25, c.y + 0.7), Vector3(4.4, 0.25, 5.8), "floor")
	m.finish()
	add_child(m)
	_mark(m, y)
	thing("chest", c.x + 2.4, c.y + 2.4, {"packet": 15, "ingot": 2, "medicine": 1}, y + 3.4)
	thing("bedroll", c.x + 1, c.y + 1.6)
	prop("banner", 3.6, c.x - 6, c.y + 5)
	lair("skywing", c.x + 8, c.y, "tower")
	lair("skywing", c.x - 8, c.y + 4, "tower")


func _quarry() -> void:
	var c: Vector2 = PLACES.quarry.at
	prop("cart", 1.7, c.x + 3, c.y + 5, 1.0)
	thing("chest", c.x - 12, c.y - 8, {"ingot": 3, "keg": 3})
	thing("crate", c.x + 8, c.y + 9, {"ore": 5})
	thing("crate", c.x + 9, c.y + 8, {"ore": 4, "stone": 6})
	thing("barrel", c.x - 10, c.y - 10, {"keg": 2})
	lair("brute", c.x - 6, c.y - 6, "quarry")
	lair("raptor", c.x + 4, c.y - 2, "quarry")
	lair("raptor", c.x + 6, c.y, "quarry")
	lair("spitter", c.x - 10, c.y + 4, "quarry")


func _foundry() -> void:
	var c: Vector2 = PLACES.foundry.at
	var y: float = PLACES.foundry.h
	var m := Mason.new()
	m.base = y
	var w := 15.0
	var d := 12.0
	m.side(Vector2(c.x - w, c.y + d), Vector2(c.x + w, c.y + d), y, 6.0, "iron", "door", 0.6, 6.0)
	m.side(Vector2(c.x + w, c.y - d), Vector2(c.x + w, c.y + d), y, 6.0, "iron", "", 0.6)
	m.side(Vector2(c.x - w, c.y - d), Vector2(c.x + w, c.y - d), y, 6.0, "iron", "", 0.6)
	m.side(Vector2(c.x - w, c.y - d), Vector2(c.x - w, c.y + d), y, 6.0, "iron", "door", 0.6, 4.0)
	m.block(Vector3(c.x, y - 0.42, c.y), Vector3(w * 2, 1.0, d * 2), "iron")
	m.block(Vector3(c.x, y + 6.1, c.y - d * 0.55), Vector3(w * 2, 0.3, d * 0.9), "iron")     # half its roof has fallen in
	for k in [-1, 1]:
		for j in [-1, 1]:
			m.block(Vector3(c.x + 7.5 * k, y + 3, c.y + 4.5 * j), Vector3(1.4, 6.2, 1.4), "brass")
	m.block(Vector3(c.x, y + 1.6, c.y - 8.5), Vector3(7, 3.4, 4), "brass")          # the great boiler
	m.block(Vector3(c.x - 11.5, y + 7, c.y - 9), Vector3(2.6, 15, 2.6), "iron")
	m.block(Vector3(c.x + 11.5, y + 8, c.y - 9), Vector3(2.6, 17, 2.6), "iron")
	m.finish()
	add_child(m)
	_mark(m, y)
	lamp(Vector3(c.x, y + 2.5, c.y - 5.5), Color(1.0, 0.45, 0.15), 16.0, 3.0)
	lamp(Vector3(c.x - 10, y + 3.5, c.y + 6), Color(1.0, 0.6, 0.25), 9.0, 1.5)
	lamp(Vector3(c.x + 10, y + 3.5, c.y + 6), Color(1.0, 0.6, 0.25), 9.0, 1.5)
	thing("forge", c.x + 12, c.y - 4)
	thing("chest", c.x + 5.5, c.y - 9.5, {"cog": 6, "ingot": 5, "bolts": 60}, y + 0.1)
	thing("chest", c.x - 5.5, c.y - 9.5, {"bolts": 60, "ingot": 3, "medicine": 2}, y + 0.1)
	for p in [[-12, 3], [12, 8], [3, 9], [-3, -4], [18, 2], [-19, -5]]: thing("scrap", c.x + p[0], c.y + p[1], {"cog": 1, "bolts": 10})
	for p in [[-3, 15], [4, 16], [-9, 0], [9, 1], [0, 3], [-18, 3], [5, -3]]: lair("clock", c.x + p[0], c.y + p[1], "foundry")
	lair("gearknight", c.x - 4, c.y - 4, "foundry")
	lair("gearknight", c.x + 5, c.y + 5, "foundry")


func _nest() -> void:
	var c: Vector2 = PLACES.nest.at
	for p in [[-14, -6], [-8, -15], [3, -17], [13, -9], [16, 2], [-17, 6], [-4, -8], [8, -2]]:
		thing("nest", c.x + p[0], c.y + p[1], {"egg": 2})
	thing("chest", c.x - 2, c.y - 21, {"medicine": 3, "packet": 30, "keg": 4})
	for p in [[-8, 8], [9, 9], [-12, 0], [12, -3], [2, 12], [-3, 4]]: lair("raptor", c.x + p[0], c.y + p[1], "nest")
	for p in [[-15, -9], [14, 6], [6, -14]]: lair("spitter", c.x + p[0], c.y + p[1], "nest")
	lair("brute", c.x + 10, c.y + 15, "nest")
	lair("tyrant", c.x, c.y - 9, "nest")
	lamp(Vector3(c.x, PLACES.nest.h + 3, c.y - 9), Color(0.6, 1.0, 0.25), 22.0, 1.4)
