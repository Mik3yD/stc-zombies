extends SceneTree
## Screenshots of the gamer tag screen, the lobby chat and the in-game chat
## (production/qa/evidence/chat/). Hosts a Wi-Fi game alone; the other players' lines are made up.
## Run: godot --path . --resolution 1280x720 -s res://tests/chat_shots.gd
##      add `-- --touch` for the phone layout (files end in _touch).

const OUT := "res://production/qa/evidence/chat/"
var t := 0.0
var step := 0
var game
var suffix := ""


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	suffix = "_touch" if "--touch" in OS.get_cmdline_user_args() else ""


func _shot(file_name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + file_name + suffix + ".png"))
	print("saved ", file_name + suffix)


func _process(delta: float) -> bool:
	t += delta
	if game == null:
		game = root.get_node("/root/Game")
		game.comms.gamer_tag = ""  # not saved: the menu opens on the tag screen
		change_scene_to_file("res://scenes/menu.tscn")
		return false
	match step:
		0:
			if t > 1.0:
				current_scene.tag_field.text = "Mikey"
				_shot("tag_screen")
				game.comms.gamer_tag = "Mikey"
				current_scene._show_main()
				step = 1
				t = 0.0
		1:
			if t > 0.7:
				_shot("menu_main")
				current_scene._host()
				step = 2
				t = 0.0
		2:
			if t > 0.7:
				game.comms.notice("ZedHunter joined")
				game.comms._add("ZedHunter", 1, "yo! can you hear me?")
				game.comms._add("Mikey", 0, "loud and clear, starting in a sec")
				step = 5
				t = 0.0
		5:
			if t > 0.3:
				_shot("lobby_chat")
				game.net.start_session()
				step = 3
				t = 0.0
		3:
			if game.running and t > 4.0:
				game.comms._add("ZedHunter", 1, "box is by the cinema")
				game.comms._add("Mikey", 0, "on my way")
				_shot("game_chat")
				game.hud.chat_box.set_open(true)
				step = 4
				t = 0.0
		4:
			if t > 0.5:
				_shot("game_chat_open")
				game.net.leave()
				quit()
	return false
