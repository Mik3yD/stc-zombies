extends RefCounted
## Builds the STC upper-level map in code, following Mikey's reference maps.
## Top-down: x = east(+)/west(-), z = south(+)/north(-). Metres. Everything is on the upper level.
##
##  Stage 1  THEATRE        x -10..10, z 0..28.5. Screen at the north wall. The room is the Blender model
##                          assets/models/theatre/stc_theatre.glb (floors, seats, details, colliders).
##                          Cross aisle (start) is level with the Cineplex at y=0; the front block
##                          AA–HH sits in a pit down to y=-1.6; the rear block A–L climbs to y=4.95, and the
##                          top row (L) backs onto the back wall.
##                          Exit hallways: a tunnel down each side (|x| 6..10) at cross-aisle height. Each
##                          opens into the room at row E (z 19.95), goes through the back wall and opens
##                          up into an exit lobby (z 28.7..33.2). The east lobby has a boarded exit door
##                          zombies break in (on its east wall), the Second Chance Soda machine and a pile
##                          of ripped-out seats. The west lobby has the Cinema Exit on its inner wall: double
##                          doors into the orange "8" alcove between the lobbies, which opens straight onto
##                          the Cineplex walkway (the real auditorium 8's doors, from Mikey's photos).
##                          Projection booth behind the back wall, above the top row: zombies break in
##                          through its window, drop onto row L, whose middle seats are ripped out, and walk
##                          along the row to a stair aisle. The projector's beam throws their shadows on the screen.
##  Stage 2  CINEPLEX       Upper walkway behind (south of) the theatre, reached through the Cinema Exit
##                          alcove: a crescent round an open atrium, after Mikey's stage 2 sketch and
##                          photos (cineplex_walkway.gd). Auditoriums 7 and 9-12 in rooms along its outer
##                          wall, 10 and 12 with boarded windows. Debris (a buyable zone, "cineplex_ground") blocks the two
##                          escalators down to the ground floor (cineplex_ground.gd): auditoriums 1-6,
##                          the concession, the soda island, the arcade, the box office and the glass
##                          front doors (zombie windows), and the Mall Entrance in the far wall.
##  Stage 3  FOOD COURT     Curved corridor heading east from the Mall Entrance, opening into the food
##                          court plaza.
##  Stage 4  UPPER LEVEL    The store loop around a central block of shops.
##
## Store signs use generic names. Rename them in STORES.
##
## Stages 1 and 2 are in world coordinates. Stages 3-5 are built in their own frame (the mall frame,
## where the corridor heads west), under a node placed by MALL_XFORM; their coordinates below are in
## that frame: MALL_XFORM * a position there gives the world position.

const Geo := preload("res://scripts/geo.gd")
const BarrierScript := preload("res://scripts/barrier.gd")
const P := preload("res://scripts/purchasables.gd")
const Walkway := preload("res://scripts/cineplex_walkway.gd")
const Ground := preload("res://scripts/cineplex_ground.gd")

const WALL_T := 0.4
const WIN_W := 1.6
const WIN_BOTTOM := 0.6
const WIN_TOP := 2.2
const THEATRE_MODEL := "res://assets/models/theatre/stc_theatre.glb"
const THEATRE_PIT := -1.6  ## Screen-level floor of the theatre (the cross aisle is at 0).
## Exit hallways. Must match HALL_* / VEST_* in art/blender/stc_theatre_blockout.py.
const HALL_X := 6.0        ## |x| of the tunnel's inner wall; the tunnel runs out to the side wall
const HALL_MOUTH_Z := 19.95  ## where the tunnel opens into the theatre (row E)
const HALL_H := 3.2        ## tunnel / lobby ceiling height
const LOBBY_X := 3.0       ## exit lobby runs from |x| = LOBBY_X to the side wall
const LOBBY_Z := 33.2      ## inside face of the lobby's far wall (the exit door)
const RUBBLE_X := 5.6      ## the east lobby's seat pile runs from its inner wall out to this x
const CINEMA_EXIT_W := 2.4  ## Cinema Exit door (west exit lobby → the alcove onto the Cineplex)
const CINEMA_EXIT_H := 3.0
const SOUTH_SEG := 4  ## the walkway's south wall, with the "8" alcove (cineplex_walkway.gd's OUTER_EAST)
const EXIT_WINDOW_D := 1.5  ## the east exit lobby's boarded exit door, along its outer wall from z 28.5
const THEATRE_NUMBER := 8  ## the theatre's auditorium number, on its sign over the alcove
const C_ALCOVE_WALL := Color(0.93, 0.6, 0.16)  ## the alcove's orange tiled walls
const C_ALCOVE_FLOOR := Color(0.23, 0.23, 0.24)
## The other auditoriums on the Cineplex walkway, from Mikey's markup of the upper level: each a room
## running along the outside of the walkway's outer wall, with an opening onto the walkway.
## [outer wall segment (see _cineplex), from and to (distance along it), depth out from the wall,
## the opening's from and to, the room's ends (at from, at to: "door": closed doors; "window":
## boarded, zombies break in from outside, beside the room; "wall"), number, and for a window, the
## zombies' ground beside the room: how far along past the end, how far out from the wall].
const AUDITORIUM_ROOMS := [
	[0, 0.94, 6.5, 2.5, 2.5, 5.0, "door", "window", 12, [3.8, 6.5]],
	[1, 0.74, 6.44, 2.5, 2.9, 5.1, "door", "wall", 11, []],
	[2, 0.3, 5.2, 2.5, 2.6, 4.8, "door", "window", 10, [2.1, 9.0]],
	[3, 2.3, 7.8, 2.5, 3.93, 6.13, "door", "door", 9, []],
	[6, 0.74, 7.24, 2.5, 2.74, 5.24, "door", "door", 7, []],
]
const AUD_ALCOVE_H := 3.2  ## the auditorium rooms' and alcoves' ceiling height
## The ground floor's auditoriums, each in an alcove in the atrium's far wall, from Mikey's ground
## floor maps: [Walkway.NORTH segment (from NORTH[i] to NORTH[i + 1]), distance along it, width,
## depth, number, far end ("window": boarded, zombies break in; "door": closed doors), how far the
## zombies' ground behind a window reaches].
## 1-3 in the east, 4-6 in the west; 2, 4 and 6 are boarded windows.
const GROUND_AUDITORIUMS := [
	[0, 3.6, 3.6, 3.0, 1, "door", 0.0],
	[5, 3.3, 3.6, 3.0, 2, "window", 8.0],
	[7, 3.1, 3.6, 3.0, 3, "door", 0.0],
	[13, 2.8, 3.6, 3.0, 4, "window", 8.0],
	[13, 7.6, 3.6, 3.0, 5, "door", 0.0],
	[14, 2.8, 3.6, 3.0, 6, "window", 8.0],
]
const AUD_PLATFORM := 0.6  ## the ground floor auditoriums' landings: four 0.15 m steps up
## The glass front of the building: the Walkway.NORTH segment, and where its two boarded doors (zombie
## windows) are along it.
const FRONT_SEG := 11
const FRONT_DOORS := [2.4, 6.2]
const C_FRONT_GLASS := Color(0.28, 0.4, 0.5)
## The top seat row (L). Must match the rear rows in art/blender/stc_theatre_blockout.py:
## CROSS_Z + REAR_RISE * 11 above the pit, the row starting at CROSS_Y1 + REAR_PITCH * 11.
const TOP_ROW_FLOOR := THEATRE_PIT + 1.6 + 0.45 * 11  ## y 4.95
const TOP_ROW_SEAT_Z := 15.75 + 1.05 * 11 + 0.5       ## z 27.8, the seats' centre line
const STAIR_AISLE_X := 3.64  ## |x| of the middle of each stair aisle
## Projection booth, behind the back wall above the top row. Its floor is BOOTH_RAISE above row L
## (BOOTH_RAISE in the Blender script), so the window looks out over the seats.
const BOOTH_RAISE := 0.9
const BOOTH_FLOOR := TOP_ROW_FLOOR + BOOTH_RAISE  ## y 5.85
## Where the projector's lens is (z). The booth ends 1.6 m behind it, short of the Cineplex walkway
## (whose wall there is at z LOBBY_Z + 0.4).
const BOOTH_LENS_Z := 31.4
const BOOTH_SPAWN := Vector2(2.4, 3.4)  ## how far behind the booth window its zombies appear
## Where the beam's light really starts (z), on the same line from the screen through the window:
## further back than the booth goes, so the beam and the shadows in it are the size they were when
## the booth was deep. What stands between it and the window (the booth's back wall, the Cineplex
## wall above the alcove, the projector) is on BEAM_SKIP_LAYER, which the beam neither lights nor
## takes shadows from.
const BEAM_ORIGIN_Z := 38.0
const BEAM_SKIP_LAYER := 1 << 19  ## render layer 20
const SCREEN_CENTRE := Vector3(0, 2.8, 0.5)  ## middle of the curved screen
const BOOTH_BEAM_ENERGY := 8.0   ## projector brightness
const BOOTH_HAZE := 0.15         ## how much of the beam you see in the air (0 = none)
const SCREEN_GLOW := 0.08        ## the screen's own glow outside the beam
const BEAM_ROWS := ["F", "G", "H", "I", "J", "K", "L"]  ## seat rows under the beam, which cast no shadow

const C_THEATRE_WALL := Color(0.14, 0.11, 0.13)
const C_CINEPLEX_WALL := Color(0.32, 0.12, 0.26)
const C_MALL_WALL := Color(0.78, 0.76, 0.72)
const C_STORE_GLASS := Color(0.35, 0.5, 0.6)

## Real store (from the map) → name shown in game.
const STORES := {
	"uncle_tetsu": "CHEESECAKE CO.",
	"urban_customz": "CUSTOM KICKS",
	"sukoshi": "SNACK SHOP",
	"urban_planet": "URBAN WEAR",
	"old_navy": "FAMILY FASHION",
	"wireless_wave": "WIRELESS",
	"indigo": "BOOKS & MORE",
	"lindt": "CHOCOLATIER",
	"yogen_fruz": "FROZEN YOGURT",
	"tim_hortons": "COFFEE & DONUTS",
	"jollibee": "CHICKENJOY",
	"sansotei": "RAMEN HOUSE",
	"chick_fil_a": "CHICKEN SANDWICH",
	"body_shop": "BODY CARE",
	"zara": "FAST FASHION",
	"uniqlo": "BASICS CO.",
	"aritzia": "BOUTIQUE",
	"lululemon": "ATHLEISURE",
	"foot_locker": "SNEAKER SHOP",
	"jd_sports": "SPORTS",
	"samsung": "TECH STORE",
	"coach": "LEATHER GOODS",
	"michael_kors": "HANDBAGS",
	"lenscrafters": "OPTICAL",
}

