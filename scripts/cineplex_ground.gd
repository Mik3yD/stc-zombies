extends "res://scripts/cineplex_walkway.gd"
## Stage 2's ground floor, from Mikey's two ground floor maps and his photos (01-32): the lobby
## under the walkway and the open atrium, 5.5 m down (GROUND_Y). A buyable zone, "cineplex_ground":
## the debris at the two escalator tops opens it.
##
## level_builder.gd's _cineplex_ground() builds its walls: the outer wall's lower storey under the
## walkway, and the atrium's far wall with auditoriums 1-6 on raised landings (2, 4 and 6 boarded
## windows zombies break in through), the glass front with its two boarded doors (also windows),
## and the Mall Entrance. This builds the lobby itself: the floor, the concession under its hanging
## menu wall, the soda island, the arcade and vending row under the walkway, the box office by the
## front doors, a movie standee, a giant hanging gorilla, a chrome pillar with ring lights, a water
## station under the stairs, high-top tables and the lights. Names are generic, like the mall's.

const C_STEEL := Color(0.7, 0.71, 0.74)
const C_RED := Color(0.75, 0.08, 0.1)
## Where things stand (world x, z).
const CONCESSION := Vector2(5.5, 63.0)  ## the middle of its counter; it faces west
const SODA_ISLAND := Vector2(6.5, 53.5)
const STANDEE := Vector2(-12.0, 63.5)
const WATER_STATION := Vector2(-11.2, 57.6)
const GORILLA := Vector3(-14.0, 1.2, 59.0)
const RING_PILLAR := Vector2(-10.7, 54.4)  ## one of PILLARS
const HIGH_TOPS := [Vector2(-1.0, 58.5), Vector2(-2.5, 63.0), Vector2(-0.5, 67.5), Vector2(13.0, 69.3), Vector2(15.5, 66.0)]

var box_spots: Array = []  ## Mystery Box spots on the ground floor: [position, facing into the room]


func build_ground(root_node: Node3D, nav_region: Node3D) -> void:
	root = root_node
	nav = nav_region
	var floor_m := _carpet_mat().duplicate() as StandardMaterial3D
	floor_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flat_floor(ground_polygon(), GROUND_Y, floor_m, "GroundFloor")
	_concession(CONCESSION, Vector2(-1, 0))
	_soda_island(SODA_ISLAND)
	_solid_cyl(SODA_ISLAND, 2.0, 2.2)
	_arcade()
	_box_office()
	_glass_front()
	_swirl_wall()
	_standee(STANDEE, Vector2(0.8, -0.6).normalized())
	_water_station(WATER_STATION, Vector2(1, 0))
	_gorilla(GORILLA)
	_ring_lights(RING_PILLAR)
	for p: Vector2 in HIGH_TOPS:
		_high_top(p)
	_ground_lights()
	# The Mystery Box's ground floor spot: against the wall under the walkway, south of the arcade.
	var m := _on_outer(4, 3.3, 0.55)
	box_spots.append([_at(m[0], GROUND_Y), Vector3(m[1].x, 0, m[1].y)])


# ---------------------------------------------------------------- helpers
## Point d along outer wall segment i, extra in front of its inside face, and the way into the room.
func _on_outer(i: int, d: float, extra := 0.0) -> Array:
	return _on_wall(outer[i], outer[i + 1], d, extra, ground_polygon())


## Point d along Walkway.NORTH segment i, extra in front of its inside face, and the way into the room.
## (NORTH runs the other way round the ground floor's outline, so its inside comes from the atrium's.)
func _on_north(i: int, d: float, extra := 0.0) -> Array:
	return _on_wall(NORTH[i], NORTH[i + 1], d, extra, atrium_polygon())


## Point d along the wall from a to b, extra in front of its inside face (poly: an outline that runs
## from a to b), and the way into the room.
func _on_wall(a: Vector2, b: Vector2, d: float, extra: float, poly: PackedVector2Array) -> Array:
	var n := inward(a, b, poly)
	return [a + (b - a).normalized() * d + n * (0.2 + extra), n]


## Solid upright cylinder (collision only), on the navmesh.
func _solid_cyl(p: Vector2, r: float, h: float) -> void:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	body.position = _at(p, GROUND_Y + h * 0.5)
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	nav.add_child(body)


