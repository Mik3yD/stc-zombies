extends "res://scripts/cineplex_walkway.gd"
## Stage 2's ground floor, from Mikey's ground floor markup and his photos (01-32): the lobby under
## the open atrium, 5.5 m down (GROUND_Y). A buyable zone, "cineplex_ground": the debris at the two
## escalator tops opens it.
##
## level_builder.gd's _cineplex_ground() builds the atrium's far wall (NORTH) with auditoriums 1-6
## off the two raised landings (zombies come out of 1, 3, 4 and 6 and down the steps), the glass
## front with its two boarded doors (zombie windows), and the landings. This builds the lobby
## itself: the floor, the back rooms' walls along the walkway side (LOBBY_SOUTH) and their dark
## roof, the snack bar under the railing, the round concession island (its drinks station's dispensers are all
## four perk machines), the box office by the front doors, the closed Mall Entrance with the power switch
## beside it, Pack-a-Punch, a giant hanging gorilla, a chrome pillar with ring
## lights, a popcorn topping counter by the stairs, the staff alcove under the walkway beside them, high-top tables and the lights. Names are generic.

const C_STEEL := Color(0.7, 0.71, 0.74)
const C_RED := Color(0.75, 0.08, 0.1)
const C_WALL := Color(0.3, 0.12, 0.18)  ## level_builder.gd's C_CINEPLEX_WALL
const C_ALCOVE_WALL := Color(0.93, 0.85, 0.62)  ## the staff alcove's cream walls (Mikey's photo)
const C_STAFF_WALL := Color(0.72, 0.73, 0.74)  ## its grey east wall
const WALL_T := 0.4
const PerkMachine := preload("res://scripts/perk_machine.gd")
## Where things stand (world x, z).
const ISLAND := Vector2(8.5, 53.0)  ## the round concession island's centre
const ISLAND_R := 3.8
## The drinks station on its side facing the escalator and the snack bar (photo: a curved booth
## of soda dispensers under a lit header): BOOTH_MID its middle (degrees, x to z), one dispenser
## every BOOTH_STEP. Every perk machine is one of its dispensers; "" is a plain soda dispenser.
const BOOTH_MID := -34.0
const BOOTH_STEP := 22.0
const BOOTH := ["tough_nut", "rapid_fire", "", "fast_hands", "second_chance"]
const TOPPING_COUNTER := Vector2(-3.6, 54.0)
const GORILLA := Vector3(-14.0, 6.2, 54.9)  ## above landing B's overhang
const RING_PILLAR := Vector2(-10.7, 50.3)  ## one of PILLARS
const HIGH_TOPS := [Vector2(-1.0, 54.4), Vector2(2.5, 58.5), Vector2(-0.5, 62.9), Vector2(12.0, 60.0)]
## Buyables on the far wall: [NORTH segment, distance along it].
const POWER_AT := [1, 1.6]  ## beside the Mall Entrance
const PAP_AT := [9, 1.2]  ## clear of the opened corner (CUT_CORNER)
const BOX_AT := [12, 4.0]
## How high the back rooms' walls go: up to the walkway's underside.
const BACK_TOP := -0.5

var box_spots: Array = []  ## Mystery Box spots on the ground floor: [position, facing into the room]


func build_ground(root_node: Node3D, nav_region: Node3D) -> void:
	root = root_node
	nav = nav_region
	var floor_m := _carpet_mat().duplicate() as StandardMaterial3D
	floor_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flat_floor(ground_polygon(), GROUND_Y, floor_m, "GroundFloor")
	# The landings' floors: zombies only (level_builder.gd builds their steps and the players' wall).
	_flat_floor(landing_polygon(LANDING_A, LANDING_A_FRONT), GROUND_Y + LANDING_H, floor_m, "LandingA", 8)
	_flat_floor(landing_polygon(LANDING_B, LANDING_B_FRONT), GROUND_Y + LANDING_H, floor_m, "LandingB", 8)
	_back_rooms()
	_snack_bar()
	_concession_island()
	_box_office()
	_front_hall()
	_mall_entrance()
	_topping_counter(TOPPING_COUNTER, Vector2(1, 0))
	_alcove()
	_corner_cut(floor_m)
	_cafe()
	_arcade()
	_gorilla(GORILLA)
	_ring_lights(RING_PILLAR)
	for p: Vector2 in HIGH_TOPS:
		_high_top(p)
	_ground_lights()
	var sw := _on_north(POWER_AT[0], POWER_AT[1])
	P.power_switch(nav, _at(sw[0], GROUND_Y), _at(sw[1], 0.0))
	var pap := _on_north(PAP_AT[0], PAP_AT[1])
	P.pack_a_punch(nav, _at(pap[0], GROUND_Y), _at(pap[1], 0.0))
	var m := _on_north(BOX_AT[0], BOX_AT[1], 0.55)
	box_spots.append([_at(m[0], GROUND_Y), _at(m[1], 0.0)])


## The two escalators' footprints (the up one with its stairs), a little wider than they are: the
## back rooms' walls and roof leave them clear.
func escalator_footprints() -> Array:
	return [_footprint(ESC_UP_TOP, ESC_UP_HEADING, -1.6, 2.15), _footprint(ESC_DOWN_TOP, ESC_DOWN_HEADING, 0.2, 1.8)]


func _footprint(top: Vector2, heading: Vector2, lat0: float, lat1: float) -> PackedVector2Array:
	var h := heading.normalized()
	var lat := Vector2(-h.y, h.x)
	var t0 := top - h * 0.5
	var t1 := top + h * (_esc_run() + 1.0)
	return PackedVector2Array([t0 + lat * lat0, t1 + lat * lat0, t1 + lat * lat1, t0 + lat * lat1])


# ---------------------------------------------------------------- helpers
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


# ---------------------------------------------------------------- back rooms
## The lobby's walkway side: purple walls from the floor up to the walkway's underside along
## LOBBY_SOUTH (and under the railing past landing B), stopping under the escalators, and a
## dark roof just under the walkway's level over what lies between them and the railing (the
## kitchen and back rooms), so nobody sees in from above.
func _back_rooms() -> void:
	var feet := escalator_footprints()
	var chain: Array = [NORTH[NORTH.size() - 1]] + LOBBY_SOUTH + [NORTH[0]]
	var lobby := ground_polygon()
	var wall := _m(C_WALL)
	var cream := _m(C_ALCOVE_WALL)
	var grey := _m(C_STAFF_WALL)
	var base := _m(Color(0.08, 0.05, 0.08))
	var cafe_wall := _m(Color(0.22, 0.22, 0.24))
	var arcade_wall := _m(Color(0.07, 0.07, 0.09))
	for i in chain.size() - 1:
		var a: Vector2 = chain[i]
		var b: Vector2 = chain[i + 1]
		var pts: Array = [a, b]
		var k_south := i - 1  # chain[i] is LOBBY_SOUTH[i - 1]
		var wm := wall
		if k_south >= ALCOVE[0] and k_south < ALCOVE[1]:
			wm = grey if k_south == ALCOVE[1] - 1 else cream
		elif k_south >= CAFE[0] and k_south < CAFE[1]:
			wm = cafe_wall
		elif k_south >= ARCADE[0] and k_south < ARCADE[1]:
			wm = arcade_wall
		for k in pts.size() - 1:
			var pieces: Array = [PackedVector2Array([pts[k], pts[k + 1]])]
			for f: PackedVector2Array in feet:
				var kept: Array = []
				for pc: PackedVector2Array in pieces:
					kept.append_array(Geometry2D.clip_polyline_with_polygon(pc, f))
				pieces = kept
			# Where the escalators pass over the wall, it stops just under them (their underside).
			var under: Array = []
			for j in feet.size():
				var top: Vector2 = [ESC_UP_TOP, ESC_DOWN_TOP][j]
				var hd: Vector2 = [ESC_UP_HEADING, ESC_DOWN_HEADING][j].normalized()
				for pc: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([pts[k], pts[k + 1]]), feet[j]):
					var t := maxf((pc[0] - top).dot(hd), (pc[pc.size() - 1] - top).dot(hd))
					under.append([pc, minf(BACK_TOP, -t * tan(deg_to_rad(ESC_PITCH_DEG)) - 0.25)])
			var runs: Array = []
			for pc: PackedVector2Array in pieces:
				runs.append([pc, BACK_TOP])
			for r: Array in runs + under:
				var pc: PackedVector2Array = r[0]
				var p0: Vector2 = pc[0]
				var p1: Vector2 = pc[pc.size() - 1]
				var len_ := p0.distance_to(p1)
				var wh: float = float(r[1]) - GROUND_Y
				if len_ < 0.05 or wh < 0.3:
					continue
				var bs := _facing((p1 - p0).normalized().orthogonal())
				_block(Vector3(len_ + 0.05, wh, WALL_T), wm, _at((p0 + p1) * 0.5, GROUND_Y + wh * 0.5), bs)
				if i > 0:  # not under the railing past landing B
					var n := inward(p0, p1, lobby)
					_box(Vector3(len_, 0.2, 0.04), base, _at((p0 + p1) * 0.5 + n * (WALL_T * 0.5 + 0.02), GROUND_Y + 0.1), bs)
	# The roof: the atrium, less the lobby, the landings and the escalators.
	var cut: Array = [lobby, landing_polygon(LANDING_A, LANDING_A_FRONT), landing_polygon(LANDING_B, LANDING_B_FRONT)] + feet
	var pieces: Array = [atrium_polygon()]
	for c_: PackedVector2Array in cut:
		var kept: Array = []
		for pc: PackedVector2Array in pieces:
			kept.append_array(_outlines(Geometry2D.clip_polygons(pc, c_)))
		pieces = kept
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pc: PackedVector2Array in pieces:
		for i in Geometry2D.triangulate_polygon(pc):
			st.set_normal(Vector3.UP)
			st.add_vertex(_at(pc[i], -SLAB_T - 0.08))
	var m := _m(C_UNDERSIDE, 0.0, 0.0, 0.9).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(st.commit(), m, Vector3.ZERO)


## The outlines among clip results, without any holes (which wind the other way).
func _outlines(polys: Array) -> Array:
	var cw := 0
	for r: PackedVector2Array in polys:
		cw += 1 if Geometry2D.is_polygon_clockwise(r) else 0
	var out: Array = []
	for r: PackedVector2Array in polys:
		if r.size() >= 3 and (cw == 0 or cw == polys.size() or not Geometry2D.is_polygon_clockwise(r)):
			out.append(r)
	return out


## The snack bar's back wall (SNACK_BACK), as a line along LOBBY_SOUTH.
func _snack_back() -> Array:
	return LOBBY_SOUTH.slice(SNACK_BACK[0], SNACK_BACK[1] + 1)


## The line through pts moved off d towards the lobby (corners mitred).
func _off_line(pts: Array, d: float) -> Array:
	var lobby := ground_polygon()
	var ns: Array = []
	for i in pts.size() - 1:
		ns.append(inward(pts[i], pts[i + 1], lobby))
	var out: Array = []
	for i in pts.size():
		var n: Vector2 = ns[mini(i, ns.size() - 1)]
		if i > 0 and i < pts.size() - 1:
			var m: Vector2 = (ns[i - 1] + ns[i]).normalized()
			n = m / m.dot(ns[i])
		out.append(pts[i] + n * d)
	return out


## Point s metres along the line through pts, and the way the line runs there.
func _along(pts: Array, s: float) -> Array:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var l := a.distance_to(b)
		if s <= l or i == pts.size() - 2:
			return [a + (b - a) / l * s, (b - a) / l]
		s -= l
	return [pts[0], Vector2.RIGHT]


func _line_len(pts: Array) -> float:
	var l := 0.0
	for i in pts.size() - 1:
		l += (pts[i] as Vector2).distance_to(pts[i + 1])
	return l


## The way into the lobby from q, square to a line running along u.
func _lobby_side(q: Vector2, u: Vector2) -> Vector2:
	var dir := Vector2(u.y, -u.x)
	return dir if Geometry2D.is_point_in_polygon(q + dir, ground_polygon()) else -dir