# The old Cineplex rotunda (24-sided, segment k centred at angle k*15°, 0° = east, 90° = south).
# Stage 2 is now the walkway (cineplex_walkway.gd); the ring is kept only because the mall
# corridor (stage 3) starts at its segment 15, and MALL_XFORM was worked out from it.
const ROT_R := 14.0
const ROT_N := 24
## Centre in the mall frame (see MALL_XFORM).
var rot_c := Vector2(-10.2 - 14.0 * cos(deg_to_rad(7.5)), 14.5)
const ROT_APOTHEM := 13.880230  ## ROT_R * cos(7.5°): centre to the middle of a wall segment
## Where stages 3-5 are placed: turned round (the corridor heads east) and down to the Cineplex ground
## floor (Walkway.GROUND_Y), so the corridor's mouth (the old ring's segment 15, from _rot_point(15)
## to _rot_point(16)) is the Mall Entrance in the atrium's far wall (Walkway.MALL_DOOR).
## World position = MALL_XFORM * position in the mall frame.
const MALL_XFORM := Transform3D(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-5.25, -5.5, 70.14))

# Flooded lower level, under the food court. Reached by a ramp down the old escalator well.
const LOWER_Y := -5.0  ## Lower-level floor height.
const WATER_DEPTH := 0.6  ## Knee-deep.
const LOWER_CEIL := -0.5  ## Underside of the food court floor.
## Escalator well in the food court floor, as a Rect2 in (x, z). The ramp runs down it from east to west.
const RAMP_HOLE := Rect2(-73.0, -6.0, 12.0, 3.0)
## Lower-level footprint in (x, z), the food court's.
const LOWER_RECT := Rect2(-86.0, -14.0, 31.5, 26.0)
const C_LOWER_WALL := Color(0.3, 0.33, 0.31)


## True when pos (world) is anywhere in the lower level (floor, water or the bottom of the ramp).
static func in_lower_level(pos: Vector3) -> bool:
	var p := MALL_XFORM.affine_inverse() * pos
	return p.y < LOWER_Y + 2.0 and LOWER_RECT.has_point(Vector2(p.x, p.z))


## True when pos (world, feet) is standing in the flood water.
static func in_water(pos: Vector3) -> bool:
	var p := MALL_XFORM.affine_inverse() * pos
	return p.y < LOWER_Y + WATER_DEPTH and LOWER_RECT.has_point(Vector2(p.x, p.z))

var root: Node3D
var nav: Node3D  ## the navigation region, or (for stages 3-5) the node under it placed by MALL_XFORM
var box_spots: Array = []
var theatre_model: Node3D  ## the theatre room model (its seat meshes are reused for the lobby seat pile)


func build(root_node: Node3D, nav_region: NavigationRegion3D) -> void:
	root = root_node
	nav = nav_region
	_theatre()
	_cineplex()
	var world_spots := box_spots.size()
	# Stages 3-5, in the mall frame: one node under the scene root and one under the navigation
	# region (so their colliders are baked into the navmesh), both placed by MALL_XFORM.
	var mall_root := Node3D.new()
	mall_root.name = "Mall"
	mall_root.transform = MALL_XFORM
	root_node.add_child(mall_root)
	var mall_nav := Node3D.new()
	mall_nav.name = "MallNav"
	mall_nav.transform = MALL_XFORM
	nav_region.add_child(mall_nav)
	root = mall_root
	nav = mall_nav
	_floors_and_ceilings()
	_corridor()
	_food_court()
	_upper_level()
	_lower_level()
	root = root_node
	nav = nav_region
	for i in range(world_spots, box_spots.size()):
		box_spots[i] = [MALL_XFORM * (box_spots[i][0] as Vector3), MALL_XFORM.basis * (box_spots[i][1] as Vector3)]


func box_locations() -> Array:
	return box_spots


# ================================================================ helpers
func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _yaw_basis(u: Vector2) -> Basis:
	return Basis(Vector3.UP, atan2(-u.y, u.x))


func _facing_basis(dir: Vector3) -> Basis:
	return Basis.looking_at(dir, Vector3.UP)


## Wall from a to b (x,z). interior is any point on the play side, used to work out "outward".
## feats: {"d": distance from a, "kind": "window" | "door", "w": width, "t": top, "label": text}
## A window feat may set "y": the height of the floor it sits on, above the wall's base (default 0),
## "depth": how far the zombies' ground behind it reaches (default 10 m; 0: none, the caller builds
## it) and "gw": how wide that ground is (default 5 m).
## Returns the outward normal.
## base: y of the bottom of the wall (windows sit WIN_BOTTOM above it). Door feats may set "b" (bottom
## of the opening above base) and "t" (top of the opening above base).
func _seg(a: Vector2, b: Vector2, h: float, color: Color, interior: Vector2, zone := "", feats: Array = [], base := 0.0) -> Vector2:
	var length := a.distance_to(b)
	var u := (b - a) / length
	var n := Vector2(-u.y, u.x)
	if n.dot((a + b) * 0.5 - interior) < 0.0:
		n = -n
	var openings: Array = []
	for f in feats:
		if f["kind"] == "window":
			var wy: float = f.get("y", 0.0)
			openings.append([f["d"] - WIN_W * 0.5, f["d"] + WIN_W * 0.5, wy + WIN_BOTTOM, wy + WIN_TOP])
		else:
			var w: float = f.get("w", 3.0)
			openings.append([f["d"] - w * 0.5, f["d"] + w * 0.5, f.get("b", 0.0), f.get("t", 3.5)])
	openings.sort_custom(func(x, y): return x[0] < y[0])
	h -= base
	var pieces: Array = []
	var cur := 0.0
	for o in openings:
		if o[0] > cur:
			pieces.append([cur, o[0], 0.0, h])
		if o[2] > 0.0:
			pieces.append([o[0], o[1], 0.0, o[2]])
		if o[3] < h:
			pieces.append([o[0], o[1], o[3], h])
		cur = o[1]
	if cur < length:
		pieces.append([cur, length, 0.0, h])
	var basis := _yaw_basis(u)
	for pc in pieces:
		var c2: Vector2 = a + u * ((pc[0] + pc[1]) * 0.5)
		Geo.box(nav, _v3(c2, base + (pc[2] + pc[3]) * 0.5), Vector3(pc[1] - pc[0], pc[3] - pc[2], WALL_T), color, 1, 0.0, basis)
	for f in feats:
		var p2: Vector2 = a + u * float(f["d"])
		var fy: float = base + float(f.get("y", 0.0))
		if f["kind"] == "window":
			_barrier(_v3(p2, fy), _v3(n), zone, f.get("depth", 10.0), f.get("gw", 5.0))
		if f.has("label"):
			_wall_label(p2 - n * 0.22, -n, f["label"], fy + 3.0, 44, Color(1, 0.85, 0.5))
	return n


## A closed run of walls through points.
func _walls(points: Array, h: float, color: Color, interior: Vector2, zone := "", feats_by_seg := {}) -> void:
	for i in points.size() - 1:
		_seg(points[i], points[i + 1], h, color, interior, zone, feats_by_seg.get(i, []))


## Point on the inside face of a wall plus the inward direction, for mounting things.
func _mount(a: Vector2, b: Vector2, d: float, interior: Vector2) -> Array:
	var u := (b - a).normalized()
	var n := Vector2(-u.y, u.x)
	if n.dot((a + b) * 0.5 - interior) < 0.0:
		n = -n
	var p := a + u * d - n * 0.2
	return [_v3(p), _v3(-n)]


func _wall_label(p: Vector2, inward: Vector2, text: String, y: float, size: int, color: Color) -> Label3D:
	var l := Geo.label(root, text, _v3(p, y), size, color)
	l.transform.basis = _facing_basis(_v3(-inward))
	return l


## Storefront: glass panel + lit sign on the inside face of a wall.
func _storefront(a: Vector2, b: Vector2, d: float, width: float, store_key: String, interior: Vector2) -> void:
	var m := _mount(a, b, d, interior)
	var pos: Vector3 = m[0]
	var inward: Vector3 = m[1]
	var basis := _facing_basis(-inward)
	Geo.deco(root, pos + inward * 0.02 + Vector3(0, 1.6, 0), Vector3(width, 2.6, 0.04), C_STORE_GLASS, 0.15, basis)
	Geo.deco(root, pos + inward * 0.03 + Vector3(0, 3.3, 0), Vector3(width, 0.6, 0.06), Color(0.1, 0.1, 0.12), 0.0, basis)
	var l := Geo.label(root, STORES.get(store_key, store_key), pos + inward * 0.1 + Vector3(0, 3.3, 0), 40, Color(1, 1, 1))
	l.transform.basis = basis


## depth: how far out the zombies' ground behind the window reaches (none if under 0.4 m); width:
## how wide it is.
func _barrier(pos: Vector3, outward: Vector3, zone: String, depth := 10.0, width := 5.0) -> void:
	var b = BarrierScript.new()
	b.zone = zone
	var basis := _facing_basis(outward)
	b.transform = Transform3D(basis, pos)
	root.add_child(b)
	Game.barriers.append(b)
	# Ground behind the window (inside the closed store / auditorium). Zombies only.
	if depth > 0.4:
		Geo.box(root, pos + outward * (0.4 + depth) * 0.5 + Vector3(0, -0.25, 0), Vector3(width, 0.5, depth - 0.4), Color(0.06, 0.06, 0.07), 8, 0.0, basis)
	Geo.light(root, pos + outward * 3.0 + Vector3(0, 2.5, 0), Color(0.5, 0.6, 0.8), 0.5, 7.0)


# ================================================================ floors / ceilings
func _floors_and_ceilings() -> void:
	# Stages 3-5 only (mall frame): the theatre's floors come from the Blender model (see _theatre),
	# the Cineplex's from cineplex_walkway.gd.
	# Corridor, food court plaza, connector, upper-level loop
	Geo.box(nav, Vector3(-46.35, -0.25, -2.0), Vector3(16.3, 0.5, 12.0), Color(0.6, 0.58, 0.55))
	# Food court plaza, x -86.2..-54.5, z -14.2..12.2, with the escalator well (RAMP_HOLE) cut out.
	var fc := Color(0.62, 0.6, 0.56)
	var hx0 := RAMP_HOLE.position.x
	var hx1 := RAMP_HOLE.end.x
	var hz0 := RAMP_HOLE.position.y
	var hz1 := RAMP_HOLE.end.y
	Geo.box(nav, Vector3(-70.35, -0.25, (-14.2 + hz0) * 0.5), Vector3(31.7, 0.5, hz0 + 14.2), fc)
	Geo.box(nav, Vector3(-70.35, -0.25, (hz1 + 12.2) * 0.5), Vector3(31.7, 0.5, 12.2 - hz1), fc)
	Geo.box(nav, Vector3((-86.2 + hx0) * 0.5, -0.25, (hz0 + hz1) * 0.5), Vector3(hx0 + 86.2, 0.5, hz1 - hz0), fc)
	Geo.box(nav, Vector3((hx1 - 54.5) * 0.5, -0.25, (hz0 + hz1) * 0.5), Vector3(-54.5 - hx1, 0.5, hz1 - hz0), fc)
	Geo.box(nav, Vector3(-91.2, -0.25, 0.0), Vector3(10.0, 0.5, 8.4), Color(0.6, 0.58, 0.55))
	Geo.box(nav, Vector3(-116.1, -0.25, 0.0), Vector3(40.2, 0.5, 48.4), Color(0.64, 0.62, 0.58))
	# Ceilings (player-only layer so zombies never path over them)
	var cc := Color(0.7, 0.7, 0.68)
	Geo.box(root, Vector3(-46.35, 7.3, -2.0), Vector3(16.3, 0.5, 12.0), cc, 64)
	Geo.box(root, Vector3(-70.35, 7.3, -1.0), Vector3(31.7, 0.5, 26.4), cc, 64)
	Geo.box(root, Vector3(-91.2, 7.3, 0.0), Vector3(10.0, 0.5, 8.4), cc, 64)
	Geo.box(root, Vector3(-116.1, 7.3, 0.0), Vector3(40.2, 0.5, 48.4), cc, 64)


