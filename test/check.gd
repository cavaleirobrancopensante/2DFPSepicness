extends Node
## Plays through every system once:  godot --headless --fixed-fps 60 --path . res://test/check.tscn
var m
var bad := 0

func ok(what: String, yes: bool) -> void:
	print(("  ok    " if yes else "  WRONG ") + what)
	if not yes: bad += 1

func steps(n: int) -> void:
	for i in n: await get_tree().physics_frame

func tap(a: String, n := 2) -> void:
	Input.action_press(a)
	await steps(n)
	Input.action_release(a)
	await steps(2)

func slot_of(id: String) -> int:
	for i in Player.SLOTS: if not G.player.bag[i].is_empty() and G.player.bag[i].id == id: return i
	return -1

func hold(id: String) -> void:
	var i := slot_of(id)
	if i >= 8:
		var b = G.player.bag[0]
		G.player.bag[0] = G.player.bag[i]
		G.player.bag[i] = b
		i = 0
	G.player.slot = i
	G.player.wait = 0.0
	G.player.reload = 0.0
	G.player.since = 9.0
	G.player.swing_hit = true

func face(at: Vector3) -> void:
	var v: Vector3 = at - (G.player.position + Vector3(0, 1.62, 0))
	G.player.yaw = atan2(-v.x, -v.z)
	G.player.pitch = atan2(v.y, Vector2(v.x, v.z).length())
	G.player.kick = 0.0

func stand(at: Vector3) -> void:
	G.player.position = Vector3(at.x, G.world.ground(at.x, at.z) + 0.05, at.z)
	G.player.velocity = Vector3.ZERO

func calm() -> void:
	for f in m.foes: if is_instance_valid(f): f.queue_free()
	m.foes = []
	for l in G.world.lairs: l.foe = null; l.dead = m.clock
	m.boss = null
	G.player.hp = G.player.max_hp()

func thing(kind: String) -> Thing:
	for o in get_tree().get_nodes_in_group("things"): if o.kind == kind and not o.is_queued_for_deletion(): return o
	return null

