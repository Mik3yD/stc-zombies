extends Node3D
## Floating power-up drop. Walk into it to grab it. Disappears after 25 seconds.
##
## Each kind has its own small 3D object, built from primitive meshes (no art files):
##   max_ammo       an ammo crate with brass rounds standing on its lid
##   insta_kill     a bone-white skull with glowing red eyes
##   double_points  a spinning gold coin stamped "x2"
##   nuke           a finned bomb with a yellow-and-black hazard band and a trefoil
##   carpenter      a claw hammer resting across a plank
## Every kind sits over a glowing floor ring, inside a faint column of light, with sparkles rising
## around it and its name above. The node's origin is 0.9 m above the floor it dropped on.

const LIFETIME := 25.0
const FLOOR_Y := -0.9  ## the floor, relative to the node
const INFO := {
	"max_ammo": {"label": "MAX AMMO", "color": Color(0.2, 0.9, 0.3)},
	"insta_kill": {"label": "INSTA-KILL", "color": Color(0.95, 0.95, 0.95)},
	"double_points": {"label": "x2", "color": Color(1.0, 0.8, 0.1)},
	"nuke": {"label": "NUKE", "color": Color(1.0, 0.35, 0.1)},
	"carpenter": {"label": "CARPENTER", "color": Color(0.95, 0.6, 0.25)},
}

var kind := "max_ammo"
## On a joiner's device: only shows the host's power-up (the host sees who picks it up).
var puppet := false
var age := 0.0
## The object itself: it bobs and turns.
var core: Node3D
var ring: MeshInstance3D
var base_y := 0.0


