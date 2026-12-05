extends RefCounted
## Stage 2's atrium, after the real Scarborough cinema (see Mikey's photos): the upper level is a
## ring walkway around an open atrium, edged with gold railings, under a tall dark-blue ceiling with
## ducts, hanging panels and big hanging sculptures. Below is the ground-floor lobby: soda fountain
## island, snack bar, coffee corner, convenience counter, arcade, party rooms, ticket kiosks and the
## escalators up. The lobby is scenery for now: the escalators are closed at the top.
##
## Signs use generic names, like the mall's stores. The sculptures are original (rocket, astronaut,
## caped hero, robot), not the real ones' characters.
##
## No longer built as it stands: stage 2 is now the walkway in cineplex_walkway.gd, which extends this
## script for its helpers, materials, carpet and sculptures. Its ground-floor lobby pieces wait for
## Mikey's ground floor sketch.

const Geo := preload("res://scripts/geo.gd")

const GROUND_Y := -5.5   ## the lobby floor; the upper level is at y 0
const ATRIUM_R := 8.5    ## radius of the opening in the upper floor
const CEIL_Y := 11.0     ## underside of the ceiling
const SLAB_T := 0.5      ## upper floor thickness
const RAIL_SEGS := 48
## The escalators' top: the atrium edge at this angle (0° = east, 90° = south). They run down into
## the atrium heading ESC_HEADING.
const ESC_TOP_DEG := 270.0
const ESC_HEADING_DEG := 110.0
const ESC_PITCH_DEG := 30.0

const C_PURPLE := Color(0.3, 0.1, 0.23)
const C_CREAM := Color(0.93, 0.83, 0.55)
const C_GOLD := Color(0.95, 0.72, 0.22)
const C_CEIL := Color(0.03, 0.05, 0.14)

var root: Node3D
var nav: Node3D  ## the navigation region, or a node under it
var c: Vector2          ## atrium centre (x, z)
var outer_apothem := 0.0  ## distance from c to the inside of the ring's outer walls
var _carpet: StandardMaterial3D
var _mats := {}


func build(root_node: Node3D, nav_region: Node3D, centre: Vector2, apothem: float) -> void:
	root = root_node
	nav = nav_region
	c = centre
	outer_apothem = apothem
	_upper_floor()
	_railing()
	_columns()
	_ceiling()
	_ground_floor()
	_soda_island(c + Vector2(4.0, 2.2))
	_storefronts()
	_escalators()
	_sculptures()
	_lights()


# ---------------------------------------------------------------- helpers
func _dir(deg: float) -> Vector2:
	return Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))


func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Cached material: colour, glow, metal, roughness, alpha.
func _m(color: Color, glow := 0.0, metal := 0.0, rough := 0.7, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [color.to_html(), glow, metal, rough, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.metallic = metal
	m.roughness = rough
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, basis := Basis.IDENTITY, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis, pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else root).add_child(mi)
	return mi


func _box(size: Vector3, mat: Material, pos: Vector3, basis := Basis.IDENTITY, parent: Node = null) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, mat, pos, basis, parent)


func _cyl(r_top: float, r_bottom: float, h: float, mat: Material, pos: Vector3, basis := Basis.IDENTITY, parent: Node = null, sides := 16) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bottom
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	return _mesh(cm, mat, pos, basis, parent)


func _sphere(r: float, mat: Material, pos: Vector3, parent: Node = null, squash := 1.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * squash
	s.radial_segments = 16
	s.rings = 8
	return _mesh(s, mat, pos, Basis.IDENTITY, parent)


## A rod from a to b (a cylinder whose ends are at a and b).
func _rod(a: Vector3, b: Vector3, r: float, mat: Material, parent: Node = null, sides := 8) -> MeshInstance3D:
	var d := b - a
	var up := d.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(side, up, side.cross(up))
	return _cyl(r, r, d.length(), mat, (a + b) * 0.5, basis, parent, sides)


## Basis whose -Z faces dir (horizontal).
func _facing(dir: Vector2) -> Basis:
	return Basis.looking_at(Vector3(dir.x, 0, dir.y), Vector3.UP)


func _label(text: String, pos: Vector3, size: int, color: Color, basis := Basis.IDENTITY, outline := 8) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = color
	l.outline_size = outline
	l.pixel_size = 0.008
	l.transform = Transform3D(basis * Basis(Vector3.UP, PI), pos)  # text faces +Z: turn it to face the way basis looks back from
	l.double_sided = false
	root.add_child(l)
	return l


## Solid, invisible box (collision only) on the given layer, under the navigation region when the
## navmesh should see it (layer 1).
func _solid(size: Vector3, pos: Vector3, basis := Basis.IDENTITY, layer := 1) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.transform = Transform3D(basis, pos)
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	(nav if layer == 1 else root).add_child(body)


## The speckled cinema carpet: dark, with flecks of blue, purple, teal and grey. World-mapped, so
## any floor shape can use it.
func _carpet_mat() -> StandardMaterial3D:
	if _carpet:
		return _carpet
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.07, 0.065, 0.09))
	var flecks := [Color(0.25, 0.3, 0.6), Color(0.4, 0.2, 0.45), Color(0.15, 0.4, 0.45), Color(0.4, 0.4, 0.42), Color(0.55, 0.45, 0.2)]
	for i in 420:
		img.set_pixel(rng.randi() % 64, rng.randi() % 64, flecks[rng.randi() % flecks.size()])
	_carpet = StandardMaterial3D.new()
	_carpet.albedo_texture = ImageTexture.create_from_image(img)
	_carpet.uv1_triplanar = true
	_carpet.uv1_world_triplanar = true
	_carpet.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_carpet.roughness = 1.0
	return _carpet


