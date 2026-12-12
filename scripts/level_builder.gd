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
##                          escalators down to the ground floor (cineplex_ground.gd): the lobby, with the
##                          round concession island (soda, perks), the snack bar, the box office, the glass
##                          front doors (zombie windows) and the closed Mall Entrance; auditoriums 1-6 open
##                          off two raised landings zombies come down from.
##
## The mall (food court, upper and lower level) comes after the Cineplex; it is not built yet.
##
## World coordinates throughout.

const Geo := preload("res://scripts/geo.gd")
const BarrierScript := preload("res://scripts/barrier.gd")
const P := preload("res://scripts/purchasables.gd")
const Walkway := preload("res://scripts/cineplex_walkway.gd")
const Ground := preload("res://scripts/cineplex_ground.gd")
const CineRail := preload("res://scripts/cine_rail.gd")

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
## The big lit sign for the premium-format screens, high on the walkway's outer wall over the
## stairs (Mikey's photo of the lobby by the stairs): [outer wall segment, distance along it].
const PREMIUM_SIGN := [5, 3.4]
const AUD_ALCOVE_H := 3.2  ## the auditorium rooms' and alcoves' ceiling height
## The ground floor's auditoriums, each in an alcove in the atrium's far wall off a raised landing
## (cineplex_walkway.gd's LANDING_A and LANDING_B), from Mikey's ground floor markup: [Walkway.NORTH
## segment (from NORTH[i] to NORTH[i + 1]), distance along it, width, depth, number, far end ("open":
## a dark doorway zombies walk out of, across the landing and down its steps; "door": closed doors)].
## 1-3 off landing A in the east, 4-6 off landing B in the west.
const GROUND_AUDITORIUMS := [
	[3, 1.29, 2.0, 2.0, 1, "open"],
	[4, 2.35, 3.2, 2.0, 2, "door"],
	[7, 1.66, 2.4, 2.0, 3, "open"],
	[14, 1.73, 2.4, 2.5, 4, "open"],
	[15, 1.745, 2.4, 2.5, 5, "door"],
	[17, 1.76, 2.4, 2.5, 6, "open"],
]
## How far past a landing's front (down its stairs) its zombies walk before they hunt.
const LANDING_DROP := 1.6
## The glass front of the building: the Walkway.NORTH segment, and where its two boarded doors (zombie
## windows) are along it.
const FRONT_SEG := 11
const FRONT_DOORS := [2.4, 6.2]
const C_FRONT_GLASS := Color(0.28, 0.4, 0.5)
const C_RISER := Color(0.93, 0.85, 0.62)  ## the landings' cream risers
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
const C_CINEPLEX_WALL := Color(0.3, 0.12, 0.18)  ## plum-maroon, from the photos
## The mall's flooded lower level is not built yet (stages 3-5 come after the Cineplex): nowhere is
## in it or in its water. Kept for game.gd's lower-level hordes and water slowdown.
static func in_lower_level(_pos: Vector3) -> bool:
	return false


static func in_water(_pos: Vector3) -> bool:
	return false

var root: Node3D
var nav: Node3D  ## the navigation region
var box_spots: Array = []
var theatre_model: Node3D  ## the theatre room model (its seat meshes are reused for the lobby seat pile)


func build(root_node: Node3D, nav_region: NavigationRegion3D) -> void:
	root = root_node
	nav = nav_region
	# The cineplex's big painted surfaces get the plaster texture.
	for c: Color in [C_CINEPLEX_WALL, C_ALCOVE_WALL, C_RISER, Walkway.C_CEIL, Walkway.C_UNDERSIDE, Ground.C_STAFF_WALL]:
		Geo.plastered[c.to_html()] = true
	_theatre()
	_cineplex()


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


