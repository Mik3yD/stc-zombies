extends RefCounted
## The cineplex's surface textures, drawn in code from Mikey's lobby photos and cached: the confetti
## carpet, the painted plaster of the walls and ceiling, the checkerboard tile and the railing's
## diamond wire mesh. All seamless and mipmapped (crisp up close, no sparkle far off), meant for
## world triplanar mapping so any shape can wear them.

const FILTER := BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
const CARPET_SIZE := 512
const CARPET_METRES := 3.0  ## how much floor one carpet tile covers
## The carpet's colours (photos): near black, with gold pennants, lilac leaves, pink and teal bits,
## gold stars and thin purple streamers.
const C_CARPET := Color(0.035, 0.03, 0.05)
const C_GOLD := Color(0.93, 0.72, 0.2)
const C_LILAC := Color(0.62, 0.52, 0.82)
const C_PINK := Color(0.88, 0.45, 0.62)
const C_TEAL := Color(0.3, 0.65, 0.6)
const C_PURPLE := Color(0.45, 0.28, 0.62)
const C_CREAMY := Color(0.92, 0.86, 0.7)

static var _cache := {}


## The carpet as a world-mapped material.
static func carpet() -> StandardMaterial3D:
	if _cache.has("carpet_mat"):
		return _cache["carpet_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _carpet_tex()
	m.texture_filter = FILTER
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / CARPET_METRES
	m.roughness = 1.0
	_cache["carpet_mat"] = m
	return m


## Painted plaster: a soft, seamless greyscale mottle to multiply a wall colour by.
static func plaster() -> ImageTexture:
	if _cache.has("plaster"):
		return _cache["plaster"]
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.02
	n.fractal_octaves = 4
	var src := n.get_seamless_image(256, 256)
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for y in 256:
		for x in 256:
			var v := 0.9 + src.get_pixel(x, y).r * 0.1 + rng.randf_range(-0.012, 0.012)
			img.set_pixel(x, y, Color(v, v, v))
	return _store("plaster", img)


## Gives material m (albedo colour already set) the plaster texture, world-mapped.
static func plaster_on(m: StandardMaterial3D) -> void:
	m.albedo_texture = plaster()
	m.texture_filter = FILTER
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 3.0


## Checkerboard floor tile (the photos' cream and terracotta squares under the walkway), 0.6 m
## tiles with thin grout. tile_a, tile_b: the two colours.
static func checker(tile_a: Color, tile_b: Color) -> StandardMaterial3D:
	var key := "checker_%s_%s" % [tile_a.to_html(), tile_b.to_html()]
	if _cache.has(key):
		return _cache[key]
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var grout := Color(0.55, 0.52, 0.48)
	for y in s:
		for x in s:
			var c := tile_a if (x < s / 2) == (y < s / 2) else tile_b
			if x % (s / 2) < 1 or y % (s / 2) < 1:
				c = grout
			else:
				c = c * (1.0 + rng.randf_range(-0.03, 0.03))
			img.set_pixel(x, y, c)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _store(key + "_tex", img)
	m.texture_filter = FILTER
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 1.2
	m.roughness = 0.3
	m.metallic_specular = 0.6
	_cache[key] = m
	return m


## The railing's diamond wire mesh (white lines on clear: tint with albedo_color).
static func diamond_mesh() -> ImageTexture:
	if _cache.has("mesh"):
		return _cache["mesh"]
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for y in s:
		for x in s:
			# Two sets of diagonal wires, each a couple of pixels thick.
			var d1 := posmod(x + y, s / 2)
			var d2 := posmod(x - y, s / 2)
			var on := minf(minf(d1, s / 2 - d1), minf(d2, s / 2 - d2))
			if on < 3.0:
				img.set_pixel(x, y, Color(1, 1, 1, 1.0 if on < 2.2 else 0.6))
	return _store("mesh", img)


## Brushed steel: fine vertical grain (texture v runs up walls and pillars), greyscale to multiply
## a metal colour by.
static func brushed() -> ImageTexture:
	if _cache.has("brushed"):
		return _cache["brushed"]
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var cols := PackedFloat32Array()
	var v := 0.0
	for x in s:
		v = clampf(v * 0.7 + rng.randf_range(-0.05, 0.05), -0.08, 0.08)
		cols.append(v)
	for y in s:
		for x in s:
			var g := 0.9 + cols[x] + rng.randf_range(-0.015, 0.015)
			img.set_pixel(x, y, Color(g, g, g))
	return _store("brushed", img)


## Gives metal material m the brushed grain, world-mapped.
static func brushed_on(m: StandardMaterial3D) -> void:
	m.albedo_texture = brushed()
	m.texture_filter = FILTER
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 0.8


## A dim, warm lobby for shiny things to reflect: dark ceiling above, a band of warm light at eye
## height (the lit walls and signs), dark carpet below.
static func lobby_sky() -> Sky:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.05, 0.05, 0.1)
	sm.sky_horizon_color = Color(0.55, 0.38, 0.3)
	sm.ground_horizon_color = Color(0.4, 0.28, 0.25)
	sm.ground_bottom_color = Color(0.04, 0.03, 0.05)
	sm.sky_curve = 0.25
	sm.ground_curve = 0.15
	sm.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sm
	return sky


