extends SceneTree
## Renders one view per stage to /home/claude/shots (run under xvfb with --rendering-driver opengl3).
var t := 0.0
var shot := 0
var opened := false
var game
## Stages 3-5 are built in the mall frame: world position = M * the position there.
const M := Transform3D(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-5.25, -5.5, 70.14))  ## level_builder.gd MALL_XFORM (a -s script cannot preload it: it needs the Game autoload)
# [time, position, look-at target, name]
const VIEWS := [
	[20.0, Vector3(0, 0.1, 14.5), Vector3(0, 1.6, 0), "1_theatre_cross_aisle"],
	[21.0, Vector3(3.64, 5.05, 27.5), Vector3(0, 1.0, 0), "1_theatre_back_row"],
	[22.0, Vector3(7.2, 0.55, 17.0), Vector3(-4, -0.4, 8.5), "1_theatre_ref1_side_stairs"],
	[23.0, Vector3(-8.4, -1.5, 8.0), Vector3(6.5, 2.0, 18.5), "1_theatre_ref2_side_aisle"],
	[24.0, Vector3(0, -1.5, 2.0), Vector3(0, 2.5, 20), "1_theatre_screen_looking_back"],
	[25.0, Vector3(-4.0, 0.1, 14.2), Vector3(-8.2, 1.4, 21.0), "1_theatre_hallway_mouth"],
	[26.0, Vector3(-7.9, 0.1, 20.6), Vector3(-6.0, 1.2, 33.0), "1_theatre_in_hallway"],
	[27.0, Vector3(7.0, 0.1, 29.2), Vector3(5.0, 1.2, 33.2), "1_theatre_exit_lobby"],
	[28.0, Vector3(-2, 0.1, 37), Vector3(20, 1.5, 43), "2_cineplex_walkway"],
	[29.0, M * Vector3(-38, 0.1, 1.5), M * Vector3(-54, 1.6, -2), "3_corridor"],
	[30.0, M * Vector3(-56, 0.1, -2), M * Vector3(-84, 1.6, 4), "3_food_court"],
	[31.0, M * Vector3(-99, 0.1, 18), M * Vector3(-101, 1.6, -20), "4_upper_level"],
]
func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	# Test runs never count toward the live community kill counter. Set every frame: restart() clears it.
	game.cheats_used = true
	var p = game.player
	if p == null: return false
	p.invulnerable = 1.0
	if not opened and game.running:
		opened = true
		game.points = 100000
		for n in game.nav_region.find_children("*", "", true, false):
			if "opens_zone" in n: n.interact(p)
		game.turn_power_on()
		game.points = 4350
		game.add_points(0)
	if shot < VIEWS.size():
		var v = VIEWS[shot]
		if t > v[0] - 0.4:
			p.global_position = v[1]
			var d: Vector3 = v[2] - (v[1] + Vector3(0, 1.62, 0))
			p.rotation.y = atan2(-d.x, -d.z)
			p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		if t > v[0]:
			root.get_viewport().get_texture().get_image().save_png("/home/claude/shots/%s.png" % v[3])
			shot += 1
		return false
	return true
