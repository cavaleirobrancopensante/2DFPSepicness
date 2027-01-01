extends Node
## Runs the game: the clock, the attacks by night, the lairs, the deeds, saving, and everything that comes from the keyboard.

const DAY := 840.0                  # seconds from one dawn to the next
const SAVE := "user://island.save"
const OPTIONS := "user://options.cfg"
const LEVELS := {
	# harm you take, strength of the enemy, size of the night's attacks, hunger, powder and shot you find
	"Easy": {"harm": 0.6, "hp": 0.8, "crowd": 0.65, "hunger": 0.7, "ammo": 1.4},
	"Normal": {"harm": 1.0, "hp": 1.0, "crowd": 1.0, "hunger": 1.0, "ammo": 1.0},
	"Hard": {"harm": 1.25, "hp": 1.15, "crowd": 1.25, "hunger": 1.3, "ammo": 0.8},
}
const DEEDS := {
	"village": "Reach the village of Saint Brendan",
	"night": "Live through a night",
	"rebels": "Clear the Rebel Fort, in the %s",
	"foundry": "Break the Gearknights of the Foundry, in the %s",
	"nest": "Slay the Tyrant in the Brood Nest, in the %s",
}

var clock := 8.0 / 24.0
var level := "Normal"
var foes: Array = []
var drops: Array = []
var broken := {}
var deeds := {}
var won_shown := false
var world: World
var player: Player
var fx: Fx
var hud: Hud
var box: SubViewportContainer
var view: SubViewport
var playing := false
var boss: Foe
var wave_t := 0.0
var stray_t := 20.0
var lair_t := 0.0
var mood_t := 0.0
var fight_t := 0.0
var fight := ""
var warned := -1
var nights := 0
var was_night := false
var save_t := 0.0
var still := 0.0
var held := false
var opts := {"sound": 0.8, "music": 0.55, "speed": 1.0, "pixels": 2, "touch": false, "invert": false}
# fingers
var stick_id := -1
var stick_from := Vector2.ZERO
var stick_at := Vector2.ZERO
var look_id := -1
var pads := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	G.main = self
	_keys()
	_read_options()
	box = SubViewportContainer.new()
	box.stretch = true
	box.stretch_shrink = opts.pixels
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(box)
	view = SubViewport.new()
	view.audio_listener_enable_3d = true
	view.handle_input_locally = false
	view.process_mode = Node.PROCESS_MODE_PAUSABLE
	box.add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	G.hud = hud
	layer.add_child(hud)
	Sfx.set_volumes(opts.sound, opts.music)
	hud.open("menu")
	Sfx.music("menu")
	get_tree().auto_accept_quit = false


func _keys() -> void:
	var k := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "run": [KEY_SHIFT], "jump": [KEY_SPACE],
		"reload": [KEY_R], "use": [KEY_E, KEY_F], "bag": [KEY_TAB, KEY_I], "build": [KEY_B], "map": [KEY_M], "cry": [KEY_Q], "fire": [], "alt": [], "pause": [KEY_ESCAPE, KEY_P]}
	for a in k:
		if not InputMap.has_action(a): InputMap.add_action(a, 0.3)
		for c in k[a]:
			var e := InputEventKey.new()
			e.physical_keycode = c
			InputMap.action_add_event(a, e)


# --- beginnings and ends --------------------------------------------------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(SAVE)


func clear() -> void:
	playing = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	still = 0.0
	Sfx.leave()
	for c in view.get_children(): c.queue_free()
	foes = []
	drops = []
	broken = {}
	deeds = {}
	boss = null
	won_shown = false
	clock = 8.0 / 24.0
	wave_t = 0.0
	warned = -1
	nights = 0
	was_night = false
	fight = ""
	Bill.solids.clear()


func rule(k: String) -> float:
	return LEVELS[level][k]


func deed_text(k: String) -> String:
	return DEEDS[k] % World.bearing(k) if "%s" in DEEDS[k] else DEEDS[k]


func begin(seed_no: int, way := 2) -> void:
	clear()
	world = World.new()
	G.world = world
	view.add_child(world)
	world.build(seed_no, way)
	fx = Fx.new()
	G.fx = fx
	world.add_child(fx)
	player = Player.new()
	G.player = player
	var at: Vector2 = World.PLACES.landing.at
	player.position = Vector3(at.x, world.ground(at.x, at.y + 4) + 0.1, at.y + 4)
	player.spawn = player.position
	var to: Vector2 = World.PLACES.village.at - at
	if way >= 2: player.yaw = atan2(-to.x, -to.y)
	view.add_child(player)
	Sfx.enter(world)