# ================================================================ stage 1: theatre
func _theatre() -> void:
	var inside := Vector2(0, 14)
	var h := 10.0
	var pit := THEATRE_PIT
	# The room itself: Blender model exported by stc_theatre_blockout.py. Blender's +Y (away from
	# the screen) becomes +Z here, so the model is turned 180° and dropped so the cross aisle is at y=0.
	# It goes under the navigation region so its colliders are baked into the zombie navmesh.
	var model: Node3D = load(THEATRE_MODEL).instantiate()
	model.name = "TheatreModel"
	model.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, pit, 0))
	nav.add_child(model)
	theatre_model = model
	# Ceiling (player-only layer so zombies never path over it).
	Geo.box(root, Vector3(0, 10.25, 14.25), Vector3(20.4, 0.5, 28.9), Color(0.05, 0.05, 0.07), 64)

	# North (screen) wall.
	_seg(Vector2(-10, 0), Vector2(10, 0), h, C_THEATRE_WALL, inside, "", [], pit)
	# East wall: a boarded side exit on the flat part of the side aisle.
	_seg(Vector2(10, 0), Vector2(10, 28.5), h, C_THEATRE_WALL, inside, "theatre",
		[{"d": 5.0, "kind": "window"}], pit)
	# South (back) wall with an opening where each exit hallway passes through (cross-aisle height),
	# and the projection booth's window above the top row, which zombies break in through.
	var hall_w := 9.8 - HALL_X
	var hall_d := 10.0 - (HALL_X + 9.8) * 0.5
	_seg(Vector2(10, 28.5), Vector2(-10, 28.5), h, C_THEATRE_WALL, inside, "theatre",
		[{"d": hall_d, "kind": "door", "w": hall_w, "b": -pit, "t": -pit + HALL_H},
		{"d": 20.0 - hall_d, "kind": "door", "w": hall_w, "b": -pit, "t": -pit + HALL_H},
		{"d": 10.0, "kind": "window", "y": BOOTH_FLOOR - pit, "label": "PROJECTION", "depth": BOOTH_LENS_Z + 1.6 - 28.5}], pit)
	# Row L's middle seats are ripped out (art/blender/stc_theatre_blockout.py): zombies through the
	# booth window drop onto the floor there and walk along the row to a stair aisle.
	var booth_window = Game.barriers.back()
	booth_window.spawn_range = BOOTH_SPAWN
	booth_window.landing = Vector3(0, TOP_ROW_FLOOR + 0.05, TOP_ROW_SEAT_Z)
	for s: float in [-1.0, 1.0]:
		booth_window.row_exits.append(Vector3(s * STAIR_AISLE_X, TOP_ROW_FLOOR + 0.05, TOP_ROW_SEAT_Z - 0.3))
	# West wall (the way to the Cineplex is through the west exit lobby, see _exit_hallways).
	_seg(Vector2(-10, 28.5), Vector2(-10, 0), h, C_THEATRE_WALL, inside, "", [], pit)

	var title := Geo.label(root, "NOW SHOWING\nTHE LAST MALL WALK", Vector3(0, 2.9, 0.55), 110, Color(0.15, 0.15, 0.2))
	title.outline_size = 0
	# The title sits in the projector's beam: as a shadow caster it would black out its whole box.
	title.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_projection_booth(model)
	Geo.light(root, Vector3(0, 3.0, 4.5), Color(0.7, 0.8, 1.0), 1.6, 22.0, true)
	Geo.light(root, Vector3(-6, 8.5, 10), Color(1, 0.85, 0.7), 0.6, 15.0)
	Geo.light(root, Vector3(6, 8.5, 10), Color(1, 0.85, 0.7), 0.6, 15.0)
	Geo.light(root, Vector3(0, 8.5, 23), Color(1, 0.8, 0.6), 0.7, 14.0)
	# Wall buys (the self-revive perk is in the east exit lobby)
	P.wall_buy(nav, Vector3(9.8, 0, 14.5), Vector3.LEFT, "m14", 500)
	P.wall_buy(nav, Vector3(-9.8, pit, 3.5), Vector3.RIGHT, "double_barrel", 500)
	_exit_hallways()


## The projection booth behind the back wall, above the top row (L). Its projector shines through
## the booth window onto the screen, so a zombie at the window, or climbing through it, casts its
## shadow on the screen. The window is a boarded barrier (built with the back wall).
func _projection_booth(model: Node3D) -> void:
	var win := Vector3(0, BOOTH_FLOOR + (WIN_BOTTOM + WIN_TOP) * 0.5, 28.5)
	var aim := SCREEN_CENTRE
	# On the line from the screen through the window, so the beam fills the window.
	var lens := win + (win - aim) / (win.z - aim.z) * (BOOTH_LENS_Z - win.z)
	var fy := BOOTH_FLOOR
	var hw := 2.6
	var top := fy + 4.2
	var zb := 28.7
	var ze := BOOTH_LENS_Z + 1.6
	var c := Color(0.12, 0.1, 0.1)
	# Walls and ceiling: zombie-only collision (layer 8), outside the navigation region.
	for s: float in [-1.0, 1.0]:
		Geo.box(root, Vector3(s * (hw + 0.15), (fy + top) * 0.5, (zb + ze) * 0.5), Vector3(0.3, top - fy, ze - zb), c, 8)
	_skip_beam(Geo.box(root, Vector3(0, (fy + top) * 0.5, ze + 0.15), Vector3(hw * 2 + 0.6, top - fy, 0.3), c, 8))
	Geo.deco(root, Vector3(0, top + 0.15, (zb + ze) * 0.5), Vector3(hw * 2 + 0.6, 0.3, ze - zb + 0.3), c)
	# The projector: a body on a stand, with a lit lens.
	var dir := (aim - lens).normalized()
	var pb := Basis.looking_at(dir, Vector3.UP)
	_skip_beam(Geo.deco(root, lens + pb * Vector3(0, 0, 0.6), Vector3(0.7, 0.6, 1.0), Color(0.18, 0.18, 0.2), 0.0, pb))
	_skip_beam(Geo.deco(root, Vector3(lens.x, (fy + lens.y - 0.3) * 0.5, lens.z + 0.6), Vector3(0.25, lens.y - 0.3 - fy, 0.25), Color(0.1, 0.1, 0.1)))
	_skip_beam(Geo.deco(root, lens + pb * Vector3(0, 0, 0.08), Vector3(0.24, 0.24, 0.06), Color(1, 0.97, 0.85), 4.0, pb))
	# The beam: a shadowed spotlight at BEAM_ORIGIN_Z, behind the lens on the same line, wide
	# enough that the window frames it.
	var origin := win + (win - aim) / (win.z - aim.z) * (BEAM_ORIGIN_Z - win.z)
	var spot := SpotLight3D.new()
	spot.transform = Transform3D(pb, origin + dir * 0.05)
	spot.light_cull_mask = 0xFFFFF & ~BEAM_SKIP_LAYER
	spot.shadow_caster_mask = 0xFFFFF & ~BEAM_SKIP_LAYER
	spot.light_color = Color(1.0, 0.96, 0.86)
	spot.light_energy = BOOTH_BEAM_ENERGY
	# Range well past the screen: Godot's falloff reaches zero at the range, so a range just past
	# the screen would leave it almost unlit.
	spot.spot_range = (aim - origin).length() * 1.6
	spot.spot_attenuation = 0.2
	spot.spot_angle = rad_to_deg(atan(1.4 / absf(win.z - origin.z)))
	spot.spot_angle_attenuation = 0.4
	spot.shadow_enabled = true
	spot.shadow_bias = 0.05
	root.add_child(spot)
	_beam_haze(origin, win, aim)
	# The boards on the booth window let the light through (gaps between them), so only zombies
	# in the beam cast shadows on the screen.
	for bar in Game.barriers:
		if bar.global_position.distance_to(Vector3(win.x, fy, win.z)) < 0.5:
			for board in bar.board_meshes:
				board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The back rows (F-L) sit in the bottom of the beam; their shadows would black out the lower
	# half of the screen, so they don't cast any.
	for seat in model.find_children("Seat*", "", true, false):
		var row := String(seat.name).get_slice("_", 1).rstrip("0123456789")
		if row in BEAM_ROWS and seat is GeometryInstance3D:
			(seat as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Dim the screen's own glow so the projector's light, and the shadows in it, show.
	var screen := model.find_child("Screen", true, false) as MeshInstance3D
	if screen:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.85, 0.85, 0.88)
		sm.emission_enabled = true
		sm.emission = Color(0.55, 0.6, 0.7)
		sm.emission_energy_multiplier = SCREEN_GLOW
		sm.roughness = 1.0
		screen.material_override = sm
		# The screen catches the beam; casting a shadow of its own, it would shade itself.
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Puts node (a mesh, or a body's meshes) on BEAM_SKIP_LAYER: the projector beam passes through it.
func _skip_beam(node: Node) -> void:
	var meshes: Array = [node] if node is VisualInstance3D else node.find_children("*", "VisualInstance3D", true, false)
	for m: VisualInstance3D in meshes:
		m.layers = BEAM_SKIP_LAYER
		if m is GeometryInstance3D:
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A faint see-through wedge of light from the booth window to the screen (the dust in the beam).
## It is only a look: the shadows come from the spotlight.
func _beam_haze(lens: Vector3, win: Vector3, aim: Vector3) -> void:
	var t := (lens.z - aim.z) / (lens.z - win.z)
	var hx := WIN_W * 0.5
	var hy := (WIN_TOP - WIN_BOTTOM) * 0.5
	var near: Array[Vector3] = []
	var far: Array[Vector3] = []
	for corner in [Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)]:
		var p := Vector3(win.x + corner.x, win.y + corner.y, win.z - 0.25)
		near.append(p)
		far.append(lens + (Vector3(p.x, p.y, win.z) - lens) * t)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var j := (i + 1) % 4
		for v in [[near[i], 1.0], [far[i], 0.0], [far[j], 0.0], [near[i], 1.0], [far[j], 0.0], [near[j], 1.0]]:
			st.set_color(Color(1, 1, 1, v[1]))
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.55, 0.55, 0.5, BOOTH_HAZE)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## The two exit hallways' lobbies behind the theatre, plus signs and lights in the tunnels.
## The tunnels themselves (floor, inner wall, ceiling) are in the Blender model.
func _exit_hallways() -> void:
	var hall_c := (HALL_X + 9.8) * 0.5
	var lobby_d := LOBBY_Z - 28.3
	for s: float in [-1.0, 1.0]:
		var xi: float = s * (LOBBY_X - 0.2)
		var xo: float = s * 10.0
		var zf := LOBBY_Z + 0.2
		var inside := Vector2(s * (LOBBY_X + 9.8) * 0.5, (28.7 + LOBBY_Z) * 0.5)
		var lobby_mid := (28.7 + LOBBY_Z) * 0.5
		# Lobby walls. West: the inner wall has the Cinema Exit, double doors into the alcove onto
		# the Cineplex. East: the inner wall has the alcove's other doorway, broken and choked with the
		# seat pile; the outer wall has the boarded exit door zombies break in (its far wall backs onto
		# the Cineplex), and the far wall has the Second Chance Soda.
		_seg(Vector2(xo, zf), Vector2(xi, zf), HALL_H + 0.2, C_THEATRE_WALL, inside)
		if s < 0.0:
			_seg(Vector2(xi, 28.5), Vector2(xi, zf), HALL_H + 0.2, C_THEATRE_WALL, inside, "",
				[{"d": lobby_mid - 28.5, "kind": "door", "w": CINEMA_EXIT_W, "t": CINEMA_EXIT_H}])
			P.door(nav, Vector3(xi, 0, lobby_mid), Vector3.RIGHT, CINEMA_EXIT_W, CINEMA_EXIT_H, 750, "cineplex",
				"Cinema Exit", Color(0.07, 0.07, 0.09))
			_seg(Vector2(xo, 28.5), Vector2(xo, zf), HALL_H + 0.2, C_THEATRE_WALL, inside)
		else:
			_seg(Vector2(xi, 28.5), Vector2(xi, zf), HALL_H + 0.2, C_THEATRE_WALL, inside, "",
				[{"d": lobby_mid - 28.5, "kind": "door", "w": CINEMA_EXIT_W, "t": CINEMA_EXIT_H}])
			# The window is south of the middle, its zombies' ground narrow: auditorium 9's room is
			# just north of it, outside the walkway's wall.
			_seg(Vector2(xo, 28.5), Vector2(xo, zf), HALL_H + 0.2, C_THEATRE_WALL, inside, "theatre",
				[{"d": EXIT_WINDOW_D, "kind": "window", "label": "EXIT", "gw": 3.0}])
			# The soda machine stands on the far wall, over the floor the seat pile leaves.
			P.perk(nav, Vector3((RUBBLE_X + absf(xo) - 0.2) * 0.5, 0, LOBBY_Z), Vector3.FORWARD, "second_chance")
			_seat_blockade(xi)
		# Floor (through the doorway in the back wall) and ceiling.
		var fc := Vector3(inside.x, -0.25, 28.3 + lobby_d * 0.5)
		Geo.box(nav, fc, Vector3(abs(xo - xi), 0.5, lobby_d), Color(0.08, 0.07, 0.09))
		Geo.box(root, Vector3(fc.x, HALL_H + 0.25, fc.z), Vector3(abs(xo - xi), 0.5, lobby_d), Color(0.1, 0.1, 0.12), 64)
		# Lighting: dim warm strip in the tunnel, red emergency light in the lobby.
		Geo.light(root, Vector3(s * hall_c, HALL_H - 0.4, 22.5), Color(1, 0.75, 0.45), 0.5, 7.0)
		Geo.light(root, Vector3(s * hall_c, HALL_H - 0.4, 26.5), Color(1, 0.75, 0.45), 0.4, 6.0)
		Geo.light(root, Vector3(inside.x, HALL_H - 0.4, LOBBY_Z - 1.5), Color(1, 0.2, 0.12), 1.0, 7.0)
		var sign := Geo.label(root, "EXIT", Vector3(s * hall_c, HALL_H + 0.35, HALL_MOUTH_Z - 0.12), 70, Color(1, 0.15, 0.1))
		sign.outline_size = 0
		sign.rotation.y = PI  # face the cross aisle
		Geo.light(root, Vector3(s * hall_c, HALL_H + 0.1, HALL_MOUTH_Z - 0.8), Color(1, 0.2, 0.15), 0.5, 4.0)
	_cinema_exit_alcove()