func _checker_mat() -> StandardMaterial3D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(0.9, 0.9, 0.88))
	img.set_pixel(1, 1, Color(0.9, 0.9, 0.88))
	img.set_pixel(1, 0, Color(0.08, 0.08, 0.09))
	img.set_pixel(0, 1, Color(0.08, 0.08, 0.09))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.83, 0.83, 0.83)  # 0.6 m tiles
	m.roughness = 0.35
	return m


## A band of wall around the atrium (r from c), from y0 to y1, facing in or out.
func _ring_band(r: float, y0: float, y1: float, mat: Material, facing_in: bool, segs := 64) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var a0 := 360.0 * i / segs
		var a1 := 360.0 * (i + 1) / segs
		var p0 := c + _dir(a0) * r
		var p1 := c + _dir(a1) * r
		var n := _dir((a0 + a1) * 0.5) * (-1.0 if facing_in else 1.0)
		var nv := Vector3(n.x, 0, n.y)
		for v in [_at(p0, y0), _at(p1, y0), _at(p1, y1), _at(p0, y0), _at(p1, y1), _at(p0, y1)]:
			st.set_normal(nv)
			st.add_vertex(v)
	var m := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(st.commit(), m, Vector3.ZERO)


# ---------------------------------------------------------------- upper level
## The upper floor: a ring of boxes from the atrium edge out under the outer walls (walkable, on the
## navmesh), its edge faced in purple with a cream stripe, like the real balcony.
func _upper_floor() -> void:
	var n := 48
	var r0 := ATRIUM_R
	var r1 := outer_apothem + 0.5
	var w := 2.0 * r1 * tan(PI / n) + 0.05
	for i in n:
		var a := 360.0 * (i + 0.5) / n
		var d := _dir(a)
		var mid := c + d * ((r0 + r1) * 0.5)
		var basis := _facing(d)
		var pos := _at(mid, -SLAB_T * 0.5)
		_solid(Vector3(w, SLAB_T, r1 - r0), pos, basis)
		_box(Vector3(w, SLAB_T, r1 - r0), _carpet_mat(), pos, basis)
	# Under the outer walls where the mall entrance corridor starts (the old square slab covered it).
	var eb := Basis(Vector3.UP, deg_to_rad(45.0))
	_solid(Vector3(4.6, SLAB_T, 7.5), _at(c + Vector2(-12.12, -12.1), -SLAB_T * 0.5), eb)
	_box(Vector3(4.6, SLAB_T, 7.5), _carpet_mat(), _at(c + Vector2(-12.12, -12.1), -SLAB_T * 0.5), eb)
	# The balcony face: purple with a cream stripe and a gold lip.
	_ring_band(ATRIUM_R, -1.4, 0.02, _m(C_PURPLE), true)
	_ring_band(ATRIUM_R - 0.01, -0.95, -0.65, _m(C_CREAM, 0.15), true)
	_ring_band(ATRIUM_R - 0.02, -0.04, 0.03, _m(C_GOLD, 0.3, 0.8, 0.3), true)


