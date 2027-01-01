class_name Thing
extends StaticBody3D
## Barrels, chests, wells, benches, and everything the player builds.

const HEIGHT := {"barrel": 1.15, "crate": 1.05, "chest": 0.95, "well": 2.5, "cross": 2.7, "signpost": 2.1, "nest": 1.0, "scrap": 0.95,
	"campfire": 1.0, "workbench": 1.25, "forge": 2.3, "bedroll": 0.7, "pack": 0.6}
const RADIUS := {"barrel": 0.45, "crate": 0.55, "chest": 0.55, "well": 0.9, "cross": 0.5, "signpost": 0.15, "nest": 0.0, "scrap": 0.5,
	"campfire": 0.0, "workbench": 0.7, "forge": 0.9, "bedroll": 0.0, "pack": 0.0}

var kind := ""
var loot := {}
var text := ""
var built := false
var opened := false
var hp := -1.0
var full := 1.0
var store: Array = []
var uid := -1
var s: MeshInstance3D
var light: OmniLight3D
var door: Node3D
var door_shape: CollisionShape3D
var solids: Array[MeshInstance3D] = []
var t := 0.0
var bite := 0.0
var marks: Array = []


func setup(k: String, l := {}) -> void:
	kind = k
	loot = l
	if k in ["barrel", "crate", "nest", "scrap"]: hp = 40.0
	full = maxf(hp, 1.0)
	_standing(k)


func setup_build(k: String) -> void:
	kind = k
	built = true
	var b: Dictionary = Data.BUILDS[k]
	hp = b.hp
	full = b.hp
	if k == "chest":
		for i in 16: store.append({})
	if b.has("sprite"): _standing(k)
	else: _solid(k, b.tex)


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("things")
	t = randf() * 10.0
	mark()
	tree_exiting.connect(unmark)


## Tells the way-finder what stands here.
func mark() -> void:
	unmark()
	var nav := G.world.nav
	if nav == null: return
	if not Data.BUILDS.has(kind) or Data.BUILDS[kind].has("sprite"):
		var r: float = RADIUS.get(kind, 0.0)
		if r <= 0.15: return
		marks.append([Rect2(position.x - r, position.z - r, r * 2, r * 2), 30.0 if built else 0.0])
	elif Nav.PRICE.has(kind) and absf(position.y - G.world.ground(position.x, position.z)) < 1.7:
		var turned := roundi(rotation.y / (PI * 0.5)) % 2 != 0
		var list := parts_of(kind)
		if kind == "stairs": list = [[Vector3(0, 1, 0), Vector3(2.6, 2, 3)]]
		for p in list:
			if p[0].y - p[1].y * 0.5 > 1.5 or p[0].y + p[1].y * 0.5 < 0.5: continue
			var c: Vector3 = p[0].rotated(Vector3.UP, rotation.y) + position
			var z := Vector2(p[1].z, p[1].x) if turned else Vector2(p[1].x, p[1].z)
			marks.append([Rect2(Vector2(c.x, c.z) - z * 0.5, z), 30.0 if kind == "doorway" else Nav.PRICE[kind]])
		if kind == "doorway" and not opened:
			var z := Vector2(0.2, 1.4) if turned else Vector2(1.4, 0.2)
			marks.append([Rect2(Vector2(position.x, position.z) - z * 0.5, z), Nav.PRICE.doorway])
	for m in marks:
		if m[1] > 0.0: nav.toll(m[0], m[1])
		else: nav.wall(m[0])


func unmark() -> void:
	if is_instance_valid(G.world) and G.world.nav:
		for m in marks:
			if m[1] > 0.0: G.world.nav.toll(m[0], -m[1])
			else: G.world.nav.wall(m[0], -1)
	marks = []


func _standing(k: String) -> void:
	s = Bill.sprite("res://assets/props/%s.png" % ("chest" if k == "pack" else k), HEIGHT[k])
	add_child(s)
	if k in ["campfire", "nest"]: s.material_override.set_shader_parameter("glow", 0.55 if k == "campfire" else 0.2)
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = maxf(RADIUS[k], 0.5)
	c.height = minf(HEIGHT[k], 2.0) if k != "signpost" else 2.0
	if RADIUS[k] <= 0.0: c.height = 0.35
	cs.shape = c
	cs.position.y = c.height * 0.5
	add_child(cs)
	if k in ["campfire", "forge"]:
		light = OmniLight3D.new()
		light.light_color = Color(1.0, 0.62, 0.28)
		light.omni_range = 13.0 if k == "campfire" else 7.0
		light.light_energy = 2.4 if k == "campfire" else 1.3
		light.position = Vector3(0, 1.1, 0)
		add_child(light)