# ---------------------------------------------------------------- snack bar
## The snack bar along its back wall under the railing (photos 09, 10 and 20): a steel counter
## with tills, a popcorn case behind it, menu screens and a lit menu board on the wall, end panels
## back to the wall, and snack racks in front at either end.
func _snack_bar() -> void:
	var steel := _m(C_STEEL, 0.05, 0.85, 0.3)
	var dark := _m(Color(0.1, 0.1, 0.12))
	var top_m := CineTex.quartz()
	var back := _snack_back()
	var line := _off_line(back, 1.6)
	var s0 := 0.9
	var s1 := _line_len(line) - 1.8  # clear of the escalator coming down at the east end
	var n := int((s1 - s0) / 1.15)
	var step := (s1 - s0) / n
	for k in n:
		var at: Array = _along(line, s0 + (k + 0.5) * step)
		var q: Vector2 = at[0]
		var dir := _lobby_side(q, at[1])
		var b := _facing(dir)
		_block(Vector3(step + 0.05, 1.05, 0.7), steel, _at(q, GROUND_Y + 0.525), b)
		_box(Vector3(step + 0.07, 0.05, 0.8), top_m, _at(q, GROUND_Y + 1.07), b)
		# A dark band under the top and a black kick at the foot of the stainless front (photo).
		_box(Vector3(step + 0.06, 0.16, 0.02), dark, _at(q + dir * 0.36, GROUND_Y + 0.94), b)
		_box(Vector3(step + 0.06, 0.12, 0.02), dark, _at(q + dir * 0.36, GROUND_Y + 0.06), b)
		if k % 2 == 1:  # tills
			_box(Vector3(0.35, 0.28, 0.05), dark, _at(q - dir * 0.1, GROUND_Y + 1.3), b * Basis(Vector3.RIGHT, -0.4))
			_box(Vector3(0.3, 0.22, 0.02), _m(Color(0.3, 0.6, 1.0), 1.5), _at(q - dir * 0.07, GROUND_Y + 1.31), b * Basis(Vector3.RIGHT, -0.4))
	# End panels from the counter's ends back to the wall, and snack racks in front of them.
	var near_wall := _off_line(back, 0.2)
	for s: float in [s0, s1]:
		var e: Vector2 = _along(line, s)[0]
		var w: Vector2 = _along(near_wall, s)[0]
		var dir := (e - w).normalized()
		_block(Vector3(0.3, 1.05, e.distance_to(w) + 0.35), steel, _at((e + w) * 0.5, GROUND_Y + 0.525), _facing(dir))
		# The east rack stands back along the counter, clear of the way into the cafe.
		var back_off: Vector2 = -(_along(line, s)[1] as Vector2) * (1.4 if s == s1 else 0.0)
		_snack_rack(e + dir * 1.5 + back_off, dir)
	# The popcorn case on the back bench, the menus on the wall, and the sign over them.
	var bench := _off_line(back, 0.65)
	var mid: Array = _along(bench, _line_len(bench) * 0.5)
	var face := _lobby_side(mid[0], mid[1])
	_block(Vector3(3.4, 1.0, 0.6), steel, _at(mid[0], GROUND_Y + 0.5), _facing(face))
	_box(Vector3(1.4, 1.1, 0.5), _m(Color(0.95, 0.85, 0.5), 0.2, 0.0, 0.2, 0.55), _at(mid[0], GROUND_Y + 1.55), _facing(face))
	_box(Vector3(1.3, 0.5, 0.45), _m(Color(1.0, 0.9, 0.4), 0.6), _at(mid[0], GROUND_Y + 1.3), _facing(face))
	var wall := _off_line(back, WALL_T * 0.5 + 0.06)
	var wl := _line_len(wall)
	# The menu screens (photo): three yellow combo boards and two blue menu boards, portrait, in a
	# row on a black bulkhead over the counter.
	for k in 5:
		var at: Array = _along(wall, wl * (k + 1) / 6.0)
		var q: Vector2 = at[0]
		var dir := _lobby_side(q, at[1])
		_box(Vector3(wl / 6.0 + 0.05, 2.3, 0.12), dark, _at(q, GROUND_Y + 3.25), _facing(dir))
		_menu_board(q + dir * 0.07, dir, k)
	# Out off the wall, so the bent back wall does not hide the sign's ends.
	var sign_at: Vector2 = _along(wall, wl * 0.5)[0]
	_label("SNACKS  ·  COMBOS  ·  DRINKS", _at(sign_at + face * 1.4, GROUND_Y + 4.75), 60, Color(1, 1, 1), _facing(face), 0)
	Geo.light(root, _at(mid[0] + face * 3.0, GROUND_Y + 3.4), Color(1.0, 0.9, 0.7), 1.3, 9.0)


## Menu screen k (0-2: yellow combo boards, 3-4: blue menu boards) centred at q, facing dir: a
## glowing panel with a numbered badge, a picture of the combo and a price, or headed lists of
## items and prices with little pictures. Generic prices and names.
func _menu_board(q: Vector2, dir: Vector2, k: int) -> void:
	var b := _facing(dir)
	var lat := Vector2(-dir.y, dir.x)  # to the right as seen from the lobby
	var y := GROUND_Y + 3.25
	var navy := Color(0.05, 0.1, 0.35)
	var w := 1.2
	var h := 2.0
	if k < 3:
		_box(Vector3(w, h, 0.02), _m(Color(1.0, 0.86, 0.12), 0.9), _at(q, y), b)
		_box(Vector3(w, 0.55, 0.021), _m(Color(1.0, 0.97, 0.88), 0.9), _at(q + dir * 0.002, y - h * 0.5 + 0.3), b)
		var badge := q - lat * (w * 0.5 - 0.2) + dir * 0.012
		_cyl(0.13, 0.13, 0.01, _m(Color(1, 1, 1), 0.8), _at(badge, y + h * 0.5 - 0.2), b * Basis(Vector3.RIGHT, PI * 0.5), null, 20)
		_label(str(k + 1), _at(badge + dir * 0.01, y + h * 0.5 - 0.2), 36, navy, b, 0)
		_label(["LARGE COMBO", "FAMILY COMBO", "DUO COMBO"][k], _at(q + lat * 0.14 + dir * 0.012, y + h * 0.5 - 0.17), 13, navy, b, 0)
		_label(["$27.99", "$44.99", "$29.99"][k], _at(q + lat * 0.14 + dir * 0.012, y + h * 0.5 - 0.32), 22, navy, b, 0)
		# The picture: blue popcorn buckets heaped with popcorn, and a drink or two.
		var n_b: int = [1, 2, 1][k]
		for i in n_b:
			var bp: Vector2 = q + lat * ((i - (n_b - 1) * 0.5) * 0.32 - 0.12) + dir * 0.015
			_box(Vector3(0.26, 0.38, 0.01), _m(Color(0.1, 0.25, 0.75), 0.6), _at(bp, y - 0.05), b)
			_box(Vector3(0.22, 0.04, 0.012), _m(Color(1, 1, 1), 0.6), _at(bp, y - 0.02), b)
			for j in 3:
				_cyl(0.07, 0.07, 0.01, _m(Color(1.0, 0.93, 0.7), 0.7), _at(bp + lat * ((j - 1) * 0.08), y + 0.18), b * Basis(Vector3.RIGHT, PI * 0.5), null, 10)
		var cups: int = [1, 2, 2][k]
		for i in cups:
			var cp: Vector2 = q + lat * (0.32 + i * 0.13) + dir * 0.015
			_box(Vector3(0.11, 0.3, 0.01), _m([Color(0.85, 0.1, 0.12), Color(0.2, 0.55, 0.9)][i], 0.6), _at(cp, y - 0.1), b)
		_label("Upgrade to large +$1.99", _at(q + dir * 0.025, y - h * 0.5 + 0.3), 9, navy, b, 0)
	else:
		_box(Vector3(w, h, 0.02), _m(Color(0.08, 0.22, 0.75), 0.9), _at(q, y), b)
		var heads: Array = [["DRINKS", "POPCORN", "CANDY"], ["HOT FOOD", "COFFEE", "SHAKES"]][k - 3]
		for i in 3:
			var hy := y + h * 0.5 - 0.15 - i * 0.62
			_label(heads[i], _at(q - lat * 0.25 + dir * 0.012, hy), 20, Color(1.0, 0.86, 0.2), b, 0)
			for r in 3:
				var row: String = ["SMALL", "REGULAR", "LARGE"][r]
				_label("%s   %d.%02d" % [row, 5 + r * 2 + i, 49], _at(q - lat * 0.25 + dir * 0.012, hy - 0.14 - r * 0.11), 12, Color(1, 1, 1), b, 0)
			# Little pictures on the right: three sizes of cup, bucket or box.
			var col: Color = [Color(0.9, 0.9, 0.95), Color(0.2, 0.5, 1.0), Color(0.95, 0.3, 0.4)][i]
			for r in 3:
				var sz := 0.1 + r * 0.04
				_box(Vector3(sz * 0.7, sz, 0.01), _m(col, 0.6), _at(q + lat * (0.18 + r * 0.12) + dir * 0.015, hy - 0.25 + sz * 0.5), b)
	Geo.light(root, _at(q + dir * 0.6, y), Color(0.8, 0.85, 1.0) if k >= 3 else Color(1.0, 0.9, 0.5), 0.25, 2.5)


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


# ---------------------------------------------------------------- concession island
## The round concession island in the middle of the lobby: a steel ring counter round a cream
## core, the drinks station on its side facing the escalator (_drinks_station), and a lit menu
## ring hanging over it.
func _concession_island() -> void:
	var steel := _m(C_STEEL, 0.05, 0.85, 0.3)
	var cream := _m(C_CREAM, 0.15)
	_cyl(ISLAND_R, ISLAND_R, 1.05, steel, _at(ISLAND, GROUND_Y + 0.525), Basis.IDENTITY, null, 48)
	_cyl(ISLAND_R + 0.08, ISLAND_R + 0.08, 0.06, _m(Color(0.85, 0.85, 0.86), 0.05, 0.3, 0.25), _at(ISLAND, GROUND_Y + 1.08), Basis.IDENTITY, null, 48)
	_cyl(ISLAND_R + 0.01, ISLAND_R + 0.01, 0.25, _m(Color(0.95, 0.35, 0.25), 0.8), _at(ISLAND, GROUND_Y + 0.55), Basis.IDENTITY, null, 48)
	_cyl(1.6, 1.6, 2.4, cream, _at(ISLAND, GROUND_Y + 1.2), Basis.IDENTITY, null, 32)
	_solid_cyl(ISLAND, ISLAND_R, 2.2)
	_drinks_station()
	# The menu ring overhead, with SODA badges.
	var white := _m(Color(0.95, 0.95, 0.95), 0.25)
	_cyl(ISLAND_R - 0.4, ISLAND_R - 0.4, 0.9, white, _at(ISLAND, GROUND_Y + 5.0), Basis.IDENTITY, null, 40)
	for k in 8:
		var d := _dir(k * 45.0 + 22.5)
		var q := ISLAND + d * (ISLAND_R - 0.38)
		var b := _facing(d)
		_box(Vector3(1.5, 0.6, 0.03), _m(Color.from_hsv(fmod(0.08 + k * 0.13, 1.0), 0.45, 1.0), 1.0), _at(q, GROUND_Y + 5.0), b)
		_label("SODA" if k % 2 == 0 else "POPCORN", _at(q + d * 0.03, GROUND_Y + 5.0), 44, Color(0.78, 0.05, 0.08), b, 0)
	var hang: Array = []
	for k in 4:
		hang.append(_at(ISLAND + _dir(k * 90.0) * (ISLAND_R - 0.4), GROUND_Y + 5.45))
	_hang_points(hang)
	Geo.light(root, _at(ISLAND, GROUND_Y + 3.6), Color(1.0, 0.9, 0.75), 1.2, 9.0)