## Gold railing round the atrium: posts, top and mid rails and dark mesh panels, with an invisible
## 2.2 m wall behind it so nobody falls (or jumps) into the atrium. The rail is left open over the
## escalators' top, where a closed grille stands instead.
func _railing() -> void:
	var gold := _m(C_GOLD, 0.25, 0.85, 0.3)
	var panel := _m(Color(0.12, 0.12, 0.14), 0.0, 0.6, 0.5, 0.55)
	var r := ATRIUM_R + 0.12
	var esc_top := c + _dir(ESC_TOP_DEG) * r
	for i in RAIL_SEGS:
		var a0 := 360.0 * i / RAIL_SEGS
		var a1 := 360.0 * (i + 1) / RAIL_SEGS
		var p0 := c + _dir(a0) * r
		var p1 := c + _dir(a1) * r
		var mid := (p0 + p1) * 0.5
		var along := (p1 - p0)
		var basis := _facing(Vector2(-along.y, along.x).normalized())
		_solid(Vector3(along.length() + 0.05, 2.2, 0.15), _at(mid, 1.1), basis)
		if mid.distance_to(esc_top) < 1.7:
			continue
		_rod(_at(p0, 0.0), _at(p0, 1.08), 0.03, gold)
		_rod(_at(p0, 1.06), _at(p1, 1.06), 0.04, gold)
		_rod(_at(p0, 0.55), _at(p1, 0.55), 0.018, gold)
		_box(Vector3(along.length(), 0.88, 0.02), panel, _at(mid, 0.54), basis)


## Round white columns at the atrium edge, from the lobby floor to the ceiling, and clusters of
## stainless tubes rising out of the lobby (as behind the real soda fountain).
func _columns() -> void:
	var white := _m(Color(0.88, 0.88, 0.86), 0.05, 0.1, 0.4)
	var steel := _m(Color(0.78, 0.8, 0.84), 0.15, 0.35, 0.25)
	for a: float in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
		var p := c + _dir(a) * (ATRIUM_R + 0.5)
		_cyl(0.32, 0.32, CEIL_Y - GROUND_Y, white, _at(p, (CEIL_Y + GROUND_Y) * 0.5))
		var body := StaticBody3D.new()
		body.collision_mask = 0
		body.position = _at(p, 1.5)
		var shape := CylinderShape3D.new()
		shape.radius = 0.32
		shape.height = 3.0
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		nav.add_child(body)
	for spot in [c + Vector2(6.0, 0.2), c + Vector2(-1.5, 5.5)]:
		for k in 3:
			var p: Vector2 = spot + _dir(k * 120.0 + 20.0) * 0.45
			_cyl(0.3, 0.3, CEIL_Y - GROUND_Y, steel, _at(p, (CEIL_Y + GROUND_Y) * 0.5), Basis.IDENTITY, null, 20)


## Dark blue ceiling with big silver ducts, clusters of hanging blue panels and lighting trusses.
func _ceiling() -> void:
	Geo.box(root, _at(c + Vector2(-0.12, -1.25), CEIL_Y + 0.25), Vector3(28.0, 0.5, 30.5), C_CEIL, 64)
	var duct := _m(Color(0.6, 0.62, 0.66), 0.05, 0.9, 0.35)
	var dark := _m(Color(0.08, 0.08, 0.1), 0.0, 0.5, 0.6)
	for k in 3:
		var z := c.y - 7.0 + k * 7.0
		_rod(Vector3(c.x - 14.0, CEIL_Y - 0.7 - k * 0.2, z), Vector3(c.x + 14.0, CEIL_Y - 0.7 - k * 0.2, z), 0.45, duct, null, 14)
	_rod(Vector3(c.x + 3.0, CEIL_Y - 1.4, c.y - 14.0), Vector3(c.x + 3.0, CEIL_Y - 1.4, c.y + 14.0), 0.3, duct, null, 12)
	for k in 4:  # lighting trusses
		var x := c.x - 9.0 + k * 6.0
		_box(Vector3(0.3, 0.3, 24.0), dark, Vector3(x, CEIL_Y - 2.2, c.y))
	var blue := _m(Color(0.12, 0.22, 0.6), 0.5, 0.0, 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for cluster in [c + Vector2(-3.0, -3.0), c + Vector2(3.5, 4.0), c + Vector2(-5.0, 4.5)]:
		for i in 7:
			var p: Vector2 = cluster + Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 1.6))
			var y := CEIL_Y - rng.randf_range(1.0, 2.6)
			_box(Vector3(0.9, 0.9, 0.9), blue, _at(p, y))
			_rod(_at(p, y + 0.45), _at(p, CEIL_Y), 0.01, dark, null, 4)


# ---------------------------------------------------------------- lobby (ground floor)
func _ground_floor() -> void:
	_box(Vector3(28.0, 0.5, 30.5), _carpet_mat(), _at(c + Vector2(-0.12, -1.25), GROUND_Y - 0.25))
	# Outer walls below the upper floor, the upper floor's underside, and soffit downlights.
	_ring_band(outer_apothem - 0.2, GROUND_Y, -SLAB_T, _m(C_PURPLE.darkened(0.15)), true, 48)
	_ring_band(outer_apothem - 0.21, -2.2, -1.7, _m(C_CREAM, 0.1), true, 48)
	var lamp := _m(Color(1.0, 0.92, 0.75), 3.0)
	for i in 16:
		var p := c + _dir(i * 22.5 + 11.0) * ((ATRIUM_R + outer_apothem) * 0.5)
		_cyl(0.12, 0.12, 0.03, lamp, _at(p, -SLAB_T - 0.03))
	# Checkered floor at the foot of the escalators.
	var foot := c + _dir(ESC_TOP_DEG) * ATRIUM_R + _dir(ESC_HEADING_DEG) * (_esc_run() + 1.6)
	_box(Vector3(5.4, 0.02, 4.2), _checker_mat(), _at(foot, GROUND_Y + 0.01), _facing(_dir(ESC_HEADING_DEG)))


