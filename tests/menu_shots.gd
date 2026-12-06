extends SceneTree
## Screenshots of the start menu and the host's lobby (production/qa/evidence/menu/).
## Run: godot --path . --resolution 1280x720 -s res://tests/menu_shots.gd
## The online screens need a relay: start tools/relay/relay_server.py --port 8095 and add
##   -- --relay=ws://127.0.0.1:8095

const OUT := "res://production/qa/evidence/menu/"
var t := 0.0
var step := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://scenes/menu.tscn")


func _shot(file_name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + file_name))
	print("saved ", file_name)


func _process(delta: float) -> bool:
	t += delta
	match step:
		0:
			if t > 1.0:
				_shot("menu_main.png")
				current_scene._host()
				step = 1
				t = 0.0
		1:
			if t > 1.0:
				_shot("menu_host_lobby.png")
				current_scene._show_join()
				step = 2
				t = 0.0
		2:
			if t > 1.0:
				_shot("menu_join.png")
				current_scene._show_online()
				step = 3
				t = 0.0
		3:
			if t > 1.0:
				_shot("menu_online.png")
				current_scene._host_online()
				step = 4
				t = 0.0
		4:
			if t > 2.0:
				_shot("menu_online_lobby.png")
				root.get_node("/root/Game").net.leave()
				quit()
	return false