## The drinks station, as in the photo: a curved booth on the island's edge. A light back wall, a
## row of tall dispensers (BOOTH: the perk machines, in their colours, and one plain red one) with
## steel ice bins on top, little counters between them with cups and a round fizz logo, a white
## header overhead with coloured swirls and two lit red round signs, red end posts, a grey tile
## apron in front, downlights, and wet floor signs.
func _drinks_station() -> void:
	var half := BOOTH_STEP * BOOTH.size() * 0.5
	var a0 := BOOTH_MID - half
	var a1 := BOOTH_MID + half
	var r_back := ISLAND_R + 0.02
	var r_front := ISLAND_R + 1.2
	var hdr_lo := GROUND_Y + 3.55
	var hdr_hi := GROUND_Y + 4.3
	var wall := _two_sided(_m(Color(0.86, 0.86, 0.88), 0.08, 0.1, 0.6))
	var white := _two_sided(_m(Color(0.96, 0.96, 0.97), 0.2, 0.0, 0.5))
	var soffit := _two_sided(_m(Color(0.8, 0.8, 0.82), 0.05, 0.0, 0.7))
	var red := _m(Color(0.8, 0.06, 0.08), 0.3, 0.2, 0.4)
	var steel := _m(C_STEEL, 0.05, 0.85, 0.3)
	# Back wall, header (front face, underside, top) and the tile apron.
	_arc_wall(r_back, a0, a1, GROUND_Y, hdr_lo, wall)
	_arc_wall(r_front, a0, a1, hdr_lo, hdr_hi, white)
	_arc_floor(r_back, r_front, a0, a1, hdr_lo, soffit)
	_arc_floor(r_back, r_front, a0, a1, hdr_hi, white)
	_tile_ring(ISLAND_R, 3, 0.7, GROUND_Y + 0.012)
	# Swirls along the header: wavy ribbons in fruit colours.
	var ribbons := [[Color(0.85, 0.12, 0.12), 0.0, 0.16], [Color(0.95, 0.6, 0.1), 1.9, 0.12], [Color(0.25, 0.7, 0.25), 3.6, 0.1], [Color(0.25, 0.45, 0.9), 5.0, 0.09]]
	var seg := 2.0
	var n_seg := int((a1 - a0) / seg)
	for rb: Array in ribbons:
		var m := _m(rb[0], 0.35)
		for k in n_seg:
			var ang := a0 + (k + 0.5) * seg
			var y := (hdr_lo + hdr_hi) * 0.5 + 0.2 * sin(deg_to_rad(ang) * 7.0 + float(rb[1]))
			var d := _dir(ang)
			var tilt := 0.2 * 7.0 * cos(deg_to_rad(ang) * 7.0 + float(rb[1])) * 180.0 / PI / r_front
			_box(Vector3(deg_to_rad(seg) * r_front + 0.01, float(rb[2]) * 0.5, 0.02), m, _at(ISLAND + d * (r_front + 0.02), y), _facing(d) * Basis(Vector3.BACK, deg_to_rad(tilt)))
	# Two lit red round signs on the header.
	for f: float in [0.3, 0.7]:
		var d := _dir(lerpf(a0, a1, f))
		var b := _facing(d)
		_cyl(0.42, 0.42, 0.08, _m(Color(0.9, 0.05, 0.08), 1.4), _at(ISLAND + d * (r_front + 0.06), (hdr_lo + hdr_hi) * 0.5), b * Basis(Vector3.RIGHT, PI * 0.5), null, 32)
		_cyl(0.45, 0.45, 0.06, _m(Color(0.95, 0.95, 0.95), 0.5), _at(ISLAND + d * (r_front + 0.03), (hdr_lo + hdr_hi) * 0.5), b * Basis(Vector3.RIGHT, PI * 0.5), null, 32)
		_label("Fizz\nfountain", _at(ISLAND + d * (r_front + 0.11), (hdr_lo + hdr_hi) * 0.5), 26, Color.WHITE, b, 0)
	# Red end posts, floor to header, closing the booth's sides.
	for ang: float in [a0, a1]:
		var d := _dir(ang)
		var t := Vector2(-d.y, d.x)
		var mid := ISLAND + d * (r_back + r_front) * 0.5
		var b := _facing(t)
		_box(Vector3(r_front - r_back, hdr_hi - GROUND_Y, 0.1), red, _at(mid, (GROUND_Y + hdr_hi) * 0.5), b)
		_solid(Vector3(r_front - r_back, 2.4, 0.1), _at(mid, GROUND_Y + 1.2), b)
	# The dispensers: perk machines, or a plain one, backed onto the wall.
	for i in BOOTH.size():
		var ang := a0 + (i + 0.5) * BOOTH_STEP
		var d := _dir(ang)
		var at := _at(ISLAND + d * (r_back + 0.03), GROUND_Y)
		var id: String = BOOTH[i]
		if id != "":
			P.perk(nav, at, _at(d, 0.0), id)
		else:
			var plain := Node3D.new()
			plain.transform = Transform3D(Basis.looking_at(_at(d, 0.0), Vector3.UP), at)
			nav.add_child(plain)
			PerkMachine.build_dispenser(plain, Color(0.82, 0.07, 0.09), _m(Color(0.45, 0.75, 1.0), 1.6))
		# A downlight over each one, set in the header's underside.
		_cyl(0.09, 0.09, 0.02, _m(Color(1.0, 0.95, 0.85), 3.0), _at(ISLAND + d * (r_back + 0.75), hdr_lo - 0.01), Basis.IDENTITY, null, 12)
	# Little counters between the dispensers: steel top, white front with a round fizz logo, cups on
	# a shelf and a menu poster above.
	var cup := _m(Color(0.97, 0.97, 0.97), 0.1)
	for i in BOOTH.size() - 1:
		var ang := a0 + (i + 1) * BOOTH_STEP
		var d := _dir(ang)
		var b := _facing(d)
		var q := ISLAND + d * (r_back + 0.3)
		_block(Vector3(0.62, 0.9, 0.5), _m(Color(0.93, 0.93, 0.94), 0.05), _at(q, GROUND_Y + 0.45), b)
		_box(Vector3(0.66, 0.04, 0.54), steel, _at(q, GROUND_Y + 0.92), b)
		for k in 3:
			_cyl(0.17 - k * 0.04, 0.17 - k * 0.04, 0.012, _m(Color.from_hsv(0.0 + k * 0.28, 0.75, 0.95), 0.4), _at(q + d * (0.255 + k * 0.004), GROUND_Y + 0.5), b * Basis(Vector3.RIGHT, PI * 0.5), null, 20)
		_box(Vector3(0.6, 0.03, 0.22), steel, _at(ISLAND + d * (r_back + 0.13), GROUND_Y + 1.45), b)
		for k in 4:
			var cp := ISLAND + d * (r_back + 0.13) + Vector2(-d.y, d.x) * (-0.21 + k * 0.14)
			_cyl(0.045, 0.035, 0.24, cup, _at(cp, GROUND_Y + 1.59), Basis.IDENTITY, null, 10)
		_box(Vector3(0.5, 0.62, 0.02), _m(Color(0.98, 0.92, 0.9), 0.3), _at(ISLAND + d * (r_back + 0.02), GROUND_Y + 2.25), b)
		for k in 6:
			var c := Color.from_hsv(fmod(0.95 + k * 0.07, 1.0), 0.7, 0.9)
			_box(Vector3(0.1, 0.1, 0.01), _m(c, 0.4), _at(ISLAND + d * (r_back + 0.035) + Vector2(-d.y, d.x) * (-0.13 + (k % 3) * 0.13), GROUND_Y + 2.35 - floorf(k / 3.0) * 0.17), b)
	# Light down on the station, and the wet floor signs: one at each end, and three round the
	# plain soda dispenser (in front and either side of it), clear of the perk machines.
	Geo.light(root, _at(ISLAND + _dir(BOOTH_MID) * (r_back + 1.0), hdr_lo - 0.3), Color(1.0, 0.95, 0.88), 1.4, 5.5)
	for f: float in [-0.08, 1.08]:
		var d := _dir(lerpf(a0, a1, f))
		_wet_floor_sign(ISLAND + d * (ISLAND_R + 1.85), d)
	var plain_ang := a0 + (BOOTH.find("") + 0.5) * BOOTH_STEP
	for c: Array in [[0.0, 1.25], [-BOOTH_STEP * 0.5, 0.95], [BOOTH_STEP * 0.5, 0.95]]:
		var d := _dir(plain_ang + float(c[0]))
		_wet_floor_sign(ISLAND + d * (r_back + float(c[1])), d)


## A yellow wet floor sign: a tall four-sided cone with WET FLOOR on the side facing face.
func _wet_floor_sign(p: Vector2, face: Vector2) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.2
	cm.height = 0.66
	cm.radial_segments = 4
	cm.rings = 1
	var b := _facing(face) * Basis(Vector3.UP, PI * 0.25)
	_mesh(cm, _m(Color(0.98, 0.8, 0.05), 0.15), _at(p, GROUND_Y + 0.33), b)
	_label("WET\nFLOOR", _at(p + face * 0.115, GROUND_Y + 0.38), 14, Color(0.05, 0.05, 0.05), _facing(face) * Basis(Vector3.RIGHT, deg_to_rad(-14.0)), 0)


## A material that shows from both sides.
func _two_sided(m: StandardMaterial3D) -> StandardMaterial3D:
	var d := m.duplicate() as StandardMaterial3D
	d.cull_mode = BaseMaterial3D.CULL_DISABLED
	return d