## Under the upper level, round the lobby's outer wall: the snack bar with its coffee corner, the
## convenience counter, the arcade and the party rooms; ticket kiosks and queue lines out on the floor.
func _storefronts() -> void:
	var ra := outer_apothem - 0.25
	# Snack bar (west): white sign box, counter with glass cases, glowing menu boards.
	var d := _dir(180.0)
	var p := c + d * ra
	var b := _facing(-d)
	var white := _m(Color(0.95, 0.95, 0.95), 0.4)
	_box(Vector3(7.0, 1.2, 0.5), white, _at(p - d * 0.3, -1.6), b)
	_label("SNACK BAR", _at(p - d * 0.56, -1.6), 150, Color(0.75, 0.08, 0.12), b, 0)
	_box(Vector3(6.5, 1.05, 0.9), _m(Color(0.55, 0.42, 0.32), 0.05), _at(p - d * 1.6, GROUND_Y + 0.52), b)
	_box(Vector3(6.5, 0.04, 1.0), _m(Color(0.85, 0.85, 0.82)), _at(p - d * 1.6, GROUND_Y + 1.07), b)
	_box(Vector3(2.0, 0.5, 0.7), _m(Color(0.7, 0.85, 0.95), 0.4, 0.0, 0.1, 0.45), _at(p - d * 1.6 + _dir(90.0) * 1.8, GROUND_Y + 1.35), b)
	for k in 4:
		var off := _dir(90.0) * (-2.4 + k * 1.6)
		_box(Vector3(1.3, 0.8, 0.05), _m(Color(1.0, 0.95, 0.82), 1.2), _at(p - d * 0.1 + off, -2.9), b)
	# Coffee corner beside it: a green round badge.
	var pc := c + _dir(160.0) * ra
	var bc := _facing(-_dir(160.0))
	_cyl(0.55, 0.55, 0.06, _m(Color(0.0, 0.45, 0.3), 0.8), _at(pc - _dir(160.0) * 0.08, -2.0), bc * Basis(Vector3.RIGHT, PI / 2))
	_label("COFFEE", _at(pc - _dir(160.0) * 0.13, -2.0), 52, Color(1, 1, 1), bc, 0)
	_box(Vector3(2.4, 1.05, 0.8), _m(Color(0.18, 0.13, 0.1)), _at(pc - _dir(160.0) * 1.0, GROUND_Y + 0.52), bc)
	# Convenience counter (north-west): blue LED sign, drink fridges.
	var dn := _dir(235.0)
	var pn := c + dn * ra
	var bn := _facing(-dn)
	_box(Vector3(4.2, 1.4, 0.3), _m(Color(0.1, 0.35, 0.9), 1.4), _at(pn - dn * 0.2, -1.8), bn)
	_label("SNACKS & DRINKS", _at(pn - dn * 0.37, -1.8), 96, Color(1, 1, 1), bn, 0)
	for k in 4:
		var off := _dir(235.0 + 90.0) * (-1.5 + k * 1.0)
		_box(Vector3(0.9, 2.0, 0.6), _m(Color(0.75, 0.9, 1.0), 0.9), _at(pn - dn * 0.4 + off, GROUND_Y + 1.0), bn)
	# Arcade (south-east): a row of cabinets with bright screens and a neon sign.
	var hues := [0.0, 0.12, 0.33, 0.55, 0.75, 0.9]
	for k in 6:
		var a := 70.0 + k * 7.0
		var dk := _dir(a)
		var pk := c + dk * (ra - 0.5)
		var bk := _facing(-dk)
		_box(Vector3(0.8, 1.8, 0.7), _m(Color.from_hsv(hues[k], 0.7, 0.35)), _at(pk, GROUND_Y + 0.9), bk)
		_box(Vector3(0.6, 0.45, 0.04), _m(Color.from_hsv(hues[k], 0.6, 1.0), 2.0), _at(pk - dk * 0.37, GROUND_Y + 1.35), bk)
	var da := _dir(87.0)
	_label("ARCADE", _at(c + da * (ra - 0.05), -1.5), 140, Color(1.0, 0.3, 0.8), _facing(-da), 12)
	# Party rooms (south-west).
	for a: float in [128.0, 140.0]:
		var dp := _dir(a)
		var pp := c + dp * (ra + 0.1)
		var bp := _facing(-dp)
		_box(Vector3(1.6, 2.6, 0.08), _m(Color(0.85, 0.55, 0.15), 0.1), _at(pp, GROUND_Y + 1.3), bp)
		_label("PARTY ROOM", _at(pp - dp * 0.06, GROUND_Y + 2.95), 40, Color(1, 0.9, 0.6), bp)
	# Ticket kiosks, queue posts with belts and wet-floor cones out on the lobby floor.
	for k in 4:
		var a := 200.0 + k * 6.0
		var dk := _dir(a)
		var pk := c + dk * (ATRIUM_R - 1.2)
		var bk := _facing(-dk)
		_box(Vector3(0.7, 1.6, 0.5), _m(Color(0.12, 0.12, 0.16)), _at(pk, GROUND_Y + 0.8), bk)
		_box(Vector3(0.5, 0.4, 0.03), _m(Color(0.3, 0.6, 1.0), 1.6), _at(pk - dk * 0.26, GROUND_Y + 1.25), bk)
	var post := _m(Color(0.1, 0.1, 0.1), 0.0, 0.8, 0.3)
	var belt := _m(Color(0.1, 0.12, 0.35))
	for row in 2:
		var prev := Vector3.ZERO
		for k in 5:
			var pq := c + Vector2(-2.0 + k * 1.2, 4.5 + row * 1.3)
			var v := _at(pq, GROUND_Y)
			_cyl(0.04, 0.04, 1.0, post, v + Vector3(0, 0.5, 0))
			if k > 0:
				_rod(prev + Vector3(0, 0.92, 0), v + Vector3(0, 0.92, 0), 0.025, belt, null, 4)
			prev = v
	var cone := _m(Color(1.0, 0.75, 0.05), 0.2)
	for q in [c + Vector2(2.2, -0.6), c + Vector2(6.5, 4.8), c + Vector2(-3.8, 1.2)]:
		_cyl(0.0, 0.17, 0.6, cone, _at(q, GROUND_Y + 0.3))


