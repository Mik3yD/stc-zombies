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


static func light(parent: Node, pos: Vector3, color: Color, energy := 1.0, light_range := 12.0, shadows := false) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = color
	o.light_energy = energy
	o.omni_range = light_range
	o.shadow_enabled = shadows
	parent.add_child(o)
	return o