func new_game(seed_no := 0, l := "Normal") -> void:
	level = l
	begin(seed_no if seed_no > 0 else randi_range(1, 99999))
	for e in [["musket", 1], ["hatchet", 1], ["packet", 16], ["bread", 2], ["waterskin", 2], ["bandage", 1]]: player.take(e[0], e[1], true)
	_go()
	hud.tale("The Crown's last ship broke on the rocks of an island no chart admits to. You have one musket, one hatchet, and the sound of a bell inland.")


func _go() -> void:
	playing = true
	hud.close()
	grab()


func store() -> void:
	if not playing or player.dead: return
	var s := {"v": 1, "way": world.way, "level": level, "seed": world.seed_no, "clock": clock, "nights": nights, "broken": broken, "deeds": deeds, "won": won_shown, "player": player.save()}
	var cut := []
	for i in world.growth.size():
		if world.growth[i].gone >= 0.0: cut.append([i, world.growth[i].gone])
	s["cut"] = cut
	var open := []
	var built := []
	for o: Thing in get_tree().get_nodes_in_group("things"):
		if o.is_queued_for_deletion(): continue
		if o.built: built.append([o.kind, o.position, o.rotation.y, o.hp, o.store, o.opened])
		elif o.kind == "pack": built.append(["pack", o.position, 0.0, 0.0, o.loot, false])
		elif o.opened and o.uid >= 0: open.append(o.uid)
	s["open"] = open
	s["built"] = built
	var l := []
	for e in world.lairs: l.append(e.dead)
	s["lairs"] = l
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f: f.store_var(s)


func resume() -> bool:
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null: return false
	var s = f.get_var()
	if not s is Dictionary or s.get("v") != 1: return false
	level = s.get("level", "Normal")
	begin(s.seed, s.get("way", 1))      # games begun on the first island stay on it
	clock = s.clock
	nights = s.nights
	deeds = s.deeds
	won_shown = s.won
	broken = s.broken
	for o: Thing in world.things.duplicate():
		if broken.has(o.uid): o.queue_free()
		elif o.uid in s.open: o.look_open()
	for c in s.cut: world.fell(c[0], c[1])
	for b in s.built:
		if b[0] == "pack":
			_pack(b[4], b[1])
			continue
		var o := raise_build(b[0], b[1], b[2], true)
		o.hp = b[3]
		o.store = b[4]
		if b[5]: o.use()
	for i in mini(world.lairs.size(), s.lairs.size()): world.lairs[i].dead = s.lairs[i]
	player.load_from(s.player)
	was_night = is_night()
	warned = day() if hour() > 19.3 else day() - 1
	_go()
	return true


func to_menu() -> void:
	store()
	clear()
	release()
	hud.open("menu")
	Sfx.around("")
	Sfx.music("menu")


func player_died() -> void:
	release()
	var t := get_tree().create_timer(1.6, true, false, true)
	t.timeout.connect(func():
		if playing and player.dead:
			hud.open("death")
			Sfx.music("lose"))


func rise() -> void:
	# tools and weapons stay on the body; the rest lies in a pack where you fell
	var lost := {}
	for i in Player.SLOTS:
		var b: Dictionary = player.bag[i]
		if b.is_empty() or Data.WEAPONS.has(b.id) and b.id != "keg" and b.id != "torch": continue
		lost[b.id] = lost.get(b.id, 0) + b.n
		player.bag[i] = {}
	var at := player.position
	if at.y < 0.5: at = player.spawn
	if not lost.is_empty(): _pack(lost, at + Vector3(0, 0.05, 0))
	for f: Foe in foes.duplicate():
		if f.hunter and not f.dead:
			foes.erase(f)
			f.queue_free()
	player.dead = false
	player.position = player.spawn + Vector3(0, 0.2, 0)
	player.velocity = Vector3.ZERO
	player.hp = player.max_hp() * 0.7
	player.food = maxf(player.food, 45.0)
	player.water = maxf(player.water, 45.0)
	player.cam.rotation.z = 0.0
	player.take("packet", 6, true)
	fight = ""
	hud.close()
	grab()
	hud.toast("You lost your pack where you fell. It is marked on the map.")
	store()