## The round soda fountain island: a raised base, red dispenser towers round a central unit, and a
## white canopy ring with red badges.
func _soda_island(p: Vector2) -> void:
	var red := _m(Color(0.78, 0.05, 0.08), 0.3)
	var white := _m(Color(0.95, 0.95, 0.95), 0.25)
	_cyl(2.4, 2.4, 0.12, _m(Color(0.75, 0.75, 0.75)), _at(p, GROUND_Y + 0.06), Basis.IDENTITY, null, 32)
	_cyl(1.1, 1.1, 1.0, _m(Color(0.85, 0.85, 0.85)), _at(p, GROUND_Y + 0.62), Basis.IDENTITY, null, 24)
	for k in 6:
		var a := k * 60.0 + 30.0
		var d := _dir(a)
		var q := p + d * 1.7
		var b := _facing(d)
		_box(Vector3(0.62, 1.9, 0.55), red, _at(q, GROUND_Y + 1.07), b)
		_box(Vector3(0.42, 0.5, 0.03), _m(Color(0.6, 0.85, 1.0), 1.5), _at(q + d * 0.29, GROUND_Y + 1.5), b)
		_box(Vector3(0.48, 0.06, 0.2), _m(Color(0.2, 0.2, 0.2)), _at(q + d * 0.32, GROUND_Y + 0.75), b)
	_cyl(0.15, 0.15, 1.8, white, _at(p, GROUND_Y + 2.0))
	_cyl(2.3, 2.3, 0.7, white, _at(p, GROUND_Y + 3.2), Basis.IDENTITY, null, 32)
	for k in 4:
		var d := _dir(k * 90.0 + 45.0)
		var q := p + d * 2.31
		var b := _facing(d)
		_cyl(0.3, 0.3, 0.04, red, _at(q, GROUND_Y + 3.2), b * Basis(Vector3.RIGHT, PI / 2))
		_label("SODA", _at(q + d * 0.03, GROUND_Y + 3.2), 40, Color(1, 1, 1), b, 0)
	for k in 4:
		var d := _dir(k * 90.0)
		_label("SODA FOUNTAIN", _at(p + d * 2.32, GROUND_Y + 3.25), 48, Color(0.78, 0.05, 0.08), _facing(d), 0)


# ---------------------------------------------------------------- escalators
func _esc_run() -> float:
	return (0.0 - GROUND_Y) / tan(deg_to_rad(ESC_PITCH_DEG))