## The alcove outside the Cinema Exit, as in Mikey's photos of auditorium 8: between the two exit
## lobbies, under the projection booth. The Cinema Exit's double doors are in its west wall (the west
## lobby's inner wall); its south side opens onto the Cineplex walkway. Its east
## wall has the other doorway (into the east lobby), its doors broken and the opening choked with
## ripped-out seats (_choked_doorway). Orange walls with a white diagonal grid, a grey floor, a white
## ceiling with downlights, and a big "8" on the north wall, straight ahead as you come in.
## Its west and east walls are the lobbies' inner walls; the north wall is the theatre's back wall.
func _cinema_exit_alcove() -> void:
	var x0 := -(LOBBY_X - 0.4)  # inside faces of the lobbies' inner walls
	var x1 := LOBBY_X - 0.4
	var z0 := 28.7  # inside face of the theatre's back wall
	var z1 := LOBBY_Z + 0.2  # where it meets the Cineplex walkway
	var w := x1 - x0
	var zc := (z0 + z1) * 0.5
	var h := HALL_H + 0.2
	# Floor, just under the Cineplex carpet where the two meet; and the ceiling.
	Geo.box(nav, Vector3(0, -0.27, (z0 - 0.2 + z1 + 0.3) * 0.5), Vector3(w + 0.4, 0.5, z1 + 0.3 - z0 + 0.2), C_ALCOVE_FLOOR)
	Geo.box(root, Vector3(0, h + 0.25, (z0 - 0.2 + z1) * 0.5), Vector3(w + 0.4, 0.5, z1 - z0 + 0.2), Color(0.86, 0.86, 0.84), 64)
	# Orange tiled lining on the three walls (the west and east ones have gaps for the doorways).
	var tile := _tile_mat()
	var lin := 0.03
	var door_z := (28.7 + LOBBY_Z) * 0.5
	var dz0 := door_z - CINEMA_EXIT_W * 0.5 - 0.1
	var dz1 := door_z + CINEMA_EXIT_W * 0.5 + 0.1
	var panels := [
		[Vector3(0, h * 0.5, z0 + lin), Vector3(w, h, 0.04)],
	]
	for x: float in [x0 + lin, x1 - lin]:
		panels.append([Vector3(x, h * 0.5, (z0 + dz0) * 0.5), Vector3(0.04, h, dz0 - z0)])
		panels.append([Vector3(x, h * 0.5, (dz1 + z1) * 0.5), Vector3(0.04, h, z1 - dz1)])
		panels.append([Vector3(x, (CINEMA_EXIT_H + 0.1 + h) * 0.5, door_z), Vector3(0.04, h - CINEMA_EXIT_H - 0.1, dz1 - dz0)])
	for pn in panels:
		var mi := Geo.deco(root, pn[0], pn[1], C_ALCOVE_WALL)
		mi.material_override = tile
	# Black baseboard.
	Geo.deco(root, Vector3(0, 0.08, z0 + 0.05), Vector3(w, 0.16, 0.04), Color(0.03, 0.03, 0.03))
	for z: Array in [[z0, dz0], [dz1, z1]]:
		Geo.deco(root, Vector3(x1 - 0.05, 0.08, (z[0] + z[1]) * 0.5), Vector3(0.04, 0.16, z[1] - z[0]), Color(0.03, 0.03, 0.03))
	# The big "8" and the screen's name on the north wall, straight ahead from the Cineplex.
	var face := _facing_basis(Vector3.FORWARD)
	var eight := Geo.label(root, str(THEATRE_NUMBER), Vector3(0.9, 2.45, z0 + 0.08), 170, Color(1.0, 0.86, 0.55))
	eight.transform.basis = face
	eight.outline_size = 0
	var name_ := Geo.label(root, "ULTRA SCREEN", Vector3(0.3, 1.55, z0 + 0.08), 52, Color(0.2, 0.24, 0.32))
	name_.transform.basis = face
	name_.outline_size = 0
	# Downlights.
	for z: float in [z0 + 1.2, z1 - 1.4]:
		Geo.deco(root, Vector3(0, h - 0.01, z), Vector3(0.22, 0.02, 0.22), Color(1, 0.97, 0.9), 3.0)
		Geo.light(root, Vector3(0, h - 0.3, z), Color(1, 0.95, 0.85), 0.9, 6.0)
	_choked_doorway(x1, door_z)


## The alcove's east doorway (wall face at x = face_x, centred on z = door_z), into the east exit
## lobby: its doors are broken, one fallen in and one hanging off, and the opening is stacked to the
## top with ripped-out seats, running on into the lobby's seat pile. It reads as a way through, but
## nobody gets past: one invisible box, solid to players and zombies (and baked into the navmesh),
## fills the doorway and the heap's foot in the alcove.
func _choked_doorway(face_x: float, door_z: float) -> void:
	var half_w := CINEMA_EXIT_W * 0.5
	var x_in := face_x - 0.75  # how far the heap spills into the alcove
	var x_out := LOBBY_X + 0.1  # just into the lobby's own pile
	var body := StaticBody3D.new()
	body.name = "ChokedDoorway"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(x_out - x_in, CINEMA_EXIT_H, CINEMA_EXIT_W + 0.2)
	cs.shape = box
	body.add_child(cs)
	body.position = Vector3((x_in + x_out) * 0.5, CINEMA_EXIT_H * 0.5, door_z)
	nav.add_child(body)
	# Dark frame round the opening, on the alcove side.
	var frame := Color(0.06, 0.06, 0.07)
	for s: float in [-1.0, 1.0]:
		Geo.deco(root, Vector3(face_x - 0.03, CINEMA_EXIT_H * 0.5, door_z + s * (half_w + 0.05)), Vector3(0.08, CINEMA_EXIT_H, 0.1), frame)
	Geo.deco(root, Vector3(face_x - 0.03, CINEMA_EXIT_H + 0.05, door_z), Vector3(0.08, 0.1, CINEMA_EXIT_W + 0.2), frame)
	var meshes := _seat_meshes()
	if meshes.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var heap := Node3D.new()
	heap.name = "DoorwaySeats"
	root.add_child(heap)
	# Seats heaped in the opening: a wide foot spilling into the alcove, narrowing up to the
	# header. [x from, x to, z half-width, y, how many, tip]
	var layers := [
		[x_in + 0.15, x_out, half_w + 0.1, 0.0, 6, 0.4],
		[x_in + 0.25, x_out, half_w, 0.5, 6, 1.4],
		[x_in + 0.45, x_out, half_w - 0.1, 1.05, 5, 1.6],
		[x_in + 0.55, x_out, half_w - 0.15, 1.6, 5, 1.6],
		[face_x - 0.1, x_out, half_w - 0.2, 2.15, 4, 1.8],
		[face_x - 0.05, x_out, half_w - 0.3, 2.6, 3, 1.8],
	]
	for l in layers:
		for i in int(l[4]):
			var px: float = rng.randf_range(l[0], l[1])
			var pz: float = door_z + ((i + 0.5) / float(l[4]) - 0.5) * 2.0 * float(l[2]) + rng.randf_range(-0.12, 0.12)
			var tip: float = l[5]
			var seat := MeshInstance3D.new()
			seat.mesh = meshes[rng.randi() % meshes.size()]
			seat.transform = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-tip, tip),
				rng.randf_range(-PI, PI), rng.randf_range(-tip, tip))), Vector3(px, l[3], pz))
			heap.add_child(seat)
	# The broken doors: one fallen in, lying across the foot of the heap; one hanging off its top
	# hinge at the north jamb.
	var leaf := Color(0.07, 0.07, 0.09)
	var leaf_w := half_w - 0.02
	Geo.deco(root, Vector3(face_x - 0.55, 0.45, door_z + 0.35),
		Vector3(0.06, CINEMA_EXIT_H - 0.1, leaf_w), leaf, 0.0, Basis.from_euler(Vector3(0.25, 0.3, 1.25)))
	Geo.deco(root, Vector3(face_x - 0.12, CINEMA_EXIT_H * 0.55, door_z - half_w + 0.45),
		Vector3(0.06, CINEMA_EXIT_H - 0.1, leaf_w), leaf, 0.0, Basis.from_euler(Vector3(0.35, -0.45, 0.08)))