## A curved wall round ISLAND at radius r, from angle a0 to a1 (degrees, x to z), y0 up to y1.
func _arc_wall(r: float, a0: float, a1: float, y0: float, y1: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(2, int((a1 - a0) / 3.0))
	for k in n:
		var da := _dir(lerpf(a0, a1, float(k) / n))
		var db := _dir(lerpf(a0, a1, float(k + 1) / n))
		var pa := ISLAND + da * r
		var pb := ISLAND + db * r
		var nrm := _at((da + db).normalized(), 0.0)
		for v: Vector3 in [_at(pa, y0), _at(pa, y1), _at(pb, y1), _at(pa, y0), _at(pb, y1), _at(pb, y0)]:
			st.set_normal(nrm)
			st.add_vertex(v)
	_mesh(st.commit(), mat, Vector3.ZERO)


## A flat curved band round ISLAND from radius r0 to r1, from angle a0 to a1 (degrees), at height y.
## The glossy tile ring all round the island (photos): rows of tiles row_w deep from radius r0,
## about as long as they are deep, light and dark grey alternating, in thin dark grout, with a
## steel edge strip round the outside.
func _tile_ring(r0: float, rows: int, row_w: float, y: float) -> void:
	var tiles := [_two_sided(_m(Color(0.6, 0.6, 0.62), 0.0, 0.0, 0.2)), _two_sided(_m(Color(0.29, 0.29, 0.31), 0.0, 0.0, 0.2))]
	var grout := _m(Color(0.12, 0.12, 0.13))
	var sts := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	for st: SurfaceTool in sts:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := 0.012  # half the grout's width
	for row in rows:
		var ra := r0 + row * row_w
		var rb := ra + row_w
		var n := int(round(TAU * (ra + rb) * 0.5 / row_w))
		var step := 360.0 / n
		for k in n:
			var a0 := k * step + (step * 0.5 if row % 2 == 1 else 0.0)
			var gd := rad_to_deg(g / ra)
			_ring_quad(sts[(k + row) % 2], ra + g, rb - g, a0 + gd, a0 + step - gd, y)
			_ring_quad(sts[2], ra, rb, a0 - gd, a0 + gd, y + 0.001)
		_ring_quad(sts[2], rb - g, rb + g, 0.0, 360.0, y + 0.001)
	for i in 3:
		_mesh(sts[i].commit(), tiles[i] if i < 2 else grout, Vector3.ZERO)
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var re := r0 + rows * row_w
	_ring_quad(edge, re, re + 0.06, 0.0, 360.0, y + 0.002)
	_mesh(edge.commit(), _m(Color(0.7, 0.71, 0.74), 0.0, 0.7, 0.3), Vector3.ZERO)


## A piece of ring round the island from radius r0 to r1 and angle a0 to a1 (degrees), at y.
func _ring_quad(st: SurfaceTool, r0: float, r1: float, a0: float, a1: float, y: float) -> void:
	var n := maxi(1, int((a1 - a0) / 4.0))
	for k in n:
		var da := _dir(lerpf(a0, a1, float(k) / n))
		var db := _dir(lerpf(a0, a1, float(k + 1) / n))
		for v: Vector2 in [ISLAND + da * r0, ISLAND + da * r1, ISLAND + db * r1, ISLAND + da * r0, ISLAND + db * r1, ISLAND + db * r0]:
			st.set_normal(Vector3.UP)
			st.add_vertex(_at(v, y))


func _arc_floor(r0: float, r1: float, a0: float, a1: float, y: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(2, int((a1 - a0) / 3.0))
	for k in n:
		var da := _dir(lerpf(a0, a1, float(k) / n))
		var db := _dir(lerpf(a0, a1, float(k + 1) / n))
		for v: Vector2 in [ISLAND + da * r0, ISLAND + da * r1, ISLAND + db * r1, ISLAND + da * r0, ISLAND + db * r1, ISLAND + db * r0]:
			st.set_normal(Vector3.UP)
			st.add_vertex(_at(v, y))
	_mesh(st.commit(), mat, Vector3.ZERO)


# ---------------------------------------------------------------- mall entrance
## The Mall Entrance in the far wall's east end, closed for now (the mall comes later): a steel
## roller shutter under a lit sign.
func _mall_entrance() -> void:
	var m := _on_north(MALL_SEG, MALL_D, 0.02)
	var p: Vector2 = m[0]
	var n: Vector2 = m[1]
	var b := _facing(-n)
	var u := Vector2(-n.y, n.x)
	var shutter := _m(Color(0.55, 0.56, 0.58), 0.0, 0.7, 0.45)
	_box(Vector3(3.2, 3.5, 0.06), _m(Color(0.1, 0.1, 0.11)), _at(p, GROUND_Y + 1.75), b)
	for k in 16:
		_box(Vector3(3.0, 0.2, 0.05), shutter, _at(p + n * 0.05, GROUND_Y + 0.12 + k * 0.215), b)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.12, 3.6, 0.15), _m(Color(0.3, 0.3, 0.32), 0.0, 0.8, 0.3), _at(p + u * (s * 1.56) + n * 0.06, GROUND_Y + 1.8), b)
	_box(Vector3(3.4, 0.45, 0.35), _m(Color(0.3, 0.3, 0.32), 0.0, 0.8, 0.3), _at(p + n * 0.15, GROUND_Y + 3.75), b)
	_box(Vector3(3.6, 0.7, 0.12), _m(Color(0.05, 0.04, 0.07)), _at(p + n * 0.1, GROUND_Y + 4.5), b)
	_label("MALL", _at(p + n * 0.17, GROUND_Y + 4.5), 90, Color(0.75, 0.9, 1.0), _facing(n), 0)
	_label("CLOSED", _at(p + n * 0.1, GROUND_Y + 1.8), 56, Color(0.95, 0.2, 0.15), _facing(n), 6)


# ---------------------------------------------------------------- front of house
## The box office on the front hall's side wall opposite segment 10 (NORTH segment 12), towards the lobby end (photos
## 01-04): a counter with glass windows above it, a lit "TICKETS" sign, and queue posts with red
## ropes in front.
func _box_office() -> void:
	var seg := 12
	var a: Vector2 = NORTH[seg]
	var b: Vector2 = NORTH[seg + 1]
	var u := (b - a).normalized()
	# On the hall's side (HALL_WEST), past landing B's corner where it stands free.
	var m := _on_wall(HALL_WEST[0], HALL_WEST[1], 7.9, 0.55, atrium_polygon())  # 7.9 m back from the glass front: its far end at the wall's free end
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


## The front hall, from Mikey's photo looking down it to the glass front: the hall's three walls
## (NORTH segments 10, 11 and 12) as frames to place things in, then each part.
var _hall := {}


func _front_hall() -> void:
	var apoly := atrium_polygon()
	for k: int in [10, 11, 12]:
		var a: Vector2 = NORTH[k]
		var b: Vector2 = NORTH[k + 1]
		_hall[k] = [a, (b - a).normalized(), inward(a, b, apoly), a.distance_to(b)]
	_glass_front()
	_wave_wall()
	_film_strips()
	_guest_services()
	_drum_pillar()
	_ticket_podiums()
	_hall_ceiling()


## A point on hall wall k (10: left, looking from the lobby to the glass; 11: the glass front, from
## its left end; 12: right, from the glass end), t along it and off in front of it.
func _hp(k: int, t: float, off := 0.0) -> Vector2:
	var w: Array = _hall[k]
	return w[0] + w[1] * t + w[2] * off


