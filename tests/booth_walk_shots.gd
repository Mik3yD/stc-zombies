extends SceneTree
## Screenshots the back of the theatre: the seats running to the back wall, the raised projection
## booth window, the beam on the screen, row L with its middle seats ripped out, the pile of seats
## blocking the east exit lobby, then a zombie climbing out of the booth window, walking along
## row L to the stair aisle and down.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/booth_walk_shots.gd -- <output dir>
## [time, name, player position, look-at point]
const STILLS := [
	[2.0, "back_wall", Vector3(0.0, 0.1, 14.5), Vector3(0.0, 4.6, 28.0)],
	[2.6, "back_wall_side", Vector3(-3.64, 2.6, 21.5), Vector3(1.5, 5.2, 28.0)],
	[3.2, "screen_beam", Vector3(0.0, 0.1, 14.5), Vector3(0.0, 2.8, 0.5)],
	[3.8, "row_from_west_aisle", Vector3(-3.64, 4.95, 27.3), Vector3(3.0, 5.0, 27.9)],
	[4.4, "row_from_east_aisle", Vector3(3.64, 4.95, 27.3), Vector3(-3.0, 5.0, 27.9)],
	[5.0, "row_from_below", Vector3(0.0, 3.15, 23.6), Vector3(0.0, 5.0, 27.8)],
	[5.6, "seat_pile", Vector3(8.6, 0.05, 29.4), Vector3(4.3, 1.0, 31.6)],
	[6.2, "seat_pile_from_door", Vector3(8.0, 0.05, 32.7), Vector3(4.0, 1.0, 29.6)],
]
const CRAWL_VIEW := [Vector3(-3.9, 4.95, 26.6), Vector3(0.3, 5.0, 28.0)]
var t := 0.0
var out_dir := ""
var done := {}
var booth
var zombie: Node3D
var started := -1.0
var k := 0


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


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	var s := ""
	if zombie and is_instance_valid(zombie):
		s = " zombie state=%d at %s" % [zombie.state, zombie.global_position.snapped(Vector3(0.1, 0.1, 0.1))]
	print("SHOT ", name, s)


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 100.0
	for z in get_nodes_in_group("zombies"):
		if z != zombie:
			z.remove_from_group("zombies")
			z.queue_free()
	for s in STILLS:
		if not done.has(s[1]):
			if t > s[0] - 0.5:
				_look(p, s[2], s[3])
			if t > s[0]:
				_shot(s[1])
				done[s[1]] = true
			return false
	if booth == null:
		for b in game.barriers:
			if not b.row_exits.is_empty():
				booth = b
		zombie = game.ZombieScript.new()
		zombie.setup(booth, 100000, "walk")
		game.world.add_child(zombie)
		game.zombies_alive = 1
		started = t
	_look(p, CRAWL_VIEW[0], CRAWL_VIEW[1])
	# Every 0.8 s from the moment the last board comes off.
	var due := 5.5 + k * 0.8
	if t - started > due:
		_shot("walk_%02d" % k)
		k += 1
	return k >= 12