## Two escalators side by side, from the lobby up to the atrium edge, with glass sides and black
## handrails. Closed for now: a grille and a sign across the top.
func _escalators() -> void:
	var top := c + _dir(ESC_TOP_DEG) * (ATRIUM_R + 0.05)
	var h := _dir(ESC_HEADING_DEG)
	var lat := Vector2(-h.y, h.x)
	var run := _esc_run()
	var rise := -GROUND_Y
	var length := sqrt(run * run + rise * rise)
	var pitch := deg_to_rad(ESC_PITCH_DEG)
	# Basis: -Z down the slope, Y up from the steps.
	var fwd := Vector3(h.x, 0, h.y)
	var slope := (fwd * run + Vector3(0, -rise, 0)).normalized()
	var up := slope.cross(Vector3(lat.x, 0, lat.y)).normalized()
	if up.y < 0.0:
		up = -up
	var x_axis := up.cross(-slope).normalized()
	var basis := Basis(x_axis, up, -slope)
	var steel := _m(Color(0.65, 0.66, 0.7), 0.05, 0.9, 0.3)
	var step_m := _m(Color(0.25, 0.25, 0.27), 0.0, 0.8, 0.4)
	var glass := _m(Color(0.7, 0.85, 0.95), 0.1, 0.0, 0.05, 0.3)
	var rail := _m(Color(0.04, 0.04, 0.04), 0.0, 0.0, 0.4)
	var comb := _m(Color(1.0, 0.8, 0.1), 0.6)
	for side: float in [-0.7, 0.7]:
		var lo := lat * side
		var a := _at(top + lo, 0.0)
		var b := _at(top + lo + h * run, GROUND_Y)
		var mid := (a + b) * 0.5
		_box(Vector3(1.35, 0.7, length), steel, mid - up * 0.45, basis)  # truss
		var n := int(length / 0.42)
		for i in n:  # steps
			var t := (i + 0.5) / n
			var sp := a.lerp(b, t)
			_box(Vector3(1.0, 0.2, 0.4), step_m, sp + up * 0.02 + Vector3(0, 0.08, 0))
			_box(Vector3(1.0, 0.03, 0.03), comb, sp + Vector3(0, 0.19, 0) + Vector3(h.x, 0, h.y) * 0.19)
		for s: float in [-0.6, 0.6]:  # glass sides and handrails
			var off := Vector3(lat.x, 0, lat.y) * s
			_box(Vector3(0.03, 0.9, length), glass, mid + off + up * 0.5, basis)
			_box(Vector3(0.09, 0.07, length + 0.6), rail, mid + off + up * 0.98, basis)
		_box(Vector3(1.3, 0.05, 1.6), steel, _at(top + lo + h * (run + 0.8), GROUND_Y + 0.02), _facing(h))  # bottom plate
	_box(Vector3(0.3, 0.9, length), steel, (_at(top, 0.0) + _at(top + h * run, GROUND_Y)) * 0.5 + up * 0.1, basis)  # divider
	# Closed at the top: a roll-down grille across the landing, and a sign.
	var gb := _facing(-h)
	var g := _at(top - h * 0.05, 0.0)
	var bar := _m(Color(0.55, 0.56, 0.6), 0.1, 0.9, 0.35)
	for k in 15:
		var off := Vector3(lat.x, 0, lat.y) * (-1.45 + k * 0.207)
		_box(Vector3(0.03, 2.3, 0.03), bar, g + off + Vector3(0, 1.15, 0))
	for y: float in [0.4, 1.2, 2.0]:
		_box(Vector3(3.0, 0.05, 0.05), bar, g + Vector3(0, y, 0), gb)
	_box(Vector3(3.2, 0.25, 0.25), _m(Color(0.15, 0.15, 0.17)), g + Vector3(0, 2.4, 0), gb)
	var sign_ := _label("ESCALATOR CLOSED", g + Vector3(0, 1.6, 0) - Vector3(h.x, 0, h.y) * 0.06, 44, Color(1, 0.85, 0.2), gb)
	sign_.outline_size = 10


# ---------------------------------------------------------------- sculptures
## Big original sculptures hanging over the atrium on cables, like the real lobby's: a retro rocket,
## a floating astronaut, a flying caped hero and a robot.
func _sculptures() -> void:
	_rocket(_at(c + Vector2(-2.5, -5.0), 6.8))
	_astronaut(_at(c + Vector2(5.2, -3.0), 5.6))
	_hero(_at(c + Vector2(-5.2, 2.0), 6.6))
	_robot(_at(c + Vector2(3.0, 5.6), 5.4))


func _hang(node: Node3D, points: Array) -> void:
	var cable := _m(Color(0.05, 0.05, 0.05))
	for p in points:
		var w: Vector3 = node.global_transform * p if node.is_inside_tree() else node.transform * p
		_rod(w, Vector3(w.x, CEIL_Y, w.z), 0.012, cable, null, 4)


