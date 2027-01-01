extends "res://test/check.gd"
## A middling player fights whole nights in the open, without walls, so that the numbers can be tuned.
##   godot --headless --fixed-fps 60 --path . res://test/bot.tscn -- LEVEL SEED
const KIT := {
	1: {"musket": 1, "hatchet": 1, "packet": 28, "bandage": 3, "waterskin": 2},
	2: {"musket": 1, "blunder": 1, "hatchet": 1, "packet": 35, "lead": 40, "bandage": 4},
	3: {"musket": 1, "blunder": 1, "sabre": 1, "packet": 45, "lead": 60, "bandage": 6, "armour": 1},
	5: {"musket": 1, "blunder": 1, "sabre": 1, "repeater": 1, "packet": 60, "lead": 60, "bolts": 400, "bandage": 8, "medicine": 2, "armour": 1},
	8: {"musket": 1, "blunder": 1, "sabre": 1, "repeater": 1, "packet": 60, "lead": 90, "bolts": 600, "bandage": 10, "medicine": 4, "armour": 1},
}
var hurt_sum := 0.0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var lv: String = a[0]
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await steps(5)
	for n in KIT:
		seed(int(a[1]) * 100 + n)
		m.new_game(int(a[1]), lv)
		m.opts.touch = false
		await steps(5)
		var p: Player = G.player
		calm()
		for i in Player.SLOTS: p.bag[i] = {}
		for id in KIT[n]: p.take(id, KIT[n][id], true)
		var v: Vector2 = World.PLACES.village.at + Vector2(-2, 10)
		stand(Vector3(v.x, 0, v.y))
		m.nights = n
		m.warned = n
		m.was_night = true
		m.clock = n - 1 + 20.35 / 24.0
		m.warned = int(m.clock)
		m.wave_t = 3.0
		var shots0 := p.count("packet") + p.count("lead") / 2
		hurt_sum = 0.0
		var before := p.hp
		var t := 0
		var lag := 0.0
		var foe: Foe = null
		while t < 262 * 60 and not p.dead:
			await steps(1)
			t += 1
			if p.hp < before: hurt_sum += before - p.hp
			before = p.hp
			if t % 15 == 0 or not is_instance_valid(foe) or foe.dead:
				foe = null
				var near := 45.0
				for f in m.foes:
					if is_instance_valid(f) and not f.dead and f.aware and f.position.distance_to(p.position) < near:
						near = f.position.distance_to(p.position)
						foe = f
				lag = 0.25
			lag -= 1.0 / 60
			for k in ["fire", "forward", "back", "left", "right"]: Input.action_release(k)
			if p.hp < 50.0 and p.wait <= 0.0:
				for id in ["medicine", "bandage"]:
					if p.count(id) > 0:
						p.consume(slot_of(id))
						break
			if foe == null: continue
			var gap := foe.position.distance_to(p.position) - foe.r
			var w := "musket" if p.count("packet") + p.mags.musket > 0 else "hatchet"
			if slot_of("blunder") >= 0 and gap < 9.0 and p.count("lead") + p.mags.blunder > 0: w = "blunder"
			if slot_of("repeater") >= 0 and p.count("bolts") + p.mags.repeater > 0: w = "repeater"
			var blade := "sabre" if slot_of("sabre") >= 0 else "hatchet"
			if gap < 2.6 and w != "repeater" and (not p.mags.has(w) or p.mags[w] == 0): w = blade
			if p.holding() != w and p.reload <= 0.0: p.select(slot_of(w))
			var aim := foe.middle() - p.cam.global_position
			var yaw := atan2(-aim.x, -aim.z) + sin(t * 0.13) * 0.035
			p.yaw = rotate_toward(p.yaw, yaw, 0.11)
			p.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length()) + cos(t * 0.17) * 0.02
			if gap < 7.0: Input.action_press("back")
			Input.action_press("left" if (t / 90) % 2 == 0 else "right")
			if absf(angle_difference(p.yaw, yaw)) < 0.06 and t % 8 < 4 and lag < 0.15 and (gap < 30.0 or w == "musket"): Input.action_press("fire")
		print("%-6s night %d  %s after %3d s, took %4d harm, %2d slain, %d bandages left, %d shots used" % [lv, n, "FELL " if p.dead else "lived", t / 60, hurt_sum, p.kills, p.count("bandage"), shots0 - p.count("packet") - p.count("lead") / 2])
		m.to_menu()
		await steps(5)
	get_tree().quit()