func _wall_label(p: Vector2, inward: Vector2, text: String, y: float, size: int, color: Color) -> Label3D:
	var l := Geo.label(root, text, _v3(p, y), size, color)
	l.transform.basis = _facing_basis(_v3(-inward))
	return l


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
	_premium_sign(_walk_mount(outer, poly, PREMIUM_SIGN[0], PREMIUM_SIGN[1], 0.12))

	# Posters on the walls between the openings.
	for p in [[SOUTH_SEG, 3.8], [5, 3.4], [8, 1.35], [2, 1.4], [3, 2.0]]:
		var mp := _walk_mount(outer, poly, p[0], p[1], -0.15)
		var face := _facing_basis(-mp[1])
		Geo.poster(root, mp[0] + Vector3(0, 2.2, 0) + mp[1] * 0.02, face, 1.3, 2.0, p[0] + 10)
		Geo.deco(root, mp[0] + Vector3(0, 2.2, 0) - mp[1] * 0.01, Vector3(1.6, 2.2, 0.03), Color(0.95, 0.75, 0.3), 0.3, face)

	# Buyables: the Mystery Box past auditorium 11, the MP5 beside the alcove. (Every perk machine
	# is at the lobby's drinks station: cineplex_ground.gd.)
	var mb := _walk_mount(outer, poly, 1, 8.3, 0.35)
	box_spots.append([mb[0], mb[1]])
	var mw := _walk_mount(outer, poly, SOUTH_SEG, 14.6)
	P.wall_buy(nav, mw[0], mw[1], "mp5", 1000)

	_cineplex_ground(walk)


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


## Stage 2's ground floor, from Mikey's ground floor markup and photos (see cineplex_ground.gd), a
## buyable zone ("cineplex_ground", the debris at the escalator tops): the atrium's far wall from the
## floor to the ceiling with auditoriums 1-6 (GROUND_AUDITORIUMS) off the two raised landings, the
## landings' steps and the open ways zombies come down them, and the glass front doors (boarded,
## zombies break in); then the lobby itself.
func _cineplex_ground(walk: Ground) -> void:
	var gy := Walkway.GROUND_Y
	var lh := Walkway.LANDING_H
	var carpet: StandardMaterial3D = walk._carpet_mat()
	# The far wall, with its openings. Its inside comes from the atrium's outline, which runs with it.
	var apoly := Walkway.atrium_polygon()
	var feats := {}
	for au in GROUND_AUDITORIUMS:
		feats[au[0]] = feats.get(au[0], []) + [{"d": au[1], "kind": "door", "w": au[2], "b": lh, "t": lh + AUD_ALCOVE_H}]
	for d: float in FRONT_DOORS:
		feats[FRONT_SEG] = feats.get(FRONT_SEG, []) + [{"d": d, "kind": "window", "depth": 8.0}]
	var north: Array = Walkway.NORTH
	# The opened corner beside Pack-a-Punch: both walls cut back from it (walk.build_ground builds
	# its floor, back walls and pillars).
	var cc := Walkway.CUT_CORNER
	var cut := Walkway.CORNER_CUT
	var len_in: float = (north[cc - 1] as Vector2).distance_to(north[cc])
	feats[cc - 1] = feats.get(cc - 1, []) + [{"d": len_in - cut * 0.5, "kind": "door", "w": cut, "b": 0.0, "t": Walkway.OVERHANG_Y0}]
	feats[cc] = feats.get(cc, []) + [{"d": cut * 0.5, "kind": "door", "w": cut, "b": 0.0, "t": Walkway.OVERHANG_Y0}]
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
		_cineplex_wall_trim(a, b, inside, gy + (lh if _on_landing(i) else 0.0), false, i != FRONT_SEG, gaps)
	for au in GROUND_AUDITORIUMS:
		var a: Vector2 = north[au[0]]
		var b: Vector2 = north[au[0] + 1]
		_auditorium_alcove(a, b, Walkway.inward(a, b, apoly), gy + lh, au, carpet)
	# The landings' fronts, from the far wall at one end round to where each ends.
	var la: Array = Walkway.LANDING_A_FRONT
	var lb: Array = Walkway.LANDING_B_FRONT
	_landing_front([north[Walkway.LANDING_A[0]], la[1], la[0], north[Walkway.LANDING_A[1]]], Walkway.LANDING_A_STAIRS, carpet)
	var lb_edge: Array = lb.duplicate()
	lb_edge.reverse()  # from the front hall's free-standing side's end round to under the railing
	_landing_front(lb_edge, Walkway.LANDING_B_STAIRS, carpet)
	# The front hall's side where it stands free past landing B's corner (Walkway.HALL_WEST), floor
	# to ceiling, trimmed on both faces (landing B's floor on the far one).
	var hw0: Vector2 = north[Walkway.LANDING_B[0]]
	var hw1: Vector2 = Walkway.HALL_WEST[1]
	var hall_in: Vector2 = (hw0 + hw1) * 0.5 + Walkway.inward(Walkway.HALL_WEST[0], hw1, apoly)
	_seg(hw0, hw1, Walkway.CEIL_Y, C_CINEPLEX_WALL, hall_in, "cineplex_ground", [], gy)
	_cineplex_wall_trim(hw0, hw1, hall_in, gy, false, true, [])
	_cineplex_wall_trim(hw0, hw1, (hw0 + hw1) - hall_in, gy + lh, false, true, [])
	walk.build_ground(root, nav)
	for l: Array in [[Walkway.LANDING_A, Walkway.LANDING_A_FRONT, Walkway.LANDING_A_PILLARS], [Walkway.LANDING_B, Walkway.LANDING_B_FRONT, Walkway.LANDING_B_PILLARS]]:
		var span: Array = l[0]
		var rooms := GROUND_AUDITORIUMS.filter(func(au: Array) -> bool: return au[0] >= span[0] and au[0] < span[1])
		walk.landing_dressing(span, l[1], l[2], rooms)
	for spot in walk.box_spots:
		box_spots.append(spot)