## A visible box that is also solid (on the navmesh).
func _block(size: Vector3, mat: Material, pos: Vector3, basis := Basis.IDENTITY) -> void:
	_box(size, mat, pos, basis)
	_solid(size, pos, basis)


# ---------------------------------------------------------------- concession
## The concession stand (photos 09, 10 and 20): a curved steel counter bulging towards face, with
## tills and a popcorn case, the kitchen block behind it, menu screens over the counter and a big
## menu wall hanging above, and snack racks in front.
func _concession(p: Vector2, face: Vector2) -> void:
	var lat := Vector2(-face.y, face.x)
	var steel := _m(C_STEEL, 0.05, 0.85, 0.3)
	var dark := _m(Color(0.1, 0.1, 0.12))
	var red := _m(C_RED, 0.1)
	var top_m := _m(Color(0.85, 0.85, 0.86), 0.05, 0.3, 0.25)
	# Kitchen block behind the counter: red walls, a door, a steel hood.
	var back := p - face * 3.6
	_block(Vector3(8.4, 3.2, 2.6), red, _at(back, GROUND_Y + 1.6), _facing(face))
	_box(Vector3(1.0, 2.1, 0.06), _m(Color(0.9, 0.9, 0.9)), _at(back + face * 1.31 + lat * 2.6, GROUND_Y + 1.05), _facing(face))
	_box(Vector3(5.0, 0.6, 1.2), steel, _at(back + face * 1.6, GROUND_Y + 2.9), _facing(face))
	# The curved counter: an arc of radius 5 round a point behind it.
	var c0 := p - face * 5.0
	for k in 7:
		var ang := deg_to_rad(-36.0 + k * 12.0)
		var dir := face.rotated(ang)
		var q := c0 + dir * 5.0
		var b := _facing(dir)
		_block(Vector3(1.1, 1.05, 0.7), steel, _at(q, GROUND_Y + 0.525), b)
		_box(Vector3(1.12, 0.05, 0.8), top_m, _at(q, GROUND_Y + 1.07), b)
		_box(Vector3(1.0, 0.3, 0.02), _m(Color(0.95, 0.35, 0.25), 0.8), _at(q + dir * 0.36, GROUND_Y + 0.5), b)
		if k % 2 == 1:  # tills
			_box(Vector3(0.35, 0.28, 0.05), dark, _at(q - dir * 0.1, GROUND_Y + 1.3), b * Basis(Vector3.RIGHT, -0.4))
			_box(Vector3(0.3, 0.22, 0.02), _m(Color(0.3, 0.6, 1.0), 1.5), _at(q - dir * 0.07, GROUND_Y + 1.31), b * Basis(Vector3.RIGHT, -0.4))
	# Popcorn case on the counter's back bench.
	var pc := p - face * 1.6
	_box(Vector3(1.4, 1.1, 0.9), _m(Color(0.95, 0.85, 0.5), 0.2, 0.0, 0.2, 0.55), _at(pc, GROUND_Y + 1.6), _facing(face))
	_box(Vector3(1.3, 0.5, 0.8), _m(Color(1.0, 0.9, 0.4), 0.6), _at(pc, GROUND_Y + 1.3), _facing(face))
	_block(Vector3(3.4, 1.0, 0.7), steel, _at(pc, GROUND_Y + 0.5), _facing(face))
	# Menu screens over the counter, then the big menu wall hanging above (yellow, blue and white).
	for k in 5:
		var q := p - face * 2.0 + lat * ((k - 2) * 1.45)
		var col: Color = [Color(1.0, 0.9, 0.2), Color(0.95, 0.95, 0.9), Color(1.0, 0.9, 0.2), Color(0.2, 0.45, 1.0), Color(0.2, 0.45, 1.0)][k]
		_box(Vector3(1.35, 0.8, 0.08), dark, _at(q, GROUND_Y + 3.75), _facing(face))
		_box(Vector3(1.25, 0.7, 0.02), _m(col, 1.2), _at(q + face * 0.05, GROUND_Y + 3.75), _facing(face))
	_label("SNACKS  ·  COMBOS  ·  DRINKS", _at(p - face * 1.9 + face * 0.1, GROUND_Y + 4.35), 56, Color(1, 1, 1), _facing(face), 0)
	var wall_c := p - face * 2.5
	_box(Vector3(7.6, 3.8, 0.2), dark, _at(wall_c, GROUND_Y + 7.0), _facing(face))
	for row in 3:
		for k in 5:
			var q := wall_c + face * 0.11 + lat * ((k - 2) * 1.45)
			var hue := fmod(0.12 + (row * 5 + k) * 0.17, 1.0)
			_box(Vector3(1.35, 1.1, 0.02), _m(Color.from_hsv(hue, 0.35, 1.0), 1.0), _at(q, GROUND_Y + 5.85 + row * 1.2), _facing(face))
	_hang_points([_at(wall_c + lat * 3.4, GROUND_Y + 8.9), _at(wall_c - lat * 3.4, GROUND_Y + 8.9)])
	# Snack racks in front, at either end of the counter.
	for s: float in [-1.0, 1.0]:
		var r := p + face * 1.6 + lat * (s * 4.2)
		_snack_rack(r, face)


