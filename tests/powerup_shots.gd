extends SceneTree
## Screenshots every power-up: all five in a row in the Cineplex lobby, then each one up close.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/powerup_shots.gd -- <output dir>
const KINDS := ["max_ammo", "insta_kill", "double_points", "nuke", "carpenter"]
## The Cineplex upper level (mall frame, moved by MALL_OFFSET): flat, open and lit.
const M := Vector3(24.08023, 0.0, 32.78023)  ## level_builder.gd MALL_OFFSET (a -s script cannot preload it: it needs the Game autoload)
const ROW := M + Vector3(-24.0, 0.0, 8.5)
var t := 0.0
var out_dir := ""
var drops := {}
var step := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _look(p, pos: Vector3, at: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var to: Vector3 = at - (pos + Vector3(0, 1.6, 0))
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or t < 3.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	for z in get_nodes_in_group("zombies"):
		z.queue_free()
	if drops.is_empty():
		_look(p, ROW + Vector3(0, 0.1, -4.5), ROW + Vector3(0, 0.9, 0))  # out of pick-up reach first
		if t < 3.5:
			return false
		for i in KINDS.size():
			game.spawn_powerup(KINDS[i], ROW + Vector3(3.2 - i * 1.6, 0.0, 0.0))
		for n in game.world.get_children():
			if "kind" in n and n.kind in KINDS:
				drops[n.kind] = n
				n.age = -1000.0  # never blink or expire during the shots
		return false
	# Row: from 4 m back. Then each one from 1.5 m.
	var shots := [["all", ROW + Vector3(0, 0.1, -4.5), ROW + Vector3(0, 0.9, 0)]]
	for k in KINDS:
		var at: Vector3 = drops[k].global_position
		shots.append([k, at + Vector3(0.2, -0.8, -1.6), at + Vector3(0, -0.05, 0)])
	if step >= shots.size():
		return true
	var s: Array = shots[step]
	# The player picks up anything within 1.4 m of their feet: keep them out of reach for close-ups.
	_look(p, s[1], s[2])
	var due := 3.6 + step * 0.9
	if t > due:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("powerup_%d_%s.png" % [step, s[0]]))
		print("SHOT ", s[0])
		step += 1
	return false
