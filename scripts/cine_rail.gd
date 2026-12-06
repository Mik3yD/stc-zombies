extends RefCounted
## The cineplex railing, from Mikey's photo of the lobby by the stairs: flat yellow posts that bow
## out in a gentle curve, maroon wire-mesh panels between them, a round silver top rail and a
## stainless kick band along the foot. Used along the walkway's atrium edge, both sides of the
## stairs, the down escalator's landing and the raised landings' fronts. Visual only: whoever builds
## one adds its invisible wall.

const C_POST := Color(0.98, 0.78, 0.1)
const C_MESH := Color(0.45, 0.07, 0.13)
const C_STEEL := Color(0.78, 0.8, 0.84)
const POST_EVERY := 1.2
const KICK := 0.1  ## kick band height
const BOW := 0.07  ## how far the posts bow out at their middle

static var _mats := {}


## A run of railing whose foot goes from a to b (level, or sloped like a stair's), height tall,
## its posts bowing out towards outward (the side away from the people it guards; horizontal).
## end_posts: whether to stand a post at each end (off where a run carries straight on).
static func build(parent: Node, a: Vector3, b: Vector3, outward: Vector3, height := 1.06, end_posts := true) -> void:
	var run := b - a
	var len_ := run.length()
	if len_ < 0.05:
		return
	var out := Vector3(outward.x, 0, outward.z).normalized()
	var n := maxi(1, ceili(Vector2(run.x, run.z).length() / POST_EVERY))
	for k in n + 1:
		if not end_posts and (k == 0 or k == n):
			continue
		_post(parent, a + run * (float(k) / n), run, out, height)
	_rod(parent, a + Vector3(0, height, 0), b + Vector3(0, height, 0), 0.032, _mat("steel"))
	_quad(parent, [a + Vector3(0, KICK + 0.02, 0), a + Vector3(0, height - 0.08, 0), b + Vector3(0, height - 0.08, 0), b + Vector3(0, KICK + 0.02, 0)], _mat("mesh"))
	_quad(parent, [a, a + Vector3(0, KICK, 0), b + Vector3(0, KICK, 0), b], _mat("kick"))


## One flat yellow post at foot p, bowing out along out over its height.
static func _post(parent: Node, p: Vector3, run: Vector3, out: Vector3, height: float) -> void:
	var u := Vector3(run.x, 0, run.z).normalized()
	var segs := 4
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var p0 := p + Vector3(0, height * t0, 0) + out * BOW * sin(PI * t0)
		var p1 := p + Vector3(0, height * t1, 0) + out * BOW * sin(PI * t1)
		var y := (p1 - p0).normalized()
		var z := u.cross(y).normalized()
		var x := y.cross(z)
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.07, p0.distance_to(p1) + 0.01, 0.022)
		mi.mesh = box
		mi.material_override = _mat("post")
		mi.transform = Transform3D(Basis(x, y, z), (p0 + p1) * 0.5)
		parent.add_child(mi)


static func _rod(parent: Node, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = a.distance_to(b)
	cyl.radial_segments = 10
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = m
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	parent.add_child(mi)


## A flat four-sided panel through the corners pts (in order), seen from both sides.
static func _quad(parent: Node, pts: Array, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nrm: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(nrm)
		st.add_vertex(pts[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	parent.add_child(mi)


static func _mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	match kind:
		"post":
			m.albedo_color = C_POST
			m.metallic = 0.3
			m.roughness = 0.45
			m.emission_enabled = true
			m.emission = C_POST
			m.emission_energy_multiplier = 0.12
		"steel":
			m.albedo_color = C_STEEL
			m.metallic = 0.5
			m.roughness = 0.3
			m.emission_enabled = true
			m.emission = C_STEEL
			m.emission_energy_multiplier = 0.1
		"kick":
			m.albedo_color = C_STEEL
			m.metallic = 0.5
			m.roughness = 0.3
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"mesh":
			# A fine square wire grid: the texture's lines are opaque and the gaps cut out.
			var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
			img.fill(Color(1, 1, 1, 0))
			for i in 32:
				for j in 4:
					img.set_pixel(i, j, Color.WHITE)
					img.set_pixel(j, i, Color.WHITE)
			m.albedo_texture = ImageTexture.create_from_image(img)
			m.albedo_color = C_MESH
			m.metallic = 0.1
			m.roughness = 0.5
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(14, 14, 14)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mats[kind] = m
	return m
