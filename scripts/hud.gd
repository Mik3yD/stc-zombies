extends CanvasLayer
## On-screen HUD built in code: round tally, points, ammo, prompts, perks, power-ups, damage, game over.

const ChatBoxScript := preload("res://scripts/chat_box.gd")
const PERK_SHORT := {
	"tough_nut": ["TOUGH NUT", Color(0.95, 0.25, 0.2)],
	"fast_hands": ["FAST HANDS", Color(0.25, 0.9, 0.35)],
	"rapid_fire": ["RAPID FIRE", Color(1.0, 0.65, 0.2)],
	"second_chance": ["2ND CHANCE", Color(0.35, 0.6, 1.0)],
}

var round_label: Label
var points_label: Label
var weapon_label: Label
var ammo_label: Label
var prompt_label: Label
var message_label: Label
var perks_box: HBoxContainer
var powerup_label: Label
var crosshair: Label
var hitmarker_label: Label
var damage_rect: ColorRect
var help_label: Label
## Frames per second and the graphics preset, top centre (menu: "FPS counter").
var fps_label: Label
var _fps_timer := 0.0
var game_over_panel: Control
var game_over_label: Label
var popup_anchor: Control
## Points popups made in the same frame (a kill's +10 and its bonus) stack downwards instead of overlapping.
var _popup_frame := -1
var _popup_stack := 0
var message_tween: Tween
var boss_label: Label
var boss_bar: ProgressBar
## Time left in the boss round, under the bar.
var boss_timer_label: Label
var victory_box: VBoxContainer
var victory_label: Label
var victory_sub_label: Label
var victory_tween: Tween
var community_label: Label
## Co-op: each teammate's points, and whether they are down or out, under our points.
var team_box: VBoxContainer
## Co-op: "DOWN — bleeding out" while we wait for a teammate to revive us.
var downed_label: Label
## Round the run ended on; -1 while playing. The game-over text is redrawn when the community total arrives.
var game_over_round := -1
## Game-over buttons (for touch, and for the mouse): play again (not for a joiner) and back to the menu.
var again_button: Button
var menu_button: Button
## Co-op only: chat and voice (scripts/chat_box.gd).
var chat_box: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	damage_rect = ColorRect.new()
	damage_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_rect.color = Color(0.6, 0, 0, 0)
	damage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(damage_rect)

	crosshair = _label(root, "+", 28, Color(1, 1, 1, 0.8))
	_place(crosshair, Vector2(0.5, 0.5), Vector2(-8, -20), Vector2(400, 60))

	hitmarker_label = _label(root, "x", 34, Color.WHITE)
	hitmarker_label.modulate.a = 0.0
	_place(hitmarker_label, Vector2(0.5, 0.5), Vector2(-9, -24), Vector2(400, 60))

	round_label = _label(root, "", 96, Color(0.75, 0.05, 0.05))
	_place(round_label, Vector2(0, 1), Vector2(30, -130), Vector2(400, 60))

	perks_box = HBoxContainer.new()
	_place(perks_box, Vector2(0, 1), Vector2(34, -170), Vector2(400, 60))
	perks_box.add_theme_constant_override("separation", 10)
	root.add_child(perks_box)

	points_label = _label(root, "500", 40, Color(1, 0.92, 0.6))
	_place(points_label, Vector2(1, 0.5), Vector2(-220, 40), Vector2(400, 60))
	team_box = VBoxContainer.new()
	_place(team_box, Vector2(1, 0.5), Vector2(-220, 100), Vector2(220, 160))
	team_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(team_box)
	downed_label = _label(root, "", 34, Color(1, 0.3, 0.25))
	_place(downed_label, Vector2(0.5, 0.5), Vector2(-300, 60), Vector2(600, 100))
	downed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_anchor = Control.new()
	_place(popup_anchor, Vector2(1, 0.5), Vector2(-120, 40), Vector2(400, 60))
	popup_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(popup_anchor)

	weapon_label = _label(root, "", 24, Color(0.9, 0.9, 0.9))
	_place(weapon_label, Vector2(1, 1), Vector2(-360, -110), Vector2(330, 30))
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	ammo_label = _label(root, "", 44, Color.WHITE)
	_place(ammo_label, Vector2(1, 1), Vector2(-360, -80), Vector2(330, 50))
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	prompt_label = _label(root, "", 26, Color.WHITE)
	_place(prompt_label, Vector2(0.5, 0.5), Vector2(-400, 70), Vector2(800, 40))
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	message_label = _label(root, "", 52, Color(1, 0.85, 0.3))
	_place(message_label, Vector2(0.5, 0), Vector2(-500, 90), Vector2(1000, 70))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	powerup_label = _label(root, "", 26, Color(1, 0.9, 0.3))
	_place(powerup_label, Vector2(0.5, 1), Vector2(-300, -70), Vector2(600, 40))
	powerup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	boss_label = _label(root, "", 30, Color(1, 0.3, 0.2))
	_place(boss_label, Vector2(0.5, 0), Vector2(-300, 160), Vector2(600, 40))
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A dark, outlined track with a red fill, so the boss's health reads at a glance.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.05, 0.02, 0.02, 0.85)
	track.border_color = Color(0.9, 0.75, 0.6, 0.9)
	track.set_border_width_all(2)
	track.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.08, 0.06)
	fill.set_corner_radius_all(2)
	fill.set_content_margin_all(0)
	fill.expand_margin_top = -3
	fill.expand_margin_bottom = -3
	fill.expand_margin_left = -3
	fill.expand_margin_right = -3
	boss_bar.add_theme_stylebox_override("background", track)
	boss_bar.add_theme_stylebox_override("fill", fill)
	_place(boss_bar, Vector2(0.5, 0), Vector2(-300, 205), Vector2(600, 26))
	root.add_child(boss_bar)
	boss_timer_label = _label(root, "", 30, Color(1, 0.9, 0.8))
	_place(boss_timer_label, Vector2(0.5, 0), Vector2(-100, 234), Vector2(200, 40))
	boss_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_label.visible = false
	boss_bar.visible = false
	boss_timer_label.visible = false

	# Spans the screen width (40 px margins) and wraps, so it can never run off an edge.
	victory_box = VBoxContainer.new()
	victory_box.anchor_left = 0.0
	victory_box.anchor_right = 1.0
	victory_box.anchor_top = 0.5
	victory_box.anchor_bottom = 0.5
	victory_box.offset_left = 40
	victory_box.offset_right = -40
	victory_box.offset_top = -200
	victory_box.offset_bottom = 20
	victory_box.alignment = BoxContainer.ALIGNMENT_CENTER
	victory_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	victory_box.modulate.a = 0.0
	root.add_child(victory_box)
	victory_label = _label(victory_box, "", 72, Color(1, 0.85, 0.2))
	victory_sub_label = _label(victory_box, "", 32, Color(1, 0.85, 0.2))
	for l in [victory_label, victory_sub_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	community_label = _label(root, "", 18, Color(0.75, 0.9, 1.0, 0.85))
	_place(community_label, Vector2(1, 0), Vector2(-520, 16), Vector2(500, 30))
	community_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	community_label.visible = Game.kill_counter.enabled()
	_on_community(Game.kill_counter.total, Game.kill_counter.online)

	help_label = _label(root, "WASD move · Shift sprint · Space jump · Mouse aim/fire · R reload\nE use/buy (hold to rebuild) · V knife · Q or 1/2 switch gun · Esc free mouse", 18, Color(1, 1, 1, 0.75))
	help_label.position = Vector2(20, 16)
	fps_label = _label(root, "", 18, Color(0.7, 1, 0.7, 0.9))
	_place(fps_label, Vector2(0.5, 0), Vector2(-150, 8), Vector2(300, 26))
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Game.touch_mode:
		help_label.text = "Left thumb: move (push all the way to sprint) · Drag right side: look\nUSE lights up when there's something to buy · Hold USE to rebuild"
	var ht := create_tween()
	ht.tween_interval(20.0)
	ht.tween_property(help_label, "modulate:a", 0.0, 2.0)

	game_over_panel = ColorRect.new()
	(game_over_panel as ColorRect).color = Color(0, 0, 0, 0.75)
	game_over_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	game_over_panel.visible = false
	root.add_child(game_over_panel)
	game_over_label = _label(game_over_panel, "", 48, Color(0.9, 0.1, 0.1))
	# Anchors AND offsets: anchors alone leave the label at its text-sized rect in the top-left.
	game_over_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	_place(row, Vector2(0.5, 1), Vector2(-300, -120), Vector2(600, 72))
	game_over_panel.add_child(row)
	again_button = _game_over_button(row, "Play Again", Game.play_again)
	menu_button = _game_over_button(row, "Menu", Game.to_menu)
	if Game.touch_mode:
		_touch_layout()
	if Game.net.is_online():
		# Co-op: chat and voice. Buttons along the top, recent messages down the left side.
		chat_box = ChatBoxScript.new(true)
		chat_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(chat_box)

	Game.points_changed.connect(_on_points)
	Game.round_changed.connect(_on_round)
	Game.round_ended.connect(_on_round_end)
	Game.message.connect(show_message)
	Game.game_over.connect(_on_game_over)
	Game.boss_health_changed.connect(_on_boss_health)
	Game.boss_left.connect(_on_boss_left)
	Game.main_quest_won.connect(_on_main_quest_won)
	Game.kill_counter.total_changed.connect(_on_community)


func _game_over_button(parent: Node, text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 72)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(f)
	parent.add_child(b)
	return b


## On touch the buttons fill the bottom-right, so the points, team list and gun move to the top.
func _touch_layout() -> void:
	_place(points_label, Vector2(0, 0), Vector2(30, 14), Vector2(300, 50))
	_place(popup_anchor, Vector2(0, 0), Vector2(170, 14), Vector2(300, 50))
	_place(team_box, Vector2(0, 0), Vector2(30, 66), Vector2(220, 160))
	_place(weapon_label, Vector2(1, 0), Vector2(-360, 44), Vector2(330, 30))
	_place(ammo_label, Vector2(1, 0), Vector2(-360, 72), Vector2(330, 50))
	help_label.position = Vector2(20, 240)


func _place(c: Control, anchor: Vector2, offset: Vector2, size: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size.x
	c.offset_bottom = offset.y + size.y


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	_update_team()
	fps_label.visible = Game.show_fps
	_fps_timer -= delta
	if Game.show_fps and _fps_timer <= 0.0:
		_fps_timer = 0.5
		fps_label.text = "%d FPS · %s" % [Engine.get_frames_per_second(), Game.quality.to_upper()]
	var parts: Array = []
	if Game.instakill_time > 0.0:
		parts.append("INSTA-KILL %d" % ceili(Game.instakill_time))
	if Game.double_points_time > 0.0:
		parts.append("DOUBLE POINTS %d" % ceili(Game.double_points_time))
	powerup_label.text = "    ".join(parts)
	var left := Game.boss_time_left()
	boss_timer_label.visible = left >= 0.0 and boss_bar.visible
	if boss_timer_label.visible:
		var secs := ceili(left)
		boss_timer_label.text = "%d:%02d" % [secs / 60, secs % 60]
		# The last 10 seconds turn red.
		boss_timer_label.add_theme_color_override("font_color", Color(1, 0.25, 0.2) if secs <= 10 else Color(1, 0.9, 0.8))


## Teammates' points and state (co-op only), and our own downed / bled-out notice.
func _update_team() -> void:
	var others: Array = Game.players.filter(func(p: Node3D) -> bool: return is_instance_valid(p) and p != Game.player)
	while team_box.get_child_count() < others.size():
		_label(team_box, "", 24, Color.WHITE)
	for i in team_box.get_child_count():
		var l := team_box.get_child(i) as Label
		l.visible = i < others.size()
		if not l.visible:
			continue
		var p: Node3D = others[i]
		var state := ""
		if p.dead:
			state = "  OUT"
		elif p.downed:
			state = "  DOWN %d" % ceili(p.bleed_left)
		l.text = "%s  %s%s" % [p.player_name(), _commas(p.points), state]
		l.add_theme_color_override("font_color", Game.player_color(p.slot))
	var me: Node3D = Game.player
	downed_label.text = ""
	if me and me.dead:
		downed_label.text = "YOU BLED OUT
Back in next round"
	elif me and me.downed and me.bleed_left > 0.0:
		downed_label.text = "DOWN!  Bleeding out %d
%s" % [ceili(me.bleed_left),
			"Being revived..." if me.revive_progress > 0.0 else "A teammate can revive you"]


func _on_points(total: int, delta: int) -> void:
	points_label.text = str(total)
	var p := _label(popup_anchor, ("+%d" % delta) if delta > 0 else str(delta), 24,
		Color(1, 0.9, 0.3) if delta > 0 else Color(1, 0.3, 0.3))
	var f := Engine.get_process_frames()
	_popup_stack = _popup_stack + 1 if f == _popup_frame else 0
	_popup_frame = f
	p.position = Vector2(randf_range(-10, 30), randf_range(-6, 6) + _popup_stack * 28)
	var t := p.create_tween()
	t.set_parallel(true)
	t.tween_property(p, "position", p.position + Vector2(60, -30), 0.8)
	t.tween_property(p, "modulate:a", 0.0, 0.8)
	t.chain().tween_callback(p.queue_free)


func _tally(r: int) -> String:
	# Classic tally marks up to 5, numbers after.
	if r <= 5:
		return "I".repeat(r)
	return str(r)


func _on_round(r: int) -> void:
	round_label.text = _tally(r)
	var t := create_tween()
	t.tween_property(round_label, "modulate", Color(1, 1, 1, 1), 0.0)
	for i in 3:
		t.tween_property(round_label, "modulate:a", 0.2, 0.35)
		t.tween_property(round_label, "modulate:a", 1.0, 0.35)
	show_message(("BOSS ROUND %d" % r) if Game.is_boss_round(r) else ("ROUND %d" % r))


func _on_round_end(_r: int) -> void:
	var t := create_tween()
	t.tween_property(round_label, "modulate", Color(1, 1, 1, 0.4), 1.0)


func show_message(text: String) -> void:
	message_label.text = text
	if message_tween:
		message_tween.kill()
	message_label.modulate.a = 1.0
	message_tween = create_tween()
	message_tween.tween_interval(1.8)
	message_tween.tween_property(message_label, "modulate:a", 0.0, 0.6)


func _on_boss_health(boss_name: String, health: int, max_health: int) -> void:
	boss_label.text = "%s   %d / %d" % [boss_name, maxi(health, 0), max_health]
	boss_bar.max_value = max_health
	boss_bar.value = maxi(health, 0)
	boss_label.visible = true
	boss_bar.visible = true


func _on_boss_left() -> void:
	boss_label.visible = false
	boss_bar.visible = false


func _on_main_quest_won() -> void:
	victory_label.text = "VICTORY!"
	victory_sub_label.text = "The main boss is dead.\nKeep going - bigger ones are coming."
	if victory_tween:
		victory_tween.kill()
	victory_tween = create_tween()
	victory_tween.tween_property(victory_box, "modulate:a", 1.0, 0.5)
	victory_tween.tween_interval(5.0)
	victory_tween.tween_property(victory_box, "modulate:a", 0.0, 1.5)


func _on_game_over(r: int) -> void:
	# Nothing from the fight stays on screen behind the game-over panel.
	_on_boss_left()
	if victory_tween:
		victory_tween.kill()
	victory_box.modulate.a = 0.0
	# The points counter sits where the community kills line ends (TD-005); the run's over anyway.
	points_label.visible = false
	popup_anchor.visible = false
	game_over_panel.visible = true
	again_button.visible = not Game.net.is_client()
	game_over_round = r
	_draw_game_over()


func _draw_game_over() -> void:
	var r := game_over_round
	game_over_label.text = "GAME OVER\n\nYou survived %d round%s\nKills: %d   Headshots: %d\n%s\n\n%s" % [
		r, "" if r == 1 else "s", Game.kills, Game.headshots, _community_text() if Game.kill_counter.enabled() else "", _again_text()]


func _again_text() -> String:
	if Game.touch_mode:
		return "Waiting for the host to play again" if Game.net.is_client() else ""
	if Game.net.is_client():
		return "Waiting for the host to play again\nM: back to the menu"
	if Game.net.is_host():
		return "Press Enter to play again (everyone)\nM: back to the menu"
	return "Press Enter to play again\nM: back to the menu"


## Community kill counter line, e.g. "COMMUNITY KILLS 123,456 / 1,000,000".
func _community_text() -> String:
	var kc = Game.kill_counter
	var goal := _commas(kc.unlock_total())
	if kc.online:
		return "COMMUNITY KILLS %s / %s" % [_commas(kc.total), goal]
	var waiting: int = kc.pending_kills()
	var waiting_text := ""
	if waiting > 0:
		waiting_text = ", %s waiting to send" % _commas(waiting)
	if kc.total < 0:
		return "COMMUNITY KILLS: OFFLINE%s" % waiting_text
	return "COMMUNITY KILLS %s / %s (OFFLINE%s)" % [_commas(kc.total), goal, waiting_text]


func _on_community(_total: int, _online: bool) -> void:
	community_label.text = _community_text()
	if game_over_round >= 0:
		_draw_game_over()


static func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# ---- called by the player
func set_weapon(weapon_name: String, mag: int, reserve: int, upgraded: bool) -> void:
	weapon_label.text = weapon_name
	weapon_label.add_theme_color_override("font_color", Color(0.8, 0.55, 1.0) if upgraded else Color(0.9, 0.9, 0.9))
	ammo_label.text = "%d / %d" % [mag, reserve]


func set_prompt(text: String) -> void:
	if Game.touch_mode:
		text = text.replace("Press E", "Tap USE").replace("Hold E", "Hold USE")
	prompt_label.text = text


func set_damage(amount: float) -> void:
	damage_rect.color.a = clampf(amount, 0.0, 1.0) * 0.45


func hitmarker(headshot: bool) -> void:
	hitmarker_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3) if headshot else Color.WHITE)
	hitmarker_label.modulate.a = 1.0
	create_tween().tween_property(hitmarker_label, "modulate:a", 0.0, 0.2)


func set_perks(ids: Array) -> void:
	for c in perks_box.get_children():
		c.queue_free()
	for id in ids:
		var info: Array = PERK_SHORT.get(id, [id, Color.WHITE])
		var l := _label(perks_box, info[0], 18, info[1])
		l.add_theme_constant_override("outline_size", 4)