## A wire rack of brightly bagged snacks, about 1.6 m tall.
func _snack_rack(p: Vector2, face: Vector2) -> void:
	var lat := Vector2(-face.y, face.x)
	var wire := _m(Color(0.25, 0.25, 0.27), 0.0, 0.7, 0.4)
	_block(Vector3(1.1, 1.6, 0.6), wire, _at(p, GROUND_Y + 0.8), _facing(face))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(p.x * 31.0 + p.y * 7.0))
	for row in 4:
		for k in 4:
			var q := p + face * 0.31 + lat * ((k - 1.5) * 0.25)
			var hue := rng.randf()
			_box(Vector3(0.2, 0.28, 0.05), _m(Color.from_hsv(hue, 0.85, 0.95), 0.3), _at(q, GROUND_Y + 0.3 + row * 0.38), _facing(face))


## Thin black cables from each point up to the ceiling.
func _hang_points(points: Array) -> void:
	var cable := _m(Color(0.05, 0.05, 0.05))
	for w: Vector3 in points:
		_rod(w, Vector3(w.x, CEIL_Y, w.z), 0.012, cable, null, 4)


# ---------------------------------------------------------------- arcade
## The arcade under the walkway's east end (photos 07 and 08): rows of lit cabinets along the outer
## wall, prize cranes, a glowing sign on the walkway's underside, and a row of vending machines
## along the next wall.
func _arcade() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in [1, 2]:
		var a: Vector2 = outer[i]
		var b: Vector2 = outer[i + 1]
		var len_ := a.distance_to(b)
		var d := 1.3
		while d < len_ - 1.0:
			var m := _on_outer(i, d, 0.45)
			if rng.randf() < 0.25:
				_prize_crane(m[0], m[1], rng.randf())
			else:
				_cabinet(m[0], m[1], rng.randf())
			d += 1.25
	var s := _on_outer(1, 5.0, 0.05)
	var face: Vector2 = s[1]
	_box(Vector3(5.0, 0.9, 0.12), _m(Color(0.05, 0.05, 0.08)), _at(s[0], -1.3), _facing(-face))
	_label("ARCADE", _at(s[0] + face * 0.08, -1.3), 120, Color(1.0, 0.85, 0.1), _facing(face), 0)
	_box(Vector3(5.0, 0.06, 0.06), _m(Color(0.2, 0.9, 1.0), 3.0), _at(s[0] + face * 0.1, -1.82), _facing(-face))
	Geo.light(root, _at(s[0] + face * 3.0, GROUND_Y + 3.5), Color(0.6, 0.4, 1.0), 1.3, 11.0)
	Geo.light(root, _at(_on_outer(2, 3.5, 3.0)[0], GROUND_Y + 3.5), Color(0.3, 0.8, 1.0), 1.0, 9.0)
	# Vending machines.
	for k in 3:
		var m := _on_outer(3, 2.0 + k * 1.1, 0.45)
		var col: Color = [C_RED, Color(0.15, 0.35, 0.8), Color(0.2, 0.2, 0.22)][k]
		var b := _facing(-m[1])
		_block(Vector3(1.0, 1.95, 0.8), _m(col, 0.15), _at(m[0], GROUND_Y + 0.975), b)
		_box(Vector3(0.6, 1.3, 0.02), _m(Color(0.85, 0.95, 1.0), 1.2), _at(m[0] + m[1] * 0.41 - Vector2(-m[1].y, m[1].x) * 0.15, GROUND_Y + 1.15), b)