## The theatre model's seat meshes: loose, broken, torn and intact (for the heaps of ripped-out seats).
func _seat_meshes() -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	for prefix in ["SeatLoose", "SeatBroken", "SeatTorn", "Seat_"]:
		var mi := theatre_model.find_child(prefix + "*", true, false) as MeshInstance3D
		if mi and mi.mesh:
			meshes.append(mi.mesh)
	return meshes


## Orange tiles with a white diagonal grid (the alcove walls), in world space so it lines up
## across panels.
func _tile_mat() -> StandardMaterial3D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	img.fill(C_ALCOVE_WALL)
	var line := Color(1.0, 0.86, 0.66)
	for i in n:
		for t in 2:
			img.set_pixel((i + t) % n, i, line)
			img.set_pixel((n - 1 - i + t) % n, i, line)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.0, 1.0, 1.0) / 1.1  # one diamond about every 1.1 m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.8
	return m


## A barricade of ripped-out theatre seats filling the inner end of the east exit lobby, from
## its inner wall (x = xi) out to RUBBLE_X, as if someone had blocked it off with them. The seats
## are the theatre model's own seat meshes (intact, torn, broken and ripped out with a standard
## still on), heaped up to about 2.3 m. One invisible box carries the collision: solid and
## permanent, under the navigation region so zombies path around it, and too tall to stand on.
func _seat_blockade(xi: float) -> void:
	var x0 := xi + 0.2
	var w := RUBBLE_X - x0
	var z0 := 28.7
	var d := LOBBY_Z - z0
	var cx := x0 + w * 0.5
	var zc := z0 + d * 0.5
	var height := 2.3
	var body := StaticBody3D.new()
	body.name = "SeatBlockade"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, height, d)
	cs.shape = box
	body.add_child(cs)
	body.position = Vector3(cx, height * 0.5, zc)
	nav.add_child(body)
	var meshes := _seat_meshes()
	if meshes.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 2611
	var pile := Node3D.new()
	pile.name = "SeatPile"
	root.add_child(pile)
	# Layers of seats, fewer on each one up, the top ones tipped every which way. The seats' own
	# origin is the floor under the cushion, so each is lifted to its layer.
	var layers := [[4, 6, 0.0], [3, 5, 0.55], [3, 4, 1.1], [2, 3, 1.6]]
	for li in layers.size():
		var cols: int = layers[li][0]
		var rows: int = layers[li][1]
		var y: float = layers[li][2]
		var shrink := 1.0 - li * 0.15
		for r in rows:
			for c in cols:
				var px := cx + ((c + 0.5) / cols - 0.5) * w * shrink + rng.randf_range(-0.15, 0.15)
				var pz := zc + ((r + 0.5) / rows - 0.5) * d * shrink + rng.randf_range(-0.2, 0.2)
				var tip := 0.25 if li == 0 else 1.6
				var b := Basis.from_euler(Vector3(rng.randf_range(-tip, tip), rng.randf_range(-PI, PI),
					rng.randf_range(-tip, tip)))
				var seat := MeshInstance3D.new()
				seat.mesh = meshes[rng.randi() % meshes.size()]
				# Tipped seats sit their middle on the layer, upright ones their feet.
				var lift := 0.0 if li == 0 else -0.35
				seat.transform = Transform3D(b, Vector3(px, y + lift + (0.0 if li == 0 else 0.4), pz))
				pile.add_child(seat)
	# Two more on top, one hanging over the front.
	for spot in [Vector3(cx - 0.2, 2.0, zc - 0.6), Vector3(cx + 0.4, 1.95, zc + 0.9)]:
		var seat := MeshInstance3D.new()
		seat.mesh = meshes[0]
		seat.transform = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-1.2, 1.2),
			rng.randf_range(-PI, PI), rng.randf_range(-1.2, 1.2))), spot)
		pile.add_child(seat)


# ================================================================ stage 2: cineplex
# The old ring's geometry now only fixes where the mall corridor starts (see MALL_XFORM).
func _rot_point(k: int) -> Vector2:
	var a := deg_to_rad((k - 0.5) * 360.0 / ROT_N)
	return rot_c + Vector2(cos(a), sin(a)) * ROT_R


func _rot_dir(k: int) -> Vector2:
	var a := deg_to_rad(k * 360.0 / ROT_N)
	return Vector2(cos(a), sin(a))


func _rot_mount(k: int, extra := 0.0) -> Array:
	var r := ROT_R * cos(deg_to_rad(180.0 / ROT_N)) - 0.2 - extra
	var d := _rot_dir(k)
	return [_v3(rot_c + d * r), _v3(-d)]


## Stage 2's upper walkway, from Mikey's sketch, photos and markup (see cineplex_walkway.gd): the
## outer walls round the walkway with the openings into the auditorium rooms and the theatre's "8"
## alcove, the rooms themselves, signs, posters and buyables. World coordinates: the walkway's south
## wall meets the "8" alcove at x 0. Then the ground floor under it (_cineplex_ground).
func _cineplex() -> void:
	var h := Walkway.CEIL_Y
	var outer: Array = Walkway.OUTER_EAST + Walkway.OUTER_WEST
	var walk := Ground.new()
	walk.outer = outer
	var poly := walk.walkway_polygon()
	# Openings per outer wall segment (i: from outer[i] to outer[i + 1]): the theatre's "8" alcove
	# (segment SOUTH_SEG), then one per auditorium room.
	var alcove_w := 2.0 * (LOBBY_X - 0.4)
	var feats := {
		SOUTH_SEG: [{"d": 10.4, "kind": "door", "w": alcove_w, "t": HALL_H + 0.2}],
	}
	for r in AUDITORIUM_ROOMS:
		feats[r[0]] = feats.get(r[0], []) + [{"d": (r[4] + r[5]) * 0.5, "kind": "door", "w": r[5] - r[4], "t": AUD_ALCOVE_H}]
	# The last segment (the stub's side along the atrium) is the far wall's too: built with it.
	for i in outer.size() - 2:
		var a: Vector2 = outer[i]
		var b: Vector2 = outer[i + 1]
		var inside: Vector2 = (a + b) * 0.5 + Walkway.inward(a, b, poly)
		var before := nav.get_child_count()
		_seg(a, b, h, C_CINEPLEX_WALL, inside, "cineplex", feats.get(i, []))
		if i == SOUTH_SEG:
			# The wall over the alcove stands in the projector beam's path (see BEAM_ORIGIN_Z).
			for k in range(before, nav.get_child_count()):
				_skip_beam(nav.get_child(k))
		var gaps: Array = []
		for f in feats.get(i, []):
			gaps.append([f["d"] - f["w"] * 0.5, f["d"] + f["w"] * 0.5])
		_cineplex_wall_trim(a, b, inside, 0.0, i == SOUTH_SEG, true, gaps)
	var m8 := _walk_mount(outer, poly, SOUTH_SEG, 10.4)
	_auditorium_sign(m8[0], m8[1], THEATRE_NUMBER, false)
	var carpet: StandardMaterial3D = walk._carpet_mat()
	for r in AUDITORIUM_ROOMS:
		var a: Vector2 = outer[r[0]]
		var b: Vector2 = outer[r[0] + 1]
		_auditorium_room(a, b, Walkway.inward(a, b, poly), r, carpet)
	walk.build_walkway(root, nav, outer)

	# Posters on the walls between the openings.
	for p in [[SOUTH_SEG, 3.8], [5, 3.4], [8, 1.35], [2, 1.4], [3, 2.0]]:
		var mp := _walk_mount(outer, poly, p[0], p[1], -0.15)
		var face := _facing_basis(-mp[1])
		Geo.deco(root, mp[0] + Vector3(0, 2.2, 0), Vector3(1.4, 2.0, 0.04), Color.from_hsv(p[0] * 0.13 + 0.2, 0.6, 0.8), 0.6, face)
		Geo.deco(root, mp[0] + Vector3(0, 2.2, 0) - mp[1] * 0.01, Vector3(1.6, 2.2, 0.03), Color(0.95, 0.75, 0.3), 0.3, face)

	# Buyables: Tough Nut on the east wall past auditorium 12, the Mystery Box past 11, the MP5
	# beside the alcove.
	var mt := _walk_mount(outer, poly, 0, 7.4)
	P.perk(nav, mt[0], mt[1], "tough_nut")
	var mb := _walk_mount(outer, poly, 1, 8.3, 0.35)
	box_spots.append([mb[0], mb[1]])
	var mw := _walk_mount(outer, poly, SOUTH_SEG, 14.6)
	P.wall_buy(nav, mw[0], mw[1], "mp5", 1000)

	_cineplex_ground(walk, outer)


