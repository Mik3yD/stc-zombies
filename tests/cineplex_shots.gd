extends SceneTree
## Screenshots of the Cineplex's upper walkway, atrium and ground floor, to compare with Mikey's photos.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/cineplex_shots.gd -- <output dir> [only]
## only: shot name prefixes, comma-separated (e.g. 47,48), to take just those.
## World positions (stage 2 is built in world coordinates, south of the theatre; its ground floor is
## at y -5.5).
const SHOTS := [
	["1_from_alcove", Vector3(0.0, 0.1, 32.5), Vector3(0.0, 2.0, 46.0)],
	["2_east_along_walkway", Vector3(4.0, 0.1, 37.0), Vector3(25.0, 2.0, 42.0)],
	["3_west_end", Vector3(4.0, 0.1, 37.0), Vector3(-15.0, 2.0, 46.0)],
	["4_down_escalator_top", Vector3(10.5, 0.1, 39.4), Vector3(17.0, -2.0, 46.9)],
	["5_up_escalator_top", Vector3(-4.5, 0.1, 44.9), Vector3(-7.0, -3.0, 55.9)],
	["6_sculptures", Vector3(8.0, 0.1, 38.0), Vector3(6.0, 6.5, 57.9)],
	["7_east_end", Vector3(24.0, 0.1, 48.0), Vector3(31.0, 2.0, 52.0)],
	["8_across_atrium", Vector3(25.0, 0.1, 51.0), Vector3(0.0, 1.0, 65.9)],
	["9_west_wall", Vector3(-4.0, 0.1, 37.0), Vector3(-11.0, 1.5, 40.0)],
	["10_room_12", Vector3(27.0, 0.1, 53.0), Vector3(32.0, 1.4, 53.0)],
	["11_room_11", Vector3(25.2, 0.1, 45.9), Vector3(29.0, 1.4, 42.6)],
	["12_room_10", Vector3(18.9, 0.1, 40.8), Vector3(20.6, 1.4, 36.1)],
	["13_room_9", Vector3(12.1, 0.1, 37.7), Vector3(14.2, 1.4, 33.2)],
	["14_room_7", Vector3(-8.6, 0.1, 43.1), Vector3(-13.4, 1.4, 41.8)],
	["15_escalator_debris", Vector3(10.0, 0.1, 39.9), Vector3(13.6, 0.3, 42.9)],
	["16_ground_from_stairs", Vector3(-7.0, -5.4, 61.0), Vector3(8.5, -4.0, 53.0)],
	["17_snack_bar", Vector3(2.0, -5.4, 56.0), Vector3(7.5, -3.5, 46.5)],
	["18_front_doors", Vector3(0.0, -5.4, 61.9), Vector3(-12.0, -2.5, 69.4)],
	["19_box_office", Vector3(-1.0, -5.4, 60.0), Vector3(-5.0, -4.0, 68.5)],
	["20_landing_a", Vector3(12.0, -5.4, 57.0), Vector3(15.0, -4.0, 64.5)],
	["21_landing_b", Vector3(-6.0, -5.4, 63.5), Vector3(-12.5, -4.0, 57.5)],
	["22_island_perks", Vector3(15.5, -5.4, 51.0), Vector3(8.5, -4.2, 52.5)],
	["23_mall_entrance", Vector3(22.0, -5.4, 56.0), Vector3(30.4, -4.0, 60.0)],
	["24_pack_a_punch", Vector3(1.0, -5.4, 58.0), Vector3(0.5, -4.5, 65.0)],
	["25_atrium_from_ground", Vector3(17.0, -5.4, 56.9), Vector3(2.0, 3.0, 42.9)],
	["26_stairs_bottom", Vector3(-3.0, -5.4, 62.0), Vector3(-7.0, -2.0, 50.0)],
	["27_auditorium_3", Vector3(10.0, -5.4, 62.0), Vector3(5.5, -3.8, 67.2)],
	["28_stub_wall", Vector3(-6.0, 0.1, 43.0), Vector3(-16.0, 2.0, 49.0)],
	["29_room_12_window", Vector3(31.6, 0.1, 55.0), Vector3(31.6, 1.4, 49.0)],
	["30_room_10_window", Vector3(22.4, 0.1, 37.5), Vector3(18.9, 1.4, 36.2)],
	["31_outside_room_12", Vector3(34.5, 0.1, 44.5), Vector3(31.6, 1.4, 50.2)],
	["32_outside_rooms_10_9", Vector3(21.0, 0.1, 30.0), Vector3(17.6, 1.4, 36.3)],
	["33_east_lobby_exit", Vector3(16.0, 0.1, 30.0), Vector3(10.0, 1.4, 30.0)],
	["34_back_rooms_from_walkway", Vector3(6.0, 0.1, 38.5), Vector3(6.0, -4.0, 47.0)],
	["35_under_the_stairs", Vector3(-4.5, -5.4, 55.5), Vector3(-7.0, -4.2, 48.5)],
	["36_under_down_escalator", Vector3(16.5, -5.4, 52.5), Vector3(12.5, -4.0, 43.0)],
	["37_stairs_side", Vector3(-0.5, -4.2, 54.0), Vector3(-6.0, -3.0, 53.0)],
	["38_down_escalator_side", Vector3(10.5, -4.0, 51.5), Vector3(16.0, -3.0, 46.0)],
	["39_down_landing_rail", Vector3(14.6, 0.1, 42.0), Vector3(10.5, -1.5, 44.5)],
	["40_down_landing_from_lobby", Vector3(8.0, -5.4, 47.5), Vector3(12.5, 0.3, 42.0)],
	["41_down_escalator_from_bottom", Vector3(20.0, -4.2, 52.8), Vector3(15.0, -2.0, 45.5)],
	["42_drinks_station", Vector3(14.2, -4.0, 46.0), Vector3(10.6, -3.6, 50.0)],
	["43_drinks_station_close", Vector3(12.0, -4.0, 47.6), Vector3(10.9, -3.9, 49.6)],
	["44_lobby_by_the_box_office", Vector3(5.5, -4.0, 57.0), Vector3(-4.0, -4.2, 62.0)],
	["45_front_hall", Vector3(-4.0, -4.0, 62.0), Vector3(-13.0, -3.6, 73.0)],
	["46_front_hall_from_doors", Vector3(-13.5, -4.0, 71.5), Vector3(-5.0, -4.2, 62.0)],
	["47_photo_corner", Vector3(3.0, -4.0, 56.0), Vector3(-4.0, -3.0, 48.0)],
	["48_alcove_close", Vector3(1.5, -4.0, 50.5), Vector3(-3.5, -3.6, 43.5)],
	["49_alcove_from_stairs", Vector3(-4.0, -4.0, 52.5), Vector3(0.0, -3.8, 42.0)],
	["50_railing_on_walkway", Vector3(-1.0, 0.1, 43.0), Vector3(-6.0, -0.4, 49.0)],
	["51_premium_sign", Vector3(1.0, -4.0, 55.0), Vector3(-8.2, 5.6, 36.1)],
	["52_premium_sign_close", Vector3(-2.0, 0.1, 42.0), Vector3(-8.1, 5.0, 36.1)],
	["53_front_hall_photo", Vector3(-1.0, -4.0, 60.5), Vector3(-15.5, -1.0, 73.5)],
	["54_front_hall_mid", Vector3(-6.5, -4.0, 64.0), Vector3(-15.5, -0.5, 73.5)],
	["55_guest_services", Vector3(-11.5, -4.0, 67.5), Vector3(-12.5, -3.5, 74.5)],
	["56_drum_pillar", Vector3(-9.0, -4.0, 68.5), Vector3(-17.5, 2.0, 68.0)],
	["57_landing_a_photo", Vector3(20.0, -4.0, 52.0), Vector3(11.0, -2.0, 66.0)],
	["58_landing_a_east", Vector3(20.5, -4.0, 55.0), Vector3(15.0, -3.0, 64.0)],
	["59_landing_a_west", Vector3(9.0, -4.0, 58.5), Vector3(6.0, -3.5, 66.0)],
	["60_landing_b_north", Vector3(-4.0, -4.0, 62.0), Vector3(-11.5, -2.5, 52.0)],
	["61_landing_b_front", Vector3(-3.0, -4.0, 55.5), Vector3(-12.0, -2.5, 55.0)],
	["62_pap_corner", Vector3(6.5, -4.0, 55.0), Vector3(0.0, -3.5, 65.0)],
	["63_corner_cut_close", Vector3(2.5, -4.0, 61.0), Vector3(-2.5, -3.5, 66.0)],
	["64_snack_bar_close", Vector3(4.5, -4.0, 50.5), Vector3(4.0, -3.0, 45.0)],
	["65_cafe", Vector3(10.0, -4.0, 45.0), Vector3(14.6, -3.4, 39.6)],
	["66_arcade", Vector3(22.0, -4.0, 58.5), Vector3(27.0, -3.5, 51.0)],
	["67_landing_b_wide", Vector3(-1.0, -4.0, 58.0), Vector3(-18.0, -3.5, 57.0)],
	["68_landing_b_from_stairs", Vector3(-6.0, -4.0, 61.0), Vector3(-14.0, -4.5, 58.0)],
	["69_snack_bar_bay", Vector3(5.0, -4.0, 49.0), Vector3(6.0, -3.6, 37.0)],
	["70_west_from_walkway", Vector3(-9.0, 0.8, 46.0), Vector3(-20.0, -4.0, 57.0)],
	["71_front_terrace", Vector3(-4.0, -4.0, 66.5), Vector3(-17.0, -3.8, 66.0)],
	["73_landing_a_moved", Vector3(4.0, -4.0, 55.0), Vector3(14.0, -3.5, 68.0)],
	["74_landing_a_east", Vector3(22.0, -4.0, 56.0), Vector3(12.0, -3.5, 68.0)],
	["75_arcade_open", Vector3(14.0, -4.0, 50.0), Vector3(25.0, -3.8, 46.0)],
	["76_arcade_to_escalator", Vector3(27.0, -4.0, 49.0), Vector3(16.0, -3.5, 44.0)],
]
var t := 0.0
var out_dir := ""
var step := 0
var shots: Array = SHOTS


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	if args.size() > 1:
		shots = SHOTS.filter(func(s: Array) -> bool:
			for pre: String in args[1].split(","):
				if (s[0] as String).begins_with(pre + "_"):
					return true
			return false)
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
	if step >= shots.size():
		return true
	var s: Array = shots[step]
	_look(p, s[1], s[2])
	if t > 3.6 + step * 0.8:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("cineplex_%s.png" % s[0]))
		print("SHOT ", s[0])
		step += 1
	return false
