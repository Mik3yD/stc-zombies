extends Control
## Start menu: play alone, host a game on the Wi-Fi, or join one (production/multiplayer-plan.md).
## Joiners see the games announced on their Wi-Fi and tap one; typing the host's address is the
## fallback for networks that block the announcement.

var title: Label
var status: Label
var buttons: VBoxContainer
var games_box: VBoxContainer
var ip_field: LineEdit
var _view := "main"


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.02, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.custom_minimum_size = Vector2(520, 0)
	col.position = Vector2(-260, -260)
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	title = _label(col, "STC ZOMBIES", 64, Color(0.8, 0.08, 0.08))
	status = _label(col, "", 22, Color(0.9, 0.85, 0.8))
	buttons = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	col.add_child(buttons)
	games_box = VBoxContainer.new()
	games_box.add_theme_constant_override("separation", 8)
	col.add_child(games_box)
	Game.net.lobby_changed.connect(_refresh)
	Game.net.games_found.connect(_on_games)
	Game.net.connection_lost.connect(func(reason: String):
		_show_main()
		status.text = reason)
	if Game.net.is_online() and not Game.net.in_session:
		_refresh()  # back from a game with the lobby still up
	else:
		Game.net.leave()
		_show_main()


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(text: String, f: Callable, parent: Node = null) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", 28)
	b.pressed.connect(f)
	(parent if parent else buttons).add_child(b)
	return b


func _clear() -> void:
	for c in buttons.get_children():
		c.queue_free()
	for c in games_box.get_children():
		c.queue_free()
	ip_field = null


func _show_main() -> void:
	_view = "main"
	_clear()
	Game.net.stop_listening()
	status.text = "Up to 4 players on the same Wi-Fi"
	_button("Play Solo", func():
		Game.net.leave()
		Game.restart())
	_button("Host a Wi-Fi Game", _host)
	_button("Join a Wi-Fi Game", _show_join)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	buttons.add_child(row)
	var gfx := _button("", func(): pass, row)
	gfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gfx.add_theme_font_size_override("font_size", 22)
	gfx.pressed.connect(func():
		var names: Array = Game.QUALITY_NAMES
		Game.set_quality(names[(names.find(Game.quality) + 1) % names.size()])
		gfx.text = _quality_text())
	gfx.text = _quality_text()
	var fps := _button("", func(): pass, row)
	fps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps.add_theme_font_size_override("font_size", 22)
	fps.pressed.connect(func():
		Game.set_show_fps(not Game.show_fps)
		fps.text = _fps_text())
	fps.text = _fps_text()
	_button("Quit", func(): get_tree().quit())


func _quality_text() -> String:
	return "Graphics: %s" % Game.quality.capitalize()


func _fps_text() -> String:
	return "FPS counter: %s" % ("On" if Game.show_fps else "Off")


func _host() -> void:
	var err := Game.net.host_game()
	if err != OK:
		status.text = "Couldn't host (error %d). Is another game using port %d?" % [err, Game.net.PORT]
		return
	_view = "lobby"
	_refresh()


func _show_join() -> void:
	_view = "join"
	_clear()
	status.text = "Looking for games on this Wi-Fi..."
	Game.net.listen_for_games()
	ip_field = LineEdit.new()
	ip_field.placeholder_text = "Or type the host's address (e.g. 192.168.1.20)"
	ip_field.custom_minimum_size = Vector2(0, 52)
	ip_field.add_theme_font_size_override("font_size", 22)
	buttons.add_child(ip_field)
	_button("Join that address", func():
		if ip_field.text.strip_edges() != "":
			_join(ip_field.text.strip_edges()))
	_button("Back", _show_main)


func _on_games(games: Array) -> void:
	if _view != "join":
		return
	for c in games_box.get_children():
		c.queue_free()
	status.text = "Tap a game to join it" if not games.is_empty() else "Looking for games on this Wi-Fi..."
	for g: Dictionary in games:
		var full := int(g.get("players", 0)) >= int(g.get("max", 4))
		var b := _button("%s  —  %d/%d players%s" % [g.get("name", "Game"), int(g.get("players", 0)),
			int(g.get("max", 4)), "  (full)" if full else ""], _join.bind(String(g["ip"])), games_box)
		b.disabled = full


func _join(ip: String) -> void:
	var err := Game.net.join_game(ip)
	if err != OK:
		status.text = "Couldn't join %s (error %d)" % [ip, err]
		return
	_view = "lobby"
	_clear()
	status.text = "Joining %s..." % ip
	_button("Leave", func():
		Game.net.leave()
		_show_main())


## The lobby: who's in, and (for the host) the Start button.
func _refresh() -> void:
	if _view != "lobby" and not (Game.net.is_online() and not Game.net.in_session):
		return
	_view = "lobby"
	_clear()
	var names: Array = []
	var slots: Array = Game.net.roster.values().map(func(e): return int(e["slot"]))
	slots.sort()
	for s: int in slots:
		names.append("P%d%s" % [s + 1, " (you)" if s == Game.net.my_slot else ""])
	if Game.net.is_host():
		var addr: String = Game.net.lan_address()
		status.text = "Hosting on this Wi-Fi. Players: %s\nOthers pick \"Join a Wi-Fi Game\"%s" % [", ".join(names),
			(" (address: %s)" % addr) if addr != "" else ""]
		_button("Start (%d player%s)" % [names.size(), "" if names.size() == 1 else "s"], Game.net.start_session)
	else:
		status.text = "Joined! Players: %s\nWaiting for the host to start..." % ", ".join(names)
	_button("Leave", func():
		Game.net.leave()
		_show_main())