## One auditorium's room (spec: an AUDITORIUM_ROOMS entry) outside the walkway's outer wall from a
## to b (inward: the unit normal into the walkway), as in Mikey's markup: purple walls, carpet, a
## white ceiling with a downlight, the number sign over its opening onto the walkway, and at each
## end closed double doors, a plain wall, or a boarded window. A window's zombies come from outside
## beside the room: their ground runs along past that end, out from the walkway's wall.
func _auditorium_room(a: Vector2, b: Vector2, inward: Vector2, spec: Array, carpet: StandardMaterial3D) -> void:
	var d0: float = spec[1]
	var d1: float = spec[2]
	var depth: float = spec[3]
	var u := (b - a).normalized()
	var n := -inward  # out of the walkway, into the room
	var at := func(along: float, out: float) -> Vector2: return a + u * along + n * out
	var mid: Vector2 = at.call((d0 + d1) * 0.5, depth * 0.5)
	var hh := AUD_ALCOVE_H + 0.2
	var basis := _yaw_basis(u)
	var length := d1 - d0
	# The back wall, the floor (carpet, on the navmesh) and the ceiling.
	_seg(at.call(d0 - WALL_T * 0.5, depth), at.call(d1 + WALL_T * 0.5, depth), hh, C_CINEPLEX_WALL, mid)
	var floor_ := Geo.box(nav, _v3(mid, -0.25), Vector3(length, 0.5, depth), C_ALCOVE_FLOOR, 1, 0.0, basis)
	(floor_.get_child(0) as MeshInstance3D).material_override = carpet
	Geo.box(root, _v3(mid, hh + 0.25), Vector3(length + 0.4, 0.5, depth + 0.2), Color(0.86, 0.86, 0.84), 64, 0.0, basis)
	Geo.deco(root, _v3(at.call((d0 + d1) * 0.5, depth - WALL_T * 0.5 - 0.02), 0.1), Vector3(length, 0.2, 0.04), Color(0.08, 0.05, 0.08), 0.0, basis)
	var lamp: Vector2 = at.call((d0 + d1) * 0.5, depth * 0.5)
	Geo.deco(root, _v3(lamp, hh - 0.01), Vector3(0.22, 0.02, 0.22), Color(1, 0.97, 0.9), 3.0)
	Geo.light(root, _v3(lamp, hh - 0.3), Color(1, 0.95, 0.85), 0.8, 7.0)
	var open_mid := (float(spec[4]) + float(spec[5])) * 0.5
	_auditorium_sign(_v3(a + u * open_mid + inward * 0.2), _v3(inward), spec[8], false)
	# The ends.
	for e in 2:
		var d: float = d0 if e == 0 else d1
		var kind: String = spec[6 + e]
		var s := -1.0 if e == 0 else 1.0  # the way out past this end
		var into := -u * s  # the end's inside face looks back into the room
		if kind != "window":
			_seg(at.call(d, 0.0), at.call(d, depth), hh, C_CINEPLEX_WALL, mid)
		if kind == "door":
			var face := _facing_basis(_v3(-into))
			var end := _v3(at.call(d, depth * 0.5) + into * (WALL_T * 0.5 + 0.01))
			for t: float in [-1.0, 1.0]:
				var side := _v3(n) * t * 0.5
				Geo.deco(root, end + Vector3(0, 1.4, 0) + side, Vector3(0.96, 2.8, 0.08), Color(0.12, 0.1, 0.13), 0.0, face)
				Geo.deco(root, end + Vector3(0, 1.3, 0) + side * 0.2 + _v3(into) * 0.06, Vector3(0.05, 0.6, 0.05), Color(0.8, 0.8, 0.82), 0.2, face)
			Geo.deco(root, end + Vector3(0, 2.95, 0) + _v3(into) * 0.01, Vector3(depth - 0.4, 0.3, 0.1), Color(0.95, 0.75, 0.3), 0.3, face)
		elif kind == "window":
			_seg(at.call(d, 0.0), at.call(d, depth), hh, C_CINEPLEX_WALL, mid, "cineplex",
				[{"d": depth * 0.5, "kind": "window", "depth": 0.0}])
			_wall_label(at.call(d, depth * 0.5) + into * 0.22, into, str(spec[8]), 2.75, 64, Color(1, 0.85, 0.5))
			# The zombies' ground beside the room, past this end, and where they appear on it.
			var past: float = spec[9][0]
			var out: float = spec[9][1]
			var gc: Vector2 = at.call(d + s * (0.25 + past * 0.5), (0.25 + out) * 0.5)
			Geo.box(root, _v3(gc, -0.25), Vector3(past, 0.5, out - 0.25), Color(0.06, 0.06, 0.07), 8, 0.0, basis)
			var w = Game.barriers.back()
			w.spawn_from = _v3(at.call(d + s * (0.25 + past * 0.5), 0.0))
			w.spawn_dir = _v3(n)
			w.spawn_range = Vector2(depth + 1.0, out - 0.8)
			w.spawn_lateral = minf(past * 0.5 - 0.6, 1.2)


## Stage 2's ground floor, from Mikey's ground floor maps and photos (see cineplex_ground.gd), a
## buyable zone ("cineplex_ground", the debris at the escalator tops): the walls under the walkway,
## the atrium's far wall from the floor to the ceiling with auditoriums 1-6 (GROUND_AUDITORIUMS),
## the glass front doors (boarded, zombies break in) and the Mall Entrance; then the lobby itself.
func _cineplex_ground(walk: Ground, outer: Array) -> void:
	var gy := Walkway.GROUND_Y
	var poly := walk.ground_polygon()
	var carpet: StandardMaterial3D = walk._carpet_mat()
	# Under the walkway: the outer wall's ground floor storey (not its last segment, the far wall's).
	for i in outer.size() - 2:
		var a: Vector2 = outer[i]
		var b: Vector2 = outer[i + 1]
		var inside: Vector2 = (a + b) * 0.5 + Walkway.inward(a, b, poly)
		_seg(a, b, 0.0, C_CINEPLEX_WALL, inside, "", [], gy)
		_cineplex_wall_trim(a, b, inside, gy, false, true, [], false)
	# The atrium's far wall, with its openings. (Its segments run the other way round the ground
	# floor's outline, so their inside comes from the atrium's outline, which runs with them.)
	var apoly := Walkway.atrium_polygon()
	var feats := {}
	for au in GROUND_AUDITORIUMS:
		feats[au[0]] = feats.get(au[0], []) + [{"d": au[1], "kind": "door", "w": au[2], "b": AUD_PLATFORM, "t": AUD_PLATFORM + AUD_ALCOVE_H}]
	var north: Array = Walkway.NORTH
	var mall_seg: int = north.find(Walkway.MALL_DOOR[0])
	feats[mall_seg] = [{"d": Walkway.MALL_DOOR[0].distance_to(Walkway.MALL_DOOR[1]) * 0.5, "kind": "door", "w": 3.0, "t": 3.5}]
	for d: float in FRONT_DOORS:
		feats[FRONT_SEG] = feats.get(FRONT_SEG, []) + [{"d": d, "kind": "window", "depth": 8.0}]
	for i in north.size() - 1:
		var a: Vector2 = north[i]
		var b: Vector2 = north[i + 1]
		var inside: Vector2 = (a + b) * 0.5 + Walkway.inward(a, b, apoly)
		var colour := C_FRONT_GLASS if i == FRONT_SEG else C_CINEPLEX_WALL
		_seg(a, b, Walkway.CEIL_Y, colour, inside, "cineplex_ground", feats.get(i, []), gy)
		var gaps: Array = []
		for f in feats.get(i, []):
			var fw: float = f.get("w", WIN_W)
			gaps.append([f["d"] - fw * 0.5, f["d"] + fw * 0.5])
		_cineplex_wall_trim(a, b, inside, gy, false, i != FRONT_SEG, gaps)
	for au in GROUND_AUDITORIUMS:
		var a: Vector2 = north[au[0]]
		var b: Vector2 = north[au[0] + 1]
		var inward := Walkway.inward(a, b, apoly)
		_auditorium_alcove(a, b, inward, gy + AUD_PLATFORM, "cineplex_ground", au, carpet)
		_auditorium_platform(a, b, inward, au[1], au[2], carpet)
	walk.build_ground(root, nav)
	for spot in walk.box_spots:
		box_spots.append(spot)


## Point on the inside face of outer wall segment i, d along it (extra further in), and the
## direction into the walkway.
func _walk_mount(outer: Array, poly: PackedVector2Array, i: int, d: float, extra := 0.0) -> Array:
	var a: Vector2 = outer[i]
	var b: Vector2 = outer[i + 1]
	var n := Walkway.inward(a, b, poly)
	var p := a + (b - a).normalized() * d + n * (0.2 + extra)
	return [_v3(p), _v3(n)]


## A big glowing auditorium number in a dark marquee box on the wall at pos (facing inward), with
## a light strip under it. door: also build a closed double door (the auditorium isn't open).
func _auditorium_sign(pos: Vector3, inward: Vector3, number: int, door: bool) -> void:
	pos += inward * 0.05
	var face := _facing_basis(-inward)
	Geo.deco(root, pos + Vector3(0, 5.2, 0), Vector3(2.0, 1.9, 0.25), Color(0.05, 0.04, 0.07), 0.0, face)
	Geo.deco(root, pos + Vector3(0, 4.15, 0) + inward * 0.1, Vector3(2.0, 0.08, 0.08), Color(1.0, 0.9, 0.7), 2.5, face)
	var l := Geo.label(root, str(number), pos + Vector3(0, 5.25, 0) + inward * 0.14, 230, Color(1, 1, 1), false)
	l.transform.basis = face
	l.outline_size = 0
	if door:
		var dark := Color(0.12, 0.1, 0.13)
		for s: float in [-1.0, 1.0]:
			var side := inward.cross(Vector3.UP).normalized() * s * 0.62
			Geo.deco(root, pos + Vector3(0, 1.4, 0) + side + inward * 0.02, Vector3(1.2, 2.8, 0.08), dark, 0.0, face)
			Geo.deco(root, pos + Vector3(0, 1.3, 0) + side * 0.25 + inward * 0.08, Vector3(0.05, 0.6, 0.05), Color(0.8, 0.8, 0.82), 0.2, face)
		Geo.deco(root, pos + Vector3(0, 2.95, 0) + inward * 0.03, Vector3(2.7, 0.3, 0.1), Color(0.95, 0.75, 0.3), 0.3, face)