## A steel handrail or post from a to b (looks only).
func _steel_rod(a: Vector3, b: Vector3) -> void:
	var len_ := a.distance_to(b)
	var dir := (b - a) / len_
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD
	Geo.deco(root, (a + b) * 0.5, Vector3(0.05, 0.05, len_), CineRail.C_STEEL, 0.15, Basis.looking_at(dir, up))


## True when Walkway.NORTH segment i backs one of the raised landings.
func _on_landing(i: int) -> bool:
	for span: Array in [Walkway.LANDING_A, Walkway.LANDING_B]:
		if i >= span[0] and i < span[1]:
			return true
	return false


## A raised landing's front (edge: the points along it), from Mikey's markup: a purple riser with a
## gold lip, the walkway's gold railing along it, and at stairs a small flight of three carpeted
## steps down to the lobby (Walkway.LANDING_STAIRS_W wide) with gold nosings. An invisible wall
## only players meet runs along it all (the landings are the zombies'). Each "open" auditorium off
## the landing gets an open way in (a barrier with no boards) at the top of the flight: its zombies
## come out of the doorway, across the landing and down the stairs.
func _landing_front(edge: Array, stairs: Vector2, carpet: StandardMaterial3D) -> void:
	var gy := Walkway.GROUND_Y
	var lh := Walkway.LANDING_H
	var sw := Walkway.LANDING_STAIRS_W
	var lobby := Walkway.ground_polygon()
	var apoly := Walkway.atrium_polygon()
	var top := Vector2.INF  # the top of the flight, on the edge
	var top_out := Vector2.ZERO
	for i in edge.size() - 1:
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[i + 1]
		var len_ := a.distance_to(b)
		var u := (b - a) / len_
		var out := Vector2(-u.y, u.x)  # off the landing, into the lobby
		if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.5, lobby):
			out = -out
		var basis := _yaw_basis(u)
		var mid := (a + b) * 0.5
		# The riser (on the navmesh: the lobby's edge): cream, with a stainless band along its top
		# (Mikey's photo of landing A).
		Geo.box(nav, _v3(mid - out * 0.08, gy + lh * 0.5), Vector3(len_, lh, 0.16), C_RISER, 1, 0.0, basis)
		Geo.deco(root, _v3(mid + out * 0.01, gy + lh - 0.1), Vector3(len_, 0.2, 0.05), CineRail.C_STEEL, 0.15, basis)
		# The flight, if it comes down from this piece; the railing along the rest.
		var rail: Array = [[0.0, len_]]
		var q := Geometry2D.get_closest_point_to_segment(stairs, a, b)
		if q.distance_to(stairs) < 0.3:
			var t := clampf(a.distance_to(q), sw * 0.5, len_ - sw * 0.5)
			top = a + u * t
			top_out = out
			rail = [[0.0, t - sw * 0.5], [t + sw * 0.5, len_]]
			for k in 3:
				var sh := lh * (3 - k) / 4.0
				var sc := top + out * (0.35 * k + 0.175)
				var step := Geo.box(nav, _v3(sc, gy + sh * 0.5), Vector3(sw, sh, 0.35), C_ALCOVE_FLOOR, 1, 0.0, basis)
				(step.get_child(0) as MeshInstance3D).material_override = carpet
				Geo.deco(root, _v3(sc + out * 0.16, gy + sh - 0.02), Vector3(sw, 0.04, 0.04), CineRail.C_STEEL, 0.15, basis)
			# Steel handrails down both sides of the flight.
			for s: float in [-1.0, 1.0]:
				var e0 := top + u * (s * (sw * 0.5 - 0.06))
				var e1 := e0 + out * 1.05
				_steel_rod(_v3(e0, gy + lh + 0.9), _v3(e1 + out * 0.3, gy + 0.9))
				for e: Vector2 in [e0, e1 + out * 0.3]:
					var ey := gy + (lh if e == e0 else 0.0)
					_steel_rod(_v3(e, ey), _v3(e, gy + (lh if e == e0 else 0.0) + 0.92))
		for r: Array in rail:
			if r[1] - r[0] > 0.1:
				_landing_rail(a + u * float(r[0]), a + u * float(r[1]), gy + lh, out)
		# Players only: an invisible wall up the landing's edge (zombies walk through it).
		var body := StaticBody3D.new()
		body.collision_layer = 4
		body.collision_mask = 0
		body.transform = Transform3D(basis, _v3(mid - out * 0.1, gy + 1.8))
		var shape := BoxShape3D.new()
		shape.size = Vector3(len_ + 0.2, 3.6, 0.2)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		root.add_child(body)
	if top == Vector2.INF:
		push_error("cineplex: a landing's stairs (%s) are not on its front" % stairs)
		return
	# The open ways in: the open auditoriums off this landing.
	for au in GROUND_AUDITORIUMS:
		if au[5] != "open":
			continue
		var a: Vector2 = Walkway.NORTH[au[0]]
		var b: Vector2 = Walkway.NORTH[au[0] + 1]
		var mouth: Vector2 = a + (b - a).normalized() * float(au[1])
		if mouth.distance_to(top) > 12.0:
			continue  # off the other landing
		var into := Walkway.inward(a, b, apoly)
		var w = BarrierScript.new()
		w.zone = "cineplex_ground"
		w.open = true
		w.transform = Transform3D(_facing_basis(_v3(-top_out)), _v3(top, gy + lh))
		w.drop_to = _v3(top + top_out * LANDING_DROP, gy)
		# They appear just out of the doorway (in its shadow), on the side nearer the stairs, so they
		# walk straight to them clear of the doorway's sides.
		var along := (b - a).normalized()
		var shift := signf(along.dot(top - mouth)) * minf(0.5, float(au[2]) * 0.5 - 0.7)
		w.spawn_from = _v3(mouth + into * 0.7 + along * shift, gy + lh)
		w.spawn_dir = _v3(into)
		w.spawn_range = Vector2(-0.3, 0.1)
		w.spawn_lateral = 0.2
		root.add_child(w)
		Game.barriers.append(w)