func _pack(loot: Dictionary, at: Vector3) -> void:
	var o := Thing.new()
	o.setup("pack", loot)
	o.position = at
	world.add_child(o)


func raise_build(kind: String, at: Vector3, turn: float, quiet := false) -> Thing:
	var o := Thing.new()
	o.setup_build(kind)
	o.position = at
	o.rotation.y = turn
	world.add_child(o)
	if not quiet:
		Sfx.at("build", at, 1.0)
		fx.smoke(at + Vector3(0, 0.4, 0), Vector3(0, 0.5, 0), 8, Color(0.6, 0.5, 0.38))
	return o


# --- time -----------------------------------------------------------------------------------------------------------

func day() -> int: return int(clock)
func hour() -> float: return fmod(clock, 1.0) * 24.0
func is_night() -> bool: return hour() > 20.3 or hour() < 4.8


func sleep(bed: Thing) -> void:
	player.spawn = bed.position + Vector3(0, 0.3, 0)
	if not is_night():
		hud.toast("This is your camp now. You will wake here if you fall.")
		return
	for f: Foe in foes:
		if not f.dead and f.aware and f.position.distance_to(player.position) < 45.0:
			hud.toast("You cannot sleep with enemies so close")
			return
	hud.fade()
	clock = day() + (6.0 / 24.0 if hour() < 12.0 else 1.0 + 6.0 / 24.0)
	player.food = maxf(8.0, player.food - 22.0)
	player.water = maxf(8.0, player.water - 25.0)
	player.hp = player.max_hp()
	Sfx.ui("bell", -8.0)


func freeze(s: float) -> void:
	still = maxf(still, s)
	Engine.time_scale = 0.08


func _process(dt: float) -> void:
	if still > 0.0:
		still -= dt / maxf(Engine.time_scale, 0.01)
		if still <= 0.0: Engine.time_scale = 1.0
	if not playing or get_tree().paused: return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: held = true
	elif held and not hud.busy() and not opts.touch and not player.dead:
		held = false
		pause()       # the browser let the mouse go
		return
	clock += dt / DAY
	var red := 1.0 if nights > 0 and nights % 3 == 0 or nights >= 6 else 0.35
	world.light_up(hour(), red if not _peace() else 0.0, player.cam.global_position)
	fx.mat.set_shader_parameter("bright", lerpf(0.34, 1.0, smoothstep(4.5, 7.5, hour()) * (1.0 - smoothstep(18.0, 20.5, hour()))))
	Sfx.around("amb_night" if is_night() else "amb_day")
	_night(dt)
	_lairs(dt)
	_strays(dt)
	_mood(dt)
	_places()
	save_t += dt
	if save_t > 30.0:
		save_t = 0.0
		world.regrow(clock)
		store()
	for i in range(foes.size() - 1, -1, -1):
		if not is_instance_valid(foes[i]) or foes[i].dead and foes[i].t > 0.5: foes.remove_at(i)
	if Input.is_action_just_pressed("use") and not hud.busy() and not player.dead and is_instance_valid(player.looking): player.looking.use()
	if player.touch_move != Vector2.ZERO and hud.busy(): player.touch_move = Vector2.ZERO


# --- enemies --------------------------------------------------------------------------------------------------------

func _peace() -> bool:
	return deeds.has("nest") and deeds.has("foundry") and deeds.has("rebels")