## One auditorium's alcove, like the theatre's "8" one: a recess through the wall from a to b
## (inward: the unit normal into the lobby) with its floor at floor_y (spec: one GROUND_AUDITORIUMS
## entry), purple walls, carpet, a white ceiling with a downlight, the number
## sign over its mouth, and at its far end either the auditorium's closed double doors or a boarded
## window zombies break in through (in zone).
func _auditorium_alcove(a: Vector2, b: Vector2, inward: Vector2, floor_y: float, zone: String, spec: Array, carpet: StandardMaterial3D) -> void:
	var d: float = spec[1]
	var w: float = spec[2]
	var depth: float = spec[3]
	var u := (b - a).normalized()
	var n := -inward  # out of the lobby, into the alcove
	var f0 := a + u * (d - w * 0.5)
	var f1 := a + u * (d + w * 0.5)
	var b0 := f0 + n * depth
	var b1 := f1 + n * depth
	var mid := a + u * d + n * (depth * 0.5)
	var hh := AUD_ALCOVE_H + 0.2
	var basis := _yaw_basis(u)
	# Walls: the two sides, then the far end (a boarded window, or plain behind the closed doors).
	_seg(f0, b0, floor_y + hh, C_CINEPLEX_WALL, mid, "", [], floor_y)
	_seg(f1, b1, floor_y + hh, C_CINEPLEX_WALL, mid, "", [], floor_y)
	var window: bool = spec[5] == "window"
	var far_feats: Array = []
	if window:
		far_feats = [{"d": w * 0.5, "kind": "window", "depth": spec[6]}]
	_seg(b0, b1, floor_y + hh, C_CINEPLEX_WALL, mid, zone, far_feats, floor_y)
	# Floor (carpet, on the navmesh) and ceiling.
	var floor_ := Geo.box(nav, _v3(a + u * d + n * (depth * 0.5 + 0.05), floor_y - 0.25), Vector3(w + 0.4, 0.5, depth + 0.3), C_ALCOVE_FLOOR, 1, 0.0, basis)
	(floor_.get_child(0) as MeshInstance3D).material_override = carpet
	Geo.box(root, _v3(mid, floor_y + hh + 0.25), Vector3(w + 0.4, 0.5, depth + 0.4), Color(0.86, 0.86, 0.84), 64, 0.0, basis)
	# Baseboards, the downlight, and the sign over the mouth.
	var dark := Color(0.08, 0.05, 0.08)
	for s: float in [-1.0, 1.0]:
		var side := a + u * (d + s * (w * 0.5 - WALL_T * 0.5 - 0.02)) + n * (depth * 0.5)
		Geo.deco(root, _v3(side, floor_y + 0.1), Vector3(0.04, 0.2, depth), dark, 0.0, basis)
	var lamp := a + u * d + n * (depth * 0.5)
	Geo.deco(root, _v3(lamp, floor_y + hh - 0.01), Vector3(0.22, 0.02, 0.22), Color(1, 0.97, 0.9), 3.0)
	Geo.light(root, _v3(lamp, floor_y + hh - 0.3), Color(1, 0.95, 0.85), 0.8, 6.0)
	_auditorium_sign(_v3(a + u * d + inward * 0.2, floor_y), _v3(inward), spec[4], false)
	# The far end, facing back out to the lobby.
	var end := _v3(a + u * d + n * (depth - WALL_T * 0.5 - 0.01), floor_y)
	var face := _facing_basis(_v3(n))
	if window:
		_wall_label(a + u * d + n * (depth - 0.22), -n, str(spec[4]), floor_y + 2.75, 64, Color(1, 0.85, 0.5))
	else:
		for s: float in [-1.0, 1.0]:
			var side := _v3(u) * s * 0.62
			Geo.deco(root, end + Vector3(0, 1.4, 0) + side, Vector3(1.2, 2.8, 0.08), Color(0.12, 0.1, 0.13), 0.0, face)
			Geo.deco(root, end + Vector3(0, 1.3, 0) + side * 0.25 - _v3(n) * 0.06, Vector3(0.05, 0.6, 0.05), Color(0.8, 0.8, 0.82), 0.2, face)
		Geo.deco(root, end + Vector3(0, 2.95, 0) - _v3(n) * 0.01, Vector3(2.7, 0.3, 0.1), Color(0.95, 0.75, 0.3), 0.3, face)


## The raised landing in front of a ground floor auditorium's alcove (d along the wall from a to b,
## alcove width w), as in Mikey's photos at B: carpeted, AUD_PLATFORM high, three steps down to the
## lobby across its front, with gold railings along its sides.
func _auditorium_platform(a: Vector2, b: Vector2, inward: Vector2, d: float, w: float, carpet: StandardMaterial3D) -> void:
	var gy := Walkway.GROUND_Y
	var u := (b - a).normalized()
	var basis := _yaw_basis(u)
	var c := a + u * d
	var depth := 2.0
	var pw := w + 1.0
	var gold := Color(0.95, 0.72, 0.22)
	var top := Geo.box(nav, _v3(c + inward * (WALL_T * 0.5 + depth * 0.5), gy + AUD_PLATFORM * 0.5), Vector3(pw, AUD_PLATFORM, depth), C_ALCOVE_FLOOR, 1, 0.0, basis)
	(top.get_child(0) as MeshInstance3D).material_override = carpet
	for k in 3:
		var sh := AUD_PLATFORM * (3 - k) / 4.0
		var sc := c + inward * (WALL_T * 0.5 + depth + 0.35 * k + 0.175)
		var step := Geo.box(nav, _v3(sc, gy + sh * 0.5), Vector3(pw, sh, 0.35), C_ALCOVE_FLOOR, 1, 0.0, basis)
		(step.get_child(0) as MeshInstance3D).material_override = carpet
		Geo.deco(root, _v3(sc + inward * 0.16, gy + sh - 0.02), Vector3(pw, 0.04, 0.04), gold, 0.4, basis)
	for s: float in [-1.0, 1.0]:
		var side := c + u * (s * (pw * 0.5 - 0.05))
		var p0 := side + inward * (WALL_T * 0.5 + 0.1)
		var p1 := side + inward * (WALL_T * 0.5 + depth - 0.05)
		for p: Vector2 in [p0, p1]:
			Geo.deco(root, _v3(p, gy + AUD_PLATFORM + 0.5), Vector3(0.06, 1.0, 0.06), gold, 0.2)
		Geo.deco(root, _v3((p0 + p1) * 0.5, gy + AUD_PLATFORM + 1.0), Vector3(0.06, 0.06, depth - 0.15), gold, 0.3, basis)
		Geo.deco(root, _v3((p0 + p1) * 0.5, gy + AUD_PLATFORM + 0.5), Vector3(0.02, 0.9, depth - 0.15), Color(0.12, 0.12, 0.14), 0.0, basis)


## Trim on the inside of the wall from a to b, as in the real lobby: a cream band and a gold line
## high up (band), and (baseboard) a dark baseboard at floor y, broken at gaps ([from, to] along the
## wall: the openings). beam: they stand in the projector beam's path (see BEAM_ORIGIN_Z).
func _cineplex_wall_trim(a: Vector2, b: Vector2, inside: Vector2, floor_y: float, beam: bool, baseboard: bool, gaps: Array, band := true) -> void:
	var mid := (a + b) * 0.5
	var inward := (inside - mid).normalized()
	var basis := _yaw_basis((b - a).normalized())
	var w := a.distance_to(b)
	var face := _v3(mid + inward * (WALL_T * 0.5 + 0.02))
	if band:
		var band_ := Geo.deco(root, face + Vector3(0, 7.6, 0), Vector3(w, 0.7, 0.04), Color(0.93, 0.83, 0.55), 0.15, basis)
		var line := Geo.deco(root, face + Vector3(0, 8.1, 0), Vector3(w, 0.08, 0.05), Color(0.95, 0.72, 0.22), 0.6, basis)
		if beam:
			_skip_beam(band_)
			_skip_beam(line)
	if not baseboard:
		return
	var u := (b - a) / w
	var cur := 0.0
	gaps.sort_custom(func(x, y): return x[0] < y[0])
	for g in gaps + [[w, w]]:
		if g[0] > cur + 0.05:
			var c := _v3(a + u * ((cur + g[0]) * 0.5) + inward * (WALL_T * 0.5 + 0.02))
			Geo.deco(root, c + Vector3(0, floor_y + 0.1, 0), Vector3(g[0] - cur, 0.2, 0.04), Color(0.08, 0.05, 0.08), 0.0, basis)
		cur = maxf(cur, g[1])


# ================================================================ stage 3: corridor + food court
func _corridor() -> void:
	var h := 7.0
	var inside := Vector2(-46, -1)
	var pa := _rot_point(15)  # south-west edge of the entrance
	var pb := _rot_point(16)  # north-east edge
	var s1 := Vector2(-39.5, 1.7)
	var s2 := Vector2(-54.5, 2.0)
	var n1 := Vector2(-37.0, -1.0)
	var n2 := Vector2(-54.5, -6.0)
	_seg(pa, s1, h, C_MALL_WALL, inside)
	_seg(s1, s2, h, C_MALL_WALL, inside, "food_court", [{"d": 9.8, "kind": "window"}])
	_seg(pb, n1, h, C_MALL_WALL, inside)
	# Floor and ceiling where the corridor leaves the Cineplex ground floor (the old ring's slab,
	# between its outer wall and the corridor floor), and the shutter at the Mall Entrance.
	var mouth := rot_c + Vector2(-12.12, -12.1)
	var mb := Basis(Vector3.UP, deg_to_rad(45.0))
	Geo.box(nav, _v3(mouth, -0.25), Vector3(4.6, 0.5, 7.5), Color(0.6, 0.58, 0.55), 1, 0.0, mb)
	Geo.box(root, _v3(mouth, 7.3), Vector3(4.6, 0.5, 7.5), Color(0.7, 0.7, 0.68), 64, 0.0, mb)
	var m := _rot_mount(15, -0.2)
	P.door(nav, m[0], -m[1], 3.0, 3.5, 1000, "food_court", "Mall Entrance", Color(0.45, 0.45, 0.5))
	_wall_label(_rot_point(15).lerp(_rot_point(16), 0.5) - _rot_dir(15) * 0.25, -_rot_dir(15), "MALL", 4.4, 60, Color(1, 0.9, 0.6))
	_seg(n1, n2, h, C_MALL_WALL, inside, "food_court", [{"d": 11.5, "kind": "window"}])
	# Storefronts
	_storefront(n1, n2, 3.5, 4.0, "uncle_tetsu", inside)
	_storefront(n1, n2, 8.0, 3.5, "urban_customz", inside)
	_storefront(n1, n2, 15.5, 3.5, "sukoshi", inside)
	_storefront(s1, s2, 3.5, 4.0, "old_navy", inside)
	_storefront(s1, s2, 12.8, 3.0, "wireless_wave", inside)
	var mw := _mount(s1, s2, 7.0, inside)
	P.wall_buy(nav, mw[0], mw[1], "remington", 1200)
	for lp in [Vector3(-37, 6.4, 2.5), Vector3(-42, 6.4, 0), Vector3(-47, 6.4, -1.5), Vector3(-52, 6.4, -2)]:
		Geo.light(root, lp, Color(1, 0.97, 0.9), 1.1, 10.0)


func _food_court() -> void:
	var h := 7.0
	var inside := Vector2(-70, 0)
	var nw := Vector2(-86, -14)
	var ne := Vector2(-54.5, -14)
	var se := Vector2(-54.5, 12)
	var sw := Vector2(-86, 12)
	_seg(ne, nw, h, C_MALL_WALL, inside, "food_court", [{"d": 8.0, "kind": "window"}, {"d": 23.0, "kind": "window"}])
	_seg(ne, Vector2(-54.5, -6), h, C_MALL_WALL, inside)
	_seg(Vector2(-54.5, 2), se, h, C_MALL_WALL, inside)
	_seg(se, sw, h, C_MALL_WALL, inside, "food_court", [{"d": 13.5, "kind": "window"}, {"d": 23.75, "kind": "window"}])
	_seg(sw, nw, h, C_MALL_WALL, inside, "", [{"d": 12.0, "kind": "door", "w": 3.0, "t": 3.5}])
	P.door(nav, Vector3(-86, 0, 0), Vector3.LEFT, 3.0, 3.5, 1250, "upper_level", "Debris", Color(0.42, 0.33, 0.22))

	# North side shops, south side food counters
	_storefront(ne, nw, 4.0, 4.0, "urban_planet", inside)
	_storefront(ne, nw, 12.5, 4.0, "indigo", inside)
	_storefront(ne, nw, 18.0, 3.5, "lindt", inside)
	_storefront(ne, nw, 27.5, 4.0, "body_shop", inside)
	var stalls := ["tim_hortons", "jollibee", "sansotei", "chick_fil_a"]
	for i in stalls.size():
		var d: float = [3.0, 8.0, 19.0, 28.5][i]
		_storefront(se, sw, d, 4.0, stalls[i], inside)
		var m := _mount(se, sw, d, inside)
		Geo.box(nav, m[0] + m[1] * 0.8 + Vector3(0, 0.55, 0), Vector3(3.5, 1.1, 0.8), Color(0.35, 0.3, 0.28), 1, 0.0, _facing_basis(m[1]))
	# Tables
	for x in [-80.0, -74.0, -68.0, -62.0]:
		for z in [3.5, 7.5]:
			Geo.box(nav, Vector3(x, 0.375, z), Vector3(1.4, 0.75, 1.4), Color(0.85, 0.82, 0.75))
	# Frozen yogurt kiosk (the escalator well down to the lower level is built in _lower_level)
	Geo.box(nav, Vector3(-77, 0.55, -7), Vector3(3.0, 1.1, 2.0), Color(0.9, 0.5, 0.7))
	Geo.label(root, STORES["yogen_fruz"], Vector3(-77, 2.2, -7), 40, Color(1, 0.7, 0.85), true)
	for x in [-80.0, -68.0, -58.0]:
		for z in [-8.0, 6.0]:
			Geo.light(root, Vector3(x, 6.4, z), Color(1, 0.97, 0.9), 0.9, 12.0)

	var mp := _mount(sw, nw, 21.0, inside)
	P.power_switch(nav, mp[0], mp[1])
	var mf := _mount(ne, nw, 15.4, inside)
	P.perk(nav, mf[0], mf[1], "fast_hands")
	var mb := _mount(se, sw, 15.6, inside)
	box_spots.append([mb[0] + mb[1] * 0.35, mb[1]])


