extends "res://scripts/cineplex_atrium.gd"
## Stage 2's upper walkway, from Mikey's stage 2 sketch and his photos from spots A-K: a crescent of
## carpet round the south side of a big open atrium, at the theatre's level, with auditoriums 7 and
## 9-12 in rooms along its outer wall and a gold railing along the atrium edge. Two escalators run
## down to the ground floor (cineplex_ground.gd, 5.5 m down), each blocked at the top by debris
## the players buy their way through (zone "cineplex_ground"). The (closed) mall entrance is on the
## ground floor, in the far wall's east end (MALL_SEG).
##
## World coordinates (x east, z south), like the theatre: the walkway meets the theatre's "8" alcove
## on its south wall at x 0. The sketch is drawn the other way up: its bottom is the theatre side.
## level_builder.gd's _cineplex() builds the outer walls, doors, windows, signs and buyables along
## OUTER_*; this builds the floor, the railing, the atrium, the escalators and the sculptures.
##
## Reuses the old ring atrium's helpers, materials and sculptures (cineplex_atrium.gd).

## The walkway's outer wall, from its east end (where the railing meets it) round to the south wall,
## from Mikey's markup of the upper level. The auditorium rooms (level_builder.gd's
## AUDITORIUM_ROOMS) stand outside it, each opening onto the walkway. OUTER_WEST carries it on.
const OUTER_EAST := [
	Vector2(30.44, 56.7), Vector2(30.1, 46.9), Vector2(23.4, 39.2), Vector2(17.9, 37.2),
	Vector2(10.4, 33.6), Vector2(-5.9, 33.6),
]
## The rest of the outer wall: round the stub (the east passage in the sketch) to the railing's
## west end. Its last segment, the stub's side along the atrium, is a solid wall from the ground
## floor to the ceiling: NORTH's last segment too, built with the far wall.
const OUTER_WEST := [
	Vector2(-10.46, 38.5), Vector2(-12.5, 46.05), Vector2(-18.15, 46.3), Vector2(-18.15, 49.0),
	Vector2(-13.1, 49.7),
]
## The atrium edge (the railing), from the outer wall's east end to its west end.
const RAIL := [
	Vector2(30.44, 56.7), Vector2(25.5, 56.9), Vector2(23.3, 52.9), Vector2(19.6, 47.3), Vector2(15.2, 43.3),
	Vector2(11.5, 41.0), Vector2(5.6, 40.5), Vector2(1.1, 42.1), Vector2(-2.6, 47.3), Vector2(-5.2, 48.1),
	Vector2(-10.7, 50.3), Vector2(-13.1, 49.7),
]
## The atrium's outer wall on the far (north) side, from the railing's east end round to its west
## end, the stub's wall along the atrium last, from Mikey's ground floor markup. It runs from the
## ground floor up to the ceiling. Segments 2-7 back raised landing A (auditoriums 1-3) and 13-19
## landing B (auditoriums 4-6); 11 is the glass front, at the end of the front hall (10 its side,
## set 6 m further out than in the markup, for a longer front lobby; 12 the start of its other side,
## the rest of which stands free: HALL_WEST). Landing B and its wall (13-19) stand LANDING_B_SHIFT
## along that side from where the markup had them (Mikey's expansion markup, 2026-12-12), for a
## deeper landing B; 19-21 close it off down to and along the stub's edge, and 21-22 is the stub's
## own side. Landing A, its wall (2-8) and its front stand LANDING_A_SHIFT back (north) from where
## the markup had them, for more lobby in front of it (Mikey's markup, 2026-12-12); 1 and 8 run on
## from the walls that stayed put to meet it.
const LANDING_B_SHIFT := Vector2(-5.37, 5.66)
const LANDING_A_SHIFT := Vector2(1.0, 5.4)
const NORTH := [
	Vector2(30.44, 56.7), Vector2(30.4, 61.9), Vector2(22.8, 59.5) + LANDING_A_SHIFT, Vector2(20.7, 64.2) + LANDING_A_SHIFT,
	Vector2(18.6, 65.7) + LANDING_A_SHIFT, Vector2(14.5, 68.0) + LANDING_A_SHIFT, Vector2(12.4, 68.6) + LANDING_A_SHIFT, Vector2(6.1, 68.9) + LANDING_A_SHIFT,
	Vector2(5.92, 65.58) + LANDING_A_SHIFT, Vector2(2.82, 64.96), Vector2(-1.95, 64.96), Vector2(-11.71, 75.84),
	Vector2(-19.21, 71.26), Vector2(-10.0, 61.55) + LANDING_B_SHIFT, Vector2(-11.3, 62.8) + LANDING_B_SHIFT,
	Vector2(-13.67, 60.27) + LANDING_B_SHIFT, Vector2(-15.5, 57.3) + LANDING_B_SHIFT, Vector2(-16.05, 54.8) + LANDING_B_SHIFT,
	Vector2(-16.4, 51.3) + LANDING_B_SHIFT, Vector2(-18.15, 49.0) + LANDING_B_SHIFT, Vector2(-23.52, 49.0),
	Vector2(-18.15, 49.0), Vector2(-13.1, 49.7),
]
## The front hall's other side, from the glass front's end to the lobby, where the markup had it (the
## front terrace): along NORTH segment 12 and on past landing B's corner (NORTH[13], on it) as a
## free-standing wall, floor to ceiling, landing B behind it.
const HALL_WEST := [Vector2(-19.21, 71.26), Vector2(-11.66, 63.3)]
## The closed Mall Entrance: the NORTH segment it is in and how far along it.
const MALL_SEG := 0
const MALL_D := 3.4
## The raised landings in front of the auditoriums: zombies only (they come out of the auditoriums
## and down the steps). Each runs along NORTH from its first to its last index; its front edge (the
## steps down to the lobby), listed in order, runs back from the last one to the first.
const LANDING_A := [2, 8]
const LANDING_H := 0.6  ## how high the landings are above the lobby: four 0.15 m steps
const LANDING_A_FRONT := [Vector2(8.2, 65.8) + LANDING_A_SHIFT, Vector2(15.9, 62.4) + LANDING_A_SHIFT]
## Landing B runs from its back wall (moved, LANDING_B_SHIFT) all the way to the walls down to and
## along the stub (19-22) and out to its front, which starts where the front hall's free-standing
## side ends (HALL_WEST[1]); its last piece, back along that wall, is not a front. The front's north
## half stands ~3 m back (west) of where the first markup had it, and the hall's free-standing side
## is that much shorter to meet it (Mikey's markups, 2026-12-12).
const LANDING_B := [13, 22]
const LANDING_B_FRONT := [Vector2(-10.56, 50.38), Vector2(-12.0, 51.3), Vector2(-14.58, 54.96), Vector2(-14.58, 57.5), Vector2(-11.66, 63.3)]
## The lobby's edge on the walkway side, from under the railing's west end round to the outer
## wall's east end: walls under the railing (the kitchen and back rooms behind them), the snack
## bar's bay back under the walkway (its back wall from SNACK_BACK[0] to SNACK_BACK[1]), the alcove under the walkway beside the
## stairs (ALCOVE), and the corner under the walkway's east end (the last point, on the outer wall).
const LOBBY_SOUTH := [
	Vector2(-10.56, 50.38), Vector2(-9.6, 50.3), Vector2(-6.7, 49.6), Vector2(-5.24, 49.0),
	Vector2(-4.7, 48.9), Vector2(-4.7, 44.22), Vector2(-1.75, 40.07), Vector2(1.1, 42.1),
	Vector2(1.1, 37.1), Vector2(5.6, 35.5), Vector2(11.5, 36.0),
	Vector2(11.5, 41.0), Vector2(13.49, 38.0), Vector2(17.26, 40.5),
	Vector2(15.27, 43.5), Vector2(17.75, 41.86), Vector2(19.11, 43.11), Vector2(22.75, 45.61),
	Vector2(28.43, 46.97), Vector2(30.22, 50.28), Vector2(30.44, 55.77),
]
## The cafe opened up under the walkway beside the down escalator's top (Mikey's photos): LOBBY_SOUTH
## from this index to that one (its west side, back wall and east side); its open front is the
## railing's line from the first point to the last.
const CAFE := [11, 14]
## The arcade opened up under the walkway's east end, below auditoriums 11 and 12 (photo): likewise.
## Its back walls stand well back under the walkway, from beside the down escalator round to the
## outer wall, so it runs open under the railing all the way from the cafe (Mikey's markup,
## 2026-12-12); the first piece, back from the cafe's corner, closes off the wedge behind the cafe.
const ARCADE := [14, 20]
## Where the arcade's sign hangs: along the railing's line over its east end, where it first opened.
const ARCADE_SIGN := [Vector2(23.44, 52.95), Vector2(30.44, 55.77)]
## The alcove under the walkway between the stairs and the snack bar, from Mikey's photo of that
## corner: LOBBY_SOUTH from this index to that one, its back wall 3.5 m in under the walkway (parallel
## to the railing), cream, with a staff door and a drinking fountain; its east side (the last
## segment) a grey wall with another staff door. Silver pillars (ALCOVE_PILLARS) hold up the
## walkway's edge across its mouth.
const ALCOVE := [3, 7]
const ALCOVE_PILLARS := [Vector2(-2.6, 47.3), Vector2(-0.75, 44.7)]
## The snack bar's back wall: LOBBY_SOUTH from this index to that one. It was on the railing's line
## (Mikey's markup); his expansion markup (2026-12-12) pushed it about 5 m back under the walkway,
## so the snack bar stands in an open bay the railing's line runs across (7-8 and 10-11 its sides).
const SNACK_BACK := [8, 10]
## Where each landing's small flight of stairs comes down (on its front edge, from Mikey's markup),
## and how wide the flights are. The rest of each front has the walkway's gold railing.
const LANDING_A_STAIRS := Vector2(14.5, 63.0) + LANDING_A_SHIFT
const LANDING_B_STAIRS := Vector2(-12.97, 60.69)
const LANDING_STAIRS_W := 2.0
## Escalator tops on the railing and the way each runs down: A-B (up from the ground floor, with
## stairs on its east side) in the west, E-G (down to the soda island) in the east.
const ESC_UP_TOP := Vector2(-6.4, 48.6)
const ESC_UP_HEADING := Vector2(-0.12, 0.99)
const ESC_DOWN_TOP := Vector2(13.35, 42.15)
const ESC_DOWN_HEADING := Vector2(0.64, 0.77)
## Silver pillars standing at the atrium edge (from the photos at C, D, E and K).
const PILLARS := [Vector2(15.2, 43.3), Vector2(1.1, 42.1), Vector2(23.3, 52.9), Vector2(-10.7, 50.3), Vector2(19.6, 47.3)]
const C_SILVER := Color(0.72, 0.74, 0.78)
const C_UNDERSIDE := Color(0.16, 0.12, 0.17)  ## the walkway's underside, seen from the ground floor
## What clearing the debris at an escalator top costs; it opens the ground floor.
const ESC_DEBRIS_COST := 1250