func _night(dt: float) -> void:
	if hour() > 19.3 and warned < day():
		warned = day()
		if not _peace():
			nights += 1
			Sfx.ui("bell")
			hud.headline("NIGHT %d" % nights, "The bell tolls. They are coming.")
			get_tree().create_timer(2.5, false).timeout.connect(func(): Sfx.ui("bell"))
			get_tree().create_timer(5.0, false).timeout.connect(func(): Sfx.ui("bell"))
	var now := is_night()
	if was_night and not now:
		if nights > 0:
			if not deeds.has("night"): deed("night")
			else: hud.headline("DAWN", "You have lived through %d night%s." % [nights, "s" if nights > 1 else ""])
			player.gain(25 * nights)
		for f: Foe in foes: f.hunter = false
	if now and not was_night:
		wave_t = 2.0
		if not _peace(): Sfx.say("base_attack")
	was_night = now
	if not now or _peace() or player.dead or hour() > 3.8 and hour() < 12.0: return
	wave_t -= dt
	if wave_t > 0.0: return
	wave_t = maxf(20.0, 36.0 - nights * 1.5)
	var alive := 0
	for f: Foe in foes: if f.hunter and not f.dead: alive += 1
	var n := maxi(1, roundi((3 + int(nights * 1.3) if nights < 3 else mini(4 + int(nights * 1.9), 20)) * rule("crowd")))
	n = mini(n, 30 - alive)
	if n <= 0: return
	var list := []
	if not deeds.has("nest"):
		list.append_array(["raptor", "raptor", "raptor"])
		if nights >= 2: list.append_array(["spitter", "skywing"])
		if nights >= 3: list.append_array(["brute", "spitter"])
		if nights >= 5: list.append_array(["brute", "spitter", "skywing"])
	if nights >= 2 and not deeds.has("foundry") and (nights % 3 == 0 or deeds.has("nest")):
		list.append_array(["clock", "clock", "clock"])
		if nights >= 5: list.append("gearknight")
	if nights >= 2 and not deeds.has("rebels") and (nights % 4 == 0 or list.is_empty()): list.append_array(["rebel", "rebel"])
	if list.is_empty(): list = ["raptor"]
	var a := randf() * TAU
	for i in n:
		var k: String = list.pick_random()
		if k in ["brute", "gearknight"] and i > nights / 2: k = list[0]
		var at := spot(a + randf_range(-0.5, 0.5), 40.0, 56.0)
		if at == Vector3.ZERO: continue
		var f := Foe.spawn(k, at)
		f.hunter = true
		f.aware = true


func spot(a: float, near: float, far: float) -> Vector3:
	for i in 24:
		var v := Vector3(cos(a), 0, sin(a)) * randf_range(near, far)
		a += 0.35
		var p := player.position + v
		p.y = world.ground(p.x, p.z)
		if p.y > 1.2 and world.slope(p.x, p.z).y > 0.75: return p
	return Vector3.ZERO


func _lairs(dt: float) -> void:
	lair_t -= dt
	if lair_t > 0.0: return
	lair_t = 0.5
	for i in world.lairs.size():
		var l: Dictionary = world.lairs[i]
		var gap: float = l.at.distance_to(player.position)
		if l.foe != null:
			if not is_instance_valid(l.foe) or l.foe.dead: l.foe = null
			elif gap > 130.0 and not l.foe.hunter and l.foe.position.distance_to(player.position) > 100.0:
				foes.erase(l.foe)
				l.foe.queue_free()
				l.foe = null
			continue
		if l.dead >= 0.0 and (clock - l.dead < 2.0 or deeds.has(l.place) or l.place == "village" and deeds.has("village")): continue
		if gap < 95.0 and (gap > 30.0 or l.dead < 0.0):
			l.dead = -1.0
			l.foe = Foe.spawn(l.kind, l.at)
			l.foe.lair = i


func _strays(dt: float) -> void:
	stray_t -= dt
	if stray_t > 0.0 or is_night() or deeds.has("nest") or player.dead: return
	stray_t = randf_range(45.0, 80.0)
	if foes.size() > 14: return
	var at := spot(randf() * TAU, 55.0, 75.0)
	if at == Vector3.ZERO or world.place_at(Vector2(at.x, at.z), 1.3) != "": return
	var k := "raptor"
	if clock > 1.3 and randf() < 0.3: k = "spitter"
	if clock > 2.3 and randf() < 0.15: k = "brute"
	for i in (randi_range(1, 2 + mini(day(), 2)) if k == "raptor" else 1): Foe.spawn(k, at + Vector3(i * 1.5, 0, randf() * 2.0))


