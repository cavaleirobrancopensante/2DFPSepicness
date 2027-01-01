class_name Mason
extends StaticBody3D
## Raises the island's own buildings: collects boxes by texture, then makes one mesh of each texture.

var st := {}
var base := 0.0          # the height where a tile of wall begins


func sheet(tex: String) -> SurfaceTool:
	if not st.has(tex):
		st[tex] = SurfaceTool.new()
		st[tex].begin(Mesh.PRIMITIVE_TRIANGLES)
	return st[tex]


func block(c: Vector3, s: Vector3, tex: String, hard := true) -> void:
	Bill.box(sheet(tex), c, s, base)
	if hard: shape(c, s)


func shape(c: Vector3, s: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = c
	add_child(cs)


func finish() -> void:
	for tex in st:
		var mi := MeshInstance3D.new()
		mi.mesh = st[tex].commit()
		mi.material_override = Bill.solid(tex)
		add_child(mi)
	st.clear()
	collision_layer = 1
	collision_mask = 0


## One side of a house, from a to b on the ground plan.  gap: "", "door" or "window"
func side(a: Vector2, b: Vector2, y: float, h: float, tex: String, gap := "", t := 0.25, gw := 1.5) -> void:
	var along := (b - a).normalized()
	var length := a.distance_to(b)
	var put := func(from: float, to: float, y0: float, y1: float) -> void:
		if to - from < 0.01 or y1 - y0 < 0.01: return
		var m := a + along * (from + to) * 0.5
		var s := Vector3(absf(along.x) * (to - from) + absf(along.y) * t, y1 - y0, absf(along.y) * (to - from) + absf(along.x) * t)
		block(Vector3(m.x, y + (y0 + y1) * 0.5, m.y), s, tex)
	var mid := length * 0.5
	match gap:
		"door":
			put.call(0.0, mid - gw * 0.5, -1.0, h)
			put.call(mid + gw * 0.5, length, -1.0, h)
			put.call(mid - gw * 0.5, mid + gw * 0.5, minf(2.4, h) if gw < 3.0 else h * 0.8, h)
		"window":
			put.call(0.0, mid - 0.6, -1.0, h)
			put.call(mid + 0.6, length, -1.0, h)
			put.call(mid - 0.6, mid + 0.6, -1.0, 1.05)
			put.call(mid - 0.6, mid + 0.6, 2.05, h)
		_:
			put.call(0.0, length, -1.0, h)


## A gabled house.  door: 0 south (+z), 1 east, 2 north, 3 west
func house(c: Vector3, w: float, d: float, h: float, wall: String, door: int, roof := "roof") -> void:
	var x0 := c.x - w * 0.5; var x1 := c.x + w * 0.5
	var z0 := c.z - d * 0.5; var z1 := c.z + d * 0.5
	var gaps := ["window", "window", "window", "window"]
	gaps[door] = "door"
	side(Vector2(x0, z1), Vector2(x1, z1), c.y, h, wall, gaps[0])
	side(Vector2(x1, z0), Vector2(x1, z1), c.y, h, wall, gaps[1])
	side(Vector2(x0, z0), Vector2(x1, z0), c.y, h, wall, gaps[2])
	side(Vector2(x0, z0), Vector2(x0, z1), c.y, h, wall, gaps[3])
	block(c + Vector3(0, -0.4, 0), Vector3(w, 1.0, d), "floor")
	block(c + Vector3(0, h + 0.05, 0), Vector3(w, 0.12, d), "floor")
	gable(c + Vector3(0, h + 0.1, 0), w, d, wall, roof)


func gable(c: Vector3, w: float, d: float, wall: String, roof: String) -> void:
	var o := 0.45
	var long_x := w > d
	var half := (d if long_x else w) * 0.5
	var run := (w if long_x else d) * 0.5
	var rise := half * 0.95
	var s := sheet(roof)
	var g := sheet(wall)
	var p := func(u: float, v: float, y: float) -> Vector3:   # u along the ridge, v across it
		return c + (Vector3(u, y, v) if long_x else Vector3(v, y, u))
	var drop := o * rise / half
	var slope := sqrt(half * half + rise * rise) * (half + o) / half / 3.0
	for k in [-1.0, 1.0]:
		var n: Vector3 = (Vector3(0, half, k * rise) if long_x else Vector3(k * rise, half, 0)).normalized()
		# front faces run clockwise: seen from the other slope the ridge runs the other way
		var e: float = -1.0 if (k < 0.0) == long_x else 1.0
		Bill.face(s, p.call(e * (-run - o), 0.0, rise), p.call(e * (run + o), 0.0, rise), p.call(e * (run + o), k * (half + o), -drop), p.call(e * (-run - o), k * (half + o), -drop), n,
			Vector2(0, 0), Vector2((run + o) * 2.0 / 3.0, 0), Vector2((run + o) * 2.0 / 3.0, slope), Vector2(0, slope))
		var gn: Vector3 = Vector3(k, 0, 0) if long_x else Vector3(0, 0, k)
		for v in [[-half * e, 0.0], [half * e, 0.0], [0.0, rise]]:
			g.set_normal(gn)
			g.set_uv(Vector2(v[0] / 3.0, -v[1] / 3.0))
			g.add_vertex(p.call(k * run, v[0], v[1]))