const P := preload("res://scripts/purchasables.gd")
const EscalatorScript := preload("res://scripts/escalator.gd")
const CineRail := preload("res://scripts/cine_rail.gd")

var outer: Array  ## the whole outer wall, OUTER_EAST + OUTER_WEST
## The railing's invisible wall where each escalator leaves it: [size, position, basis] per piece,
## keyed by the escalator top. They belong to the debris door there, so they go when it is cleared.
var _rail_gaps := {}


func build_walkway(root_node: Node3D, nav_region: Node3D, outer_wall: Array) -> void:
	root = root_node
	nav = nav_region
	outer = outer_wall
	c = Vector2(5.0, 58.9)  # middle of the atrium, for the sculptures and the atrium lights
	_walkway_floor()
	_atrium_edge()
	_pillars()
	_walkway_ceiling()
	_walkway_underside()
	_escalator(ESC_UP_TOP, ESC_UP_HEADING, true)
	_escalator(ESC_DOWN_TOP, ESC_DOWN_HEADING, false)
	_sculptures()
	_walkway_lights()


## The walkway polygon (outer wall, then back along the railing).
func walkway_polygon() -> PackedVector2Array:
	var poly := PackedVector2Array(outer)
	for i in range(RAIL.size() - 2, 0, -1):
		poly.append(RAIL[i])
	return poly


