extends SceneTree
## Screenshots of the level from two fixed views, to compare graphics presets and batching
## (production/qa/evidence/graphics/<name>_<view>.png). Not headless:
##   godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/graphics_shots.gd -- --quality=medium --shot-name=medium
## Add --no-batch to see the level unbatched.

const OUT := "res://production/qa/evidence/graphics/"
## [position, yaw degrees, pitch degrees]
const VIEWS := {
	"theatre": [Vector3(0, 0.1, 14.5), 0.0, -4.0],
	"cineplex": [Vector3(-6.0, 0.1, 40.0), 200.0, -2.0],
}
var t := 0.0
var game
var stage := 0
var views: Array = VIEWS.keys()
var shot_name := "shot"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot-name="):
			shot_name = a.trim_prefix("--shot-name=")
	change_scene_to_file("res://scenes/main.tscn")


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	if game.player == null or not game.running:
		return false
	var p = game.player
	if stage == 0:
		game.zombies_frozen = true
		game.cheats_used = true
		game.hud.visible = false
	var i := stage / 2
	if i >= views.size():
		quit()
		return false
	var v: Array = VIEWS[views[i]]
	if stage % 2 == 0:
		p.global_position = v[0]
		p.rotation.y = deg_to_rad(v[1])
		p.head.rotation.x = deg_to_rad(v[2])
		p.velocity = Vector3.ZERO
		t = 0.0
		stage += 1
	elif t > 1.5:
		var f: String = "%s_%s.png" % [shot_name, views[i]]
		root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + f))
		print("saved ", f)
		stage += 1
	return false