func foe_died(f: Foe, by: Node) -> void:
	if f.lair >= 0:
		world.lairs[f.lair].dead = clock
		world.lairs[f.lair].foe = null
	if by is Player or f.target is Player:
		player.kills += 1
		player.gain(f.d.xp)
		if f.d.has("heavy"): player.grin = 2.5
		for id in f.d.drop:
			var c: Array = f.d.drop[id]
			var n := randi_range(c[1], c[2])
			if id in ["packet", "lead", "bolts"]: n = maxi(1, roundi(n * rule("ammo")))
			if randf() < c[0]: Drop.put(id, n, f.middle(), Vector3(randf_range(-2.5, 2.5), 4.5, randf_range(-2.5, 2.5)))
	if f == boss: boss = null
	if f.kind == "tyrant": deed("nest")
	if f.lair >= 0:
		var place: String = world.lairs[f.lair].place
		if place == "rebels" and not deeds.has("rebels"):
			var left := 0
			for l in world.lairs: if l.place == "rebels" and l.dead < 0.0: left += 1
			if left == 0: deed("rebels")
		if f.kind == "gearknight" and not deeds.has("foundry"):
			var left := 0
			for l in world.lairs: if l.place == "foundry" and l.kind == "gearknight" and l.dead < 0.0: left += 1
			if left == 0: deed("foundry")


func boss_wakes(f: Foe) -> void:
	if boss == f: return
	boss = f
	hud.headline("THE TYRANT", "Father of the Brood")
	Sfx.at("roar", f.position, 9.0)
	player.shake(0.5)


func boss_calls(f: Foe) -> void:
	Sfx.at("roar", f.position, 9.0)
	player.shake(0.4)
	hud.toast("The Tyrant calls its young!", Color(1, 0.5, 0.4))
	for i in 3 + f.calls:
		var a := randf() * TAU
		var p := f.position + Vector3(cos(a), 0, sin(a)) * 7.0
		p.y = world.ground(p.x, p.z)
		var c := Foe.spawn("raptor" if i % 4 != 3 else "spitter", p)
		c.aware = true
		c.hunter = true


func scatter(got: Dictionary, at: Vector3) -> void:
	for id in got:
		if got[id] > 0: Drop.put(id, got[id], at, Vector3(randf_range(-1.5, 1.5), 3.5, randf_range(-1.5, 1.5)) + (player.position - at).normalized() * 2.5)


func deed(k: String) -> void:
	if deeds.has(k): return
	deeds[k] = clock
	Sfx.ui("ui_achievement")
	player.gain(80 if k in ["village", "night"] else 300)
	player.grin = 3.0
	hud.headline("IT IS DONE", deed_text(k))
	if _peace() and not won_shown:
		get_tree().create_timer(5.0, false).timeout.connect(func():
			if won_shown or player.dead: return
			won_shown = true
			store()
			release()
			hud.open("win")
			Sfx.say("victory", true)
			Sfx.music("win")
			get_tree().paused = true)


func _places() -> void:
	if not deeds.has("village") and Vector2(player.position.x, player.position.z).distance_to(World.PLACES.village.at) < 26.0: deed("village")
	hud.here(world.place_at(Vector2(player.position.x, player.position.z), 1.15))


func _mood(dt: float) -> void:
	mood_t -= dt
	fight_t -= dt
	if mood_t > 0.0 or player.dead: return
	mood_t = 0.7
	var n := {"brood": 0, "clock": 0, "rebel": 0}
	for f: Foe in foes:
		if not f.dead and f.aware and f.position.distance_to(player.position) < 32.0: n[f.side] += 3 if f.d.has("heavy") else 1
	var most := "brood"
	for k in n: if n[k] > n[most]: most = k
	if is_instance_valid(boss) and boss.aware:
		fight = "boss"
		fight_t = 6.0
	elif n[most] >= 2:
		if fight == "" or fight_t < 3.0: fight = {"brood": "brood", "clock": "clock", "rebel": "crown"}[most]
		fight_t = 9.0
	elif fight_t <= 0.0: fight = ""
	Sfx.music(fight if fight != "" else ("night" if is_night() else "day"))


# --- hands on the keys ----------------------------------------------------------------------------------------------

func grab() -> void:
	if not opts.touch: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func release() -> void:
	held = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for a in ["fire", "alt", "jump", "run"]: Input.action_release(a)


func pause() -> void:
	release()
	hud.open("pause")
	get_tree().paused = true
	store()


func unpause() -> void:
	get_tree().paused = false
	hud.close()
	grab()