func _rocket(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(0.0, deg_to_rad(30.0), deg_to_rad(-55.0))  # nose up and away
	root.add_child(n)
	var silver := _m(Color(0.85, 0.86, 0.9), 0.15, 0.9, 0.2)
	var red := _m(Color(0.85, 0.1, 0.08), 0.3, 0.3, 0.4)
	_cyl(0.55, 0.55, 3.2, silver, Vector3.ZERO, Basis.IDENTITY, n, 20)
	_cyl(0.0, 0.55, 1.5, red, Vector3(0, 2.35, 0), Basis.IDENTITY, n, 20)
	_cyl(0.55, 0.35, 0.6, silver, Vector3(0, -1.9, 0), Basis.IDENTITY, n, 20)
	for k in 3:
		var a := k * TAU / 3
		_box(Vector3(0.08, 1.3, 0.9), red, Vector3(cos(a) * 0.75, -1.5, sin(a) * 0.75), Basis(Vector3.UP, -a), n)
	for y: float in [0.6, -0.3]:
		_cyl(0.2, 0.2, 0.08, _m(Color(0.3, 0.7, 1.0), 2.0), Vector3(0, y, 0.54), Basis(Vector3.RIGHT, PI / 2), n)
	var flame := _m(Color(1.0, 0.55, 0.1), 4.0, 0.0, 1.0, 0.8)
	_cyl(0.35, 0.0, 1.6, flame, Vector3(0, -3.0, 0), Basis.IDENTITY, n, 12)
	_cyl(0.2, 0.0, 1.0, _m(Color(1.0, 0.95, 0.6), 5.0), Vector3(0, -2.6, 0), Basis.IDENTITY, n, 10)
	Geo.light(n, Vector3(0, -3.0, 0), Color(1.0, 0.6, 0.2), 1.6, 6.0)
	_hang(n, [Vector3(0, 1.2, 0), Vector3(0, -1.2, 0)])


func _astronaut(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(deg_to_rad(20.0), deg_to_rad(-140.0), deg_to_rad(15.0))
	root.add_child(n)
	var suit := _m(Color(0.92, 0.92, 0.9), 0.15, 0.0, 0.6)
	var trim := _m(Color(0.9, 0.4, 0.1), 0.2)
	_box(Vector3(1.0, 1.2, 0.6), suit, Vector3(0, 0.3, 0), Basis.IDENTITY, n)          # torso
	_box(Vector3(0.9, 1.0, 0.45), suit, Vector3(0, 0.3, -0.5), Basis.IDENTITY, n)      # backpack
	_sphere(0.48, suit, Vector3(0, 1.3, 0), n)                                        # helmet
	_sphere(0.36, _m(Color(0.95, 0.7, 0.2), 0.8, 1.0, 0.1), Vector3(0, 1.3, 0.2), n, 0.8)  # gold visor
	_box(Vector3(1.02, 0.12, 0.62), trim, Vector3(0, -0.2, 0), Basis.IDENTITY, n)      # belt
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * 0.55, 0.75, 0), Vector3(s * 1.2, 0.2, 0.5), 0.17, suit, n)     # arms out
		_sphere(0.17, trim, Vector3(s * 1.25, 0.15, 0.55), n)
		_rod(Vector3(s * 0.28, -0.3, 0), Vector3(s * 0.45, -1.4, 0.3), 0.2, suit, n)    # legs
		_box(Vector3(0.32, 0.25, 0.5), trim, Vector3(s * 0.47, -1.55, 0.4), Basis.IDENTITY, n)
	_hang(n, [Vector3(0, 1.8, 0)])


func _hero(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(deg_to_rad(-70.0), deg_to_rad(50.0), 0.0)  # flying, fist first
	root.add_child(n)
	var suit := _m(Color(0.15, 0.3, 0.75), 0.2, 0.2, 0.5)
	var cape := _m(Color(0.8, 0.08, 0.1), 0.2, 0.0, 0.7)
	var skin := _m(Color(0.85, 0.65, 0.5), 0.1)
	_box(Vector3(0.9, 1.3, 0.5), suit, Vector3(0, 0.2, 0), Basis.IDENTITY, n)
	_sphere(0.3, skin, Vector3(0, 1.15, 0), n)
	_sphere(0.31, _m(Color(0.1, 0.08, 0.06)), Vector3(0, 1.24, -0.04), n, 0.7)  # hair
	_box(Vector3(0.6, 0.35, 0.05), _m(Color(1.0, 0.8, 0.1), 1.0), Vector3(0, 0.45, 0.26), Basis.IDENTITY, n)  # chest emblem
	_rod(Vector3(0.5, 0.75, 0), Vector3(0.6, 2.0, 0.1), 0.15, suit, n)   # arm up, fist forward
	_sphere(0.19, skin, Vector3(0.6, 2.1, 0.1), n)
	_rod(Vector3(-0.5, 0.75, 0), Vector3(-0.7, -0.3, 0.1), 0.15, suit, n)
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * 0.22, -0.4, 0), Vector3(s * 0.3, -1.9, -0.1), 0.18, suit, n)
		_box(Vector3(0.3, 0.45, 0.35), cape, Vector3(s * 0.3, -2.0, -0.1), Basis.IDENTITY, n)  # boots
	_box(Vector3(1.3, 2.8, 0.05), cape, Vector3(0, -0.6, -0.45), Basis(Vector3.RIGHT, -0.35), n)  # cape
	_hang(n, [Vector3(0, 1.0, 0), Vector3(0, -1.5, 0)])


