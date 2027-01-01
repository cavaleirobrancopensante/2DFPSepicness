extends Node
## Draws many islands and walks each by the net:  godot --headless --path . res://test/islands.tscn -- HOWMANY
func _ready() -> void:
	var many := 8
	for a in OS.get_cmdline_user_args(): many = int(a)
	var bad := 0
	var slow := 0
	var long := 0
	for s in range(1, many + 1):
		var w := World.new()
		G.world = w
		w.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(w)
		var t := Time.get_ticks_msec()
		w.build(s)
		slow = maxi(slow, Time.get_ticks_msec() - t)
		await get_tree().process_frame
		var from: Vector2 = World.PLACES.landing.at + Vector2(0, 4)
		for k in World.PLACES:
			var p: Vector2 = World.PLACES[k].at
			for net in 2:
				if net == 1 and k == "tower": continue
				t = Time.get_ticks_usec()
				var way := w.nav.way(net, from, p)
				long = maxi(long, Time.get_ticks_usec() - t)
				var gap := way[-1].distance_to(p) if way.size() > 0 else 999.0
				if gap > 6.0:
					bad += 1
					print("  WRONG island %d: %s is cut off for net %d (%.0f m short)" % [s, k, net, gap])
			if w.ground(p.x, p.y) < 1.5:
				bad += 1
				print("  WRONG island %d: %s lies in the sea" % [s, k])
		for l in w.lairs:
			if l.at.y < 1.0:
				bad += 1
				print("  WRONG island %d: a %s of %s stands in the sea" % [s, l.kind, l.place])
		w.queue_free()
		G.world = null
		await get_tree().process_frame
	print("%d islands, slowest to make %d ms, longest search %.1f ms" % [many, slow, long / 1000.0])
	print("PASSED" if bad == 0 else "FAILED: %d" % bad)
	get_tree().quit(1 if bad else 0)
