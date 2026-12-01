extends SceneTree
## Screenshots the boss health bar during a boss round: as the round starts, once the boss is in,
## and after it has taken damage (half health, then a quarter), in the countdown's last 10 seconds, and
## once it has retreated, leaving a Max Ammo behind.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/boss_bar_shots.gd -- <output dir>
var t := 0.0
var out_dir := ""
var step := 0
var started := 0.0
var boss: Node3D
var look_from := Vector3.ZERO
var look_at := Vector3.ZERO


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name, " t=%.1f" % (t - started))


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or t < 3.0:
		return false
	p.invulnerable = 1.0
	p.velocity = Vector3.ZERO
	if look_from == Vector3.ZERO:
		p.global_position = Vector3(0, 0.1, 14.5)
		p.rotation.y = PI
		p.head.rotation.x = 0.1
	else:
		p.global_position = look_from
		var to := look_at - (look_from + Vector3(0, 1.6, 0))
		p.rotation.y = atan2(-to.x, -to.z)
		p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	match step:
		0:
			game._cheat_skip_to_boss()
			step = 1
		1:  # the boss round has just started
			if game.is_boss_round(game.current_round) and game.intermission <= 0.0:
				started = t
				step = 2
		2:
			if t - started > 0.3:
				_shot("bar_0_round_start")
				step = 3
		3:
			for z in get_nodes_in_group("zombies"):
				if "boss_name" in z:
					boss = z
			if boss and t - started > 3.0:
				_shot("bar_1_full")
				boss.take_damage(boss.max_health * 0.5, false, false)
				step = 4
		4:
			if t - started > 3.5:
				_shot("bar_2_half")
				boss.take_damage(boss.max_health * 0.25, false, false)
				step = 5
		5:
			if t - started > 4.0:
				_shot("bar_3_quarter")
				boss.retreat_left = 8.0
				step = 6
		6:
			if t - started > 4.5:
				_shot("bar_4_last_seconds")
				boss.retreat_left = 0.05
				step = 7
		7:  # the boss has gone: look at the Max Ammo it left from 3 m away
			for n in game.world.get_children():
				if "kind" in n and n.kind == "max_ammo":
					var floor_pos: Vector3 = n.global_position - Vector3(0, 0.9, 0)
					var away := (Vector3(0, 0.1, 14.5) - floor_pos) * Vector3(1, 0, 1)
					look_from = floor_pos + away.normalized() * 3.0 + Vector3(0, 0.1, 0)
					look_at = n.global_position
					step = 8
					started = t
		8:
			if t - started > 0.4:
				_shot("bar_5_retreat_max_ammo")
				return true
	return false
