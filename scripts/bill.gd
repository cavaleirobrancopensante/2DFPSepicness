class_name Bill
## Flat sprites that face the eye, and the tiling solids that do not.

const SHADER := preload("res://shaders/billboard.gdshader")
const SOLID := preload("res://shaders/solid.gdshader")
static var solids := {}


static func material(tex: Texture2D, frames := 1, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("frames", float(frames))
	m.set_shader_parameter("glow", glow)
	return m


## A quad standing on its foot, `h` metres high.
static func quad(tex: Texture2D, h: float, frames := 1, centred := false) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(h * tex.get_width() / frames / tex.get_height(), h)
	if not centred: q.center_offset = Vector3(0, h * 0.5, 0)
	return q


static func sprite(path: String, h: float, frames := 1, glow := 0.0, centred := false) -> MeshInstance3D:
	var tex: Texture2D = load(path)
	var mi := MeshInstance3D.new()
	mi.mesh = quad(tex, h, frames, centred)
	mi.material_override = material(tex, frames, glow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the picture turns to the eye, so its box must hold it from every side
	var w: float = mi.mesh.size.x
	var r := maxf(w, h)
	mi.custom_aabb = AABB(Vector3(-r, -r if centred else -0.2, -r), Vector3(r * 2, r * 2, r * 2))
	return mi


static func solid(tex: String) -> ShaderMaterial:
	if not solids.has(tex):
		var m := ShaderMaterial.new()
		m.shader = SOLID
		m.set_shader_parameter("tex", load("res://assets/textures/%s.png" % tex))
		solids[tex] = m
	return solids[tex]


static func face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	for v in [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [d, ud]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0])


## A box whose picture runs on from one box to the next: three metres to a tile.
static func box(st: SurfaceTool, c: Vector3, s: Vector3, base := 0.0) -> void:
	var a := c - s * 0.5
	var b := c + s * 0.5
	var k := 1.0 / 3.0
	var x0 := a.x * k; var x1 := b.x * k
	var z0 := a.z * k; var z1 := b.z * k
	var y0 := (base - a.y) * k; var y1 := (base - b.y) * k
	face(st, Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3(0, 0, 1), Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, y0), Vector2(x0, y0))
	face(st, Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(0, 0, -1), Vector2(x1, y1), Vector2(x0, y1), Vector2(x0, y0), Vector2(x1, y0))
	face(st, Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(1, 0, 0), Vector2(z1, y1), Vector2(z0, y1), Vector2(z0, y0), Vector2(z1, y0))
	face(st, Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3(a.x, a.y, a.z), Vector3(-1, 0, 0), Vector2(z0, y1), Vector2(z1, y1), Vector2(z1, y0), Vector2(z0, y0))
	face(st, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3(0, 1, 0), Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1))
	face(st, Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z), Vector3(0, -1, 0), Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0))
