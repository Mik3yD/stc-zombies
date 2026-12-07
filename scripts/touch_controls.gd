extends CanvasLayer
## On-screen controls for phones and tablets (Game.touch_mode): a move stick that appears under
## the left thumb, drag anywhere else to look, and round buttons for fire, aim, reload, use, knife,
## jump and swap. Buttons press the same InputMap actions the keyboard does, so the player reads
## them through player_controls.gd unchanged. Layout and feel: data/touch_controls.json.

const CONFIG := "res://data/touch_controls.json"
const DEFAULTS := {"look_sensitivity": 0.0055, "stick_radius": 95.0, "stick_zone": 0.42,
	"stick_rest": [190, 520], "sprint_at": 0.92, "aim_toggle": true, "buttons": []}
const MOVE_ACTIONS := ["move_left", "move_right", "move_forward", "move_back"]

## The local player this overlay drives (turned by look drags).
var player: Node3D
var cfg: Dictionary = {}
## Finger index -> {"kind": "stick" | "look" | "button", ...}.
var fingers := {}
## Stick centre and the current push (-1..1 each axis) while a thumb holds it.
var stick_origin := Vector2.ZERO
var stick_vec := Vector2.ZERO
var stick_finger := -1
## Aim is on (aim_toggle): tapping AIM flips it.
var aim_on := false
var _canvas: Control
var _font: Font


func _init(p: Node3D = null) -> void:
	player = p


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = load_config()
	_font = ThemeDB.fallback_font
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)


func _exit_tree() -> void:
	release_all()


static func load_config() -> Dictionary:
	var out := DEFAULTS.duplicate(true)
	if FileAccess.file_exists(CONFIG):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			out.merge(parsed, true)
		else:
			push_warning("TouchControls: %s is not valid JSON, using defaults" % CONFIG)
	return out


func _screen() -> Vector2:
	return _canvas.get_viewport_rect().size if _canvas else Vector2(1280, 720)


## Where a button's centre is on this screen (its "at" is measured from the bottom-right corner).
func button_pos(b: Dictionary) -> Vector2:
	return _screen() + Vector2(b["at"][0], b["at"][1])


## The button under this point (a little larger than drawn, for thumbs), or {}.
func button_at(pos: Vector2) -> Dictionary:
	for b: Dictionary in cfg["buttons"]:
		if pos.distance_to(button_pos(b)) <= float(b["radius"]) * 1.15:
			return b
	return {}


func _active() -> bool:
	return is_instance_valid(player) and not Game.is_game_over and visible


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _active():
				_touch_down(event.index, event.position)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		_touch_drag(event.index, event.position, event.relative)


## True if pos is on an on-screen button or text line of the HUD (chat, mic): those take the
## touch, not the move stick or the look drag.
func _on_ui(pos: Vector2) -> bool:
	for c: Node in get_tree().get_nodes_in_group("touch_ui"):
		if c is Control and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


func _touch_down(i: int, pos: Vector2) -> void:
	_touch_up(i)
	if _on_ui(pos):
		return
	var b := button_at(pos)
	if not b.is_empty():
		var action: String = b["action"]
		fingers[i] = {"kind": "button", "action": action, "look": b.get("look", false)}
		if action == "aim" and cfg["aim_toggle"]:
			aim_on = not aim_on
			if aim_on:
				Input.action_press("aim")
			else:
				Input.action_release("aim")
		else:
			Input.action_press(action)
	elif pos.x < _screen().x * float(cfg["stick_zone"]) and stick_finger < 0:
		fingers[i] = {"kind": "stick"}
		stick_finger = i
		stick_origin = pos
		_set_stick(Vector2.ZERO)
	else:
		fingers[i] = {"kind": "look"}
	_canvas.queue_redraw()