## An arcade cabinet at p facing face, coloured by hue: body, glowing screen and marquee.
func _cabinet(p: Vector2, face: Vector2, hue: float) -> void:
	var b := _facing(-face)
	_block(Vector3(0.9, 1.9, 0.8), _m(Color.from_hsv(hue, 0.7, 0.45), 0.2), _at(p, GROUND_Y + 0.95), b)
	_box(Vector3(0.7, 0.55, 0.02), _m(Color.from_hsv(fmod(hue + 0.5, 1.0), 0.6, 1.0), 2.0), _at(p + face * 0.41, GROUND_Y + 1.35), b)
	_box(Vector3(0.88, 0.25, 0.02), _m(Color.from_hsv(hue, 0.5, 1.0), 2.5), _at(p + face * 0.41, GROUND_Y + 1.78), b)
	_box(Vector3(0.88, 0.1, 0.35), _m(Color(0.1, 0.1, 0.1)), _at(p + face * 0.5, GROUND_Y + 1.0), b)


## A prize crane: a glass box of soft toys on a lit base.
func _prize_crane(p: Vector2, face: Vector2, hue: float) -> void:
	var b := _facing(-face)
	_block(Vector3(1.0, 0.9, 0.9), _m(Color.from_hsv(hue, 0.6, 0.8), 0.4), _at(p, GROUND_Y + 0.45), b)
	_box(Vector3(0.98, 1.0, 0.88), _m(Color(0.8, 0.9, 1.0), 0.2, 0.0, 0.05, 0.25), _at(p, GROUND_Y + 1.4), b)
	_box(Vector3(1.0, 0.2, 0.9), _m(Color.from_hsv(hue, 0.5, 1.0), 2.0), _at(p, GROUND_Y + 2.0), b)
	for k in 6:
		var off := Vector3((k % 3 - 1) * 0.25, 0, 0.15 if k >= 3 else -0.15)
		_sphere(0.13, _m(Color.from_hsv(fmod(hue + k * 0.15, 1.0), 0.5, 1.0)), _at(p, GROUND_Y + 1.05) + b * off)


# ---------------------------------------------------------------- front of house
## The box office along the wall beside the front doors (photos 01-04): a counter with glass
## windows above it, a lit "TICKETS" sign, and queue posts with red ropes in front.
func _box_office() -> void:
	var seg := 10
	var a: Vector2 = NORTH[seg]
	var b: Vector2 = NORTH[seg + 1]
	var u := (b - a).normalized()
	var m := _on_north(seg, 5.0, 0.55)
	var p: Vector2 = m[0]
	var n: Vector2 = m[1]
	var basis := _facing(-n)
	var wood := _m(Color(0.32, 0.12, 0.26), 0.05)
	_block(Vector3(6.0, 1.15, 0.9), wood, _at(p, GROUND_Y + 0.575), basis)
	_box(Vector3(6.05, 0.06, 1.0), _m(C_GOLD, 0.3, 0.8, 0.3), _at(p, GROUND_Y + 1.18), basis)
	for k in 4:
		var q := p + u * ((k - 1.5) * 1.5) - n * 0.2
		_box(Vector3(1.35, 1.2, 0.03), _m(Color(0.75, 0.9, 1.0), 0.1, 0.0, 0.05, 0.3), _at(q, GROUND_Y + 1.85), basis)
		_box(Vector3(0.05, 1.3, 0.06), _m(C_GOLD, 0.2, 0.8, 0.3), _at(q + u * 0.72, GROUND_Y + 1.85), basis)
	_box(Vector3(6.2, 0.8, 0.15), _m(Color(0.05, 0.04, 0.07)), _at(p - n * 0.3, GROUND_Y + 2.9), basis)
	_label("TICKETS", _at(p - n * 0.2, GROUND_Y + 2.9), 110, Color(1.0, 0.9, 0.6), _facing(n), 0)
	# Queue: two rows of posts with ropes.
	var post := _m(C_STEEL, 0.1, 0.9, 0.25)
	var rope := _m(C_RED, 0.2)
	for row in 2:
		var prev := Vector3.INF
		for k in 5:
			var q := p + n * (2.0 + row * 1.3) + u * ((k - 2) * 1.4)
			var top := _at(q, GROUND_Y + 0.95)
			_cyl(0.03, 0.03, 0.95, post, _at(q, GROUND_Y + 0.475))
			_cyl(0.18, 0.18, 0.04, post, _at(q, GROUND_Y + 0.02))
			if prev != Vector3.INF:
				_rod(prev + Vector3(0, -0.08, 0), top + Vector3(0, -0.08, 0), 0.025, rope)
			prev = top


