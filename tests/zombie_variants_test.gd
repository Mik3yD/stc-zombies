extends SceneTree
## Zombie variants (data/zombie_variants.json, scripts/zombie_variants.gd):
## - variants are picked by weight, and bosses always get the boss variant;
## - each variant has its own skin material, shared by zombies wearing the same skin;
## - tempo scales a zombie's speed;
## - the posture really bends the bones (hunch, head tilt), and headshots follow the lowered head;
## - the boss wears its armour and glowing eyes, and ordinary zombies don't.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/zombie_variants_test.gd
const Variants := preload("res://scripts/zombie_variants.gd")
var t := 0.0
var fails := 0
var done := false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _spawn(game, v: Variant, boss := false) -> Node:
	var z = (game.BossScript if boss else game.ZombieScript).new()
	if boss:
		z.configure(game.BossScript.stats_for(game.boss_config, 0), "BOSS", false)
	z.setup(game.barriers[0], 1000, "walk")
	if v != null:
		z.set_meta("force_variant", v)
	game.world.add_child(z)
	z.global_position = Vector3(0, 0, 14.5)
	z.set_physics_process(false)
	return z


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node_or_null("/root/Game")
	if game == null or game.player == null or not game.running or t < 3.0 or done:
		return false
	done = true
	game.to_spawn = 0
	game.intermission = 100.0
	var cfg := Variants.config()
	var list: Array = cfg["variants"]
	check(list.size() >= 4, "%d zombie variants" % list.size())

	# Picks follow the weights.
	seed(1234)
	var counts := {}
	var total_w := 0.0
	for v in list:
		total_w += float(v["weight"])
	for i in 4000:
		var n: String = Variants.pick(false)["name"]
		counts[n] = counts.get(n, 0) + 1
	for v in list:
		var want := 4000.0 * float(v["weight"]) / total_w
		var got := float(counts.get(v["name"], 0))
		check(absf(got - want) < want * 0.2 + 20, "%s picked %d times out of 4000 (expected about %.0f)" % [v["name"], got, want])
	check(Variants.pick(true)["name"] == cfg["boss"]["name"], "a boss gets the boss variant")

	# Materials: one per skin and variant, different between variants.
	var skin := "res://assets/models/zombies/nzp/zombie_skin_0.png"
	var mats := {}
	for v in list + [cfg["boss"]]:
		mats[v["name"]] = Variants.material(skin, v)
	check(Variants.material(skin, list[1]) == mats[list[1]["name"]], "zombies with the same skin and variant share a material")
	var images := {}
	for n in mats:
		images[(mats[n].albedo_texture as Texture2D).get_image().get_data().get_string_from_ascii().md5_text() + str((mats[n].albedo_texture as Texture2D).get_image().get_pixel(40, 70))] = n
	check(images.size() == mats.size(), "every variant's skin looks different (%d distinct of %d)" % [images.size(), mats.size()])
	for v in list + [cfg["boss"]]:
		if v.get("texture", "") in ["burn", "brute"]:
			check(mats[v["name"]].emission_enabled, "%s glows (%s)" % [v["name"], v["texture"]])

	# Tempo scales speed; posture bends bones.
	var plain: Dictionary = list[0].duplicate()
	for k in ["hunch_degrees", "lean_degrees", "head_tilt_degrees", "head_droop_degrees", "limp_degrees"]:
		plain[k] = 0
	plain["tempo"] = 1.0
	plain["height"] = [1.0, 1.0]
	var bent: Dictionary = plain.duplicate()
	bent["name"] = "bent"
	bent["hunch_degrees"] = 25
	bent["head_tilt_degrees"] = 25
	bent["tempo"] = 0.8
	seed(7)
	var a = _spawn(game, plain)
	seed(7)
	var b = _spawn(game, bent)
	check(absf(b.speed / a.speed - 0.8) < 0.001, "tempo 0.8 makes it 0.8x as fast (%.2f vs %.2f)" % [b.speed, a.speed])
	for z in [a, b]:
		z.anim.seek(0.0, true)
		z._process(0.0)
	var sk_a: Skeleton3D = a.skeleton
	var sk_b: Skeleton3D = b.skeleton
	var head := sk_a.find_bone("head")
	var ha: Vector3 = (a.global_transform.affine_inverse() * sk_a.global_transform) * sk_a.get_bone_global_pose(head).origin
	var hb: Vector3 = (b.global_transform.affine_inverse() * sk_b.global_transform) * sk_b.get_bone_global_pose(head).origin
	check(hb.z < ha.z - 0.05 and hb.y < ha.y, "a hunched zombie's head is lower and further forward (%.2f,%.2f vs %.2f,%.2f)" % [hb.y, hb.z, ha.y, ha.z])
	var qa := sk_a.get_bone_pose_rotation(head)
	var qb := sk_b.get_bone_pose_rotation(head)
	check(qa.angle_to(qb) > deg_to_rad(15), "its head is cocked (%.0f degrees off)" % rad_to_deg(qa.angle_to(qb)))

	# Headshots follow the head: a shot at a hunched zombie's head joint is a headshot, even
	# though it's below the height a straight zombie's head starts at.
	var aim: Vector3 = b.head_position()  # the head joint: the head starts just below it
	var aim_up: float = aim.y - b.global_position.y
	check(aim_up < b.head_height, "the hunched head is lower than a straight zombie's (%.2f m, head starts at %.2f)" % [aim_up, b.head_height])
	check(b.hit_region(aim) == "head", "a shot at the hunched zombie's head is a headshot")
	check(a.hit_region(a.head_position() + Vector3(0, 0.1, 0)) == "head", "and so is one at a straight zombie's head")
	check(b.hit_region(b.global_position + Vector3(0, 1.1, 0)) == "body", "a shot at its chest is still a body shot")

	# Armour: the boss has it, an ordinary zombie doesn't.
	var boss = _spawn(game, null, true)
	check(boss.variant.get("name") == cfg["boss"]["name"], "the boss spawns as the %s variant" % boss.variant.get("name"))
	var armour: Array = boss.find_children("Armor_*", "", true, false)
	check(armour.size() == 4, "the boss wears armour on 4 bones (%d)" % armour.size())
	check(not boss.find_children("*", "OmniLight3D", true, false).is_empty(), "the boss's eyes glow")
	check(a.find_children("Armor_*", "", true, false).is_empty(), "an ordinary zombie has no armour")
	for z in [a, b, boss]:
		z.remove_from_group("zombies")
		z.queue_free()
	print("DONE fails=%d" % fails)
	quit()
	return true