## The premium-format sign at mount ([wall point, way off the wall]): a dark panel with a lit gold
## border, a big "MAXVISION" logo with a red wedge, and the screens it is on. A generic name.
func _premium_sign(mount: Array) -> void:
	var pos: Vector3 = mount[0] + Vector3(0, 5.6, 0)
	var n: Vector3 = mount[1]
	var face := _facing_basis(-n)  # x: along the wall, to the right as seen from the walkway
	Geo.deco(root, pos, Vector3(5.2, 2.7, 0.12), Color(0.04, 0.03, 0.06), 0.0, face)
	Geo.deco(root, pos - n * 0.02, Vector3(5.4, 2.9, 0.08), Color(1.0, 0.8, 0.35), 1.6, face)
	Geo.deco(root, pos + face.x * -2.05 + Vector3(0, 0.45, 0) + n * 0.08, Vector3(0.45, 0.8, 0.04), Color(0.9, 0.1, 0.12), 1.8, face)
	var logo := Geo.label(root, "MAXVISION", pos + face.x * 0.35 + Vector3(0, 0.45, 0) + n * 0.1, 80, Color(1.0, 1.0, 1.0))
	logo.transform.basis = face
	logo.outline_size = 0
	var screens := Geo.label(root, "CINEMAS 7, 9, 10 & 12", pos + Vector3(0, -0.65, 0) + n * 0.1, 44, Color(1.0, 0.85, 0.45))
	screens.transform.basis = face
	screens.outline_size = 0
	Geo.light(root, pos + n * 2.0, Color(1.0, 0.85, 0.6), 0.6, 5.0)


