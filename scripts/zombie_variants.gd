extends RefCounted
## Zombie variants: how each zombie looks and moves, from data/zombie_variants.json.
##
## Look: the zombie's skin texture is tinted and painted over with a treatment (mold, blood, veins,
## burn, brute), generated here from the skin itself and cached, so zombies sharing a skin and a
## variant share one material. Burn and brute also get an emission texture (embers, glowing cracks).
## Movement: an animation tempo (its speed goes with it), and a posture laid over every animation
## frame by turning bones: a hunched back, a lean, a cocked or dropped head, a side-to-side limp.
## Bosses always use the "boss" variant, which also adds scrap-metal armour and glowing eyes.
## Used by scripts/zombie.gd (and scripts/boss.gd through it).

const PATH := "res://data/zombie_variants.json"
const TREATMENTS := ["", "mold", "blood", "veins", "burn", "brute"]

static var _cfg: Dictionary = {}
static var _mats := {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Variant = null
		if FileAccess.file_exists(PATH):
			parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_cfg = parsed
		else:
			push_warning("Zombie variants: %s is missing or invalid, zombies all look alike" % PATH)
			_cfg = {"variants": [{"name": "fresh"}], "boss": {"name": "brute"}}
	return _cfg


## A variant picked at random by weight, or the boss variant.
static func pick(boss: bool) -> Dictionary:
	var cfg := config()
	if boss:
		return cfg.get("boss", {})
	var list: Array = cfg.get("variants", [])
	var total := 0.0
	for v in list:
		total += float(v.get("weight", 1.0))
	var r := randf() * total
	for v in list:
		r -= float(v.get("weight", 1.0))
		if r <= 0.0:
			return v
	return list.back() if not list.is_empty() else {}


static func tint(v: Dictionary) -> Color:
	var t: Array = v.get("tint", [1.0, 1.0, 1.0])
	return Color(float(t[0]), float(t[1]), float(t[2]))


## The skin material for a skin texture worn by a variant (cached), or null if the skin won't load.
static func material(skin_path: String, v: Dictionary) -> StandardMaterial3D:
	var key := "%s|%s" % [skin_path, v.get("name", "")]
	if _mats.has(key):
		return _mats[key]
	var mat: StandardMaterial3D = null
	if ResourceLoader.exists(skin_path):
		var src: Texture2D = load(skin_path)
		var img := src.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var kind := String(v.get("texture", ""))
		var glow := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		var glows := _paint(img, glow, kind, tint(v), hash(skin_path))
		mat = StandardMaterial3D.new()
		mat.albedo_texture = ImageTexture.create_from_image(img)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.roughness = 1.0
		if glows:
			mat.emission_enabled = true
			mat.emission_texture = ImageTexture.create_from_image(glow)
			mat.emission = Color.BLACK  # added to the texture: only the texture glows
			mat.emission_energy_multiplier = float(v.get("glow", 1.5))
	else:
		push_warning("Zombie variants: skin %s is missing" % skin_path)
	_mats[key] = mat
	return mat


## Paints treatment kind over img (in place), with tint. Glowing parts go in glow; returns whether
## there are any.
static func _paint(img: Image, glow: Image, kind: String, tnt: Color, seed: int) -> bool:
	var big := FastNoiseLite.new()
	big.seed = seed
	big.frequency = 0.045
	big.fractal_octaves = 3
	var fine := FastNoiseLite.new()
	fine.seed = seed + 1
	fine.frequency = 0.16
	var cells := FastNoiseLite.new()
	cells.seed = seed + 2
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cells.frequency = 0.09
	var any_glow := false
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var a := c.a
			c = Color(c.r * tnt.r, c.g * tnt.g, c.b * tnt.b)
			var n := big.get_noise_2d(x, y)        # -1..1, big soft patches
			var f := fine.get_noise_2d(x, y)       # small grain
			var edge := cells.get_noise_2d(x, y) + 1.0  # 0 on the edges between cells (cracks, veins)
			var lum := c.get_luminance()
			match kind:
				"mold":
					# Grey-green fur in patches, flecked darker.
					var m := clampf((n + f * 0.4 - 0.05) * 3.0, 0.0, 1.0)
					c = c.lerp(Color(0.38, 0.45, 0.26) * (0.6 + lum), m * 0.75)
					if f > 0.45:
						c = c.darkened(0.35)
				"blood":
					# Dark red splatter, wet and darker in the middle.
					var s := clampf((n * 0.8 + f * 0.6 - 0.15) * 4.0, 0.0, 1.0)
					c = c.lerp(Color(0.32, 0.02, 0.02).lerp(Color(0.5, 0.05, 0.04), f * 0.5 + 0.5), s * 0.85)
				"veins":
					# Washed out, cold, with dark purple veins along the cell edges.
					c = Color(lum, lum, lum).lerp(c, 0.35).lightened(0.18)
					var vein := clampf(1.0 - edge * 9.0, 0.0, 1.0) * clampf(n + 0.6, 0.0, 1.0)
					c = c.lerp(Color(0.22, 0.12, 0.3), vein * 0.7)
				"burn":
					# Charred black over most of it, ember-orange in the cracks.
					var char_ := clampf((n + 0.35) * 1.6, 0.0, 1.0)
					c = c.lerp(Color(0.05, 0.04, 0.035), char_ * 0.85)
					var crack := clampf(1.0 - edge * 14.0, 0.0, 1.0) * char_
					if crack > 0.2:
						var hot := Color(1.0, 0.45, 0.08).lerp(Color(1.0, 0.8, 0.3), f * 0.5 + 0.5)
						c = c.lerp(hot, crack)
						glow.set_pixel(x, y, Color(hot.r * crack, hot.g * crack, hot.b * crack))
						any_glow = true
				"brute":
					# Thick grey hide, scarred, with molten red cracks.
					c = Color(lum, lum, lum).lerp(c, 0.3).darkened(0.25)
					c = c.lerp(Color(0.18, 0.16, 0.2), clampf(n * 1.5, 0.0, 0.6))
					var crack := clampf(1.0 - edge * 11.0, 0.0, 1.0) * clampf(n + 0.7, 0.0, 1.0)
					if crack > 0.25:
						var hot := Color(1.0, 0.18, 0.05)
						c = c.lerp(hot, crack * 0.9)
						glow.set_pixel(x, y, Color(hot.r * crack, hot.g * crack, hot.b * crack))
						any_glow = true
			c.a = a
			img.set_pixel(x, y, c)
	return any_glow


## Posture for one zombie: bone indices and axes worked out once, from the skeleton's rest pose.
## Returns {} if the skeleton lacks the bones.
static func make_posture(z: Node3D, skeleton: Skeleton3D, v: Dictionary) -> Dictionary:
	var to_skel := (z.global_transform.affine_inverse() * skeleton.global_transform).basis.orthonormalized().inverse()
	var side := (to_skel * Vector3.RIGHT).normalized()
	var fwd := (to_skel * Vector3.FORWARD).normalized()
	var turns := []  # [bone, axis in skeleton space, radians]
	var tilt_side := -1.0 if randf() < 0.5 else 1.0
	for pair in [["spine2", side, -float(v.get("hunch_degrees", 0.0))],
			["spine1", side, -float(v.get("lean_degrees", 0.0))],
			["head", fwd, float(v.get("head_tilt_degrees", 0.0)) * tilt_side],
			["head", side, -float(v.get("head_droop_degrees", 0.0))]]:
		var b := skeleton.find_bone(pair[0])
		if b >= 0 and absf(pair[2]) > 0.01:
			turns.append([b, pair[1], deg_to_rad(pair[2])])
	var root := skeleton.find_bone("spine1")
	return {
		"turns": turns,
		"limp_bone": root,
		"limp_axis": fwd,
		"limp": deg_to_rad(float(v.get("limp_degrees", 0.0))),
		"phase": randf() * TAU,
	}


## Lays the posture over the pose the animation just set. moving: how fast it is walking (m/s),
## which drives the limp.
static func apply_posture(skeleton: Skeleton3D, p: Dictionary, time: float, moving: float) -> void:
	for t in p["turns"]:
		_turn(skeleton, t[0], t[1], t[2])
	if p["limp"] > 0.0 and p["limp_bone"] >= 0 and moving > 0.2:
		var a: float = p["limp"] * sin(time * TAU * clampf(moving, 0.6, 2.5) * 0.55 + p["phase"])
		_turn(skeleton, p["limp_bone"], p["limp_axis"], a)


## Turns bone b about axis (skeleton space) through its own joint, on top of its current pose.
static func _turn(skeleton: Skeleton3D, b: int, axis: Vector3, angle: float) -> void:
	var g := skeleton.get_bone_global_pose(b).basis.orthonormalized()
	var local_axis := (g.inverse() * axis).normalized()
	var q := skeleton.get_bone_pose_rotation(b) * Quaternion(local_axis, angle)
	skeleton.set_bone_pose_rotation(b, q)


## The boss's scrap-metal armour (shoulder plates and back spikes) and glowing eyes, attached to
## its bones. Sizes are in metres on a normal-sized zombie; the boss scales the model up after.
static func add_armor(z: Node3D, skeleton: Skeleton3D, v: Dictionary) -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.3, 0.28, 0.26)
	metal.metallic = 0.7
	metal.roughness = 0.55
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color(0.38, 0.18, 0.08)
	rust.metallic = 0.3
	rust.roughness = 0.9
	var bone_tip := StandardMaterial3D.new()
	bone_tip.albedo_color = Color(0.82, 0.78, 0.66)
	bone_tip.roughness = 0.8
	var zs := z.global_transform.affine_inverse() * skeleton.global_transform
	for bone_name in ["u_arm_L", "u_arm_R"]:
		var h := _holder(skeleton, zs, bone_name)
		if h == null:
			continue
		var out := signf((zs * skeleton.get_bone_global_rest(skeleton.find_bone(bone_name)).origin).x)
		# Two overlapping plates, tilted down and out over the shoulder, with rivets.
		_piece(h, BoxMesh.new(), Vector3(0.24, 0.05, 0.26), metal, Vector3(out * 0.03, 0.09, 0.0), Vector3(0, 0, -out * 0.45))
		_piece(h, BoxMesh.new(), Vector3(0.2, 0.05, 0.22), rust, Vector3(out * 0.09, 0.02, 0.0), Vector3(0, 0, -out * 0.9))
		for k in 3:
			_piece(h, SphereMesh.new(), Vector3.ONE * 0.025, bone_tip, Vector3(out * (0.0 + k * 0.03), 0.12 - k * 0.015, -0.08 + k * 0.08), Vector3.ZERO)
		# A spike on top.
		_piece(h, _cone(), Vector3(0.05, 0.16, 0.05), bone_tip, Vector3(out * 0.02, 0.17, 0.0), Vector3(0, 0, -out * 0.3))
	var back := _holder(skeleton, zs, "spine2")
	if back:
		# A plate strapped across the back with a row of spikes up it.
		# (spine2 is the chest: its joint is about 0.2 m below the shoulders.)
		_piece(back, BoxMesh.new(), Vector3(0.32, 0.3, 0.05), metal, Vector3(0, 0.04, 0.17), Vector3(0.1, 0, 0))
		_piece(back, BoxMesh.new(), Vector3(0.42, 0.04, 0.32), rust, Vector3(0, -0.08, 0.02), Vector3.ZERO)
		for k in 4:
			_piece(back, _cone(), Vector3(0.05, 0.17 - k * 0.02, 0.05), bone_tip, Vector3(0, -0.07 + k * 0.08, 0.24), Vector3(1.2, 0, 0))
	var head := _holder(skeleton, zs, "head")
	if head:
		var ec: Array = v.get("eye_color", [1.0, 0.15, 0.05])
		var eye_col := Color(float(ec[0]), float(ec[1]), float(ec[2]))
		var eye := StandardMaterial3D.new()
		eye.albedo_color = eye_col
		eye.emission_enabled = true
		eye.emission = eye_col
		eye.emission_energy_multiplier = 6.0
		eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for s in [-1.0, 1.0]:
			_piece(head, SphereMesh.new(), Vector3.ONE * 0.035, eye, Vector3(s * 0.045, 0.1, -0.13), Vector3.ZERO)
		var light := OmniLight3D.new()
		light.light_color = eye_col
		light.light_energy = 0.8
		light.omni_range = 1.2
		light.position = Vector3(0, 0.1, -0.22)
		head.add_child(light)


## A node on bone_name whose axes and scale match the zombie's at rest (x right, y up, -z
## forward, metres), so armour can be placed without knowing how the bone is rigged.
static func _holder(skeleton: Skeleton3D, zs: Transform3D, bone_name: String) -> Node3D:
	var b := skeleton.find_bone(bone_name)
	if b < 0:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	skeleton.add_child(att)
	var h := Node3D.new()
	h.name = "Armor_" + bone_name
	h.transform = Transform3D((zs.basis * skeleton.get_bone_global_rest(b).basis).inverse(), Vector3.ZERO)
	att.add_child(h)
	return h


static func _cone() -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.radial_segments = 6
	c.rings = 1
	return c


static func _piece(parent: Node3D, mesh: PrimitiveMesh, size: Vector3, mat: Material, pos: Vector3, rot: Vector3) -> void:
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = Vector3.ONE
	elif mesh is SphereMesh:
		(mesh as SphereMesh).radius = 0.5
		(mesh as SphereMesh).height = 1.0
	elif mesh is CylinderMesh:
		(mesh as CylinderMesh).bottom_radius = 0.5
		(mesh as CylinderMesh).height = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos)
	parent.add_child(mi)