func _robot(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(0.0, deg_to_rad(150.0), deg_to_rad(10.0))
	root.add_child(n)
	var metal := _m(Color(0.55, 0.58, 0.62), 0.1, 0.9, 0.35)
	var dark := _m(Color(0.15, 0.15, 0.17), 0.0, 0.7, 0.4)
	var eye := _m(Color(0.2, 1.0, 0.9), 4.0)
	_box(Vector3(1.4, 1.5, 0.9), metal, Vector3(0, 0.2, 0), Basis.IDENTITY, n)
	_box(Vector3(0.9, 0.5, 0.05), dark, Vector3(0, 0.35, 0.46), Basis.IDENTITY, n)
	for k in 3:
		_box(Vector3(0.12, 0.12, 0.04), _m(Color.from_hsv(k * 0.3, 0.8, 1.0), 2.0), Vector3(-0.25 + k * 0.25, 0.35, 0.49), Basis.IDENTITY, n)
	_box(Vector3(0.9, 0.75, 0.8), metal, Vector3(0, 1.35, 0), Basis.IDENTITY, n)  # head
	for s: float in [-1.0, 1.0]:
		_sphere(0.12, eye, Vector3(s * 0.22, 1.4, 0.4), n)
		_rod(Vector3(s * 0.8, 0.7, 0), Vector3(s * 1.1, -0.4, 0.3), 0.14, dark, n)
		_box(Vector3(0.35, 0.3, 0.35), metal, Vector3(s * 1.12, -0.55, 0.3), Basis.IDENTITY, n)  # claws
		_rod(Vector3(s * 0.35, -0.55, 0), Vector3(s * 0.4, -1.5, 0), 0.16, dark, n)
		_box(Vector3(0.45, 0.3, 0.6), metal, Vector3(s * 0.4, -1.65, 0.05), Basis.IDENTITY, n)
	_rod(Vector3(0, 1.72, 0), Vector3(0, 2.3, 0), 0.03, dark, n)
	_sphere(0.09, _m(Color(1.0, 0.2, 0.1), 4.0), Vector3(0, 2.35, 0), n)
	_hang(n, [Vector3(0, 2.4, 0)])


# ---------------------------------------------------------------- lights
func _lights() -> void:
	# The lobby: warm light over the soda island, the snack bar and the escalator foot.
	Geo.light(root, _at(c + Vector2(4.0, 2.2), GROUND_Y + 4.5), Color(1.0, 0.85, 0.75), 1.4, 9.0)
	Geo.light(root, _at(c + _dir(180.0) * 10.5, GROUND_Y + 3.5), Color(1.0, 0.9, 0.75), 1.2, 8.0)
	Geo.light(root, _at(c + _dir(70.0) * 10.0, GROUND_Y + 3.5), Color(0.9, 0.5, 1.0), 1.0, 8.0)
	Geo.light(root, _at(c + _dir(235.0) * 10.0, GROUND_Y + 3.5), Color(0.6, 0.75, 1.0), 1.0, 8.0)
	Geo.light(root, _at(c + _dir(ESC_TOP_DEG) * 2.0, GROUND_Y + 3.0), Color(1.0, 0.95, 0.85), 1.0, 9.0)
	# The atrium: cool fill from the trusses and warm accents on the sculptures.
	Geo.light(root, Vector3(c.x, CEIL_Y - 2.6, c.y), Color(0.55, 0.65, 1.0), 1.4, 16.0)
	Geo.light(root, Vector3(c.x + 4.0, 8.5, c.y - 3.0), Color(1.0, 0.85, 0.6), 1.0, 8.0)
	Geo.light(root, Vector3(c.x - 4.0, 8.5, c.y + 3.0), Color(1.0, 0.8, 0.6), 1.0, 8.0)