func _ready() -> void:
	if FileAccess.file_exists("user://island.save"): DirAccess.remove_absolute("user://island.save")
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await steps(5)
	m.new_game(7)
	m.opts.touch = false
	await steps(30)
	var p: Player = G.player
	ok("stands on the ground", absf(p.position.y - G.world.ground(p.position.x, p.position.z)) < 0.2)
	ok("the island has woods (%d things grow)" % G.world.growth.size(), G.world.growth.size() > 300)
	calm()

	# walking
	var a := p.position
	await tap("forward", 60)
	ok("walks (%.1f m in a second)" % a.distance_to(p.position), a.distance_to(p.position) > 4.0)
	await tap("jump", 3)
	ok("jumps", p.position.y > G.world.ground(p.position.x, p.position.z) + 0.1)
	await steps(60)

	# felling, mining, gathering
	for k in [["tree", "hatchet", "wood"], ["rock", "pickaxe", "stone"], ["ore", "pickaxe", "ore"], ["bush", "hatchet", "fibre"]]:
		if slot_of("pickaxe") < 0: p.take("pickaxe", 1, true)
		var g: Dictionary
		for e in G.world.growth: if e.what == k[0] and e.gone < 0.0 and e.at.y > 2.0: g = e; break
		stand(g.at + Vector3(1.9 if k[0] != "bush" else 1.3, 0, 0))
		hold(k[1])
		await steps(3)
		for i in 12:
			if g.gone >= 0.0: break
			face(g.at + Vector3(0, 1.0 if k[0] != "bush" else 0.6, 0))
			p.wait = 0.0
			await tap("fire", 14)
		await steps(70)
		ok("%s gives %s (%d)" % [k[0], k[2], p.count(k[2])], p.count(k[2]) > 0 and g.gone >= 0.0)
	calm()

	# guns
	p.take("packet", 30, true); p.take("lead", 60, true); p.take("bolts", 200, true)
	p.take("blunder", 1, true); p.take("repeater", 1, true); p.take("sabre", 1, true); p.take("keg", 5, true)
	for g in ["musket", "blunder", "repeater", "sabre", "hatchet", "keg"]:
		calm()
		m.drops.clear()
		stand(Vector3(World.PLACES.village.at.x + 3, 0, World.PLACES.village.at.y + 18))
		var f := Foe.spawn("raptor", p.position + Vector3(0, 0, -2.2 if g in ["sabre", "hatchet"] else -9.0))
		f.position.y = G.world.ground(f.position.x, f.position.z)
		hold(g)
		if p.mags.has(g): p.mags[g] = Data.WEAPONS[g].mag
		for i in 9:
			if not is_instance_valid(f) or f.dead: break
			face(f.middle())
			if g == "keg": p.pitch += 0.1
			p.wait = 0.0
			p.since = 9.0 if g not in ["sabre", "hatchet"] else p.since
			await tap("fire", 14 if g != "keg" else 120)
		ok("%s kills a raptor" % g, not is_instance_valid(f) or f.dead)
		if p.mags.has(g):
			p.mags[g] = 0
			p.wait = 0.0
			await tap("reload", 2)
			await steps(120)
			ok("%s reloads" % g, p.mags[g] > 0)

	# being bitten
	calm()
	for k in Data.FOES:
		p.hp = p.max_hp(); p.armour = 0.0
		stand(Vector3(World.PLACES.village.at.x + 3, 0, World.PLACES.village.at.y + 18))
		var f := Foe.spawn(k, p.position + Vector3(0, 0, -8.0))
		f.position.y = G.world.ground(f.position.x, f.position.z) + f.fly
		f.aware = true
		for i in 600:
			if p.hp < p.max_hp() - 4.0: break
			await steps(1)
		ok("%s hurts the player (%d)" % [k, p.max_hp() - p.hp], p.hp < p.max_hp() - 4.0)
		p.dead = false
		calm()

	# making
	m.hud.screen = ""
	for o in [["wood", 50], ["stone", 50], ["fibre", 20], ["cloth", 12], ["ingot", 12], ["claw", 4]]:
		for i in Player.SLOTS: if not p.bag[i].is_empty() and p.bag[i].id == o[0]: p.bag[i] = {}
		p.take(o[0], o[1], true)
	var bread := p.count("torch")
	m.hud._make(Data.RECIPES[1])
	ok("makes a torch", p.count("torch") == bread + 1)
	var fire := thing("campfire")
	stand(fire.position + Vector3(2, 0, 0))
	await steps(2)
	ok("knows it stands by a fire", m.hud.near("campfire") and not m.hud.near("forge"))

	# building, with the hands
	stand(Vector3(World.PLACES.village.at.x - 2, 0, World.PLACES.village.at.y + 22))
	await steps(5)
	var before := 0
	for o in get_tree().get_nodes_in_group("things"): if o.built: before += 1
	for k in Data.BUILDS:
		for id in Data.BUILDS[k].cost: p.take(id, Data.BUILDS[k].cost[id], true)
		p.start_building(k)
		p.pitch = -0.42
		p.yaw += 0.5
		await steps(25)
		await tap("fire", 2)
		p.stop_building()
	var now := 0
	for o in get_tree().get_nodes_in_group("things"): if o.built: now += 1
	ok("builds (%d of %d pieces stood)" % [now - before, Data.BUILDS.size()], now - before >= 9)
	var door := thing("doorway")
	if door:
		door.use()
		ok("a door opens", door.opened and door_shape_off(door))
	var chest: Thing
	for o in get_tree().get_nodes_in_group("things"): if o.kind == "chest" and o.built: chest = o
	if chest: chest.store[0] = {"id": "egg", "n": 3}

	# saving and coming back
	p.food = 33.0
	m.store()
	var had := p.count("bolts")
	m.to_menu()
	await steps(5)
	ok("goes back to the menu", m.hud.screen == "menu" and m.has_save())
	ok("takes up the save", m.resume())
	await steps(10)
	p = G.player
	var again := 0
	for o in get_tree().get_nodes_in_group("things"): if o.built: again += 1
	ok("remembers the pack, the hunger and the buildings (%d)" % again, p.count("bolts") == had and absf(p.food - 33.0) < 1.0 and again == now)
	chest = null
	for o in get_tree().get_nodes_in_group("things"): if o.kind == "chest" and o.built: chest = o
	ok("remembers what lies in the chest", chest == null or chest.store[0].get("n") == 3)

	# a night
	calm()
	m.clock = 19.29 / 24.0
	m.nights = 2
	m.warned = -1
	stand(Vector3(World.PLACES.village.at.x, 0, World.PLACES.village.at.y + 4))
	m.clock = 20.4 / 24.0
	p.hp = 1e6
	await steps(600)
	var hunters := 0
	for f in m.foes: if f.hunter: hunters += 1
	ok("the night brings hunters (%d)" % hunters, hunters >= 3 and m.nights == 3)
	m.clock = 1.0 + 4.79 / 24.0
	await steps(400)
	ok("dawn counts a night lived through", m.deeds.has("night"))

	# falling and rising
	calm()
	p.hp = 5.0
	p.hurt(50.0, p.position + Vector3.RIGHT)
	await steps(130)
	ok("dies", p.dead and m.hud.screen == "death")
	m.rise()
	await steps(5)
	ok("rises, with the pack left behind", not p.dead and thing("pack") != null and p.count("wood") == 0 and slot_of("musket") >= 0)
	var pack := thing("pack")
	pack.use()
	ok("takes the pack back", p.count("wood") > 0)

	# the three enemies
	for pair in [["rebels", "rebel"], ["foundry", "gearknight"], ["nest", "tyrant"]]:
		for l in G.world.lairs: if l.place == pair[0]: l.dead = -1.0; l.foe = null
		stand(Vector3(World.PLACES[pair[0]].at.x + 40, 0, World.PLACES[pair[0]].at.y))
		p.hp = 1e6
		await steps(60)
		for i in 30:
			for f in m.foes.duplicate(): if is_instance_valid(f) and not f.dead and f.lair >= 0: f.hurt(99999.0, p.position, p)
			await steps(20)
			if m.deeds.has(pair[0]): break
		ok("%s: done" % pair[0], m.deeds.has(pair[0]))
	await steps(400)
	ok("the island is won", m.won_shown and m.hud.screen == "win")
	for s in ["menu", "options", "help", "pause", "bag", "map", "death", "win"]:
		m.hud.open(s)
		await get_tree().process_frame
	print("PASSED" if bad == 0 else "FAILED: %d" % bad)
	get_tree().quit(1 if bad else 0)

func door_shape_off(d: Thing) -> bool: return d.door_shape.disabled