## The glass front of the building (photos 01 and 02): daylight through tall glass panels with
## steel mullions over the solid (glass-coloured) wall, around the two boarded doors, with the
## cinema's name above.
func _glass_front() -> void:
	var a: Vector2 = NORTH[11]
	var b: Vector2 = NORTH[12]
	var len_ := a.distance_to(b)
	var u := (b - a) / len_
	var n := inward(a, b, atrium_polygon())
	var basis := _facing(-n)
	var glass := _m(Color(0.75, 0.88, 1.0), 0.9, 0.0, 0.1)
	var steel := _m(Color(0.25, 0.27, 0.3), 0.0, 0.8, 0.3)
	var face := n * 0.22
	_box(Vector3(len_ - 0.2, 6.8, 0.02), glass, _at(a + u * len_ * 0.5 + face, GROUND_Y + 2.3 + 3.4), basis)
	var cur := 0.1
	for d: float in [2.4, 6.2, len_ + 0.8 + 0.1]:
		var e := d - 0.8 - 0.1
		if e > cur:
			_box(Vector3(e - cur, 2.3, 0.02), glass, _at(a + u * (cur + e) * 0.5 + face, GROUND_Y + 1.15), basis)
		cur = d + 0.8 + 0.1
	var k := 0.0
	while k <= len_:
		_box(Vector3(0.1, 9.2, 0.08), steel, _at(a + u * k + face * 1.1, GROUND_Y + 4.6), basis)
		k += len_ / 6.0
	_box(Vector3(len_, 0.12, 0.1), steel, _at(a + u * len_ * 0.5 + face * 1.1, GROUND_Y + 2.3), basis)
	_label("CINEMAS", _at(a + u * len_ * 0.5 + n * 0.4, GROUND_Y + 7.6), 160, Color(1.0, 0.85, 0.5), _facing(n), 0)
	Geo.light(root, _at(a + u * len_ * 0.5 + n * 2.0, GROUND_Y + 4.0), Color(0.8, 0.9, 1.0), 1.4, 12.0)


## A cream swirl on the purple far wall behind the concession (photo 10): a wave of short strips.
func _swirl_wall() -> void:
	var m := _m(C_CREAM, 0.15)
	for seg: int in [7, 8]:
		var a: Vector2 = NORTH[seg]
		var b: Vector2 = NORTH[seg + 1]
		var len_ := a.distance_to(b)
		var u := (b - a) / len_
		var n := inward(a, b, atrium_polygon())
		var steps := int(len_ / 0.4)
		for wave in 2:
			for k in steps:
				var t0 := k * len_ / steps
				var t1 := (k + 1) * len_ / steps
				var y0 := GROUND_Y + 5.0 + wave * 1.6 + sin(t0 * 0.7 + wave * 1.3 + seg) * 0.9
				var y1 := GROUND_Y + 5.0 + wave * 1.6 + sin(t1 * 0.7 + wave * 1.3 + seg) * 0.9
				var p0 := _at(a + u * t0 + n * 0.23, y0)
				var p1 := _at(a + u * t1 + n * 0.23, y1)
				_rod(p0, p1, 0.2 - wave * 0.06, m, null, 6)