## The lobby, the ground floor's playable floor: round the far wall (skipping the landings, along
## their fronts), then back along LOBBY_SOUTH.
static func ground_polygon() -> PackedVector2Array:
	var poly := PackedVector2Array([NORTH[1], NORTH[LANDING_A[0]]])
	poly.append(LANDING_A_FRONT[1])
	poly.append(LANDING_A_FRONT[0])
	for i in range(LANDING_A[1], LANDING_B[0] + 1):
		poly.append(NORTH[i])
	for i in range(LANDING_B_FRONT.size() - 1, -1, -1):
		poly.append(LANDING_B_FRONT[i])
	for i in range(LANDING_B[1] + 1, NORTH.size()):
		poly.append(NORTH[i])
	for p: Vector2 in LOBBY_SOUTH:
		if p != poly[poly.size() - 1]:
			poly.append(p)
	return poly


## One raised landing's outline (LANDING_A or LANDING_B, with its front): along NORTH from its
## first index to its last, then back along the front, which is listed from that last end round to
## the first.
static func landing_polygon(span: Array, front: Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for i in range(span[0], span[1] + 1):
		poly.append(NORTH[i])
	for p: Vector2 in front:
		poly.append(p)
	return poly


## The dark overhang over each raised landing (Mikey's photo of auditoriums 1-3): the landing's
## outline grown OVERHANG_OUT out over the lobby, from OVERHANG_Y0 to OVERHANG_Y1 above the lobby
## floor, held up by silver pillars on the lobby floor just off the landing's front (from Mikey's
## markup of that photo: one each side of landing A's stairs and one at its west end; landing B's
## third is the ring-light pillar, PILLARS' (-10.7, 50.3)).
const OVERHANG_OUT := 0.5
const OVERHANG_Y0 := 5.0
const OVERHANG_Y1 := 9.5
const LANDING_A_PILLARS := [Vector2(16.55, 61.63) + LANDING_A_SHIFT, Vector2(9.17, 64.88) + LANDING_A_SHIFT, Vector2(5.75, 65.05) + LANDING_A_SHIFT]
const LANDING_B_PILLARS := [Vector2(-14.13, 57.3), Vector2(-12.75, 53.0)]
## The corner between the lobby and the front hall (NORTH[CUT_CORNER], beside Pack-a-Punch), opened
## up at ground level from Mikey's screenshot markup: the far wall is cut back CORNER_CUT along both
## of its sides up to OVERHANG_Y0, so players walk under the corner, which stands on two silver
## pillars (one at the corner, one where the cut starts on the lobby side).
const CUT_CORNER := 10
const CORNER_CUT := 2.4


## The opened corner's floor: the corner, the cut's end on the lobby side, the point behind them,
## the cut's end on the front hall side.
static func corner_cut_polygon() -> PackedVector2Array:
	var c: Vector2 = NORTH[CUT_CORNER]
	var p1: Vector2 = c + (NORTH[CUT_CORNER - 1] - c).normalized() * CORNER_CUT
	var p2: Vector2 = c + (NORTH[CUT_CORNER + 1] - c).normalized() * CORNER_CUT
	return PackedVector2Array([c, p1, p1 + p2 - c, p2])


static func overhang_polygon(span: Array, front: Array) -> PackedVector2Array:
	return Geometry2D.offset_polygon(landing_polygon(span, front), OVERHANG_OUT, Geometry2D.JOIN_MITER)[0]


## The atrium polygon (far wall, then back along the railing).
static func atrium_polygon() -> PackedVector2Array:
	var poly := PackedVector2Array(NORTH)
	for i in range(RAIL.size() - 2, 0, -1):
		poly.append(RAIL[i])
	return poly


## Unit normal of the edge a→b pointing into the polygon (whose winding sets the side).
static func inward(a: Vector2, b: Vector2, poly: PackedVector2Array) -> Vector2:
	var u := (b - a).normalized()
	var left := Vector2(-u.y, u.x)
	var area := 0.0
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		area += p.x * q.y - q.x * p.y
	return left if area > 0.0 else -left


# ---------------------------------------------------------------- floor and atrium
## The carpeted walkway floor at y 0: one flat polygon, walkable and on the navmesh.
func _walkway_floor() -> void:
	var m := _carpet_mat().duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flat_floor(walkway_polygon(), 0.0, m, "WalkwayFloor")


## A flat floor over poly at height y in material m: a mesh, and (named name) a walkable collider
## on the navmesh; or, on another collision layer, one off it.
func _flat_floor(poly: PackedVector2Array, y: float, m: Material, name: String, layer := 1) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.is_empty():
		push_error("cineplex: %s's outline does not triangulate" % name)
	var faces := PackedVector3Array()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx:
		var v := _at(poly[i], y)
		faces.append(v)
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
	var mi := _mesh(st.commit(), m, Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	(nav if layer == 1 else root).add_child(body)


## Along the railing: the balcony's edge (purple, a cream stripe, a stainless band along the top), the
## railing (cine_rail.gd: yellow posts, maroon mesh, silver top rail), and an invisible 2.2 m wall so nobody falls or jumps in. The rail is left open
## over the escalator tops; the invisible wall there goes to the debris door (_rail_gaps).
func _atrium_edge() -> void:
	var purple := _m(C_PURPLE)
	var cream := _m(C_CREAM, 0.15)
	var lip := _m(CineRail.C_STEEL, 0.12, 0.5, 0.3)
	var poly := atrium_polygon()
	for i in RAIL.size() - 1:
		var a: Vector2 = RAIL[i]
		var b: Vector2 = RAIL[i + 1]
		var len_ := a.distance_to(b)
		var u := (b - a) / len_
		var into_atrium := inward(a, b, poly)
		var basis := _facing(into_atrium)
		var mid := (a + b) * 0.5
		# Balcony face, just on the atrium side of the edge, as deep as the walkway's slab.
		var f := mid + into_atrium * 0.03
		_box(Vector3(len_ + 0.04, SLAB_T + 0.12, 0.06), purple, _at(f, -(SLAB_T + 0.1) * 0.5), basis)
		_box(Vector3(len_ + 0.04, 0.3, 0.07), cream, _at(f, -0.8), basis)
		_box(Vector3(len_ + 0.04, 0.2, 0.08), lip, _at(f, -0.05), basis)
		# Railing in pieces about 2 m long, each with a post at its start.
		var n := maxi(1, int(round(len_ / 2.0)))
		for k in n:
			var p0 := a + u * (len_ * k / n)
			var p1 := a + u * (len_ * (k + 1) / n)
			var pm := (p0 + p1) * 0.5
			var wall := [Vector3(p0.distance_to(p1) + 0.05, 2.2, 0.15), _at(pm, 1.1), basis]
			var gap := Vector2.INF
			if pm.distance_to(ESC_UP_TOP) < 2.4:
				gap = ESC_UP_TOP
			elif pm.distance_to(ESC_DOWN_TOP) < 1.4 and (pm - ESC_DOWN_TOP).dot(ESC_DOWN_HEADING) < 0.0:
				# (only the half the landing covers: beside the escalator itself it is a drop)
				gap = ESC_DOWN_TOP
			if gap != Vector2.INF:
				_rail_gaps[gap] = _rail_gaps.get(gap, []) + [wall]
				continue
			_solid(wall[0], wall[1], wall[2])
			CineRail.build(root, _at(p0, 0.0), _at(p1, 0.0), Vector3(into_atrium.x, 0, into_atrium.y))


## Big silver pillars at the atrium edge, from the ground floor to the ceiling.
func _pillars() -> void:
	var silver := _m(C_SILVER, 0.08, 0.6, 0.3)
	for p: Vector2 in PILLARS:
		_cyl(0.42, 0.42, CEIL_Y - GROUND_Y, silver, _at(p, (CEIL_Y + GROUND_Y) * 0.5), Basis.IDENTITY, null, 24)
		for y: float in [1.5, GROUND_Y + 1.5]:  # solid on both floors
			var body := StaticBody3D.new()
			body.collision_mask = 0
			body.position = _at(p, y)
			var shape := CylinderShape3D.new()
			shape.radius = 0.42
			shape.height = 3.0
			var col := CollisionShape3D.new()
			col.shape = shape
			body.add_child(col)
			nav.add_child(body)


## One dark-blue ceiling over the whole stage, with silver ducts and lighting trusses over the
## atrium, as in the photos.
func _walkway_ceiling() -> void:
	Geo.box(root, Vector3(-0.5, CEIL_Y + 0.25, 54.2), Vector3(71.0, 0.5, 41.6), C_CEIL, 64)
	var duct := _m(Color(0.6, 0.62, 0.66), 0.05, 0.9, 0.35)
	var dark := _m(Color(0.08, 0.08, 0.1), 0.0, 0.5, 0.6)
	for k in 3:
		var z := 51.9 + k * 7.0
		_rod(Vector3(-28.0, CEIL_Y - 0.7 - k * 0.2, z), Vector3(30.0, CEIL_Y - 0.7 - k * 0.2, z), 0.45, duct, null, 14)
	_rod(Vector3(8.0, CEIL_Y - 1.4, 40.9), Vector3(8.0, CEIL_Y - 1.4, 71.9), 0.3, duct, null, 12)
	for k in 5:
		var x := -12.0 + k * 8.0
		_box(Vector3(0.3, 0.3, 18.0), dark, Vector3(x, CEIL_Y - 2.2, 60.9))


## The walkway's underside, the ground floor's ceiling under it: a dark plane SLAB_T below the
## walkway floor, with a few downlights set in it.
func _walkway_underside() -> void:
	var poly := walkway_polygon()
	var idx := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx:
		st.set_normal(Vector3.DOWN)
		st.add_vertex(_at(poly[i], -SLAB_T))
	var m := _m(C_UNDERSIDE, 0.0, 0.0, 0.9).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(st.commit(), m, Vector3.ZERO)
	_downlights(poly, -SLAB_T, 2.6, 0.8)


## Rows of small recessed downlights (photos) in a ceiling over the floor plan poly, whose
## underside is at y: lit warm-white discs in thin dark trims, every spacing metres, at least
## margin in from its edges. Looks only (one multimesh each), no light cast.
func _downlights(poly: PackedVector2Array, y: float, spacing: float, margin: float) -> void:
	var inner := Geometry2D.offset_polygon(poly, -margin, Geometry2D.JOIN_MITER)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p: Vector2 in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var spots: Array = []
	var x := lo.x + spacing * 0.5
	while x < hi.x:
		var z := lo.y + spacing * 0.5
		while z < hi.y:
			for r: PackedVector2Array in inner:
				if Geometry2D.is_point_in_polygon(Vector2(x, z), r):
					spots.append(Vector2(x, z))
					break
			z += spacing
		x += spacing
	if spots.is_empty():
		return
	for part: Array in [[0.11, 0.02, _m(Color(0.05, 0.05, 0.06), 0.0, 0.5, 0.5)], [0.075, 0.03, _m(Color(1.0, 0.93, 0.8), 3.0)]]:
		var cm := CylinderMesh.new()
		cm.top_radius = part[0]
		cm.bottom_radius = part[0]
		cm.height = part[1]
		cm.radial_segments = 12
		cm.rings = 1
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cm
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, _at(spots[i], y - 0.005)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = part[2]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)


# ---------------------------------------------------------------- escalators
## An escalator from the railing at top down into the atrium, heading that way, with glass sides
## and black handrails (and carpeted stairs beside it on its left, going down, when stairs). Both
## are walkable ramps (30°, on the navmesh), with invisible walls along their outer sides so nobody
## drops off into the back rooms. Debris across the top blocks them until it is bought (_debris).
func _escalator(top: Vector2, heading: Vector2, stairs: bool) -> void:
	var h := heading.normalized()
	var lat := Vector2(-h.y, h.x)
	var run := _esc_run()
	var rise := -GROUND_Y
	var length := sqrt(run * run + rise * rise)
	var fwd := Vector3(h.x, 0, h.y)
	var slope := (fwd * run + Vector3(0, -rise, 0)).normalized()
	var up := slope.cross(Vector3(lat.x, 0, lat.y)).normalized()
	if up.y < 0.0:
		up = -up
	var basis := Basis(up.cross(-slope).normalized(), up, -slope)
	var steel := _m(Color(0.65, 0.66, 0.7), 0.05, 0.9, 0.3)
	var step_m := _m(Color(0.3, 0.3, 0.32), 0.0, 0.8, 0.35)
	var riser := _m(Color(0.08, 0.08, 0.09), 0.0, 0.6, 0.5)
	var glass := _m(Color(0.72, 0.85, 0.92), 0.05, 0.0, 0.03, 0.22)
	var rail := _m(Color(0.03, 0.03, 0.035), 0.0, 0.0, 0.12)  # glossy black rubber
	var comb := _m(Color(1.0, 0.8, 0.1), 0.6)
	# Beside the stairs; or, for the down escalator (which runs along the atrium edge), out over
	# the atrium, clear of the walkway, with a landing at its top that the walkway steps onto.
	var esc_off := 1.35 if stairs else 1.0
	var lo := lat * esc_off
	var a := _at(top + lo, 0.0)
	var b := _at(top + lo + h * run, GROUND_Y)
	var mid := (a + b) * 0.5
	_box(Vector3(1.35, 0.7, length), steel, mid - up * 0.45, basis)  # truss
	# The running part (escalator.gd): its steps travel once the power is on, the up one (beside
	# the stairs) from the bottom to the top and the down one from the top to the bottom, and its
	# belt carries whoever stands on the treads.
	var esc := EscalatorScript.new()
	esc.name = "EscalatorUp" if stairs else "EscalatorDown"
	esc.top = a
	esc.bottom = b
	esc.goes_up = stairs
	root.add_child(esc)
	var n := int(length / 0.42)
	esc.edge = 0.5 / n
	for i in n:
		var tread := Node3D.new()
		tread.position = a.lerp(b, (i + 0.5) / n)
		esc.add_child(tread)
		_box(Vector3(1.0, 0.2, 0.4), step_m, up * 0.02 + Vector3(0, 0.08, 0), _facing(h), tread)
		# Dark grooves across the tread, the yellow edge line at its nose and down both sides
		# (photos), and a dark riser.
		for g in 5:
			_box(Vector3(0.86, 0.006, 0.012), riser, Vector3(0, 0.181, 0) + fwd * (-0.15 + g * 0.065), _facing(h), tread)
		_box(Vector3(1.0, 0.03, 0.03), comb, Vector3(0, 0.19, 0) + fwd * 0.19, _facing(h), tread)
		for sd: float in [-0.47, 0.47]:
			var side3 := Vector3(lat.x, 0, lat.y) * sd
			_box(Vector3(0.05, 0.012, 0.4), comb, Vector3(0, 0.183, 0) + side3, _facing(h), tread)
		_box(Vector3(1.0, 0.16, 0.02), riser, Vector3(0, 0.08, 0) - fwd * 0.2, _facing(h), tread)
		esc.steps.append([tread, (i + 0.5) / n, Vector3.ZERO])
	var belt := Area3D.new()
	belt.collision_layer = 0
	belt.collision_mask = 2 | 16  # zombies and the player
	belt.monitorable = false
	var belt_shape := BoxShape3D.new()
	belt_shape.size = Vector3(1.3, 2.0, length)
	var belt_col := CollisionShape3D.new()
	belt_col.shape = belt_shape
	belt.add_child(belt_col)
	belt.transform = Transform3D(basis, (a + b) * 0.5 + up * 1.0)
	esc.add_child(belt)
	esc.belt = belt
	for s: float in [-0.6, 0.6]:
		var off := Vector3(lat.x, 0, lat.y) * s
		_box(Vector3(0.03, 0.9, length), glass, mid + off + up * 0.5, basis)
		_box(Vector3(0.09, 0.07, length + 0.6), rail, mid + off + up * 0.98, basis)
		# Steel skirt panels along the foot of the glass, inside.
		_box(Vector3(0.02, 0.22, length), steel, mid + off * 0.93 + up * 0.13, basis)
	_box(Vector3(1.3, 0.05, 1.6), steel, _at(top + lo + h * (run + 0.8), GROUND_Y + 0.02), _facing(h))
	# The down escalator's ramp is wider than it looks (2.3 m, out under its cladding) so the walkable
	# strip left between its walls, less the agent radius each side, is 1.3 m (five navmesh cells)
	# and not four: at four, a small shift in the navmesh grid (any change to the stage's extent)
	# cut it off from the walkway at its top and zombies stopped using it.
	_ramp(a, b, 2.0 if stairs else 2.3, up, basis)
	var lat3 := Vector3(lat.x, 0, lat.y)
	# The down escalator has walls on both sides: they stand just outside its ramp's edges (1.2).
	# Any further in and the strip between them is too narrow on the slope for the navmesh, and
	# zombies never use it.
	var wall_off := 0.72 if stairs else 1.2
	_solid(Vector3(0.1, 2.4, length), mid + lat3 * wall_off + up * 1.0, basis)
	if not stairs:
		_solid(Vector3(0.1, 2.4, length), mid - lat3 * wall_off + up * 1.0, basis)
	if not stairs:
		# Clad its sides in steel panels from the floor up to a straight edge just above the steps, and
		# fill underneath, so it reads as one solid flight with nothing open below it.
		var clad := _m(Color(0.6, 0.61, 0.66), 0.03, 0.35, 0.45).duplicate() as StandardMaterial3D
		clad.cull_mode = BaseMaterial3D.CULL_DISABLED
		var on := func(t: float, s: float, dy: float) -> Vector3:
			return _at(top + lo + lat * s + h * t, -t * rise / run + dy)
		for s: float in [-0.8, 0.8]:
			_quad([_at(top + lo + lat * s, GROUND_Y), on.call(0.0, s, 0.22), on.call(run, s, 0.22), _at(top + lo + lat * s + h * run, GROUND_Y)], clad)
			_rod(on.call(0.0, s, 0.22), on.call(run, s, 0.22), 0.025, _m(CineRail.C_STEEL, 0.12, 0.5, 0.3))
		_quad([_at(top + lo - lat * 0.8, GROUND_Y), _at(top + lo - lat * 0.8, 0.0), _at(top + lo + lat * 0.8, 0.0), _at(top + lo + lat * 0.8, GROUND_Y)], clad)
		var t_end := (rise - 0.3) * run / rise
		var pts := PackedVector3Array()
		for s: float in [-0.8, 0.8]:
			pts.append(_at(top + lo + lat * s, GROUND_Y))
			pts.append(on.call(0.0, s, -0.25))
			pts.append(_at(top + lo + lat * s + h * t_end, GROUND_Y))
			pts.append(on.call(t_end, s, -0.25))
		_solid_hull(pts)
		var land := top + lo - h * 1.2
		_box(Vector3(2.4, 0.06, 2.4), steel, _at(land, -0.03), _facing(h))
		_box(Vector3(2.5, 0.4, 2.4), steel, _at(land, -0.26), _facing(h))
		_solid(Vector3(2.4, 0.2, 2.4), _at(land, -0.1), _facing(h))
		# The landing sits out over the atrium: gold railing along its outer side, up to the
		# escalator's glass, and across its far end out to the walkway's railing. The railing and the
		# post on the far side stand as wide apart as the ramp's walls: any closer and the navmesh's
		# strip across the top, less the agent radius each side, is under 1 m and a small shift in its
		# grid cuts the escalator off from the walkway.
		var c := top + lo
		_gold_rail(c + lat * 1.2 - h * 2.4, c + lat * 1.2)
		_gold_rail(c - lat * 0.2 - h * 2.4, c + lat * 1.2 - h * 2.4)
		# Close the slot between the escalator's side and the walkway railing at the escalator's top.
		_solid(Vector3(0.45, 2.2, 0.15), _at(c - lat * 1.28, 1.1), _facing(h))
	if stairs:
		# Carpeted stairs beside it, as in the photos at A and B: solid steps down to the floor, cream
		# side panels with a stainless band along their straight top edge (above the nosings), and the
		# walkway's railing (cine_rail.gd) on both sides. Nothing is open underneath.
		var so := lat * -0.6
		var steps := int(rise / 0.18)
		var tread := run / steps
		var carpet := _carpet_mat()
		for i in steps:
			var y_top := -(i + 1) * rise / steps + 0.18
			var p := top + so + h * (tread * (i + 0.5))
			var hgt := y_top - GROUND_Y
			_box(Vector3(1.6, hgt, tread + 0.02), carpet, _at(p, GROUND_Y + hgt * 0.5), _facing(h))
		var side := _m(C_CREAM, 0.08, 0.0, 0.7).duplicate() as StandardMaterial3D
		side.cull_mode = BaseMaterial3D.CULL_DISABLED
		var band := _m(CineRail.C_STEEL, 0.12, 0.5, 0.3).duplicate() as StandardMaterial3D
		band.cull_mode = BaseMaterial3D.CULL_DISABLED
		# A point on the flight: t metres along it, lateral s from its centre, dy above the nosing line.
		var at := func(t: float, s: float, dy: float) -> Vector3:
			return _at(top + so + lat * s + h * t, -t * rise / run + dy)
		for s: float in [-0.83, 0.83]:
			# Side panel (stringer): cream from the floor up to a straight edge 0.2 above the
			# nosings, its top 0.4 m a stainless band (a hair proud of it).
			_quad([_at(top + so + lat * s, GROUND_Y), at.call(0.0, s, -0.2), at.call(run, s, -0.2), _at(top + so + lat * s + h * run, GROUND_Y)], side)
			var sb := s * 1.006
			_quad([at.call(0.0, sb, -0.2), at.call(0.0, sb, 0.2), at.call(run, sb, 0.2), at.call(run, sb, -0.2)], band)
			# Railing, as on the walkway.
			CineRail.build(root, at.call(0.0, s, 0.2), at.call(run, s, 0.2), Vector3(lat.x, 0, lat.y) * signf(s), 0.9)
		_ramp(_at(top + so, 0.0), _at(top + so + h * run, GROUND_Y), 2.2, up, basis)
		# The flight's open side: an invisible wall so nobody steps off it.
		var sa := _at(top + so - lat * 0.85, 0.0)
		var sb := _at(top + so - lat * 0.85 + h * run, GROUND_Y)
		_solid(Vector3(0.1, 2.4, length), (sa + sb) * 0.5 - lat3 * 0.05 + up * 1.0, basis)
		# Solid under the flight, below its ramp, so nothing walks or paths underneath.
		var t_end := (rise - 0.3) * run / rise
		var pts := PackedVector3Array()
		for s: float in [-0.8, 0.8]:
			pts.append(_at(top + so + lat * s, GROUND_Y))
			pts.append(at.call(0.0, s, -0.25))
			pts.append(_at(top + so + lat * s + h * t_end, GROUND_Y))
			pts.append(at.call(t_end, s, -0.25))
		_solid_hull(pts)
	_debris(top, top + lat * (0.375 if stairs else esc_off * 0.5), h, 3.6 if stairs else 2.0)


## A straight run of the walkway's railing (cine_rail.gd) from a to b on the walkway's level, with an
## invisible 2.2 m wall, as along the atrium edge. Its posts bow out to the left of a→b.
func _gold_rail(a: Vector2, b: Vector2) -> void:
	var u := (b - a).normalized()
	var basis := _facing(Vector2(-u.y, u.x))
	var pm := (a + b) * 0.5
	var len_ := a.distance_to(b)
	_solid(Vector3(len_ + 0.05, 2.2, 0.15), _at(pm, 1.1), basis)
	CineRail.build(root, _at(a, 0.0), _at(b, 0.0), Vector3(-u.y, 0, u.x))

## A flat four-sided panel through the corners pts (in order), seen from both sides.
func _quad(pts: Array, mat: StandardMaterial3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.add_vertex(pts[i])
	_mesh(st.commit(), mat, Vector3.ZERO)


## An invisible solid (layer 1, on the navmesh) shaped as the convex hull of the world points pts.
func _solid_hull(pts: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	nav.add_child(body)


## A walkable slope from a (top) to b (bottom), width wide, its surface on the line a-b: invisible,
## on the navmesh. up and basis are the escalator's.
func _ramp(a: Vector3, b: Vector3, width: float, up: Vector3, basis: Basis) -> void:
	_solid(Vector3(width, 0.2, a.distance_to(b)), (a + b) * 0.5 - up * 0.1, basis)


## A heap of wreckage across an escalator top (top, on the railing), on the walkway at p: a buyable
## debris door (ESC_DEBRIS_COST, opens "cineplex_ground") with crates, planks, a toppled sign and a
## barrier on it, and the railing's invisible wall across the gap (_rail_gaps). Clearing it takes
## them all away.
func _debris(top: Vector2, p: Vector2, h: Vector2, width: float) -> void:
	var lat := Vector2(-h.y, h.x)
	var centre := p - h * 0.7
	var door := P.door(nav, _at(centre, 0.0), Vector3(-h.x, 0, -h.y), width + 0.6, 2.0, ESC_DEBRIS_COST, "cineplex_ground", "Debris", Color(0.42, 0.33, 0.22))
	# Everything below hangs off the door (freed when it is cleared), placed in world coordinates.
	var heap := Node3D.new()
	heap.transform = door.transform.affine_inverse()
	door.add_child(heap)
	for wall in _rail_gaps.get(top, []):
		var body := StaticBody3D.new()
		body.collision_mask = 0
		body.transform = Transform3D(wall[2], wall[1])
		var shape := BoxShape3D.new()
		shape.size = wall[0]
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		heap.add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(p.x * 100.0 + p.y))
	var colours := [Color(0.42, 0.33, 0.22), Color(0.35, 0.28, 0.2), Color(0.3, 0.3, 0.32), Color(0.5, 0.42, 0.3)]
	# Low crates in front, the rest piled up behind the door's price sign.
	for i in 11:
		var front := i < 6
		var q := centre + lat * rng.randf_range(-width * 0.5, width * 0.5) + h * (rng.randf_range(-0.6, -0.3) if front else rng.randf_range(0.35, 0.8))
		var size := Vector3(rng.randf_range(0.5, 1.2), rng.randf_range(0.25, 0.45) if front else rng.randf_range(0.3, 0.8), rng.randf_range(0.4, 0.9))
		var y := size.y * 0.5 + (0.0 if front else rng.randf_range(0.5, 1.2))
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-PI, PI), rng.randf_range(-0.4, 0.4)))
		_box(size, _m(colours[i % colours.size()], 0.0, 0.1, 0.9), _at(q, y), basis, heap)
	for i in 4:  # planks
		var q := centre + lat * rng.randf_range(-width * 0.4, width * 0.4) + h * 0.5
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-PI, PI), rng.randf_range(0.4, 1.1)))
		_box(Vector3(0.12, 2.4, 0.25), _m(Color(0.55, 0.42, 0.26), 0.0, 0.0, 0.9), _at(q, 0.9), basis, heap)
	# A striped barrier on top and a hand-written sign, above the price.
	var bb := _facing(-h)
	_box(Vector3(width * 0.8, 0.22, 0.08), _m(Color(0.95, 0.75, 0.1), 0.3), _at(centre - h * 0.55, 2.1), bb * Basis(Vector3.FORWARD, 0.12), heap)
	var sign_ := _label("KEEP OUT", _at(centre - h * 0.62, 2.5), 40, Color(0.95, 0.9, 0.8), bb)
	sign_.outline_size = 10
	sign_.reparent(heap)