## The glass front (Mikey's photo): glass doors in steel frames below (round the two boarded
## doorways zombies break in by), a deep dark soffit with downlights over them, a dark band, and
## above it four tall bays of window grid in thick silver mullions, daylight through them.
func _glass_front() -> void:
	var w: Array = _hall[11]
	var len_: float = w[3]
	var u: Vector2 = w[1]
	var n: Vector2 = w[2]
	var basis := _facing(-n)
	var day := _m(Color(0.85, 0.93, 1.0), 1.4, 0.0, 0.1)
	var door_glass := _m(Color(0.62, 0.74, 0.82), 0.5, 0.0, 0.1)
	var frame := _m(Color(0.6, 0.62, 0.66), 0.03, 0.7, 0.35)
	var dark := _m(Color(0.17, 0.1, 0.17), 0.0, 0.0, 0.8)
	var face := 0.22
	var mid := len_ * 0.5
	# Doors: glass panes in steel frames, a transom, round the doorways.
	var cur := 0.1
	for d: float in [2.4, 6.2, len_ + 0.8 + 0.1]:
		var e := d - 0.8 - 0.1
		if e > cur:
			_box(Vector3(e - cur, 3.3, 0.02), door_glass, _at(_hp(11, (cur + e) * 0.5, face), GROUND_Y + 1.65), basis)
		cur = d + 0.8 + 0.1
	_box(Vector3(len_, 1.1, 0.02), door_glass, _at(_hp(11, mid, face), GROUND_Y + 2.85), basis)
	var k := 0.0
	while k <= len_ + 0.01:
		_box(Vector3(0.09, 3.4, 0.12), frame, _at(_hp(11, k, face + 0.05), GROUND_Y + 1.7), basis)
		k += len_ / 8.0
	for y: float in [0.05, 2.3, 3.35]:
		_box(Vector3(len_, 0.1, 0.12), frame, _at(_hp(11, mid, face + 0.05), GROUND_Y + y), basis)
	# Soffit over the doors, with downlights, and the dark band above it.
	_box(Vector3(len_, 0.5, 2.2), dark, _at(_hp(11, mid, face + 1.1), GROUND_Y + 3.9), basis)
	for t in 4:
		var q := _hp(11, len_ * (t + 0.5) / 4.0, face + 1.2)
		_cyl(0.1, 0.1, 0.02, _m(Color(1.0, 0.92, 0.75), 3.0), _at(q, GROUND_Y + 3.64), Basis.IDENTITY, null, 10)
	_box(Vector3(len_, 1.6, 0.06), dark, _at(_hp(11, mid, face + 0.02), GROUND_Y + 4.9), basis)
	# Window grid: four tall bays.
	var y0 := 5.7
	var y1 := 14.2
	_box(Vector3(len_, y1 - y0, 0.02), day, _at(_hp(11, mid, face), GROUND_Y + (y0 + y1) * 0.5), basis)
	var bays := 4
	for b in bays + 1:
		var t := 0.15 + (len_ - 0.3) * b / bays
		_box(Vector3(0.32, y1 - y0 + 0.3, 0.3), frame, _at(_hp(11, t, face + 0.15), GROUND_Y + (y0 + y1) * 0.5), basis)
		if b < bays:
			var tm := 0.15 + (len_ - 0.3) * (b + 0.5) / bays
			_box(Vector3(0.06, y1 - y0, 0.08), frame, _at(_hp(11, tm, face + 0.05), GROUND_Y + (y0 + y1) * 0.5), basis)
	var rows := 8
	for r in rows + 1:
		_box(Vector3(len_, 0.07 if r % rows != 0 else 0.25, 0.1), frame, _at(_hp(11, mid, face + 0.06), GROUND_Y + y0 + (y1 - y0) * r / rows), basis)
	_box(Vector3(len_, CEIL_Y - GROUND_Y - y1, 0.06), dark, _at(_hp(11, mid, face + 0.02), (GROUND_Y + y1 + CEIL_Y) * 0.5), basis)
	Geo.light(root, _at(_hp(11, mid, 3.0), GROUND_Y + 8.0), Color(0.85, 0.92, 1.0), 2.0, 16.0)
	Geo.light(root, _at(_hp(11, mid, 1.6), GROUND_Y + 3.2), Color(1.0, 0.9, 0.75), 0.8, 6.0)
	# Daylight from the glass spilling across the hall floor: an additive cool wash fading out
	# from the doors.
	var day_g := Gradient.new()
	day_g.set_color(0, Color(0.32, 0.36, 0.42))
	day_g.set_color(1, Color(0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = day_g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	var wash := StandardMaterial3D.new()
	wash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wash.albedo_texture = gt
	var wq := PlaneMesh.new()
	wq.size = Vector2(len_ + 1.0, 7.0)
	_mesh(wq, wash, _at(_hp(11, mid, 3.5), GROUND_Y + 0.02), _facing(-n))
	# Dark tile floor inside the doors.
	var tile := _m(Color(0.17, 0.17, 0.19), 0.0, 0.2, 0.35)
	var pts := [_hp(11, 0.0, 0.0), _hp(11, len_, 0.0), _hp(11, len_, 3.4), _hp(11, 0.0, 3.4)]
	_quad([_at(pts[0], GROUND_Y + 0.012), _at(pts[3], GROUND_Y + 0.012), _at(pts[2], GROUND_Y + 0.012), _at(pts[1], GROUND_Y + 0.012)], tile)
	for g in 8:
		var t := len_ * (g + 1) / 9.0
		_quad([_at(_hp(11, t - 0.01, 0.0), GROUND_Y + 0.015), _at(_hp(11, t - 0.01, 3.4), GROUND_Y + 0.015), _at(_hp(11, t + 0.01, 3.4), GROUND_Y + 0.015), _at(_hp(11, t + 0.01, 0.0), GROUND_Y + 0.015)], _m(Color(0.1, 0.1, 0.11)))


## The left wall's big cream and purple waves (Mikey's photo), from above the guest services
## overhang to the ceiling: cream bands with wavy edges over the purple wall.
func _wave_wall() -> void:
	var len_: float = _hall[10][3]
	var cream := _m(C_ALCOVE_WALL, 0.1, 0.0, 0.8).duplicate() as StandardMaterial3D
	cream.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bands := [
		[func(t: float) -> float: return 6.4 + 1.3 * sin(t * 0.42 + 0.3), func(t: float) -> float: return 10.8 + 1.6 * sin(t * 0.36 + 2.2)],
		[func(t: float) -> float: return 12.6 + 1.0 * sin(t * 0.5 + 1.0), func(t: float) -> float: return CEIL_Y - GROUND_Y],
	]
	var steps := int(len_ / 0.35)
	for band: Array in bands:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in steps:
			var t0 := len_ * k / steps
			var t1 := len_ * (k + 1) / steps
			var a0 := _at(_hp(10, t0, 0.22), GROUND_Y + band[0].call(t0))
			var a1 := _at(_hp(10, t1, 0.22), GROUND_Y + band[0].call(t1))
			var b0 := _at(_hp(10, t0, 0.22), GROUND_Y + band[1].call(t0))
			var b1 := _at(_hp(10, t1, 0.22), GROUND_Y + band[1].call(t1))
			for v: Vector3 in [a0, b0, b1, a0, b1, a1]:
				st.set_normal(Vector3(_hall[10][2].x, 0, _hall[10][2].y))
				st.add_vertex(v)
		_mesh(st.commit(), cream, Vector3.ZERO)
	# A wall light, as in the photo.
	var q := _hp(10, len_ - 3.0, 0.3)
	_box(Vector3(0.5, 0.06, 0.3), _m(Color(1.0, 0.95, 0.85), 3.0), _at(q, GROUND_Y + 9.0), _facing(-_hall[10][2]))
	Geo.light(root, _at(_hp(10, len_ - 3.0, 1.0), GROUND_Y + 8.5), Color(1.0, 0.9, 0.7), 1.0, 7.0)


## Two gold film strips hung on wires along the left wall (Mikey's photo): ladders of two rails
## and rungs with sprocket holes, one sweeping down the wall in a long curve, one shorter and low.
func _film_strips() -> void:
	var gold := _m(Color(0.78, 0.68, 0.42), 0.1, 0.7, 0.35)
	var len_: float = _hall[10][3]
	var nn: Vector2 = _hall[10][2]
	# [t from, t to, height from, height to, how far out at the ends, how far out in the middle, width]
	for strip: Array in [[1.0, len_ - 1.5, 13.8, 6.8, 0.5, 1.9, 1.3], [len_ - 9.0, len_ - 3.2, 6.0, 6.8, 0.4, 1.1, 1.0]]:
		var segs := 28
		var prev: Array = []
		for k in segs + 1:
			var f := float(k) / segs
			var t: float = lerpf(strip[0], strip[1], f)
			var y: float = lerpf(strip[2], strip[3], f) + sin(f * PI) * 0.8
			var off: float = strip[4] + (strip[5] - strip[4]) * sin(f * PI)
			var c := _at(_hp(10, t, off), GROUND_Y + y)
			# The strip's width runs up and out from the wall, tilted.
			var wv: Vector3 = (Vector3(0, 0.75, 0) + Vector3(nn.x, 0, nn.y) * 0.66).normalized() * (strip[6] * 0.5)
			var r0 := c - wv
			var r1 := c + wv
			if not prev.is_empty():
				_rod(prev[0], r0, 0.045, gold, null, 6)
				_rod(prev[1], r1, 0.045, gold, null, 6)
			_rod(r0, r1, 0.025, gold, null, 5)
			prev = [r0, r1]
			if k % 7 == 3:
				_rod(c, Vector3(c.x, CEIL_Y - 0.3, c.z), 0.01, _m(Color(0.2, 0.2, 0.22)), null, 4)


## The guest services corner at the glass end of the left wall (Mikey's photo): a dark purple
## overhang with a curved front edge, a silver pillar under its front, a blue back wall with notice
## boards, and a low dark counter.
func _guest_services() -> void:
	var len_: float = _hall[10][3]
	var dark := _m(Color(0.16, 0.08, 0.16), 0.0, 0.0, 0.8)
	var t0 := len_ - 6.6
	# The overhang: its plan from the wall at t0, curving out to 3.8 m at the glass.
	var plan := PackedVector2Array()
	plan.append(_hp(10, t0, 0.2))
	for k in 9:
		var f := float(k) / 8.0
		plan.append(_hp(10, lerpf(t0, len_ - 0.2, f), 0.2 + 3.6 * sin(f * PI * 0.5)))
	plan.append(_hp(10, len_ - 0.2, 0.2))
	_prism(plan, GROUND_Y + 4.0, GROUND_Y + 4.9, dark)
	for k in 3:
		var q := _hp(10, len_ - 1.2 - k * 1.5, 1.5)
		_cyl(0.1, 0.1, 0.02, _m(Color(1.0, 0.85, 0.55), 3.0), _at(q, GROUND_Y + 3.99), Basis.IDENTITY, null, 10)
	Geo.light(root, _at(_hp(10, len_ - 2.5, 1.6), GROUND_Y + 3.4), Color(1.0, 0.85, 0.6), 0.9, 6.0)
	# The silver pillar under its front, with a round plate at its head.
	var pp := _hp(10, len_ - 3.0, 3.3)
	var silver := _m(C_SILVER, 0.08, 0.7, 0.25)
	_cyl(0.28, 0.28, 4.0, silver, _at(pp, GROUND_Y + 2.0), Basis.IDENTITY, null, 20)
	_cyl(0.9, 0.9, 0.06, silver, _at(pp, GROUND_Y + 4.02), Basis.IDENTITY, null, 24)
	_solid_cyl(pp, 0.3, 3.0)
	# Blue back wall with notice boards, and the counter.
	var b := _facing(_hall[10][2])
	var blue := _m(Color(0.17, 0.2, 0.4), 0.05, 0.1, 0.7)
	_box(Vector3(4.4, 3.8, 0.04), blue, _at(_hp(10, len_ - 3.2, 0.23), GROUND_Y + 1.95), b)
	for k in 4:
		var q := _hp(10, len_ - 5.0 + k * 0.6, 0.27)
		_box(Vector3(0.45, 0.6, 0.02), _m(Color(0.92, 0.9, 0.85), 0.2), _at(q, GROUND_Y + 1.9 + (k % 2) * 0.3), b)
	_box(Vector3(1.4, 0.9, 0.02), _m(Color(0.1, 0.2, 0.5), 0.4), _at(_hp(10, len_ - 2.4, 0.27), GROUND_Y + 1.8), b)
	_label("GUEST\nSERVICES", _at(_hp(10, len_ - 2.4, 0.29), GROUND_Y + 1.8), 34, Color(0.9, 0.95, 1.0), b, 0)
	var counter := _m(Color(0.14, 0.14, 0.16), 0.0, 0.3, 0.5)
	_block(Vector3(3.0, 1.0, 0.7), counter, _at(_hp(10, len_ - 4.6, 1.0), GROUND_Y + 0.5), b)
	_box(Vector3(3.1, 0.05, 0.8), _m(C_STEEL, 0.05, 0.85, 0.3), _at(_hp(10, len_ - 4.6, 1.0), GROUND_Y + 1.02), b)
	_box(Vector3(0.4, 0.28, 0.04), _m(Color(0.2, 0.6, 1.0), 1.2), _at(_hp(10, len_ - 4.0, 0.85), GROUND_Y + 1.2), b)


## A flat slab over the floor plan poly from y0 to y1 (looks only): top, bottom and sides.
func _prism(poly: PackedVector2Array, y0: float, y1: float, mat: StandardMaterial3D) -> void:
	var m := mat.duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: float in [y0, y1]:
		for i in Geometry2D.triangulate_polygon(poly):
			st.set_normal(Vector3.UP if y == y1 else Vector3.DOWN)
			st.add_vertex(_at(poly[i], y))
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var nrm := Vector3(b.y - a.y, 0, a.x - b.x).normalized()
		for v: Vector3 in [_at(a, y0), _at(b, y0), _at(b, y1), _at(a, y0), _at(b, y1), _at(a, y1)]:
			st.set_normal(nrm)
			st.add_vertex(v)
	_mesh(st.commit(), m, Vector3.ZERO)


## The big round pillar on the right (Mikey's photo): a grey column up into a huge dark purple drum,
## its underside a cone, and a thin silver pillar by the glass.
func _drum_pillar() -> void:
	var p := _hp(12, 4.2, 1.1)
	var grey := _m(Color(0.55, 0.55, 0.58), 0.03, 0.5, 0.4)
	var drum := _m(Color(0.24, 0.12, 0.22), 0.0, 0.0, 0.8)
	var cone := _m(Color(0.33, 0.18, 0.3), 0.0, 0.0, 0.8)
	_cyl(0.45, 0.45, 6.4, grey, _at(p, GROUND_Y + 3.2), Basis.IDENTITY, null, 24)
	_solid_cyl(p, 0.47, 3.0)
	_cyl(1.9, 0.5, 1.8, cone, _at(p, GROUND_Y + 6.9), Basis.IDENTITY, null, 32)
	var top := CEIL_Y - 0.2
	_cyl(1.9, 1.9, top - (GROUND_Y + 7.8), drum, _at(p, (GROUND_Y + 7.8 + top) * 0.5), Basis.IDENTITY, null, 32)
	var q := _hp(12, 1.0, 0.45)
	_cyl(0.16, 0.16, 6.0, _m(C_SILVER, 0.08, 0.7, 0.25), _at(q, GROUND_Y + 3.0), Basis.IDENTITY, null, 16)
	_solid_cyl(q, 0.18, 3.0)


## Ticket podiums in the hall (Mikey's photo): two black lecterns, posts with black belts in lines
## back to the doors, a sign stand, a bin, and a black skirted table on the right.
func _ticket_podiums() -> void:
	var w: Array = _hall[11]
	var len_: float = w[3]
	var into: Vector2 = w[2]
	var along: Vector2 = w[1]
	var b := _facing(into)
	var black := _m(Color(0.06, 0.06, 0.07), 0.0, 0.3, 0.45)
	var steel := _m(C_STEEL, 0.08, 0.9, 0.25)
	var c := _hp(11, len_ * 0.5, 5.6)
	for s: float in [-0.95, 0.95]:
		var q := c + along * s
		_block(Vector3(0.6, 1.1, 0.5), black, _at(q, GROUND_Y + 0.55), b)
		_box(Vector3(0.66, 0.06, 0.6), _m(Color(0.85, 0.86, 0.88), 0.1, 0.6, 0.3), _at(q, GROUND_Y + 1.12), b * Basis(Vector3.RIGHT, -0.25))
		_box(Vector3(0.62, 0.08, 0.52), steel, _at(q, GROUND_Y + 0.04), b)
	# Belt posts: two lines from the podiums back towards the doors (looks only).
	for s: float in [-1.6, 1.6]:
		var prev := Vector3.INF
		for k in 4:
			var q := c + along * s - into * (k * 1.1)
			var top := _at(q, GROUND_Y + 0.95)
			_cyl(0.025, 0.025, 0.95, steel, _at(q, GROUND_Y + 0.475))
			_cyl(0.16, 0.16, 0.03, steel, _at(q, GROUND_Y + 0.015))
			if prev != Vector3.INF:
				_box(Vector3(0.05, 0.05, prev.distance_to(top)), black, (prev + top) * 0.5 + Vector3(0, -0.06, 0), _facing(into))
			prev = top
	# Sign stand.
	var sp := c - into * 1.8
	_cyl(0.02, 0.02, 1.2, steel, _at(sp, GROUND_Y + 0.6))
	_cyl(0.2, 0.2, 0.03, steel, _at(sp, GROUND_Y + 0.015))
	_box(Vector3(0.6, 0.85, 0.03), black, _at(sp, GROUND_Y + 1.45), b)
	_label("PLEASE\nKEEP YOUR\nTICKET", _at(sp + into * 0.02, GROUND_Y + 1.5), 22, Color(0.9, 0.9, 0.9), b, 0)
	# A steel bin.
	_cyl(0.25, 0.25, 0.9, steel, _at(c + along * 2.4 - into * 0.8, GROUND_Y + 0.45), Basis.IDENTITY, null, 14)
	# Black skirted table on the right, near the glass.
	var tp := _hp(12, 2.8, 1.0)
	_block(Vector3(1.8, 0.9, 0.8), black, _at(tp, GROUND_Y + 0.45), _facing(_hall[12][2]))


## The front hall's exposed roof (Mikey's photo): a ribbed dark blue deck with steel trusses
## across it and a big round duct down its length.
func _hall_ceiling() -> void:
	var deck := _m(Color(0.1, 0.13, 0.25), 0.0, 0.4, 0.6)
	var steel := _m(Color(0.32, 0.36, 0.45), 0.02, 0.7, 0.4)
	var duct := _m(Color(0.25, 0.3, 0.45), 0.02, 0.6, 0.45)
	var a0: Vector2 = NORTH[10]
	var a1: Vector2 = HALL_WEST[1]
	var g0: Vector2 = NORTH[11]
	var g1: Vector2 = NORTH[12]
	_quad([_at(a0, CEIL_Y - 0.02), _at(g0, CEIL_Y - 0.02), _at(g1, CEIL_Y - 0.02), _at(a1, CEIL_Y - 0.02)], _two_sided(deck))
	var trusses := 8
	for k in trusses + 1:
		var f := float(k) / trusses
		var l := a0.lerp(g0, f)
		var r := a1.lerp(g1, f)
		_rod(_at(l, CEIL_Y - 0.25), _at(r, CEIL_Y - 0.25), 0.06, steel, null, 6)
		_rod(_at(l, CEIL_Y - 0.9), _at(r, CEIL_Y - 0.9), 0.05, steel, null, 6)
		var n := 6
		for j in n:
			var p0 := l.lerp(r, float(j) / n)
			var p1 := l.lerp(r, float(j + 1) / n)
			_rod(_at(p0, CEIL_Y - 0.25 if j % 2 == 0 else CEIL_Y - 0.9), _at(p1, CEIL_Y - 0.9 if j % 2 == 0 else CEIL_Y - 0.25), 0.03, steel, null, 5)
	var d0 := a1.lerp(a0, 0.3)
	var d1 := g1.lerp(g0, 0.3)
	_rod(_at(d0, CEIL_Y - 1.6), _at(d1, CEIL_Y - 1.6), 0.5, duct, null, 16)


# ---------------------------------------------------------------- landings
## A raised landing (span and front: LANDING_A or LANDING_B and its front) dressed as in Mikey's
## photo of auditoriums 1-3: a huge near-black overhang over it (Walkway.overhang_polygon) with
## the auditoriums' numbers in big silver cut-out figures along its front, stepping down, a slanted
## maroon canopy with downlights over each doorway, a portrait poster screen beside each doorway,
## and silver pillars (pillars) under its front edge. Landing A also gets a long bar table with
## stools and a small table with chairs at its east end, and a popcorn display at its west end.
## rooms: level_builder.gd's GROUND_AUDITORIUMS entries off this landing, in number order.
func landing_dressing(span: Array, front: Array, pillars: Array, rooms: Array) -> void:
	var black := _m(Color(0.05, 0.04, 0.07), 0.0, 0.0, 0.85)
	_prism(overhang_polygon(span, front), GROUND_Y + OVERHANG_Y0, GROUND_Y + OVERHANG_Y1, black)
	_downlights(overhang_polygon(span, front), GROUND_Y + OVERHANG_Y0, 1.8, 0.4)
	var apoly := atrium_polygon()
	var lobby := ground_polygon()
	var maroon := _m(Color(0.42, 0.12, 0.2), 0.05, 0.0, 0.7)
	var lamp := _m(Color(1.0, 0.9, 0.7), 3.0)
	var fy := GROUND_Y + LANDING_H
	for au: Array in rooms:
		var a: Vector2 = NORTH[au[0]]
		var b: Vector2 = NORTH[au[0] + 1]
		var u := (b - a).normalized()
		var n := inward(a, b, apoly)
		var w: float = au[2]
		var mouth: Vector2 = a + u * float(au[1])
		# The canopy: from the wall over the doorway, sloping down a little to the lobby.
		var cb := _facing(n) * Basis(Vector3.RIGHT, deg_to_rad(10.0))
		var cc := mouth + n * 1.1
		_box(Vector3(w + 1.0, 0.35, 2.2), maroon, _at(cc, fy + 4.05), cb)
		_box(Vector3(w * 0.7, 0.1, 0.04), _m(Color(0.1, 0.05, 0.06)), _at(mouth + n * 2.2, fy + 3.78), _facing(n))
		_box(Vector3(w + 1.0, 0.06, 0.06), _m(Color(1.0, 0.55, 0.3), 1.5), _at(mouth + n * 2.2, fy + 3.83), _facing(n))
		for s: float in [-0.5, 0.5]:
			_cyl(0.08, 0.08, 0.02, lamp, _at(cc + u * (s * w * 0.6), fy + 3.84), Basis.IDENTITY, null, 10)
		Geo.light(root, _at(mouth + n * 1.2, fy + 3.2), Color(1.0, 0.85, 0.65), 0.8, 5.0)
		# A portrait poster screen beside the doorway.
		var side := 1.0 if float(au[1]) + w * 0.5 + 1.2 < a.distance_to(b) else -1.0
		var sp := mouth + u * (side * (w * 0.5 + 0.65)) + n * 0.24
		_box(Vector3(0.9, 1.55, 0.06), _m(Color(0.04, 0.04, 0.05), 0.0, 0.5, 0.4), _at(sp, fy + 1.75), _facing(n))
		Geo.poster(root, _at(sp + n * 0.035, fy + 1.75), _facing(n) * Basis(Vector3.UP, PI), 0.8, 1.32, int(au[4]))
	var silver := _m(C_SILVER, 0.08, 0.7, 0.25)
	for p: Vector2 in pillars:
		_pillar(p, silver)
	# The numbers, spread evenly along the front from its far end (the first number) back to its
	# start, each on the overhang's face towards the lobby there, stepping down as they go.
	var path: Array = front.duplicate()
	path.reverse()
	var total := _line_len(path)
	for k in rooms.size():
		var at: Array = _along(path, total * (k + 0.5) / rooms.size())
		var out: Vector2 = (at[1] as Vector2).orthogonal()
		if not Geometry2D.is_point_in_polygon(at[0] + out * 0.6, lobby):
			out = -out
		var f: Vector2 = at[0] + out * (OVERHANG_OUT + 0.06)
		var y := GROUND_Y + OVERHANG_Y0 + 1.5 + (rooms.size() - 1 - k) * 0.6
		Geo.cine_number(root, str(rooms[k][4]), _at(f, y), _facing(out) * Basis(Vector3.UP, PI), 260)
	if span == LANDING_A:
		var fa: Vector2 = LANDING_A_FRONT[1]
		var fb: Vector2 = LANDING_A_FRONT[0]
		var out := (fb - fa).normalized().orthogonal()  # off the landing, into the lobby
		if not Geometry2D.is_point_in_polygon((fa + fb) * 0.5 + out * 0.5, lobby):
			out = -out
		_landing_a_seating(fa, out)
		_popcorn_display(Vector2(7.95, 64.7) + LANDING_A_SHIFT, Vector2(0, -1))


## A silver pillar from the lobby floor up to the overhang's underside, solid.
func _pillar(p: Vector2, silver: Material) -> void:
	_cyl(0.35, 0.35, OVERHANG_Y0, silver, _at(p, GROUND_Y + OVERHANG_Y0 * 0.5), Basis.IDENTITY, null, 20)
	_solid_cyl(p, 0.37, 3.0)


## A long bar table with stools along landing A's east front, and a small round table with two
## chairs beside it (Mikey's photo).
func _landing_a_seating(fa: Vector2, out: Vector2) -> void:
	var e: Vector2 = NORTH[LANDING_A[0]]
	var u := (fa - e).normalized()
	var o := Vector2(-u.y, u.x)
	if o.dot(out) < 0.0:
		o = -o
	var b := _facing(o)
	var wood := _m(Color(0.32, 0.2, 0.12), 0.0, 0.1, 0.5)
	var black := _m(Color(0.07, 0.07, 0.08), 0.0, 0.6, 0.4)
	var c := e.lerp(fa, 0.5) + o * 1.9
	_box(Vector3(3.6, 0.06, 0.65), wood, _at(c, GROUND_Y + 1.05), b)
	for s: float in [-1.6, 1.6]:
		_box(Vector3(0.06, 1.02, 0.5), black, _at(c + u * s, GROUND_Y + 0.51), b)
	_box(Vector3(3.2, 0.05, 0.05), black, _at(c, GROUND_Y + 0.3), b)
	_solid(Vector3(3.6, 1.1, 0.65), _at(c, GROUND_Y + 0.55), b)
	for k in 4:
		var q := c + u * ((k - 1.5) * 0.9) + o * 0.6
		_cyl(0.18, 0.18, 0.04, black, _at(q, GROUND_Y + 0.78), Basis.IDENTITY, null, 12)
		for leg in 4:
			var lv := Vector2(cos(leg * PI * 0.5 + 0.78), sin(leg * PI * 0.5 + 0.78))
			_rod(_at(q + lv * 0.12, GROUND_Y + 0.76), _at(q + lv * 0.2, GROUND_Y), 0.015, black, null, 4)
	# The small round table and two chairs.
	var t := c + u * 3.2 + o * 0.9
	_cyl(0.4, 0.4, 0.04, black, _at(t, GROUND_Y + 0.74), Basis.IDENTITY, null, 16)
	_cyl(0.04, 0.04, 0.72, black, _at(t, GROUND_Y + 0.36))
	_solid_cyl(t, 0.4, 0.8)
	for s: float in [-1.0, 1.0]:
		var q := t + u * (s * 0.75)
		var cb := _facing(-u * s)
		_box(Vector3(0.42, 0.04, 0.42), wood, _at(q, GROUND_Y + 0.46), cb)
		_box(Vector3(0.42, 0.45, 0.04), wood, _at(q + u * (s * 0.2), GROUND_Y + 0.72), cb)
		for leg in 4:
			var lv := Vector2(cos(leg * PI * 0.5 + 0.78), sin(leg * PI * 0.5 + 0.78)) * 0.2
			_rod(_at(q + lv, GROUND_Y + 0.45), _at(q + lv, GROUND_Y), 0.012, black, null, 4)


## A dark cabinet at p facing face, with a popcorn display (a big printed popcorn box with
## popcorn spilling out of its top) on its west side and a steel bin past that (Mikey's photo of
## landing A's west end).
func _popcorn_display(p: Vector2, face: Vector2) -> void:
	var b := _facing(face)
	var lat := Vector2(-face.y, face.x)
	var box := p - lat * 1.2
	_block(Vector3(0.75, 1.7, 0.45), _m(Color(0.2, 0.32, 0.75), 0.15), _at(box, GROUND_Y + 0.85), b)
	_box(Vector3(0.6, 0.5, 0.02), _m(Color(1.0, 0.85, 0.2), 0.6), _at(box + face * 0.235, GROUND_Y + 1.2), b)
	_label("POPCORN\nSWEETER", _at(box + face * 0.25, GROUND_Y + 1.2), 22, Color(0.15, 0.2, 0.55), b, 0)
	var corn := _m(Color(1.0, 0.92, 0.6), 0.2)
	for k in 14:
		var q := box + lat * (fmod(k * 0.37, 0.6) - 0.3) + face * (fmod(k * 0.23, 0.3) - 0.15)
		_sphere(0.09, corn, _at(q, GROUND_Y + 1.75 + fmod(k * 0.13, 0.25)))
	_block(Vector3(1.4, 0.9, 0.6), _m(Color(0.08, 0.08, 0.1), 0.0, 0.3, 0.5), _at(p, GROUND_Y + 0.45), b)
	_cyl(0.24, 0.24, 0.9, _m(C_STEEL, 0.08, 0.9, 0.25), _at(p - lat * 1.9 + face * 0.6, GROUND_Y + 0.45), Basis.IDENTITY, null, 14)


## A cream swirl high on the purple far wall behind landing A (photo 10): a wave of short strips.
## (No longer built: landing A's overhang covers that wall.)
func _swirl_wall() -> void:
	var m := _m(C_CREAM, 0.15)
	for seg: int in [5, 6]:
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
## A popcorn topping counter (Mikey's photo by the stairs): a grey cabinet with a steel butter pump
## tower on top, black salt and napkin boxes either side, and a small lit sign.
func _topping_counter(p: Vector2, face: Vector2) -> void:
	var b := _facing(face)
	var lat := Vector2(-face.y, face.x)
	var grey := _m(Color(0.42, 0.43, 0.45), 0.0, 0.3, 0.55)
	var steel := _m(C_STEEL, 0.1, 0.9, 0.25)
	var black := _m(Color(0.05, 0.05, 0.06), 0.0, 0.2, 0.5)
	_block(Vector3(1.8, 0.95, 0.7), grey, _at(p, GROUND_Y + 0.475), b)
	_box(Vector3(1.86, 0.04, 0.76), steel, _at(p, GROUND_Y + 0.97), b)
	_box(Vector3(1.7, 0.12, 0.02), black, _at(p + face * 0.36, GROUND_Y + 0.1), b)  # toe kick
	# The pump tower: a steel column with a dark top, a spout and a push plate.
	_box(Vector3(0.4, 0.75, 0.38), steel, _at(p - face * 0.08, GROUND_Y + 1.36), b)
	_box(Vector3(0.42, 0.1, 0.4), black, _at(p - face * 0.08, GROUND_Y + 1.78), b)
	_rod(_at(p + face * 0.1, GROUND_Y + 1.5), _at(p + face * 0.24, GROUND_Y + 1.4), 0.03, steel)
	_box(Vector3(0.18, 0.12, 0.02), black, _at(p + face * 0.12, GROUND_Y + 1.2), b)
	for s: float in [-0.6, 0.6]:
		_box(Vector3(0.32, 0.3, 0.3), black, _at(p + lat * s, GROUND_Y + 1.14), b)
		_box(Vector3(0.2, 0.06, 0.01), _m(Color(0.95, 0.95, 0.95), 0.3), _at(p + lat * s + face * 0.155, GROUND_Y + 1.2), b)
	_box(Vector3(0.9, 0.28, 0.04), _m(Color(1.0, 0.82, 0.2), 1.0), _at(p - face * 0.3, GROUND_Y + 2.05), b)
	_label("TOPPINGS", _at(p - face * 0.27, GROUND_Y + 2.05), 26, Color(0.2, 0.05, 0.05), b, 0)


## The staff alcove under the walkway (Walkway.ALCOVE): silver pillars under the walkway's edge
## across its mouth, a blue staff door and a steel drinking fountain on its cream back wall, a grey
## staff door and a poster on its grey east wall, and downlights in the walkway's underside.
func _alcove() -> void:
	var lobby := ground_polygon()
	var silver := _m(C_SILVER, 0.08, 0.7, 0.25)
	for p: Vector2 in ALCOVE_PILLARS:
		var h := -SLAB_T - GROUND_Y
		_cyl(0.2, 0.2, h, silver, _at(p, GROUND_Y + h * 0.5), Basis.IDENTITY, null, 20)
		_cyl(0.3, 0.3, 0.12, silver, _at(p, GROUND_Y + 0.06), Basis.IDENTITY, null, 20)
		_solid_cyl(p, 0.3, 3.0)
	var k := ALCOVE[1] - 2  # the back wall
	var back := [LOBBY_SOUTH[k], LOBBY_SOUTH[k + 1]]
	var east := [LOBBY_SOUTH[k + 1], LOBBY_SOUTH[k + 2]]
	var d0 := _on_wall(back[0], back[1], 1.3, 0.0, lobby)
	_staff_door(d0[0], d0[1], Color(0.12, 0.28, 0.62))
	var f := _on_wall(back[0], back[1], 3.4, 0.0, lobby)
	_fountain(f[0], f[1])
	var d1 := _on_wall(east[0], east[1], 1.1, 0.0, lobby)
	_staff_door(d1[0], d1[1], Color(0.84, 0.85, 0.86))
	var ps := _on_wall(east[0], east[1], 2.55, 0.0, lobby)
	var pb := _facing(ps[1])
	_box(Vector3(0.95, 1.35, 0.03), _m(Color(0.1, 0.1, 0.12), 0.0, 0.6, 0.4), _at(ps[0] + ps[1] * 0.0, GROUND_Y + 1.75), pb)
	Geo.poster(root, _at(ps[0] + ps[1] * 0.02, GROUND_Y + 1.75), pb * Basis(Vector3.UP, PI), 0.78, 1.25, 7)
	# Downlights in the walkway's underside over the alcove.
	var lamp := _m(Color(1.0, 0.95, 0.85), 3.0)
	for p: Vector2 in [Vector2(-3.4, 46.2), Vector2(-1.4, 43.4), Vector2(-3.7, 48.0), Vector2(-1.0, 45.6)]:
		_cyl(0.12, 0.12, 0.02, lamp, _at(p, -SLAB_T - 0.01), Basis.IDENTITY, null, 12)
	Geo.light(root, _at(Vector2(-2.4, 45.2), GROUND_Y + 3.6), Color(1.0, 0.9, 0.75), 1.2, 7.0)


## A staff-only door flat on a wall at p (n: off the wall, into the lobby), in colour col, with a
## steel push bar and a "STAFF ONLY" plate.
func _staff_door(p: Vector2, n: Vector2, col: Color) -> void:
	var b := _facing(n)
	var u := Vector2(-n.y, n.x)
	_box(Vector3(1.1, 2.2, 0.04), _m(Color(0.55, 0.56, 0.58), 0.0, 0.6, 0.4), _at(p, GROUND_Y + 1.1), b)  # frame
	_box(Vector3(0.96, 2.12, 0.04), _m(col, 0.0, 0.2, 0.5), _at(p + n * 0.02, GROUND_Y + 1.06), b)
	# Photos: a lever handle, a steel kick plate, a small black STAFF sign and a card reader beside
	# the frame.
	var steel := _m(C_STEEL, 0.05, 0.9, 0.25)
	_box(Vector3(0.05, 0.08, 0.06), steel, _at(p + n * 0.06 + u * 0.38, GROUND_Y + 1.02), b)
	_box(Vector3(0.16, 0.025, 0.025), steel, _at(p + n * 0.1 + u * 0.32, GROUND_Y + 1.02), b)
	_box(Vector3(0.94, 0.25, 0.01), steel, _at(p + n * 0.045, GROUND_Y + 0.14), b)
	_box(Vector3(0.24, 0.1, 0.01), _m(Color(0.05, 0.05, 0.06)), _at(p + n * 0.045, GROUND_Y + 1.6), b)
	_label("STAFF", _at(p + n * 0.052, GROUND_Y + 1.6), 9, Color(0.95, 0.95, 0.95), b, 0)
	_box(Vector3(0.08, 0.12, 0.03), _m(Color(0.12, 0.12, 0.14), 0.0, 0.3, 0.4), _at(p + n * 0.03 + u * 0.72, GROUND_Y + 1.15), b)
	_box(Vector3(0.012, 0.012, 0.005), _m(Color(0.2, 1.0, 0.3), 2.0), _at(p + n * 0.047 + u * 0.72, GROUND_Y + 1.19), b)


## A steel drinking fountain on a wall at p (n: off the wall).
func _fountain(p: Vector2, n: Vector2) -> void:
	var b := _facing(n)
	var steel := _m(C_STEEL, 0.08, 0.9, 0.25)
	_box(Vector3(0.5, 0.6, 0.02), steel, _at(p + n * 0.01, GROUND_Y + 1.15), b)  # back plate
	_box(Vector3(0.46, 0.22, 0.38), steel, _at(p + n * 0.2, GROUND_Y + 0.85), b)  # bowl
	_box(Vector3(0.38, 0.02, 0.3), _m(Color(0.25, 0.26, 0.28), 0.0, 0.9, 0.2), _at(p + n * 0.21, GROUND_Y + 0.965), b)
	_rod(_at(p + n * 0.12, GROUND_Y + 0.97), _at(p + n * 0.16, GROUND_Y + 1.03), 0.015, steel)
	_solid(Vector3(0.5, 0.95, 0.42), _at(p + n * 0.21, GROUND_Y + 0.475), b)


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


# ---------------------------------------------------------------- cafe and arcade
## The cafe opened up under the walkway beside the down escalator's top (CAFE; Mikey's photos of
## the bistro there, with a generic name): a counter of wood slats with a glass case along its back
## wall under menu screens and a lit kitchen pass behind, black columns with white scribbles at its
## back corners, and over its open front a pale fascia with big lit letters (red and navy, in a
## blue halo) and a round red sweets badge.
func _cafe() -> void:
	var f0: Vector2 = LOBBY_SOUTH[CAFE[0]]
	var a: Vector2 = LOBBY_SOUTH[CAFE[0] + 1]
	var b: Vector2 = LOBBY_SOUTH[CAFE[0] + 2]
	var f1: Vector2 = LOBBY_SOUTH[CAFE[1]]
	var u := (b - a).normalized()
	var out := (f0 - a).normalized()  # from the back wall out to the lobby
	var face := _facing(out)
	var wood := _m(Color(0.45, 0.3, 0.2), 0.0, 0.0, 0.6)
	var dark := _m(Color(0.08, 0.08, 0.09))
	var mid := (a + b) * 0.5
	var cl := a.distance_to(b) - 1.0
	# The counter, 1.4 m off the back wall: wood slats, a steel top and a lit glass case.
	var cq := mid + out * 1.4
	_block(Vector3(cl, 1.0, 0.7), wood, _at(cq, GROUND_Y + 0.5), face)
	for k in int(cl / 0.12):
		_box(Vector3(0.03, 0.9, 0.02), dark, _at(cq + u * (-cl * 0.5 + 0.06 + k * 0.12) + out * 0.36, GROUND_Y + 0.5), face)
	_box(Vector3(cl + 0.1, 0.05, 0.8), _m(C_STEEL, 0.05, 0.85, 0.3), _at(cq, GROUND_Y + 1.03), face)
	_box(Vector3(cl * 0.6, 0.4, 0.6), _m(Color(0.8, 0.92, 1.0), 0.4, 0.0, 0.05, 0.35), _at(cq - u * cl * 0.15, GROUND_Y + 1.26), face)
	for k in 6:
		_box(Vector3(0.18, 0.08, 0.14), _m(Color.from_hsv(0.05 + k * 0.03, 0.6, 0.85), 0.2), _at(cq - u * (cl * 0.4 - k * 0.2), GROUND_Y + 1.12), face)
	# The back wall: a lit kitchen pass, menu screens above it, a coffee machine on the back bench.
	var wq := mid + out * (WALL_T * 0.5 + 0.02)
	_box(Vector3(cl * 0.7, 1.3, 0.02), _m(Color(0.95, 0.92, 0.85), 0.6), _at(wq, GROUND_Y + 1.85), face)
	_block(Vector3(cl, 0.9, 0.55), _m(C_STEEL, 0.05, 0.85, 0.3), _at(mid + out * 0.5, GROUND_Y + 0.45), face)
	_box(Vector3(0.5, 0.45, 0.4), _m(Color(0.15, 0.15, 0.16), 0.0, 0.6, 0.3), _at(mid + out * 0.5 + u * 0.9, GROUND_Y + 1.12), face)
	for k in 3:
		var sp := wq + u * ((k - 1) * 1.05) + out * 0.03
		_box(Vector3(0.95, 0.55, 0.04), dark, _at(sp, GROUND_Y + 3.0), face)
		_box(Vector3(0.88, 0.48, 0.01), _m([Color(0.95, 0.75, 0.2), Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.2)][k], 0.9), _at(sp + out * 0.025, GROUND_Y + 3.0), face)
		_label(["BURGERS", "HOT DOGS", "FRIES"][k], _at(sp + out * 0.035, GROUND_Y + 3.15), 14, Color(0.1, 0.05, 0.05), face * Basis(Vector3.UP, PI), 0)
	# Scribble columns in the back corners.
	for p: Vector2 in [a + u * 0.3 + out * 0.3, b - u * 0.3 + out * 0.3]:
		_box(Vector3(0.5, 5.0, 0.5), CineTex.scribble(), _at(p, GROUND_Y + 2.5), face)
	# The fascia over the open front, with the sign.
	var fm := (f0 + f1) * 0.5
	var fu := (f1 - f0).normalized()
	var fn := out
	if fn.dot(fm - mid) < 0.0:
		fn = -fn
	var fb := _facing(fn)
	var fw := f0.distance_to(f1) + 0.3
	_box(Vector3(fw, 1.5, 0.3), _m(Color(0.78, 0.78, 0.8), 0.05), _at(fm, GROUND_Y + 4.25), fb)
	var halo := Geo._wash_mat().duplicate() as StandardMaterial3D
	halo.albedo_color = Color(0.35, 0.55, 1.0)
	var hq := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(fw * 0.95, 1.6)
	hq.mesh = qm
	hq.material_override = halo
	hq.transform = Transform3D(fb * Basis(Vector3.UP, PI), _at(fm + fn * 0.16, GROUND_Y + 4.45))
	root.add_child(hq)
	var lb := fb * Basis(Vector3.UP, PI)
	var reel := Geo._number_label("REEL", 110, Color(0.85, 0.08, 0.1), 0)
	reel.font = null
	reel.transform = Transform3D(lb, _at(fm + fn * 0.2 - fu * 0.85, GROUND_Y + 4.45))
	root.add_child(reel)
	var bites := Geo._number_label("BITES", 110, Color(0.08, 0.1, 0.25), 0)
	bites.font = null
	bites.transform = Transform3D(lb, _at(fm + fn * 0.2 + fu * 0.75, GROUND_Y + 4.45))
	root.add_child(bites)
	_label("Snack Bar & Grill", _at(fm + fn * 0.2 + fu * 0.9, GROUND_Y + 3.85), 26, Color(0.35, 0.35, 0.4), fb, 0)
	_cyl(0.32, 0.32, 0.05, _m(Color(0.85, 0.08, 0.1), 0.6), _at(fm + fn * 0.18 - fu * 1.7, GROUND_Y + 3.85), fb * Basis(Vector3.RIGHT, PI * 0.5), null, 24)
	_label("SWEETS", _at(fm + fn * 0.21 - fu * 1.7, GROUND_Y + 3.85), 18, Color(1, 1, 1), fb, 0)
	Geo.light(root, _at(mid + out * 2.0, GROUND_Y + 3.6), Color(1.0, 0.92, 0.8), 1.0, 6.0)


## The arcade opened up under the walkway's east end (ARCADE; Mikey's photo, generic name): grey
## and slate striped carpet, black walls, rows of lit game cabinets (claw and prize machines,
## racers with seats, ticket games) in bright colours, and over its open front a black fascia with
## a big lit yellow-and-white sign; a silver pillar under the walkway's edge towards its east end.
func _arcade() -> void:
	var floor_poly := PackedVector2Array()
	for i in range(ARCADE[0], ARCADE[1] + 1):
		floor_poly.append(LOBBY_SOUTH[i])
	_flat_floor_look(floor_poly, GROUND_Y + 0.01, CineTex.stripe_carpet())
	# The cabinets line its longest back wall; the sign hangs over its east end (ARCADE_SIGN).
	var c: Vector2 = LOBBY_SOUTH[ARCADE[0] + 3]
	var d: Vector2 = LOBBY_SOUTH[ARCADE[0] + 4]
	var g0: Vector2 = ARCADE_SIGN[0]
	var g1: Vector2 = ARCADE_SIGN[1]
	var u := (d - c).normalized()
	var out := u.orthogonal()  # off the back wall, into the arcade
	if not Geometry2D.is_point_in_polygon((c + d) * 0.5 + out * 0.5, floor_poly):
		out = -out
	var face := _facing(out)
	# Cabinets along the back wall, facing out, and a pair of racers.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var back_len := c.distance_to(d)
	var n := int((back_len - 0.6) / 0.95)
	for k in n:
		var p := c + u * (0.75 + k * 0.95) + out * 0.75
		_cabinet(p, out, rng.randf(), k % 3)
	# A pair of racers side by side mid-floor, with room to walk round both ends and in front.
	for k in 2:
		var p := c + u * (back_len * 0.5 + (k - 0.5) * 0.92) + out * 2.3
		_cabinet(p, out, rng.randf(), 3)
	# The fascia and the sign over the open front, and the pillar midway.
	var fm := (g0 + g1) * 0.5
	var fu := (g1 - g0).normalized()
	var fn := (g1 - g0).normalized().orthogonal()  # the sign faces the lobby, off the railing's line
	if fn.dot(out) < 0.0:
		fn = -fn
	var fb := _facing(-fn)
	var fw := g0.distance_to(g1) + 0.3
	_box(Vector3(fw, 1.5, 0.3), _m(Color(0.07, 0.07, 0.08)), _at(fm, GROUND_Y + 4.25), fb)
	for k in 14:  # grey graffiti-ish strokes along the fascia
		var q := fm + fu * rng.randf_range(-fw * 0.45, fw * 0.45) + fn * 0.16
		_box(Vector3(rng.randf_range(0.2, 0.7), 0.06, 0.01), _m(Color(0.5, 0.5, 0.52), 0.15), _at(q, GROUND_Y + rng.randf_range(3.7, 4.8)), _facing(-fn) * Basis(Vector3.FORWARD, rng.randf_range(-0.8, 0.8)))
	var lb := _facing(fn) * Basis(Vector3.UP, PI)
	var x := Geo._number_label("GAME", 120, Color(1.0, 0.92, 0.15), 6)
	x.font = null
	x.outline_modulate = Color(0.2, 0.18, 0.0)
	x.transform = Transform3D(lb, _at(fm + fn * 0.2 - fu * 1.25, GROUND_Y + 4.3))
	root.add_child(x)
	var z := Geo._number_label("ZONE", 120, Color(1, 1, 1), 6)
	z.font = null
	z.outline_modulate = Color(0.25, 0.25, 0.28)
	z.transform = Transform3D(lb, _at(fm + fn * 0.2 + fu * 1.3, GROUND_Y + 4.3))
	root.add_child(z)
	_label("ENTERTAINMENT CENTRE", _at(fm + fn * 0.2, GROUND_Y + 3.75), 22, Color(1.0, 0.92, 0.15), _facing(fn), 0)
	_pillar(fm + fu * 3.0, _m(C_SILVER, 0.08, 0.7, 0.25))  # clear of the sign's letters
	Geo.light(root, _at((c + d) * 0.5 + out * 2.5, GROUND_Y + 3.5), Color(0.7, 0.6, 1.0), 1.2, 8.0)


## One arcade cabinet at p facing out: hue sets its colours; kind 0 a claw machine (glass box of
## prizes), 1 a ticket game with a big round wheel, 2 an upright video game, 3 a sit-down racer.
func _cabinet(p: Vector2, out: Vector2, hue: float, kind: int) -> void:
	var b := _facing(out)
	var body := _m(Color.from_hsv(hue, 0.75, 0.75), 0.35)
	var trim := _m(Color.from_hsv(fmod(hue + 0.5, 1.0), 0.8, 1.0), 1.6)
	var screen := _m(Color.from_hsv(fmod(hue + 0.2, 1.0), 0.4, 1.0), 1.8)
	var black := _m(Color(0.05, 0.05, 0.06))
	match kind:
		0:
			_block(Vector3(0.85, 0.9, 0.85), body, _at(p, GROUND_Y + 0.45), b)
			_box(Vector3(0.8, 0.9, 0.8), _m(Color(0.8, 0.9, 1.0), 0.3, 0.0, 0.05, 0.25), _at(p, GROUND_Y + 1.35), b)
			for i in 6:
				_sphere(0.1, _m(Color.from_hsv(fmod(hue + i * 0.17, 1.0), 0.6, 0.9), 0.3), _at(p + out * ((i % 3) * 0.2 - 0.2) + out.orthogonal() * ((i / 3) * 0.25 - 0.12), GROUND_Y + 1.0))
			_box(Vector3(0.85, 0.3, 0.85), trim, _at(p, GROUND_Y + 1.95), b)
		1:
			_block(Vector3(0.85, 2.0, 0.7), body, _at(p, GROUND_Y + 1.0), b)
			_cyl(0.33, 0.33, 0.04, screen, _at(p + out * 0.36, GROUND_Y + 1.5), b * Basis(Vector3.RIGHT, PI * 0.5), null, 24)
			_box(Vector3(0.85, 0.12, 0.04), trim, _at(p + out * 0.36, GROUND_Y + 2.0), b)
		2:
			_block(Vector3(0.75, 1.85, 0.75), black, _at(p, GROUND_Y + 0.925), b)
			_box(Vector3(0.62, 0.48, 0.02), screen, _at(p + out * 0.38, GROUND_Y + 1.35), b * Basis(Vector3.RIGHT, -0.15))
			_box(Vector3(0.75, 0.25, 0.1), trim, _at(p + out * 0.33, GROUND_Y + 1.75), b)
			_box(Vector3(0.7, 0.08, 0.3), body, _at(p + out * 0.45, GROUND_Y + 0.98), b)
			for s in [-1, 1]:
				_box(Vector3(0.02, 1.85, 0.75), body, _at(p + out.orthogonal() * (s * 0.38), GROUND_Y + 0.925), b)
		3:
			_block(Vector3(0.9, 1.7, 0.6), black, _at(p, GROUND_Y + 0.85), b)
			_box(Vector3(0.8, 0.55, 0.02), screen, _at(p + out * 0.31, GROUND_Y + 1.3), b)
			_box(Vector3(0.9, 0.2, 0.1), trim, _at(p + out * 0.3, GROUND_Y + 1.72), b)
			_block(Vector3(0.6, 0.5, 0.7), body, _at(p + out * 1.0, GROUND_Y + 0.25), b)
			_box(Vector3(0.55, 0.6, 0.12), body, _at(p + out * 1.3, GROUND_Y + 0.75), b)
			_box(Vector3(0.35, 0.35, 0.05), black, _at(p + out * 0.6, GROUND_Y + 0.95), b * Basis(Vector3.RIGHT, -0.5))


## A flat floor surface over poly at y (looks only, over the lobby's own floor).
func _flat_floor_look(poly: PackedVector2Array, y: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Geometry2D.triangulate_polygon(poly):
		st.set_normal(Vector3.UP)
		st.add_vertex(_at(poly[i], y))
	_mesh(st.commit(), m, Vector3.ZERO)


## The opened corner between the lobby and the front hall (corner_cut_polygon()): carpet under it,
## purple walls round its back up to a dark ceiling at OVERHANG_Y0 (level_builder.gd cuts the far
## wall away over it), a silver pillar at the corner and one where the cut starts on the lobby side.
func _corner_cut(floor_m: Material) -> void:
	var poly := corner_cut_polygon()
	_flat_floor(poly, GROUND_Y, floor_m, "CornerCut")
	var wall := _m(C_WALL)
	var top := OVERHANG_Y0 + 0.3
	for k: int in [1, 2]:
		var a: Vector2 = poly[k]
		var b: Vector2 = poly[k + 1]
		var u := (b - a).normalized()
		var out := u.orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.3, poly):
			out = -out
		# Its inside face on the floor's edge; the ends run on past the corners to close them.
		_block(Vector3(a.distance_to(b) + WALL_T, top, WALL_T), wall, _at((a + b) * 0.5 + out * WALL_T * 0.5, GROUND_Y + top * 0.5), _facing(out))
	_prism(poly, GROUND_Y + OVERHANG_Y0, GROUND_Y + OVERHANG_Y0 + 0.2, _m(Color(0.05, 0.04, 0.07), 0.0, 0.0, 0.85))
	var silver := _m(C_SILVER, 0.08, 0.7, 0.25)
	_pillar(poly[0], silver)
	_pillar(poly[1], silver)
	Geo.light(root, _at((poly[0] + poly[2]) * 0.5, GROUND_Y + 4.0), Color(1.0, 0.85, 0.65), 0.6, 5.0)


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
	# Under the walkway's east end (a downlight in its underside).
	var under := Vector2(27.5, 55.0)
	_box(Vector3(0.3, 0.02, 0.3), _m(Color(1.0, 0.95, 0.85), 3.0), _at(under, -SLAB_T - 0.01))
	Geo.light(root, _at(under, GROUND_Y + 3.6), Color(1.0, 0.88, 0.75), 1.0, 9.0)
	# The open lobby.
	for p: Vector2 in [Vector2(-5.0, 62.5), Vector2(4.0, 61.0), Vector2(14.0, 58.0), Vector2(24.0, 56.5),
			Vector2(-8.0, 55.0), Vector2(0.0, 52.0), Vector2(16.0, 49.0), Vector2(-17.0, 60.0), Vector2(-18.0, 52.5)]:
		Geo.light(root, _at(p, GROUND_Y + 4.5), Color(0.95, 0.85, 1.0), 1.1, 12.0)