func _touch_drag(i: int, pos: Vector2, relative: Vector2) -> void:
	if not fingers.has(i):
		return
	var f: Dictionary = fingers[i]
	if f["kind"] == "stick":
		var r := float(cfg["stick_radius"])
		var off := pos - stick_origin
		if off.length() > r:
			stick_origin = pos - off.normalized() * r  # the stick follows a thumb that slides past it
			off = pos - stick_origin
		_set_stick(off / r)
		_canvas.queue_redraw()
	elif (f["kind"] == "look" or f.get("look", false)) and _active():
		player.apply_look(relative, float(cfg["look_sensitivity"]))


func _touch_up(i: int) -> void:
	if not fingers.has(i):
		return
	var f: Dictionary = fingers[i]
	fingers.erase(i)
	if f["kind"] == "stick":
		stick_finger = -1
		_set_stick(Vector2.ZERO)
	elif f["kind"] == "button":
		var action: String = f["action"]
		if not (action == "aim" and cfg["aim_toggle"]):
			Input.action_release(action)
	_canvas.queue_redraw()


## Turns the stick's push into the four move actions (with strength) and sprint.
func _set_stick(v: Vector2) -> void:
	stick_vec = v.limit_length(1.0)
	var strengths := [maxf(-stick_vec.x, 0.0), maxf(stick_vec.x, 0.0), maxf(-stick_vec.y, 0.0), maxf(stick_vec.y, 0.0)]
	for k in MOVE_ACTIONS.size():
		if strengths[k] > 0.01:
			Input.action_press(MOVE_ACTIONS[k], strengths[k])
		else:
			Input.action_release(MOVE_ACTIONS[k])
	var sprint := stick_vec.length() >= float(cfg["sprint_at"]) and stick_vec.y < -0.5
	if sprint:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")


## Lets go of everything (leaving the game, or the game ending).
func release_all() -> void:
	fingers.clear()
	stick_finger = -1
	aim_on = false
	for a: String in MOVE_ACTIONS + ["sprint"]:
		Input.action_release(a)
	for b: Dictionary in cfg.get("buttons", []):
		Input.action_release(String(b["action"]))


func _process(_delta: float) -> void:
	if not _active():
		if not fingers.is_empty() or aim_on:
			release_all()
		_canvas.visible = is_instance_valid(player) and not Game.is_game_over
		return
	_canvas.visible = true
	# Can't aim while downed or reloading: let the toggle go with it.
	if aim_on and player.get("downed"):
		aim_on = false
		Input.action_release("aim")
	_canvas.queue_redraw()


func _draw_controls() -> void:
	var c := _canvas
	# Move stick: where the thumb put it, or a faint hint at its resting place.
	var held := stick_finger >= 0
	var centre := stick_origin if held else Vector2(cfg["stick_rest"][0], _screen().y - (720 - float(cfg["stick_rest"][1])))
	var r := float(cfg["stick_radius"])
	c.draw_circle(centre, r, Color(1, 1, 1, 0.10 if held else 0.05))
	c.draw_arc(centre, r, 0, TAU, 48, Color(1, 1, 1, 0.35 if held else 0.18), 3.0, true)
	c.draw_circle(centre + stick_vec * r, r * 0.42, Color(1, 1, 1, 0.45 if held else 0.18))
	var usable: bool = is_instance_valid(player) and player.get("focused") != null
	for b: Dictionary in cfg["buttons"]:
		var p := button_pos(b)
		var br := float(b["radius"])
		var action: String = b["action"]
		var down := Input.is_action_pressed(action)
		var tint := Color(1, 1, 1)
		if action == "fire":
			tint = Color(1, 0.35, 0.3)
		elif action == "interact" and usable:
			tint = Color(1, 0.85, 0.3)
		var fill_a := 0.42 if down else (0.30 if action == "interact" and usable else 0.16)
		c.draw_circle(p, br, Color(tint.r, tint.g, tint.b, fill_a))
		c.draw_arc(p, br, 0, TAU, 48, Color(tint.r, tint.g, tint.b, 0.75), 3.0, true)
		var label: String = b["label"]
		var size := 22 if br >= 60 else (18 if br >= 44 else 15)
		var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		c.draw_string(_font, p + Vector2(-w / 2.0, size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
			Color(1, 1, 1, 0.9))
