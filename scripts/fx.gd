class_name Fx
extends Node3D
## Blood, sparks, smoke, stains on the ground, flashes of light.

const BITS := 420
const STAINS := 170
var mm: MultiMesh
var mat: ShaderMaterial
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var life := PackedFloat32Array()
var size := PackedFloat32Array()
var fall := PackedFloat32Array()
var next := 0
var stains: MultiMesh
var stain_next := 0
var shows: Array[Dictionary] = []
var flares: Array[OmniLight3D] = []
var flare_next := 0


func _ready() -> void:
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = BITS
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/bits.gdshader")
	_crowd(mm, mat)
	for a in [pos, vel]: a.resize(BITS)
	pos.resize(BITS); vel.resize(BITS); life.resize(BITS); size.resize(BITS); fall.resize(BITS)
	for i in BITS: mm.set_instance_transform(i, _none())
	stains = MultiMesh.new()
	stains.transform_format = MultiMesh.TRANSFORM_3D
	stains.use_colors = true
	var p := PlaneMesh.new()
	p.size = Vector2.ONE
	stains.mesh = p
	stains.instance_count = STAINS
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	for b in 9:
		var c := Vector2(10, 10) + Vector2.from_angle(randf() * TAU) * randf() * 7.0
		var r := randf_range(1.0, 4.2) if b > 2 else 5.0
		for y in 20:
			for x in 20:
				if Vector2(x, y).distance_to(c) < r: img.set_pixel(x, y, Color(0.8 + 0.2 * float((x + y) % 3 == 0), 0, 0))
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/stain.gdshader")
	sm.set_shader_parameter("tex", ImageTexture.create_from_image(img))
	_crowd(stains, sm)
	for i in STAINS: stains.set_instance_transform(i, _none())
	for i in 4:
		var l := OmniLight3D.new()
		l.omni_range = 12.0
		l.visible = false
		add_child(l)
		flares.append(l)


func _none() -> Transform3D:
	return Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -80, 0))


func _crowd(m: MultiMesh, material: Material) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 100, 400))
	add_child(mi)


func bit(p: Vector3, v: Vector3, c: Color, s := 0.08, t := 0.8, g := 18.0, lit := true) -> void:
	var i := next
	next = (next + 1) % BITS
	pos[i] = p
	vel[i] = v
	life[i] = t
	size[i] = s
	fall[i] = g
	c.a = 1.0 if lit else 0.0
	mm.set_instance_color(i, c)


func blood(p: Vector3, dir: Vector3, n: int, metal := false, green := false) -> void:
	for i in n:
		var v := dir * randf_range(0.5, 4.0) + Vector3(randf_range(-1, 1), randf_range(0.1, 1.6), randf_range(-1, 1)) * randf_range(1.5, 4.5)
		if metal:
			if i % 3 == 0: bit(p, v, Color(0.72, 0.5, 0.18), randf_range(0.06, 0.13), randf_range(0.5, 1.1))
			else: bit(p, v * 1.6, Color(1.0, 0.85, 0.4), 0.05, randf_range(0.15, 0.4), 9.0, false)
		else:
			var c := Color(0.62, 0.03, 0.03).lerp(Color(0.34, 0.0, 0.02), randf())
			if green: c = Color(0.55, 0.9, 0.1).lerp(Color(0.25, 0.5, 0.0), randf())
			bit(p, v, c, randf_range(0.05, 0.15), randf_range(0.4, 1.0))


func splat(p: Vector3, metal := false) -> void:
	for i in 46:
		var v := Vector3(randf_range(-1, 1), randf_range(0.2, 1.5), randf_range(-1, 1)) * randf_range(3, 8)
		var c: Color = [Color(0.6, 0.02, 0.02), Color(0.4, 0.0, 0.02), Color(0.75, 0.3, 0.25), Color(0.85, 0.8, 0.68)][randi() % 4]
		if metal: c = [Color(0.72, 0.5, 0.18), Color(0.45, 0.3, 0.12), Color(0.5, 0.5, 0.52), Color(0.9, 0.75, 0.35)][randi() % 4]
		bit(p, v, c, randf_range(0.1, 0.3), randf_range(0.8, 1.6))


func stain(p: Vector3, s: float, c := Color(0.3, 0.01, 0.02)) -> void:
	var g := G.world.ground(p.x, p.z)
	if absf(p.y - g) > 1.5 or g < 0.5: return
	var n := G.world.slope(p.x, p.z)
	var x := n.cross(Vector3(sin(p.x * 9.0), 0, cos(p.z * 9.0))).normalized()
	stains.set_instance_transform(stain_next, Transform3D(Basis(x, n, x.cross(n)).scaled_local(Vector3(s, 1, s)), Vector3(p.x, g + 0.05 + stain_next * 0.0002, p.z)))
	stains.set_instance_color(stain_next, c)
	stain_next = (stain_next + 1) % STAINS