func _mesh(parts: Array, tex: String, parent: Node3D = self) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts: Bill.box(st, p[0], p[1])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Bill.solid(tex)
	parent.add_child(mi)
	solids.append(mi)


func _shape(c: Vector3, size: Vector3, tilt := 0.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = c
	cs.rotation.x = tilt
	add_child(cs)
	return cs


static func parts_of(k: String) -> Array:
	match k:
		"floor": return [[Vector3(0, -0.12, 0), Vector3(3, 0.24, 3)], [Vector3(-1.3, -1.1, -1.3), Vector3(0.25, 2, 0.25)], [Vector3(1.3, -1.1, -1.3), Vector3(0.25, 2, 0.25)],
			[Vector3(-1.3, -1.1, 1.3), Vector3(0.25, 2, 0.25)], [Vector3(1.3, -1.1, 1.3), Vector3(0.25, 2, 0.25)]]
		"wall": return [[Vector3(0, 1.0, 0), Vector3(3, 4, 0.22)]]
		"palisade": return [[Vector3(0, 1.0, 0), Vector3(3, 4, 0.4)]]
		"stone_wall": return [[Vector3(0, 1.0, 0), Vector3(3, 4, 0.5)]]
		"doorway": return [[Vector3(-1.1, 1.0, 0), Vector3(0.8, 4, 0.22)], [Vector3(1.1, 1.0, 0), Vector3(0.8, 4, 0.22)], [Vector3(0, 2.7, 0), Vector3(1.4, 0.6, 0.22)], [Vector3(0, -0.5, 0), Vector3(1.4, 1.0, 0.22)]]
		"stairs":
			var a := []
			for i in 8: a.append([Vector3(0, 0.19 + i * 0.375 - 0.5, 1.31 - i * 0.375), Vector3(2.6, 1.0 + 0.375 * 0.0, 0.376)])
			return a
		"spikes": return [[Vector3(0, 0.1, 0), Vector3(2.8, 0.25, 0.25)], [Vector3(-1.0, 0.45, 0), Vector3(0.14, 1.0, 0.14)], [Vector3(-0.5, 0.45, 0.2), Vector3(0.14, 1.0, 0.14)],
			[Vector3(0, 0.45, -0.1), Vector3(0.14, 1.1, 0.14)], [Vector3(0.5, 0.45, 0.2), Vector3(0.14, 1.0, 0.14)], [Vector3(1.0, 0.45, 0), Vector3(0.14, 1.0, 0.14)]]
	return []


func _solid(k: String, tex: String) -> void:
	_mesh(parts_of(k), tex)
	match k:
		"stairs": _shape(Vector3(0, 1.45, 0), Vector3(2.6, 0.2, 4.25), PI / 4.0)
		"spikes": _shape(Vector3(0, 0.15, 0), Vector3(2.8, 0.3, 0.5))
		"floor": _shape(Vector3(0, -0.12, 0), Vector3(3, 0.24, 3))
		_:
			for p in parts_of(k): _shape(p[0], p[1])
	if k == "doorway":
		door = Node3D.new()
		door.position = Vector3(-0.68, 0, 0)
		add_child(door)
		_mesh([[Vector3(0.68, 1.2, 0), Vector3(1.36, 2.4, 0.12)]], "floor", door)
		door_shape = _shape(Vector3(0, 1.2, 0), Vector3(1.4, 2.4, 0.2))


func label() -> String:
	match kind:
		"barrel", "crate", "scrap": return "Break it open"
		"nest": return "Smash the eggs"
		"chest":
			if built: return "Open your chest"
			return "" if opened else "Open the chest"
		"pack": return "Take back your pack"
		"well": return "Drink, and fill your waterskins"
		"cross": return "Pray" if G.main.day() > G.player.prayed else "You have prayed today"
		"signpost": return "Read"
		"campfire": return "Cook"
		"workbench": return "Work at the bench"
		"forge": return "Work at the forge"
		"bedroll": return "Sleep" if G.main.is_night() else "Make this your camp"
		"doorway": return "Close the door" if opened else "Open the door"
	return ""


func use() -> void:
	match kind:
		"barrel", "crate", "nest", "scrap": hurt(999.0, G.player.position, G.player)
		"chest", "pack":
			if built:
				G.hud.open_bag(self)
				Sfx.ui("ui_open_panel", -4.0)
				return
			if opened: return
			opened = true
			Sfx.at("build", position, -4.0)
			for id in loot:
				if id == "blunder" or id == "sabre" or id == "repeater": G.hud.toast("You found a %s!" % Data.ITEMS[id][0], Color(1, 0.85, 0.35))
				var left: int = G.player.take(id, loot[id])
				if left > 0: Drop.put(id, left, position + Vector3(0, 0.8, 0), Vector3(randf_range(-2, 2), 4, randf_range(-2, 2)))
			loot = {}
			if kind == "pack":
				queue_free()
				return
			look_open()
			G.player.gain(5)
		"well":
			G.player.water = G.player.most()
			Sfx.ui("harvest", -4.0)
			var had: int = G.player.count("waterskin")
			if had < 3: G.player.take("waterskin", 3 - had)
			G.hud.toast("You drink your fill")
		"cross":
			if G.main.day() > G.player.prayed:
				G.player.prayed = G.main.day()
				G.player.hp = G.player.max_hp()
				G.player.breath = G.player.max_breath()
				Sfx.ui("bell", -3.0)
				G.hud.flash(Color(1.0, 0.9, 0.6, 0.45))
				G.hud.toast("Your wounds close. Deo gratias.", Color(1, 0.92, 0.7))
		"signpost": G.hud.toast(text if text != "" else "The writing has worn away.")
		"campfire", "workbench", "forge":
			G.hud.open_bag()
			Sfx.ui("ui_open_panel", -4.0)
		"bedroll": G.main.sleep(self)
		"doorway":
			opened = not opened
			door.rotation.y = -PI * 0.5 if opened else 0.0
			door_shape.disabled = opened
			mark()
			Sfx.at("dig", position, -2.0)


func look_open() -> void:
	opened = true
	var tex: Texture2D = load("res://assets/props/chest_open.png")
	s.material_override.set_shader_parameter("tex", tex)
	s.mesh = Bill.quad(tex, 1.2)


func hurt(d: float, from: Vector3, by: Node = null, _blast := false) -> void:
	if hp < 0.0 or is_queued_for_deletion(): return
	hp -= d
	var mid := position + Vector3(0, 0.8, 0)
	for i in 6: G.fx.bit(mid, Vector3(randf_range(-2, 2), randf_range(1, 4), randf_range(-2, 2)) + (mid - from).normalized(), Color(0.5, 0.34, 0.18) if kind != "stone_wall" else Color(0.5, 0.5, 0.48), randf_range(0.06, 0.15), 0.8)
	Sfx.at("dig" if kind != "scrap" else "gear_hit", position, -3.0)
	if hp > 0.0: return
	if built:
		Sfx.at("collapse", position)
		G.fx.smoke(mid, Vector3(0, 1, 0), 16, Color(0.5, 0.45, 0.4))
		for e in store:
			if not e.is_empty(): Drop.put(e.id, e.n, mid, Vector3(randf_range(-2, 2), 4, randf_range(-2, 2)))
	else:
		G.main.broken[uid] = true
		if kind == "nest":
			Sfx.at("egg_death", position, 2.0)
			G.fx.blood(mid, Vector3.ZERO, 24, false, true)
			if by == G.player: G.player.gain(15)
		for id in loot:
			for i in mini(loot[id], 3): Drop.put(id, maxi(1, loot[id] / 3) if i > 0 or loot[id] < 4 else loot[id] - 2 * (loot[id] / 3), mid, Vector3(randf_range(-2, 2), 4.5, randf_range(-2, 2)))
		for i in 12: G.fx.bit(mid, Vector3(randf_range(-3, 3), randf_range(2, 6), randf_range(-3, 3)), Color(0.45, 0.3, 0.15), randf_range(0.1, 0.25), 1.2)
	queue_free()


func mend() -> void:
	hp = minf(full, hp + full * 0.25)


func _process(dt: float) -> void:
	t += dt
	if light:
		light.light_energy = (2.4 if kind == "campfire" else 1.3) * (0.88 + 0.12 * sin(t * 11.0) * sin(t * 7.3))
		if kind == "campfire" and randf() < dt * 7.0 and G.player.position.distance_to(position) < 40.0:
			G.fx.bit(position + Vector3(randf_range(-0.2, 0.2), 0.6, randf_range(-0.2, 0.2)), Vector3(randf_range(-0.3, 0.3), 1.6, randf_range(-0.3, 0.3)), Color(1, 0.7, 0.25), 0.05, 0.9, -0.5, false)
	if kind == "spikes":
		bite -= dt
		if bite <= 0.0:
			for f: Foe in G.main.foes:
				if not f.dead and f.fly <= 0.0 and f.position.distance_to(position) < 1.7 + f.r:
					bite = 0.6
					f.hurt(26.0, position, null)
					hp -= 9.0
			if hp <= 0.0: hurt(1.0, position)