func _ready() -> void:
	var c: Color = INFO[kind]["color"]
	core = Node3D.new()
	add_child(core)
	match kind:
		"max_ammo": _ammo_crate()
		"insta_kill": _skull()
		"double_points": _coin()
		"nuke": _bomb()
		"carpenter": _hammer()
	_aura(c)
	var name_tag := Label3D.new()
	name_tag.text = INFO[kind]["label"]
	name_tag.font_size = 32
	name_tag.outline_size = 10
	name_tag.modulate = c
	name_tag.outline_modulate = Color(0, 0, 0, 0.85)
	name_tag.pixel_size = 0.006
	name_tag.position = Vector3(0, 0.55, 0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.no_depth_test = false
	add_child(name_tag)
	var glow := OmniLight3D.new()
	glow.light_color = c
	glow.light_energy = 1.6
	glow.omni_range = 3.5
	add_child(glow)


func _process(delta: float) -> void:
	age += delta
	core.rotation.y += delta * (3.0 if kind == "double_points" else 1.6)
	core.position.y = sin(age * 2.6) * 0.1
	ring.rotation.y -= delta * 0.8
	var pulse := 1.0 + sin(age * 4.0) * 0.06
	ring.scale = Vector3(pulse, 1.0, pulse)
	if age > LIFETIME - 5.0:
		visible = fmod(age, 0.3) < 0.18
	if age > LIFETIME:
		queue_free()
		return
	if puppet:
		return
	for p: Node3D in Game.standing_players():
		if p.global_position.distance_to(global_position - Vector3(0, 0.9, 0)) < 1.4:
			Game.apply_powerup(kind, p)
			queue_free()
			return


# ---------------------------------------------------------------- shared look
## Lit, slightly shiny material; glow makes it emit its own colour.
func _mat(color: Color, glow := 0.0, metal := 0.0, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


## Unshaded, see-through and additive: for light, not objects.
func _light_mat(color: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	return m


func _part(mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else core).add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r_top: float, r_bottom: float, h: float, sides := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


func _sphere(r: float, h := -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 if h < 0.0 else h
	s.radial_segments = 20
	s.rings = 10
	return s


## A glowing ring on the floor, a faint column of light up through the object, and sparkles.
func _aura(c: Color) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.36
	t.outer_radius = 0.4
	t.rings = 32
	t.ring_segments = 6
	ring = _part(t, _light_mat(c, 0.7), Vector3(0, FLOOR_Y + 0.03, 0), Vector3.ZERO, self)
	_part(_cyl(0.37, 0.37, 0.01, 32), _light_mat(c, 0.06), Vector3(0, FLOOR_Y + 0.02, 0), Vector3.ZERO, self)
	_part(_cyl(0.1, 0.36, 2.4, 24), _light_mat(c, 0.05), Vector3(0, FLOOR_Y + 1.2, 0), Vector3.ZERO, self)
	var sparks := CPUParticles3D.new()
	sparks.amount = 18
	sparks.lifetime = 1.6
	sparks.position = Vector3(0, FLOOR_Y + 0.1, 0)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3.UP
	sparks.emission_ring_radius = 0.38
	sparks.emission_ring_inner_radius = 0.28
	sparks.emission_ring_height = 0.0
	sparks.direction = Vector3.UP
	sparks.spread = 8.0
	sparks.gravity = Vector3.ZERO
	sparks.initial_velocity_min = 0.5
	sparks.initial_velocity_max = 0.9
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = curve
	var dot := _box(Vector3(0.035, 0.035, 0.035))
	dot.material = _light_mat(c, 1.0)
	sparks.mesh = dot
	add_child(sparks)


# ---------------------------------------------------------------- the objects
## An olive ammo crate with a stencilled band and brass rounds standing on its lid.
func _ammo_crate() -> void:
	var olive := _mat(Color(0.28, 0.36, 0.16), 0.15, 0.1, 0.7)
	var dark := _mat(Color(0.12, 0.15, 0.07), 0.0, 0.2, 0.6)
	var brass := _mat(Color(0.85, 0.62, 0.22), 0.35, 0.9, 0.3)
	var copper := _mat(Color(0.75, 0.38, 0.2), 0.3, 0.9, 0.3)
	var stencil := _mat(Color(0.95, 0.85, 0.3), 1.2)
	_part(_box(Vector3(0.5, 0.26, 0.3)), olive, Vector3(0, -0.12, 0))
	_part(_box(Vector3(0.52, 0.05, 0.32)), dark, Vector3(0, 0.02, 0))             # lid rim
	_part(_box(Vector3(0.52, 0.04, 0.32)), dark, Vector3(0, -0.22, 0))            # base rim
	_part(_box(Vector3(0.1, 0.06, 0.08)), dark, Vector3(0, -0.06, 0.17))          # latch
	_part(_box(Vector3(0.3, 0.035, 0.005)), stencil, Vector3(0, -0.15, 0.153))    # stencil stripe
	_part(_box(Vector3(0.3, 0.035, 0.005)), stencil, Vector3(0, -0.15, -0.153))
	for i in 4:
		var x := -0.15 + i * 0.1
		_part(_cyl(0.032, 0.034, 0.2, 12), brass, Vector3(x, 0.145, 0))
		_part(_cyl(0.0, 0.032, 0.09, 12), copper, Vector3(x, 0.29, 0))
		_part(_cyl(0.036, 0.036, 0.015, 12), brass, Vector3(x, 0.05, 0))  # rim


## A skull: cranium, cheekbones, jaw with teeth, dark sockets with red eyes, a nose hole.
func _skull() -> void:
	var bone := _mat(Color(0.92, 0.9, 0.82), 0.25, 0.0, 0.5)
	var hole := _mat(Color(0.03, 0.02, 0.02))
	var eye := _mat(Color(1.0, 0.1, 0.05), 4.0)
	_part(_sphere(0.19, 0.34), bone, Vector3(0, 0.05, 0))                         # cranium
	_part(_box(Vector3(0.24, 0.1, 0.2)), bone, Vector3(0, -0.1, 0.03))            # cheeks
	_part(_box(Vector3(0.18, 0.07, 0.17)), bone, Vector3(0, -0.18, 0.04))         # jaw
	for s in [-1.0, 1.0]:
		_part(_sphere(0.052), hole, Vector3(s * 0.07, -0.02, 0.15))               # sockets
		_part(_sphere(0.022), eye, Vector3(s * 0.07, -0.02, 0.185))
	var nose := PrismMesh.new()
	nose.size = Vector3(0.05, 0.05, 0.02)
	_part(nose, hole, Vector3(0, -0.09, 0.135))
	for i in 5:
		_part(_box(Vector3(0.022, 0.03, 0.01)), bone, Vector3(-0.05 + i * 0.025, -0.15, 0.13))
		_part(_box(Vector3(0.016, 0.022, 0.005)), hole, Vector3(-0.0375 + i * 0.025, -0.15, 0.131))


## A thick gold coin with a raised rim, stamped "x2" on both faces.
func _coin() -> void:
	var gold := _mat(Color(1.0, 0.75, 0.15), 0.6, 1.0, 0.25)
	var deep := _mat(Color(0.7, 0.45, 0.05), 0.3, 1.0, 0.35)
	_part(_cyl(0.26, 0.26, 0.05, 32), gold, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.235
	rim.outer_radius = 0.275
	rim.rings = 32
	rim.ring_segments = 8
	_part(rim, deep, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	for s in [-1.0, 1.0]:
		var stamp := Label3D.new()
		stamp.text = "x2"
		stamp.font_size = 96
		stamp.outline_size = 0
		stamp.modulate = Color(0.45, 0.25, 0.0)
		stamp.pixel_size = 0.004
		stamp.position = Vector3(0, 0.0, s * 0.027)
		stamp.rotation.y = 0.0 if s > 0.0 else PI
		stamp.double_sided = false
		core.add_child(stamp)


## A finned bomb on its side: a long body, rounded nose, hazard band, trefoil and tail fins.
func _bomb() -> void:
	var shell := _mat(Color(0.2, 0.22, 0.2), 0.1, 0.6, 0.45)
	var yellow := _mat(Color(1.0, 0.8, 0.1), 0.9)
	var black := _mat(Color(0.05, 0.05, 0.05))
	var fin := _mat(Color(0.32, 0.34, 0.3), 0.1, 0.7, 0.4)
	var body := Node3D.new()
	body.rotation = Vector3(0, 0, PI / 2)  # lying along x
	core.add_child(body)
	_part(_cyl(0.13, 0.13, 0.36, 20), shell, Vector3.ZERO, Vector3.ZERO, body)
	_part(_sphere(0.13), shell, Vector3(0, 0.18, 0), Vector3.ZERO, body)            # nose
	_part(_cyl(0.05, 0.13, 0.14, 20), shell, Vector3(0, -0.25, 0), Vector3.ZERO, body)  # tail cone
	for i in 4:  # hazard band: alternating yellow and black rings
		_part(_cyl(0.135, 0.135, 0.025, 20), yellow if i % 2 == 0 else black, Vector3(0, 0.05 + i * 0.025, 0), Vector3.ZERO, body)
	for k in 4:
		var a := k * PI / 2
		_part(_box(Vector3(0.012, 0.13, 0.15)), fin, Vector3(cos(a) * 0.12, -0.33, sin(a) * 0.12), Vector3(0, -a, 0), body)
	_part(_cyl(0.16, 0.16, 0.012, 24), fin, Vector3(0, -0.39, 0), Vector3.ZERO, body)  # fin ring
	# Trefoil on the side facing out: three yellow blades around a black hub.
	for k in 3:
		var a := k * TAU / 3 + PI / 2
		_part(_box(Vector3(0.05, 0.035, 0.01)), yellow, Vector3(-0.07 + cos(a) * 0.04, sin(a) * 0.04, 0.132), Vector3(0, 0, a))
	_part(_cyl(0.014, 0.014, 0.012, 12), black, Vector3(-0.07, 0, 0.135), Vector3(PI / 2, 0, 0))


## A claw hammer lying across a plank.
func _hammer() -> void:
	var wood := _mat(Color(0.6, 0.4, 0.2), 0.2, 0.0, 0.7)
	var plank := _mat(Color(0.75, 0.55, 0.3), 0.15, 0.0, 0.8)
	var steel := _mat(Color(0.7, 0.72, 0.75), 0.3, 1.0, 0.3)
	var nail := _mat(Color(0.8, 0.8, 0.82), 0.4, 1.0, 0.25)
	_part(_box(Vector3(0.52, 0.06, 0.14)), plank, Vector3(0, -0.12, 0), Vector3(0, 0.35, 0))
	for x in [-0.18, 0.18]:
		var p := Vector3(x, -0.085, 0).rotated(Vector3.UP, 0.35)
		_part(_cyl(0.012, 0.012, 0.02, 8), nail, p)
	var h := Node3D.new()
	h.rotation = Vector3(0, -0.5, -0.5)
	h.position = Vector3(0, 0.05, 0)
	core.add_child(h)
	_part(_cyl(0.035, 0.042, 0.5, 12), wood, Vector3(0, -0.08, 0), Vector3.ZERO, h)  # handle
	_part(_cyl(0.045, 0.045, 0.12, 12), _mat(Color(0.15, 0.12, 0.1)), Vector3(0, -0.27, 0), Vector3.ZERO, h)  # grip
	_part(_box(Vector3(0.22, 0.08, 0.08)), steel, Vector3(0.03, 0.2, 0), Vector3.ZERO, h)  # head
	_part(_cyl(0.05, 0.05, 0.07, 14), steel, Vector3(0.16, 0.2, 0), Vector3(0, 0, PI / 2), h)  # face
	for s in [-1.0, 1.0]:  # split claw, curving down
		_part(_box(Vector3(0.14, 0.035, 0.028)), steel, Vector3(-0.14, 0.17, s * 0.022), Vector3(0, 0, -0.55), h)
