extends "res://test/shots.gd"
## More pictures: a camp, a night, a fight, and the phone's buttons.
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): out = a
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await wait(0.6)
	await snap("menu")
	m.new_game(7)
	m.opts.touch = false
	m.hud.story[1] = 0.0
	G.player.hp = 1e5
	await wait(0.3)
	m.hud.open("map"); await wait(0.1); await snap("map"); m.hud.close()
	# a camp
	var c := Vector3(-22.5, 0, 91.5)
	var y := -9.0
	for dx in [-3, 0]: for dz in [-3, 0]: for e in [-1.4, 1.4]: y = maxf(y, m.world.ground(c.x + dx + e, c.z + dz + e))
	y += 0.1
	for dx in [-3, 0]:
		for dz in [-3, 0]:
			m.raise_build("floor", Vector3(c.x + dx, y, c.z + dz), 0, true)
			m.raise_build("floor", Vector3(c.x + dx, y + 3, c.z + dz), 0, true)
	m.raise_build("doorway", Vector3(c.x, y, c.z + 1.5), 0, true).use()
	m.raise_build("wall", Vector3(c.x - 3, y, c.z + 1.5), 0, true)
	m.raise_build("stone_wall", Vector3(c.x + 1.5, y, c.z), PI / 2, true)
	m.raise_build("stone_wall", Vector3(c.x + 1.5, y, c.z - 3), PI / 2, true)
	m.raise_build("palisade", Vector3(c.x - 4.5, y, c.z), PI / 2, true)
	m.raise_build("stairs", Vector3(c.x + 3, y, c.z + 3), 0, true)
	for i in 3: m.raise_build("spikes", Vector3(c.x - 5 + i * 3, m.world.ground(c.x - 5 + i * 3, c.z + 6), c.z + 6), 0, true)
	m.raise_build("campfire", Vector3(c.x - 3, m.world.ground(c.x - 3, c.z + 3.6), c.z + 3.6), 0, true)
	for i in m.world.growth.size():
		if m.world.growth[i].gone < 0.0 and m.world.growth[i].at.distance_to(Vector3(c.x, y, c.z + 6)) < 13.0: m.world.fell(i)
	G.player.position = Vector3(c.x + 1, m.world.ground(c.x + 1, c.z + 11) + 0.2, c.z + 11)
	G.player.yaw = 0.1; G.player.pitch = 0.0
	G.player.take("blunder", 1); G.player.take("lead", 40); G.player.take("torch", 1); G.player.take("sabre", 1)
	G.player.slot = slot_of("hatchet")
	await wait(1.0)
	await snap("camp")
	m.hud.toasts.clear()
	for k in [["raptor", 3, -7], ["raptor", -1, -9], ["brute", 6, -13], ["spitter", -5, -12], ["raptor", 1, -15]]:
		var at: Vector3 = G.player.position + Vector3(k[1], 0, k[2]); at.y = m.world.ground(at.x, at.z)
		Foe.spawn(k[0], at).aware = true
	G.player.slot = slot_of("blunder"); G.player.wait = 0.0
	await wait(0.45)
	Input.action_press("fire"); await wait(0.07); await snap("fight1"); await wait(0.25); await snap("fight2"); Input.action_release("fire")
	m.clock = 22.5 / 24.0; m.nights = 1; m.warned = 0
	G.player.bag[5] = {"id": "torch", "n": 1}
	G.player.slot = 5
	await wait(0.6)
	await snap("torch")
	m.opts.touch = true
	G.player.slot = slot_of("musket")
	await wait(0.4)
	await snap("touch")
	get_tree().quit()
