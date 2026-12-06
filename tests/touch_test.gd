extends SceneTree
## Touch controls (scripts/touch_controls.gd), driven by fake finger presses: the move stick walks
## and sprints, a drag on the right turns the view, FIRE shoots, AIM toggles, USE prompts read
## "Tap USE", and the game-over screen has a Play Again button that works.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/touch_test.gd   (prints DONE fails=N)
## Without --headless (add --resolution 1280x720) it also saves screenshots to
## production/qa/evidence/touch/.

const OUT := "res://production/qa/evidence/touch/"
var t := 0.0
var game
var stage := 0
var fails := 0
var tc
var p
var start_pos: Vector3
var start_yaw := 0.0
var start_mag := 0
var shots := false


func _initialize() -> void:
	shots = DisplayServer.get_name() != "headless"
	if shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://scenes/main.tscn")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


## Positions are in game-screen units (1280 wide); a real touch arrives in window pixels.
func _win(pos: Vector2) -> Vector2:
	return root.get_final_transform() * pos


func touch(i: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _win(pos)
	e.pressed = down
	Input.parse_input_event(e)


func drag(i: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _win(pos)
	e.relative = root.get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)


func shot(file_name: String) -> void:
	if shots:
		root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + file_name))
		print("saved ", file_name)


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	if stage == 0:
		game.touch_mode = true  # before the player is built, as on a phone
		game.cheats_used = true
		stage = 1
		return false
	if game.player == null or not (game.running or game.is_game_over):
		return false
	p = game.player
	match stage:
		1:
			game.zombies_frozen = true
			tc = null
			for c in p.get_children():
				if c.get_script() and c.get_script().resource_path == "res://scripts/touch_controls.gd":
					tc = c
			check(tc != null, "the local player has touch controls")
			check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "the mouse isn't captured on touch")
			check(p.ctl.can_fire, "touch can always fire")
			if tc == null:
				return _end()
			start_pos = p.global_position
			start_yaw = p.rotation.y
			# Left thumb down, pushed all the way forward.
			touch(0, Vector2(200, 520), true)
			drag(0, Vector2(200, 400), Vector2(0, -120))
			stage = 2
			t = 0.0
		2:
			if t < 0.8:
				return false
			check(Input.is_action_pressed("move_forward") and Input.is_action_pressed("sprint"),
				"stick pushed forward walks and sprints")
			check(p.ctl.move.y < -0.95 and p.ctl.is_held("sprint"), "the player reads full forward + sprint (%s)" % p.ctl.move)
			var fwd: Vector3 = -p.global_transform.basis.z
			var moved: float = (p.global_position - start_pos).dot(fwd)
			check(moved > 0.3, "the player moved forward (%.2f m; the spawn faces a wall soon after)" % moved)
			shot("touch_moving.png")
			touch(0, Vector2(200, 400), false)
			stage = 3
			t = 0.0
		3:
			if t < 0.2:
				return false
			check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("sprint"),
				"letting go of the stick stops")
			# Drag on the right side to look (drags arrive on the next frame).
			start_yaw = p.rotation.y
			touch(1, Vector2(800, 300), true)
			drag(1, Vector2(900, 300), Vector2(100, 0))
			touch(1, Vector2(900, 300), false)
			stage = 31
			t = 0.0
		31:
			if t < 0.1:
				return false
			var turned: float = start_yaw - p.rotation.y
			var want: float = 100.0 * float(tc.cfg["look_sensitivity"])
			check(absf(turned - want) < 0.01, "a drag on the right turns the view (%.3f, want %.3f)" % [turned, want])
			# FIRE.
			start_mag = int(p._w()["mag"])
			var fire_pos: Vector2 = tc.button_pos(tc.cfg["buttons"][0])
			touch(2, fire_pos, true)
			stage = 4
			t = 0.0
		4:
			if t < 0.15:
				return false
			touch(2, tc.button_pos(tc.cfg["buttons"][0]), false)
			check(int(p._w()["mag"]) < start_mag, "FIRE shoots (mag %d -> %d)" % [start_mag, int(p._w()["mag"])])
			# AIM toggles on a tap.
			var aim_pos: Vector2 = tc.button_pos(tc.cfg["buttons"][1])
			touch(3, aim_pos, true)
			touch(3, aim_pos, false)
			stage = 5
			t = 0.0
		5:
			if t < 0.3:
				return false
			check(p.aiming, "a tap on AIM aims")
			shot("touch_aiming.png")
			var aim_pos: Vector2 = tc.button_pos(tc.cfg["buttons"][1])
			touch(3, aim_pos, true)
			touch(3, aim_pos, false)
			stage = 6
			t = 0.0
		6:
			if t < 0.2:
				return false
			check(not p.aiming, "a second tap on AIM stops aiming")
			game.hud.set_prompt("Press E to buy M14 [Cost: 500]")
			check(game.hud.prompt_label.text == "Tap USE to buy M14 [Cost: 500]", "prompts say Tap USE")
			shot("touch_hud.png")
			game.hud.set_prompt("")
			game.trigger_game_over()
			stage = 7
			t = 0.0
		7:
			if t < 0.5:
				return false
			check(game.hud.again_button.visible and game.hud.menu_button.visible, "game over shows Play Again and Menu")
			check(not tc._canvas.visible, "touch controls hide at game over")
			check(not Input.is_action_pressed("aim") and not Input.is_action_pressed("fire"), "nothing stays held at game over")
			shot("touch_game_over.png")
			game.hud.again_button.pressed.emit()
			stage = 8
			t = 0.0
		8:
			if t < 1.0:
				return false
			check(not game.is_game_over, "Play Again starts a new game")
			return _end()
	return false


func _end() -> bool:
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
	return true