func _input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventScreenDrag) and not opts.touch:
		opts.touch = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not playing: return
	if e.is_action_pressed("pause"):
		if hud.screen == "pause": unpause()
		elif hud.screen in ["bag", "map"]:
			hud.close()
			grab()
		elif player.building != "": player.stop_building()
		elif not hud.busy(): pause()
		get_viewport().set_input_as_handled()
		return
	if hud.screen in ["bag", "map"] and (e.is_action_pressed("bag") or e.is_action_pressed("map") or e.is_action_pressed("build") or e.is_action_pressed("use")):
		hud.close()
		grab()
		get_viewport().set_input_as_handled()
		return
	if hud.busy() or player.dead: return
	if opts.touch and (e is InputEventScreenTouch or e is InputEventScreenDrag):
		_fingers(e)
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k: float = 0.0022 * opts.speed
		player.look(Vector2(e.relative.x, e.relative.y * (-1.0 if opts.invert else 1.0)) * k)
	elif e is InputEventMouseButton and not opts.touch:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if e.pressed: grab()
			return
		match e.button_index:
			MOUSE_BUTTON_LEFT: _act("fire", e.pressed)
			MOUSE_BUTTON_RIGHT: _act("alt", e.pressed)
			MOUSE_BUTTON_WHEEL_UP: if e.pressed: player.select(player.slot - 1)
			MOUSE_BUTTON_WHEEL_DOWN: if e.pressed: player.select(player.slot + 1)
	elif e is InputEventKey and e.pressed and not e.echo:
		var n: int = e.physical_keycode - KEY_1
		if n >= 0 and n < Player.BELT: player.select(n)
		elif e.is_action("bag"): show_bag("pack")
		elif e.is_action("build"): show_bag("build")
		elif e.is_action("map"):
			release()
			hud.open("map")
		elif e.is_action("cry"): player.cry()


func show_bag(tab: String) -> void:
	hud.tab = tab
	hud.open_bag()


func _act(a: String, down: bool) -> void:
	if down: Input.action_press(a)
	else: Input.action_release(a)


## Left thumb walks, right thumb looks, and the painted buttons do the rest.
func _fingers(e: InputEvent) -> void:
	var w := hud.size
	if e is InputEventScreenTouch:
		if e.pressed:
			for b in hud.pad_rects():
				if b[1].grow(6).has_point(e.position):
					pads[e.index] = b[0]
					_pad(b[0], true)
					if b[0] == "fire": look_id = e.index if look_id == -1 else look_id
					return
			var i := hud.belt_at(e.position)
			if i >= 0:
				player.select(i)
				return
			if e.position.x < w.x * 0.42 and stick_id == -1:
				stick_id = e.index
				stick_from = e.position
				stick_at = e.position
			elif look_id == -1: look_id = e.index
		else:
			if pads.has(e.index):
				_pad(pads[e.index], false)
				pads.erase(e.index)
			if e.index == stick_id:
				stick_id = -1
				player.touch_move = Vector2.ZERO
			if e.index == look_id: look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == stick_id:
			stick_at = e.position
			player.touch_move = ((stick_at - stick_from) / 80.0).limit_length(1.0)
		elif e.index == look_id:
			player.look(Vector2(e.relative.x, e.relative.y * (-1.0 if opts.invert else 1.0)) * 0.0052 * opts.speed)


func _pad(a: String, down: bool) -> void:
	match a:
		"fire", "alt", "jump": _act(a, down)
		"reload":
			_act(a, down)
		"use": _act(a, down)
		"bag": if down: show_bag("pack")
		"build": if down: show_bag("build")
		"cry": if down: player.cry()
		"map": if down: hud.open("map")
		"pause": if down: pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		store()
		get_tree().quit()
	elif what in [NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_APPLICATION_PAUSED]:
		if playing and not hud.busy() and not player.dead: pause()


# --- options --------------------------------------------------------------------------------------------------------

func _read_options() -> void:
	opts.touch = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var c := ConfigFile.new()
	if c.load(OPTIONS) == OK:
		for k in ["sound", "music", "speed", "pixels", "invert"]: opts[k] = c.get_value("o", k, opts[k])


func keep_options() -> void:
	var c := ConfigFile.new()
	for k in ["sound", "music", "speed", "pixels", "invert"]: c.set_value("o", k, opts[k])
	c.save(OPTIONS)
	box.stretch_shrink = opts.pixels
	Sfx.set_volumes(opts.sound, opts.music)