## White quartz counter tops (photos): off-white with fine grey and dark flecks, glossy.
static func quartz() -> StandardMaterial3D:
	if _cache.has("quartz"):
		return _cache["quartz"]
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	img.fill(Color(0.88, 0.88, 0.87))
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 1400:
		var g := rng.randf_range(0.45, 0.75) if rng.randf() < 0.85 else 0.15
		img.set_pixel(rng.randi() % s, rng.randi() % s, Color(g, g, g * 1.02))
	var m := StandardMaterial3D.new()
	m.albedo_texture = _store("quartz_tex", img)
	m.texture_filter = FILTER
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 0.6
	m.roughness = 0.2
	_cache["quartz"] = m
	return m


# ---------------------------------------------------------------- carpet drawing
static func _carpet_tex() -> ImageTexture:
	if _cache.has("carpet"):
		return _cache["carpet"]
	var s := CARPET_SIZE
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	img.fill(C_CARPET)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	# Faint dark-purple speckle in the pile.
	for i in 9000:
		img.set_pixel(rng.randi() % s, rng.randi() % s, C_CARPET.lerp(C_PURPLE, rng.randf_range(0.1, 0.35)))
	# Thin swirling streamers.
	for i in 14:
		var col: Color = [C_PURPLE, C_LILAC, C_GOLD][rng.randi() % 3]
		var p := Vector2(rng.randf() * s, rng.randf() * s)
		var ang := rng.randf() * TAU
		var turn := rng.randf_range(-0.06, 0.06)
		for k in 110:
			_dot(img, p, 1.1, col.darkened(0.15))
			ang += turn + sin(k * 0.15) * 0.05
			p += Vector2(cos(ang), sin(ang)) * 1.4
	# Lilac and purple leaves (long ovals).
	for i in 85:
		var col: Color = [C_LILAC, C_PURPLE, C_LILAC.lightened(0.2)][rng.randi() % 3]
		_oval(img, Vector2(rng.randf() * s, rng.randf() * s), rng.randf_range(8, 15), rng.randf_range(3, 5), rng.randf() * TAU, col)
	# Gold pennants, some with coloured bands.
	for i in 80:
		var c := Vector2(rng.randf() * s, rng.randf() * s)
		var size := rng.randf_range(10, 19)
		var a := rng.randf() * TAU
		var pts := [c + Vector2.from_angle(a) * size, c + Vector2.from_angle(a + 2.6) * size * 0.55, c + Vector2.from_angle(a - 2.6) * size * 0.55]
		var col: Color = [C_GOLD, C_GOLD, C_CREAMY, C_TEAL][rng.randi() % 4]
		_tri(img, pts[0], pts[1], pts[2], col)
		if rng.randf() < 0.4:  # a band across it
			var m1: Vector2 = pts[0].lerp(pts[1], 0.55)
			var m2: Vector2 = pts[0].lerp(pts[2], 0.55)
			var band: Color = [C_PURPLE, C_TEAL, C_PINK][rng.randi() % 3]
			_tri(img, m1, pts[1], pts[2], band)
			_tri(img, m1, m2, pts[2], band)
	# Little pink and teal bits.
	for i in 90:
		var col: Color = [C_PINK, C_TEAL, C_LILAC][rng.randi() % 3]
		_oval(img, Vector2(rng.randf() * s, rng.randf() * s), rng.randf_range(2, 4), rng.randf_range(1.5, 2.5), rng.randf() * TAU, col)
	# Gold stars.
	for i in 60:
		_star(img, Vector2(rng.randf() * s, rng.randf() * s), rng.randf_range(4, 7), rng.randf() * TAU, C_GOLD.lightened(0.1))
	return _store("carpet", img)


static func _store(key: String, img: Image) -> ImageTexture:
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


## Pixels wrap round, so the pattern tiles seamlessly.
static func _put(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(posmod(x, img.get_width()), posmod(y, img.get_height()), c)


static func _tri(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var lo := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y))).floor()
	var hi := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y))).ceil()
	for y in range(int(lo.y), int(hi.y) + 1):
		for x in range(int(lo.x), int(hi.x) + 1):
			if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), a, b, c):
				_put(img, x, y, col)


static func _oval(img: Image, c: Vector2, rx: float, ry: float, ang: float, col: Color) -> void:
	var r := ceili(maxf(rx, ry))
	var u := Vector2.from_angle(ang)
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var p := Vector2(x, y)
			var a := p.dot(u) / rx
			var b := p.dot(u.orthogonal()) / ry
			if a * a + b * b <= 1.0:
				_put(img, int(c.x) + x, int(c.y) + y, col)


static func _dot(img: Image, c: Vector2, r: float, col: Color) -> void:
	_oval(img, c, r, r, 0.0, col)


static func _star(img: Image, c: Vector2, r: float, ang: float, col: Color) -> void:
	for k in 5:
		var tip := c + Vector2.from_angle(ang + k * TAU / 5.0) * r
		var l := c + Vector2.from_angle(ang + (k - 0.5) * TAU / 5.0) * r * 0.42
		var rr := c + Vector2.from_angle(ang + (k + 0.5) * TAU / 5.0) * r * 0.42
		_tri(img, tip, l, rr, col)
		_tri(img, c, l, rr, col)