# ---------------------------------------------------------------- decor
## A big movie standee (photo 15): a steel-masked villain on a throne in a green-lit frame, on a
## stepped gold base, with a "coming soon" line. An original character.
func _standee(p: Vector2, face: Vector2) -> void:
	var lat := Vector2(-face.y, face.x)
	var b := _facing(face)
	var gold := _m(C_GOLD, 0.25, 0.85, 0.3)
	var green := _m(Color(0.15, 0.55, 0.25), 0.6)
	_block(Vector3(4.2, 0.3, 2.2), gold, _at(p, GROUND_Y + 0.15), b)
	_block(Vector3(3.6, 0.3, 1.6), _m(Color(0.1, 0.1, 0.1)), _at(p - face * 0.2, GROUND_Y + 0.45), b)
	_box(Vector3(4.0, 3.6, 0.1), _m(Color(0.04, 0.1, 0.06)), _at(p - face * 0.9, GROUND_Y + 2.4), b)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.7, 3.4, 0.12), green, _at(p - face * 0.8 + lat * (s * 1.7), GROUND_Y + 2.3), b)
	var throne := _m(Color(0.2, 0.22, 0.2), 0.0, 0.6, 0.4)
	_box(Vector3(1.6, 2.4, 0.4), throne, _at(p - face * 0.6, GROUND_Y + 1.8), b)
	_box(Vector3(1.6, 0.4, 1.0), throne, _at(p - face * 0.2, GROUND_Y + 0.8), b)
	var cloak := _m(Color(0.1, 0.3, 0.15), 0.1)
	var metal := _m(Color(0.6, 0.62, 0.66), 0.1, 0.9, 0.3)
	_box(Vector3(0.9, 1.1, 0.5), cloak, _at(p - face * 0.25, GROUND_Y + 1.6), b)
	_sphere(0.24, metal, _at(p - face * 0.2, GROUND_Y + 2.4))
	_box(Vector3(0.5, 0.12, 0.04), _m(Color(0.2, 1.0, 0.4), 2.5), _at(p - face * 0.0, GROUND_Y + 2.42), b)
	for s: float in [-1.0, 1.0]:
		_rod(_at(p - face * 0.2 + lat * (s * 0.4), GROUND_Y + 1.9), _at(p + face * 0.2 + lat * (s * 0.6), GROUND_Y + 1.2), 0.11, metal)
		_rod(_at(p + lat * (s * 0.25), GROUND_Y + 1.0), _at(p + face * 0.35 + lat * (s * 0.3), GROUND_Y + 0.6), 0.13, cloak)
	_label("THE IRON TYRANT", _at(p - face * 0.83, GROUND_Y + 3.9), 64, Color(0.85, 1.0, 0.85), b, 8)
	_label("COMING SOON", _at(p + face * 1.11, GROUND_Y + 0.15), 36, Color(0.95, 0.85, 0.5), b, 0)
	Geo.light(root, _at(p + face * 2.0, GROUND_Y + 3.0), Color(0.4, 1.0, 0.5), 0.9, 6.0)


## A water station: a dark counter with two steel taps (photo 15, under the stairs).
func _water_station(p: Vector2, face: Vector2) -> void:
	var b := _facing(face)
	var lat := Vector2(-face.y, face.x)
	_block(Vector3(1.8, 0.95, 0.7), _m(Color(0.12, 0.12, 0.14)), _at(p, GROUND_Y + 0.475), b)
	var steel := _m(C_STEEL, 0.1, 0.9, 0.25)
	for s: float in [-0.45, 0.45]:
		_cyl(0.06, 0.06, 0.55, steel, _at(p + lat * s, GROUND_Y + 1.22))
		_rod(_at(p + lat * s, GROUND_Y + 1.47), _at(p + lat * s + face * 0.22, GROUND_Y + 1.4), 0.035, steel)
	_box(Vector3(1.0, 0.45, 0.04), _m(Color(0.3, 0.6, 1.0), 1.0), _at(p - face * 0.3, GROUND_Y + 1.8), b)
	_label("WATER", _at(p - face * 0.27, GROUND_Y + 1.8), 40, Color(1, 1, 1), b, 0)


