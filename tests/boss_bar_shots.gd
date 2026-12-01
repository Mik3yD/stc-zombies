extends SceneTree
## Screenshots the boss health bar during a boss round: as the round starts, once the boss is in,
## and after it has taken damage (half health, then a quarter), and in the countdown's last 10 seconds.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/boss_bar_shots.gd -- <output dir>
var t := 0.0
var out_dir := ""
var step := 0
var started := 0.0
var boss: Node3D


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
	p.global_position = Vector3(0, 0.1, 14.5)
	p.velocity = Vector3.ZERO
	p.rotation.y = PI
	p.head.rotation.x = 0.1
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
				return true
	return false