## The cineplex railing (cine_rail.gd) along a landing's front from a to b, at height y, its posts
## bowing out towards out (into the lobby).
func _landing_rail(a: Vector2, b: Vector2, y: float, out: Vector2) -> void:
	CineRail.build(root, _v3(a, y), _v3(b, y), Vector3(out.x, 0, out.y))


## Point on the inside face of outer wall segment i, d along it (extra further in), and the
## direction into the walkway.
func _walk_mount(outer: Array, poly: PackedVector2Array, i: int, d: float, extra := 0.0) -> Array:
	var a: Vector2 = outer[i]
	var b: Vector2 = outer[i + 1]
	var n := Walkway.inward(a, b, poly)
	var p := a + (b - a).normalized() * d + n * (0.2 + extra)
	return [_v3(p), _v3(n)]


## An auditorium's sign on the wall at pos (facing inward), as in Mikey's photos: the number in
## big silver figures on the wall in a warm wash of light, over a dark marquee box with a dim red
## display slot along its front. door: also build a closed double door (the auditorium isn't open).
func _auditorium_sign(pos: Vector3, inward: Vector3, number: int, door: bool) -> void:
	pos += inward * 0.05
	var face := _facing_basis(-inward)
	Geo.deco(root, pos + Vector3(0, 4.35, 0) + inward * 0.3, Vector3(2.2, 0.5, 0.7), Color(0.05, 0.04, 0.07), 0.0, face)
	Geo.deco(root, pos + Vector3(0, 4.35, 0) + inward * 0.66, Vector3(1.7, 0.14, 0.02), Color(0.75, 0.12, 0.1), 1.4, face)
	Geo.deco(root, pos + Vector3(0, 4.07, 0) + inward * 0.3, Vector3(2.2, 0.06, 0.66), Color(1.0, 0.85, 0.65), 1.5, face)
	Geo.cine_number(root, str(number), pos + Vector3(0, 5.7, 0) + inward * 0.06, face, 230)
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
## sign over its mouth, and at its far end either the auditorium's closed double doors or ("open")
## a dark doorway its zombies walk out of.
func _auditorium_alcove(a: Vector2, b: Vector2, inward: Vector2, floor_y: float, spec: Array, carpet: StandardMaterial3D) -> void:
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
	# Walls: the two sides, then the far end.
	_seg(f0, b0, floor_y + hh, C_CINEPLEX_WALL, mid, "", [], floor_y)
	_seg(f1, b1, floor_y + hh, C_CINEPLEX_WALL, mid, "", [], floor_y)
	_seg(b0, b1, floor_y + hh, C_CINEPLEX_WALL, mid, "", [], floor_y)
	var open: bool = spec[5] == "open"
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
	if not _on_landing(spec[0]):  # the landings' numbers are on their overhangs (cineplex_ground.gd)
		_auditorium_sign(_v3(a + u * d + inward * 0.2, floor_y), _v3(inward), spec[4], false)
	# The far end, facing back out to the lobby.
	var end := _v3(a + u * d + n * (depth - WALL_T * 0.5 - 0.01), floor_y)
	var face := _facing_basis(_v3(n))
	if open:
		# A dark doorway into the auditorium, with a dim red exit light over it.
		Geo.deco(root, end + Vector3(0, 1.45, 0) - _v3(n) * 0.01, Vector3(minf(w - 0.6, 2.2), 2.9, 0.04), Color(0.01, 0.01, 0.015), 0.0, face)
		Geo.deco(root, end + Vector3(0, 3.05, 0) - _v3(n) * 0.03, Vector3(0.6, 0.18, 0.06), Color(0.9, 0.1, 0.08), 2.0, face)
	else:
		for s: float in [-1.0, 1.0]:
			var side := _v3(u) * s * 0.62
			Geo.deco(root, end + Vector3(0, 1.4, 0) + side, Vector3(1.2, 2.8, 0.08), Color(0.12, 0.1, 0.13), 0.0, face)
			Geo.deco(root, end + Vector3(0, 1.3, 0) + side * 0.25 - _v3(n) * 0.06, Vector3(0.05, 0.6, 0.05), Color(0.8, 0.8, 0.82), 0.2, face)
		Geo.deco(root, end + Vector3(0, 2.95, 0) - _v3(n) * 0.01, Vector3(2.7, 0.3, 0.1), Color(0.95, 0.75, 0.3), 0.3, face)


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