## A giant gorilla hanging from the ceiling (photo 19), gripping a cable and swinging a fist.
func _gorilla(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(0.0, deg_to_rad(40.0), deg_to_rad(12.0))
	root.add_child(n)
	var fur := _m(Color(0.16, 0.14, 0.13), 0.0, 0.0, 0.95)
	var skin := _m(Color(0.3, 0.27, 0.26), 0.0, 0.0, 0.8)
	_sphere(1.1, fur, Vector3(0, 0, 0), n, 1.15)                    # body
	_sphere(0.6, fur, Vector3(0, 1.3, 0.35), n)                     # head
	_sphere(0.36, skin, Vector3(0, 1.2, 0.8), n, 0.8)               # muzzle
	for s: float in [-1.0, 1.0]:
		_sphere(0.09, _m(Color(0.9, 0.7, 0.2), 1.0), Vector3(s * 0.2, 1.45, 0.88), n)  # eyes
		_rod(Vector3(s * 0.25, -0.9, 0), Vector3(s * 0.45, -2.0, 0.3), 0.32, fur, n)  # legs
	_rod(Vector3(0.9, 0.6, 0), Vector3(1.0, 2.7, 0.1), 0.34, fur, n)       # arm up the cable
	_sphere(0.32, skin, Vector3(1.0, 2.8, 0.1), n)
	_rod(Vector3(-0.9, 0.5, 0), Vector3(-2.0, -0.4, 0.9), 0.34, fur, n)   # swinging arm
	_sphere(0.36, skin, Vector3(-2.1, -0.5, 1.0), n)
	_hang(n, [Vector3(1.0, 2.8, 0.1), Vector3(0, 1.8, 0.3)])
	Geo.light(root, pos + Vector3(0, -2.5, 1.5), Color(1.0, 0.8, 0.6), 0.8, 6.0)


## Rings of little lights round a chrome pillar (photo 19), at three heights.
func _ring_lights(p: Vector2) -> void:
	var ring := _m(C_SILVER, 0.1, 0.9, 0.25)
	var bulb := _m(Color(1.0, 0.85, 0.5), 4.0)
	for k in 3:
		var y := GROUND_Y + 2.6 + k * 1.0  # the top ring stays under the walkway
		var r := 1.2 - k * 0.1
		var segs := 16
		for i in segs:
			var a0 := TAU * i / segs
			var a1 := TAU * (i + 1) / segs
			_rod(_at(p + Vector2(cos(a0), sin(a0)) * r, y), _at(p + Vector2(cos(a1), sin(a1)) * r, y), 0.035, ring, null, 6)
			_sphere(0.05, bulb, _at(p + Vector2(cos(a0), sin(a0)) * r, y - 0.06))
		for i in 4:
			var a := TAU * i / 4 + PI / 4
			_rod(_at(p + Vector2(cos(a), sin(a)) * 0.42, y + 0.4), _at(p + Vector2(cos(a), sin(a)) * r, y), 0.02, ring, null, 4)
	Geo.light(root, _at(p, GROUND_Y + 4.0), Color(1.0, 0.85, 0.55), 1.0, 7.0)


## A round high-top table on a steel stem.
func _high_top(p: Vector2) -> void:
	_cyl(0.45, 0.45, 0.05, _m(Color(0.12, 0.1, 0.12)), _at(p, GROUND_Y + 1.05), Basis.IDENTITY, null, 20)
	_cyl(0.05, 0.05, 1.0, _m(C_STEEL, 0.0, 0.9, 0.3), _at(p, GROUND_Y + 0.52))
	_cyl(0.3, 0.3, 0.04, _m(C_STEEL, 0.0, 0.9, 0.3), _at(p, GROUND_Y + 0.02), Basis.IDENTITY, null, 16)
	_solid_cyl(p, 0.45, 1.1)


func _ground_lights() -> void:
	# Under the walkway (warm downlights in its underside).
	for p: Vector2 in [Vector2(29.0, 52.0), Vector2(22.0, 42.5), Vector2(12.0, 38.0), Vector2(2.0, 38.5),
			Vector2(-5.0, 43.0), Vector2(-14.0, 47.5), Vector2(-20.0, 52.0)]:
		_box(Vector3(0.3, 0.02, 0.3), _m(Color(1.0, 0.95, 0.85), 3.0), _at(p, -SLAB_T - 0.01))
		Geo.light(root, _at(p, GROUND_Y + 3.6), Color(1.0, 0.88, 0.75), 1.0, 9.0)
	# The open lobby.
	for p: Vector2 in [Vector2(-6.0, 68.0), Vector2(5.0, 70.0), Vector2(20.0, 66.0), Vector2(-14.0, 63.0),
			Vector2(14.0, 58.0), Vector2(-2.0, 55.0), Vector2(27.0, 64.0)]:
		Geo.light(root, _at(p, GROUND_Y + 4.5), Color(0.95, 0.85, 1.0), 1.1, 12.0)
	Geo.light(root, _at(CONCESSION + Vector2(-2.0, 0.0), GROUND_Y + 3.2), Color(1.0, 0.9, 0.7), 1.3, 8.0)