func smoke(p: Vector3, v: Vector3, n := 6, c := Color(0.78, 0.76, 0.72)) -> void:
	for i in n:
		bit(p + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), randf_range(-0.1, 0.1)), v * randf_range(0.3, 1.2) + Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.0), randf_range(-0.6, 0.6)), c.darkened(randf() * 0.25), randf_range(0.08, 0.26), randf_range(0.4, 1.1), -0.6)


## A row of frames played once where it stands.
func strip(path: String, frames: int, p: Vector3, h: float, fps := 16.0, glow := 0.9) -> void:
	var s := Bill.sprite("res://assets/fx/%s.png" % path, h, frames, glow, true)
	s.position = p
	add_child(s)
	shows.append({"s": s, "t": 0.0, "n": frames, "fps": fps})


func flare(p: Vector3, c: Color, e := 3.0, r := 12.0) -> void:
	var l := flares[flare_next]
	flare_next = (flare_next + 1) % flares.size()
	l.position = p
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.visible = true


func tracer(a: Vector3, b: Vector3, c: Color) -> void:
	var d := a.distance_to(b)
	for i in clampi(int(d / 1.4), 1, 22):
		bit(a.lerp(b, (i + randf()) / maxf(1.0, d / 1.4)), Vector3(0, 0.15, 0), c, 0.045, randf_range(0.06, 0.2), 0.0, false)


func burst(p: Vector3, r: float, dmg: float, from: Node, small := false) -> void:
	if small:
		strip("burst", 6, p, 1.5, 24.0, 1.0)
		flare(p, Color(1.0, 0.75, 0.3), 2.0, 6.0)
	else:
		strip("mortar_blast", 6, p + Vector3(0, 1.2, 0), 5.5, 12.0, 0.8)
		flare(p + Vector3(0, 1, 0), Color(1.0, 0.6, 0.25), 7.0, 20.0)
		Sfx.at("explosion", p, 5.0)
		stain(p, r * 0.9, Color(0.1, 0.08, 0.07))
		smoke(p, Vector3(0, 3, 0), 22, Color(0.35, 0.33, 0.32))
		for i in 16: bit(p, Vector3(randf_range(-1, 1), randf_range(0.5, 1.6), randf_range(-1, 1)) * 7.0, Color(0.35, 0.25, 0.15), 0.14, 1.2)
		if G.player: G.player.shake(clampf(1.0 - G.player.position.distance_to(p) / 30.0, 0.0, 1.0) * 0.5)
	for f: Foe in G.main.foes.duplicate():
		if f.dead: continue
		var d: float = maxf(0.0, f.middle().distance_to(p) - f.r)
		if d < r: f.hurt(dmg * (1.0 - 0.6 * d / r), p, from, true)
	if not small:
		if G.player.position.distance_to(p) < r * 0.8: G.player.hurt(dmg * 0.22 * (1.0 - G.player.position.distance_to(p) / r), p)
		for t in get_tree().get_nodes_in_group("things"):
			if t.position.distance_to(p) < r: t.hurt(dmg, p, from)
		for i in G.world.growth.size():
			var g: Dictionary = G.world.growth[i]
			if g.gone < 0.0 and g.at.distance_to(p) < r:
				for k in 3: G.main.scatter(G.world.strike(i, dmg * 0.4, dmg * 0.4), g.at + Vector3(0, 1, 0))


func _process(dt: float) -> void:
	for i in BITS:
		if life[i] <= 0.0: continue
		life[i] -= dt
		if life[i] <= 0.0:
			mm.set_instance_transform(i, _none())
			continue
		vel[i].y -= fall[i] * dt
		pos[i] += vel[i] * dt
		if fall[i] > 4.0:
			var g := G.world.ground(pos[i].x, pos[i].z) + size[i] * 0.3
			if pos[i].y < g:
				pos[i].y = g
				vel[i] = Vector3(vel[i].x * 0.4, -vel[i].y * 0.25, vel[i].z * 0.4)
		var s := size[i] * minf(1.0, life[i] * 4.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), pos[i]))
	for k in range(shows.size() - 1, -1, -1):
		var e := shows[k]
		e.t += dt * e.fps
		if e.t >= e.n:
			e.s.queue_free()
			shows.remove_at(k)
		else: e.s.material_override.set_shader_parameter("frame", floorf(e.t))
	for l in flares:
		if l.visible:
			l.light_energy -= dt * 28.0
			if l.light_energy <= 0.0: l.visible = false