# ================================================================ stage 4: upper level loop
func _upper_level() -> void:
	var h := 7.0
	# Connector from the food court
	_seg(Vector2(-86, -4), Vector2(-96, -4), h, C_MALL_WALL, Vector2(-91, 0))
	_seg(Vector2(-86, 4), Vector2(-96, 4), h, C_MALL_WALL, Vector2(-91, 0))
	Geo.light(root, Vector3(-91, 6.4, 0), Color(1, 0.97, 0.9), 0.8, 8.0)

	# Outer walls of the loop
	var nw := Vector2(-136, -24)
	var ne := Vector2(-96, -24)
	var se := Vector2(-96, 24)
	var sw := Vector2(-136, 24)
	_seg(nw, ne, h, C_MALL_WALL, Vector2(-116, -19), "upper_level", [{"d": 10.0, "kind": "window"}, {"d": 30.0, "kind": "window"}])
	_seg(ne, Vector2(-96, -4), h, C_MALL_WALL, Vector2(-101, -14))
	_seg(Vector2(-96, 4), se, h, C_MALL_WALL, Vector2(-101, 14))
	_seg(se, sw, h, C_MALL_WALL, Vector2(-116, 19), "upper_level", [{"d": 20.0, "kind": "window"}])
	_seg(sw, nw, h, C_MALL_WALL, Vector2(-131, 0), "upper_level", [{"d": 24.0, "kind": "window"}])
	# Central block of stores (its inside is "outside" — zombies come out of these shops)
	var bnw := Vector2(-126, -14)
	var bne := Vector2(-106, -14)
	var bse := Vector2(-106, 14)
	var bsw := Vector2(-126, 14)
	_seg(bnw, bne, h, C_MALL_WALL, Vector2(-116, -19), "upper_level", [{"d": 10.0, "kind": "window"}])
	_seg(bne, bse, h, C_MALL_WALL, Vector2(-101, 0), "upper_level", [{"d": 8.0, "kind": "window"}])
	_seg(bse, bsw, h, C_MALL_WALL, Vector2(-116, 19), "upper_level", [{"d": 10.0, "kind": "window"}])
	_seg(bsw, bnw, h, C_MALL_WALL, Vector2(-131, 0), "upper_level", [{"d": 20.0, "kind": "window"}])

	# Storefronts: block faces
	_storefront(bnw, bne, 4.0, 5.0, "uniqlo", Vector2(-116, -19))
	_storefront(bnw, bne, 16.0, 5.0, "aritzia", Vector2(-116, -19))
	_storefront(bne, bse, 18.0, 6.0, "samsung", Vector2(-101, 0))
	_storefront(bse, bsw, 4.0, 5.0, "michael_kors", Vector2(-116, 19))
	_storefront(bse, bsw, 16.0, 5.0, "coach", Vector2(-116, 19))
	_storefront(bsw, bnw, 8.0, 6.0, "zara", Vector2(-131, 0))
	# Storefronts: outer walls
	_storefront(nw, ne, 4.0, 5.0, "foot_locker", Vector2(-116, -19))
	_storefront(nw, ne, 24.0, 5.0, "lenscrafters", Vector2(-116, -19))
	_storefront(se, sw, 8.0, 6.0, "lululemon", Vector2(-116, 19))
	_storefront(sw, nw, 10.0, 6.0, "jd_sports", Vector2(-131, 0))
	# Escalators in two corners
	for c in [Vector3(-131, 0, -19), Vector3(-101, 0, 19)]:
		Geo.box(nav, c + Vector3(0, 0.55, 0), Vector3(1.8, 1.1, 5.0), Color(0.55, 0.6, 0.65))
		Geo.deco(root, c + Vector3(0, 1.15, 0), Vector3(1.8, 0.1, 5.0), Color(0.3, 0.7, 1.0), 1.0)
	for x in [-131.0, -116.0, -101.0]:
		for z in [-19.0, 0.0, 19.0]:
			if x == -116.0 and z == 0.0:
				continue
			Geo.light(root, Vector3(x, 6.4, z), Color(1, 0.97, 0.9), 0.9, 12.0)

	var mp := _mount(nw, ne, 20.0, Vector2(-116, -19))
	P.pack_a_punch(nav, mp[0], mp[1])
	var mr := _mount(sw, nw, 36.0, Vector2(-131, 0))
	P.perk(nav, mr[0], mr[1], "rapid_fire")
	var mw := _mount(bse, bsw, 12.0, Vector2(-116, 19))
	P.wall_buy(nav, mw[0], mw[1], "m14", 500)
	var mb := _mount(se, sw, 30.0, Vector2(-116, 19))
	box_spots.append([mb[0] + mb[1] * 0.35, mb[1]])


# ================================================================ stage 5: flooded lower level
## Under the food court, same footprint. A ramp runs down the old escalator well; a locked gate at
## its top keeps the level shut until Game.unlock_lower_level() (story 004's kill counter, or F5 in
## debug builds). Implements: production/epics/stc-zombies/story-003-flooded-lower-level.md
func _lower_level() -> void:
	var y0 := LOWER_Y
	var hx0 := RAMP_HOLE.position.x  # west (bottom) end of the ramp
	var hx1 := RAMP_HOLE.end.x  # east (top) end
	var hz0 := RAMP_HOLE.position.y
	var hz1 := RAMP_HOLE.end.y
	var hzc := (hz0 + hz1) * 0.5

	# Floor
	Geo.box(nav, Vector3(-70.35, y0 - 0.25, -1.0), Vector3(31.7, 0.5, 26.4), Color(0.5, 0.48, 0.42))  # mall tile, seen through the water

	# Ramp from the food court floor (y 0) at hx1 down to the lower floor at hx0.
	var run := hx1 - hx0
	var angle := atan2(-y0, run)
	var length := Vector2(run, y0).length()
	var top_mid := Vector3((hx0 + hx1) * 0.5, y0 * 0.5, hzc)
	var up := Vector3(-sin(angle), cos(angle), 0)
	Geo.box(nav, top_mid - up * 0.15, Vector3(length, 0.3, hz1 - hz0), Color(0.55, 0.6, 0.65), 1, 0.0, Basis(Vector3.BACK, angle))
	# Escalator handrails down both sides of the ramp (glowing strip on top, as on the upper level).
	for z in [hz0 + 0.1, hz1 - 0.1]:
		Geo.deco(root, top_mid + up * 1.0 + Vector3(0, 0, z - hzc), Vector3(length, 0.08, 0.08), Color(0.3, 0.7, 1.0), 1.0, Basis(Vector3.BACK, angle))

	# Railings round the well on the food court floor, open at the top (east) end.
	var rail := Color(0.55, 0.6, 0.65)
	Geo.box(nav, Vector3((hx0 + hx1) * 0.5, 0.6, hz0 - 0.1), Vector3(run + 0.4, 1.2, 0.2), rail)
	Geo.box(nav, Vector3((hx0 + hx1) * 0.5, 0.6, hz1 + 0.1), Vector3(run + 0.4, 1.2, 0.2), rail)
	Geo.box(nav, Vector3(hx0 - 0.1, 0.6, hzc), Vector3(0.2, 1.2, hz1 - hz0), rail)

	# Locked gate across the top of the ramp.
	var gate = P.DoorScript.new()
	gate.cost = 0
	gate.opens_zone = "lower_level"
	gate.title = "ESCALATOR DOWN"
	gate.locked_text = "FLOODED — LOCKED"
	gate.width = hz1 - hz0 + 0.4
	gate.height = 2.6
	gate.color = Color(0.25, 0.3, 0.35)
	gate.transform = Transform3D(Basis.looking_at(Vector3.RIGHT, Vector3.UP), Vector3(hx1 + 0.2, 0, hzc))
	nav.add_child(gate)

	# Walls, floor to the underside of the food court, with boarded windows.
	var nw := LOWER_RECT.position
	var ne := Vector2(LOWER_RECT.end.x, LOWER_RECT.position.y)
	var se := LOWER_RECT.end
	var sw := Vector2(LOWER_RECT.position.x, LOWER_RECT.end.y)
	var inside := LOWER_RECT.get_center()
	var zone_name := "lower_level"
	_seg(ne, nw, LOWER_CEIL, C_LOWER_WALL, inside, zone_name, [{"d": 8.0, "kind": "window"}, {"d": 23.0, "kind": "window"}], y0)
	_seg(se, sw, LOWER_CEIL, C_LOWER_WALL, inside, zone_name, [{"d": 9.0, "kind": "window"}, {"d": 22.0, "kind": "window"}], y0)
	_seg(sw, nw, LOWER_CEIL, C_LOWER_WALL, inside, zone_name, [{"d": 13.0, "kind": "window", "label": "LOWER LEVEL"}], y0)
	_seg(ne, se, LOWER_CEIL, C_LOWER_WALL, inside, zone_name, [{"d": 18.0, "kind": "window"}], y0)

	# Flood water: visual only, see-through; the slowdown is Game.water_speed().
	var water := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(LOWER_RECT.size.x, WATER_DEPTH, LOWER_RECT.size.y)
	water.mesh = wm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.18, 0.42, 0.42, 0.6)
	mat.roughness = 0.08
	mat.metallic = 0.5
	mat.emission_enabled = true
	mat.emission = Color(0.05, 0.16, 0.16)
	water.material_override = mat
	water.position = Vector3(inside.x, y0 + WATER_DEPTH * 0.5, inside.y)
	root.add_child(water)

	# Dim, cold light; flooded and half the power out.
	for x in [-80.0, -68.0, -58.0]:
		for lz in [-8.0, 6.0]:
			Geo.light(root, Vector3(x, LOWER_CEIL - 0.8, lz), Color(0.55, 0.8, 0.85), 0.7, 12.0)
