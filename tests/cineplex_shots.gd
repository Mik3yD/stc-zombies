extends SceneTree
## Screenshots of the Cineplex's upper level, atrium and lobby, to compare with the photos.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/cineplex_shots.gd -- <output dir>
## Stages 2-5 are built in the mall frame: world position = M + the position there.
const M := Vector3(24.08023, 0.0, 32.78023)  ## level_builder.gd MALL_OFFSET (a -s script cannot preload it: it needs the Game autoload)
const SHOTS := [
	["1_from_alcove", M + Vector3(-17.0, 0.1, 22.0), M + Vector3(-26.0, 2.5, 12.0)],
	["2_down_into_lobby", M + Vector3(-35.2, 0.1, 15.5), M + Vector3(-22.0, -5.0, 15.0)],
	["3_escalator_top", M + Vector3(-24.1, 0.1, 2.4), M + Vector3(-26.5, -3.0, 12.0)],
	["4_sculptures", M + Vector3(-12.8, 0.1, 11.5), M + Vector3(-28.0, 6.5, 14.0)],
	["5_auditorium_doors", M + Vector3(-17.0, 0.1, 7.5), M + Vector3(-28.0, 3.5, 2.0)],
	["6_lobby_floor", M + Vector3(-31.5, -5.4, 22.0), M + Vector3(-20.0, -3.5, 10.0)],
	["7_lobby_up", M + Vector3(-27.0, -5.4, 19.0), M + Vector3(-23.0, 6.0, 13.0)],
	["8_lobby_shops", M + Vector3(-24.0, -5.4, 17.0), M + Vector3(-37.0, -3.0, 11.0)],
	["9_arcade_side", M + Vector3(-17.5, -5.4, 9.0), M + Vector3(-24.0, -3.5, 27.0)],
]
var t := 0.0
var out_dir := ""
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
	if step >= SHOTS.size():
		return true
	var s: Array = SHOTS[step]
	_look(p, s[1], s[2])
	if t > 3.6 + step * 0.8:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("cineplex_%s.png" % s[0]))
		print("SHOT ", s[0])
		step += 1
	return false