# ---------------------------------------------------------------- sculptures and lights
## The hanging sculptures over the atrium, where you see them from the alcove and the walkway.
func _sculptures() -> void:
	_rocket(Vector3(3.0, 6.8, 51.9))
	_astronaut(Vector3(16.0, 5.6, 56.9))
	_hero(Vector3(-6.0, 6.6, 58.9))
	_robot(Vector3(9.0, 5.4, 63.9))


func _walkway_lights() -> void:
	var spots := [Vector2(29.0, 47.9), Vector2(24.0, 40.9), Vector2(17.0, 38.0), Vector2(10.0, 34.6),
		Vector2(4.0, 34.4), Vector2(-2.0, 35.9), Vector2(-4.5, 41.9), Vector2(-10.0, 44.4),
		Vector2(-15.5, 47.8)]
	for p: Vector2 in spots:
		Geo.light(root, _at(p, 6.5), Color(1.0, 0.85, 0.9), 1.1, 10.0)
	# The atrium: cool fill from the trusses and warm accents on the sculptures.
	Geo.light(root, Vector3(4.0, CEIL_Y - 2.6, 59.9), Color(0.55, 0.65, 1.0), 1.6, 22.0)
	Geo.light(root, Vector3(3.0, 8.5, 51.9), Color(1.0, 0.85, 0.6), 1.0, 8.0)
	Geo.light(root, Vector3(-6.0, 8.5, 58.9), Color(1.0, 0.8, 0.6), 1.0, 8.0)
	Geo.light(root, Vector3(13.0, 8.0, 59.9), Color(1.0, 0.8, 0.6), 1.0, 8.0)
