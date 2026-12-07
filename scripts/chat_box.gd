extends Control
## The chat panel (Game.comms): the message log, a line to type in, a Send button, the open-mic
## button and who is talking right now.
##
## Two ways to show it:
##   - lobby (compact = false): always open, with a dark panel behind it;
##   - in game (compact = true): CHAT and MIC buttons at the top of the screen, recent messages
##     fading out after chat_fade_seconds, and the typing line only while chat is open (CHAT, or
##     Enter / T on a keyboard). While it's open the player's controls are ignored.
## Buttons are in the "touch_ui" group, so the touch controls don't also take a thumb on them.

var compact := false

var log_view: RichTextLabel
var input: LineEdit
var send_button: Button
var mic_button: Button
var chat_button: Button
var talking_label: Label
var _input_row: HBoxContainer
var _open := false
var _render_timer := 0.0


func _init(is_compact := false) -> void:
	compact = is_compact


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := 20 if compact else 22
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	if not compact:
		var bg := Panel.new()
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.45)
		sb.set_corner_radius_all(8)
		bg.add_theme_stylebox_override("panel", sb)
		add_child(bg)
		col.offset_left = 10
		col.offset_top = 10
		col.offset_right = -10
		col.offset_bottom = -10
	add_child(col)

	# Buttons and the typing line go on top: a phone's keyboard comes up over the bottom half.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lower := col
	if compact:
		# In game the panel covers the screen: buttons at the top middle, chat down the left side.
		_place(top, Vector2(0.5, 0), Vector2(170, 8), Vector2(460, 44))
		add_child(top)
		lower = VBoxContainer.new()
		lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lower.add_theme_constant_override("separation", 6)
		_place(lower, Vector2(0, 0), Vector2(30, 236), Vector2(520, 190))
		add_child(lower)
		col.queue_free()
	else:
		col.add_child(top)
	if compact:
		chat_button = _button(top, "CHAT", func(): set_open(not _open))
	mic_button = _button(top, "", func(): Game.comms.set_mic(not Game.comms.mic_on))
	talking_label = Label.new()
	talking_label.add_theme_font_size_override("font_size", font)
	talking_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6))
	talking_label.add_theme_color_override("font_outline_color", Color.BLACK)
	talking_label.add_theme_constant_override("outline_size", 5)
	talking_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talking_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	talking_label.clip_text = true
	talking_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(talking_label)

	_input_row = HBoxContainer.new()
	_input_row.add_theme_constant_override("separation", 8)
	_input_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lower.add_child(_input_row)
	input = LineEdit.new()
	input.placeholder_text = "Say something..."
	input.max_length = int(Game.comms.cfg["chat_max"])
	input.custom_minimum_size = Vector2(0, 48)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.add_theme_font_size_override("font_size", font)
	input.text_submitted.connect(func(_t: String): _send())
	input.add_to_group("touch_ui")
	_input_row.add_child(input)
	send_button = _button(_input_row, "Send", _send)

	log_view = RichTextLabel.new()
	log_view.bbcode_enabled = false
	log_view.scroll_following = true
	log_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_view.add_theme_font_size_override("normal_font_size", font)
	log_view.add_theme_color_override("font_outline_color", Color.BLACK)
	log_view.add_theme_constant_override("outline_size", 5 if compact else 0)
	log_view.mouse_filter = Control.MOUSE_FILTER_IGNORE if compact else Control.MOUSE_FILTER_PASS
	lower.add_child(log_view)

	Game.comms.chat_changed.connect(_render)
	Game.comms.mic_changed.connect(_update_mic)
	set_open(not compact)
	_update_mic()
	_render()


func _place(c: Control, anchor: Vector2, offset: Vector2, sz: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + sz.x
	c.offset_bottom = offset.y + sz.y


func _button(parent: Node, text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110 if compact else 120, 44 if compact else 48)
	b.add_theme_font_size_override("font_size", 20)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	b.add_to_group("touch_ui")
	parent.add_child(b)
	return b


## In game: shows or hides the typing line. While it's open the player stands still and, on a
## keyboard, the mouse is free.
func set_open(on: bool) -> void:
	_open = on
	_input_row.visible = on
	if not compact:
		return
	Game.comms.typing = on
	if on:
		input.grab_focus()
		if not Game.touch_mode:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		input.release_focus()
		input.text = ""
		if not Game.touch_mode and Game.running and not Game.is_game_over:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_render()


func is_open() -> bool:
	return _open


func _send() -> void:
	Game.comms.send_chat(input.text)
	input.text = ""
	if compact:
		set_open(false)
	else:
		input.grab_focus()


func _update_mic() -> void:
	if Game.comms.mic_denied:
		mic_button.text = "MIC BLOCKED"
	else:
		mic_button.text = "MIC ON" if Game.comms.mic_on else "MIC OFF"
	mic_button.modulate = Color(0.6, 1.0, 0.65) if Game.comms.mic_on and not Game.comms.mic_denied \
		else Color(1.0, 0.6, 0.55)


## Redraws the log: everything in the lobby (or with in-game chat open), only recent lines in game.
func _render() -> void:
	log_view.clear()
	var fade_ms := int(float(Game.comms.cfg["chat_fade_seconds"]) * 1000.0)
	var now := Time.get_ticks_msec()
	var lines: Array = Game.comms.chat_log
	if compact:
		lines = lines.slice(-6) if _open else lines.filter(func(e): return now - int(e["time"]) < fade_ms).slice(-4)
	for i in lines.size():
		var e: Dictionary = lines[i]
		if i > 0:
			log_view.newline()
		if int(e["slot"]) < 0:
			log_view.push_color(Color(0.7, 0.7, 0.7))
			log_view.add_text(String(e["text"]))
			log_view.pop()
		else:
			log_view.push_color(Game.player_color(int(e["slot"])))
			log_view.add_text(String(e["name"]))
			log_view.pop()
			log_view.add_text(": " + String(e["text"]))


func _process(delta: float) -> void:
	var names: Array = Game.comms.talking_names()
	talking_label.text = ("Talking: " + ", ".join(names)) if not names.is_empty() else ""
	if compact:
		_render_timer -= delta
		if _render_timer <= 0.0:
			_render_timer = 1.0  # let old lines fade away
			_render()
		if _open and (Game.is_game_over or not Game.running):
			set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if not compact or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).keycode
	if not _open and (key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_T) and Game.running \
			and not Game.is_game_over:
		set_open(true)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if compact and _open and event.is_action_pressed("ui_cancel"):
		set_open(false)
		get_viewport().set_input_as_handled()
