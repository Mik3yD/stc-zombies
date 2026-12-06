extends RefCounted
## Small helpers for building greybox geometry in code.

static var _mats := {}
## Colours (to_html) whose materials get the painted plaster texture: the cineplex's big wall and
## ceiling colours (registered by level_builder.gd).
static var plastered := {}
const CineTex := preload("res://scripts/cine_textures.gd")


static func mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s_%s" % [color.to_html(), glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if glow == 0.0 and plastered.has(color.to_html()):
		CineTex.plaster_on(m)
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


## Solid box with collision. layer is a physics layer bitmask (1 = world, parsed for navigation).
static func box(parent: Node, center: Vector3, size: Vector3, color: Color, layer := 1, glow := 0.0, basis := Basis.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.transform = Transform3D(basis, center)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(color, glow)
	body.add_child(mi)
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


## Visual-only box (no collision).
static func deco(parent: Node, center: Vector3, size: Vector3, color: Color, glow := 0.0, basis := Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(color, glow)
	mi.transform = Transform3D(basis, center)
	parent.add_child(mi)
	return mi


static func label(parent: Node, text: String, pos: Vector3, size := 48, color := Color.WHITE, billboard := false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = color
	l.outline_size = 8
	l.position = pos
	l.pixel_size = 0.008
	l.double_sided = false
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	return l


## An auditorium number as in Mikey's photos: big silver figures with a dark edge and a shadow
## behind, and a warm salmon wash of light on the wall round them, fanning up from below. lb: the
## figures' basis (they read from its +Z side); pos: their centre, just off the wall.
static func cine_number(parent: Node, text: String, pos: Vector3, lb: Basis, size := 230) -> Label3D:
	var fwd := lb.z.normalized()
	var up := lb.y.normalized()
	var h := size * 0.008 * 0.75  # about the figures' height
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(h * 2.2, h * 2.4)
	glow.mesh = q
	glow.material_override = _wash_mat()
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.transform = Transform3D(lb, pos - up * h * 0.25 - fwd * 0.04)
	parent.add_child(glow)
	var shadow := _number_label(text, size, Color(0.08, 0.05, 0.07), 0)
	shadow.transform = Transform3D(lb, pos - fwd * 0.02 + lb.x.normalized() * 0.035 - up * 0.045)
	parent.add_child(shadow)
	var l := _number_label(text, size, Color(0.6, 0.61, 0.65), 7)
	l.outline_modulate = Color(0.3, 0.3, 0.34)
	l.transform = Transform3D(lb, pos)
	parent.add_child(l)
	return l


static func _number_label(text: String, size: int, color: Color, outline: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = _number_font()
	l.font_size = size
	l.modulate = color
	l.outline_size = outline
	l.pixel_size = 0.008
	l.double_sided = false
	return l


## A tall, slightly condensed sans like the photos' figures (falls back to the default font).
static func _number_font() -> Font:
	if _mats.has("number_font"):
		return _mats["number_font"]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift SemiCondensed", "Bahnschrift", "Arial Narrow", "DejaVu Sans Condensed"])
	f.font_weight = 600
	_mats["number_font"] = f
	return f


## The warm wash behind a number: additive, brightest low in the middle, fading out.
static func _wash_mat() -> StandardMaterial3D:
	if _mats.has("wash"):
		return _mats["wash"]
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.62, 0.5))
	g.set_color(1, Color(0, 0, 0))
	g.add_point(0.4, Color(0.4, 0.2, 0.16))
	g.add_point(0.85, Color(0, 0, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.62)
	t.fill_to = Vector2(0.5, 0.1)  # fades out before the quad's edges
	t.width = 128
	t.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = t
	m.albedo_color = Color(0.6, 0.6, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats["wash"] = m
	return m


## A lit made-up movie poster (CineTex.poster(seed)) w by h, centred at pos, its picture facing
## along face's +Z.
static func poster(parent: Node, pos: Vector3, face: Basis, w: float, h: float, seed: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	mi.mesh = q
	mi.material_override = CineTex.poster(seed)
	mi.transform = Transform3D(face, pos)
	parent.add_child(mi)
	return mi


static func light(parent: Node, pos: Vector3, color: Color, energy := 1.0, light_range := 12.0, shadows := false) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = color
	o.light_energy = energy
	o.omni_range = light_range
	o.shadow_enabled = shadows
	parent.add_child(o)
	return o
