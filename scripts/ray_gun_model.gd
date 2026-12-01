extends RefCounted
## The Ray Gun, built from primitive meshes (no art files): a sleek sci-fi pistol with a white shell
## over a graphite frame, a glass plasma cell glowing green on top, coil rings round the barrel and
## a forked emitter at the tip that holds a glowing charge. Original design.
##
## Built in camera space, in metres: x right, y up, -z forward (the muzzle), the grip at the origin.
## A "Sight" marker on top of the emitter is where aiming lines up and the muzzle flash sits.
## Used by scripts/player.gd (in the hand) and scripts/mystery_box.gd (over the box), through
## data/weapon_models.json "builder": "ray_gun".

const LENGTH := 0.44  ## grip back to emitter tip (metres), for scaling in the Mystery Box
const ENERGY := Color(0.25, 1.0, 0.55)
const SHELL := Color(0.9, 0.92, 0.95)
const FRAME := Color(0.12, 0.13, 0.16)
const TRIM := Color(0.55, 0.58, 0.64)

static var _mats := {}


static func build() -> Node3D:
	var gun := Node3D.new()
	gun.name = "RayGun"
	var shell := _m(SHELL, 0.0, 0.2, 0.25)
	var frame := _m(FRAME, 0.0, 0.6, 0.35)
	var trim := _m(TRIM, 0.0, 0.9, 0.25)
	var glow := _m(ENERGY, 3.0)
	var glass := _m(Color(0.6, 1.0, 0.8), 0.4, 0.0, 0.05, 0.35)

	# Frame: the dark core the shell panels sit on.
	_box(gun, Vector3(0.05, 0.065, 0.26), frame, Vector3(0, 0.035, -0.07))
	# Shell: two white side panels, swept back at the front and the rear, and a top spine.
	for s: float in [-1.0, 1.0]:
		_box(gun, Vector3(0.012, 0.07, 0.2), shell, Vector3(s * 0.031, 0.04, -0.05))
		_box(gun, Vector3(0.012, 0.05, 0.08), shell, Vector3(s * 0.029, 0.03, -0.18), Basis(Vector3.RIGHT, 0.35))
		_box(gun, Vector3(0.012, 0.05, 0.06), shell, Vector3(s * 0.029, 0.045, 0.06), Basis(Vector3.RIGHT, -0.5))
		# Glowing vent slits along each side.
		for k in 3:
			_box(gun, Vector3(0.004, 0.008, 0.035), glow, Vector3(s * 0.038, 0.025 + k * 0.016, -0.06))
		# Fins swept up and back over the rear.
		_box(gun, Vector3(0.005, 0.028, 0.06), shell, Vector3(s * 0.02, 0.085, 0.035), Basis(Vector3.RIGHT, -0.75) * Basis(Vector3.FORWARD, s * 0.2))
	_box(gun, Vector3(0.032, 0.012, 0.22), shell, Vector3(0, 0.075, -0.06))
	# Plasma cell: a glass tube on the spine with a glowing core and metal end caps.
	_cyl(gun, 0.017, 0.12, glass, Vector3(0, 0.1, -0.05), Basis(Vector3.RIGHT, PI / 2))
	_cyl(gun, 0.008, 0.11, glow, Vector3(0, 0.1, -0.05), Basis(Vector3.RIGHT, PI / 2))
	for z: float in [0.012, -0.112]:
		_cyl(gun, 0.02, 0.014, trim, Vector3(0, 0.1, z), Basis(Vector3.RIGHT, PI / 2))
	# Grip, raked back, with a glowing strip and a trigger in a guard.
	var rake := Basis(Vector3.RIGHT, 0.32)
	_box(gun, Vector3(0.042, 0.13, 0.05), frame, Vector3(0, -0.06, 0.03), rake)
	_box(gun, Vector3(0.046, 0.1, 0.012), shell, Vector3(0, -0.055, 0.052), rake)
	_box(gun, Vector3(0.006, 0.08, 0.004), glow, Vector3(0, -0.055, 0.059), rake)
	_box(gun, Vector3(0.012, 0.035, 0.01), trim, Vector3(0, -0.01, -0.02), Basis(Vector3.RIGHT, 0.2))
	_box(gun, Vector3(0.01, 0.008, 0.07), frame, Vector3(0, -0.04, -0.03))
	_box(gun, Vector3(0.01, 0.04, 0.008), frame, Vector3(0, -0.02, -0.065))
	# Barrel with three coil rings, brightening toward the muzzle.
	_cyl(gun, 0.014, 0.16, trim, Vector3(0, 0.035, -0.26), Basis(Vector3.RIGHT, PI / 2))
	for k in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.016
		ring.outer_radius = 0.026
		ring.rings = 16
		ring.ring_segments = 8
		_mesh(gun, ring, _m(ENERGY, 1.5 + k * 1.2), Vector3(0, 0.035, -0.22 - k * 0.04), Basis(Vector3.RIGHT, PI / 2))
	# Emitter: two forked prongs with the charge glowing between them.
	for s: float in [-1.0, 1.0]:
		_box(gun, Vector3(0.012, 0.016, 0.07), shell, Vector3(s * 0.024, 0.035, -0.37), Basis(Vector3.UP, s * 0.18))
		_box(gun, Vector3(0.004, 0.006, 0.05), glow, Vector3(s * 0.017, 0.035, -0.375), Basis(Vector3.UP, s * 0.18))
	var charge := SphereMesh.new()
	charge.radius = 0.013
	charge.height = 0.026
	_mesh(gun, charge, _m(Color(0.75, 1.0, 0.85), 6.0), Vector3(0, 0.035, -0.385))
	var halo := SphereMesh.new()
	halo.radius = 0.018
	halo.height = 0.036
	_mesh(gun, halo, _m(ENERGY, 2.0, 0.0, 1.0, 0.2), Vector3(0, 0.035, -0.385))
	# Holographic sight: a thin green pane on a post at the front of the spine.
	# On a tall post, so the barrel sits well under the line of sight when aiming.
	_box(gun, Vector3(0.006, 0.06, 0.006), frame, Vector3(0, 0.11, -0.17))
	_box(gun, Vector3(0.026, 0.004, 0.012), trim, Vector3(0, 0.14, -0.17))
	_box(gun, Vector3(0.026, 0.02, 0.002), _m(ENERGY, 1.0, 0.0, 0.1, 0.25), Vector3(0, 0.152, -0.17))

	var sight := Node3D.new()
	sight.name = "Sight"
	sight.position = Vector3(0, 0.152, -0.17)
	gun.add_child(sight)
	return gun


## The Ray Gun lying on its side over the Mystery Box: length 1 along +x (muzzle at +x), so
## mystery_box.gd can scale it to box_length like the other box guns.
static func build_box() -> Node3D:
	var holder := Node3D.new()
	var gun := build()
	# Turned so the muzzle (-z) points along +x, scaled to length 1, and centred: the model runs
	# from z +0.075 (fins) to z -0.41 (emitter), so its middle is z -0.165.
	var basis := Basis(Vector3.UP, -PI / 2) * Basis.from_scale(Vector3.ONE / LENGTH)
	gun.transform = Transform3D(basis, Vector3(-0.165 / LENGTH, 0.0, 0.0))
	holder.add_child(gun)
	return holder


static func _m(color: Color, glow := 0.0, metal := 0.0, rough := 0.6, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [color.to_html(), glow, metal, rough, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.metallic = metal
	m.roughness = rough
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, basis := Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(basis, pos)
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, basis := Basis.IDENTITY) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(parent, b, mat, pos, basis)


static func _cyl(parent: Node3D, r: float, h: float, mat: Material, pos: Vector3, basis := Basis.IDENTITY) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 1
	return _mesh(parent, c, mat, pos, basis)
