extends SceneTree
## Screenshots the theatre layout: the screen and east walls, the exit lobbies (Cinema Exit,
## rubble, Second Chance Soda) and the corridor to the Cineplex, opened.
## Run windowed: godot --path . --resolution 1280x720 -s res://tests/layout_shots.gd -- <output dir>
var t := 0.0
var out_dir := ""
var step := 0
var opened := false

## [name, position, look-at point]
const SHOTS := [
	["theatre_screen_wall", Vector3(8.3, -1.5, 7.5), Vector3(-6, 0.5, 0)],
	["theatre_east_wall", Vector3(-8.3, -1.5, 8.0), Vector3(10, 0.0, 5.0)],
	["cross_aisle_west", Vector3(2.0, 0.1, 14.5), Vector3(-10, 1.2, 14.5)],
	["west_lobby_cinema_exit", Vector3(-4.0, 0.1, 31.0), Vector3(-10, 1.3, 31.0)],
	["east_lobby_rubble", Vector3(8.8, 0.1, 29.2), Vector3(3.5, 0.8, 31.5)],
	["east_lobby_soda_and_window", Vector3(6.3, 0.1, 29.0), Vector3(9.6, 0.8, 32.5)],
	["corridor_from_door", Vector3(-10.6, 0.1, 30.95), Vector3(-15, 1.2, 30.95)],
	["corridor_to_cineplex", Vector3(-14.3, 0.1, 31.5), Vector3(-14.3, 1.2, 22.0)],
	["cineplex_to_corridor", Vector3(-17.0, 0.1, 22.0), Vector3(-14.3, 1.2, 24.3)],
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	# Test runs never count toward the live community kill counter. Set every frame: restart() clears it.
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	for z in get_nodes_in_group("zombies"):
		z.queue_free()
	if step >= SHOTS.size():
		return true
	var s: Array = SHOTS[step]
	if String(s[0]).begins_with("corridor") and not opened:
		opened = true
		game.points += 2000
		for n in game.nav_region.get_children():
			if n.has_method("interact") and "opens_zone" in n and n.opens_zone == "cineplex":
				n.interact(p)
	var due := 3.0 + step * 0.8
	if t > due - 0.5:
		p.global_position = s[1]
		p.velocity = Vector3.ZERO
		var to: Vector3 = s[2] - (s[1] + Vector3(0, 1.6, 0))
		p.rotation.y = atan2(-to.x, -to.z)
		p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	if t > due:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%d_%s.png" % [step, s[0]]))
		step += 1
	return false
