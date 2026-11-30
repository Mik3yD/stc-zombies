extends SceneTree
## Screenshots every gun held in first person, normal then Pack-a-Punched, and one while aiming.
## Run windowed: godot --path . --resolution 1280x720 -s res://tests/gun_shots.gd -- <output dir>
const GUNS := ["m1911", "mp5", "double_barrel", "python", "remington", "spas12", "m14", "ak47", "m60", "barrett", "plasma_popper"]
var t := 0.0
var step := 0
var out_dir := ""
var game


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	# Test runs never count toward the live community kill counter. Set every frame: restart() clears it.
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	# Each shot: [gun index, upgraded, aiming]; one every 0.8 s from 4 s in.
	var shots := []
	for i in GUNS.size():
		shots.append([i, false, false])
	for i in GUNS.size():
		shots.append([i, true, false])
	for i in GUNS.size():
		shots.append([i, false, true])
	if step >= shots.size():
		return _reload_shots(p)
	var s: Array = shots[step]
	var due := 4.0 + step * 0.8
	if t > due - 0.6:
		p.global_position = Vector3(0, 0.1, 14.5)
		p.rotation.y = PI
		p.head.rotation.x = 0.0
		var id: String = GUNS[s[0]]
		if p.current_weapon_id() != id:
			p.give_weapon(id)
		if s[1] and not p.is_upgraded(id):
			p.upgrade_current()
		if s[2]:
			Input.action_press("aim")
		else:
			Input.action_release("aim")
	if t > due:
		var name := "%s%s%s" % [GUNS[s[0]], "_pap" if s[1] else "", "_aim" if s[2] else ""]
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
		step += 1
	return false


var reload_step := 0
var reload_started := false


## Then each gun mid-reload: empty the magazine, reload, and shoot at 30% and 60% through.
func _reload_shots(p) -> bool:
	if reload_step >= GUNS.size() * 2:
		return _fire_shots(p)
	Input.action_release("aim")
	var id: String = GUNS[reload_step / 2]
	if not reload_started:
		if p.current_weapon_id() != id:
			p.give_weapon(id)
			return false
		if reload_step % 2 == 0:
			p.refill_ammo(id)
			p.weapons[p.current]["mag"] = 0
			p.start_reload()
		reload_started = true
		return false
	var at := 0.3 if reload_step % 2 == 0 else 0.6
	if p.reloading <= p.reload_total * (1.0 - at):
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_reload_%d.png" % [id, int(at * 100)]))
		reload_step += 1
		reload_started = false
	return false


var fire_step := 0
var fire_started := false


## Then each gun firing one shot, shot at 25% and 60% through its fire animation.
func _fire_shots(p) -> bool:
	if fire_step >= GUNS.size() * 2:
		return true
	var id: String = GUNS[fire_step / 2]
	if not fire_started:
		if p.current_weapon_id() != id:
			p.give_weapon(id)
			return false
		if p.fire_cooldown > 0.0:
			return false
		p.refill_ammo(id)
		p.reloading = 0.0
		p._try_fire(p._w(), p.W.DATA[id])
		fire_started = true
		return false
	var at := 0.25 if fire_step % 2 == 0 else 0.6
	if p.gun_anim == null or p.fire_elapsed < 0.0 or p.fire_elapsed >= p.fire_duration * at:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_fire_%d.png" % [id, int(at * 100)]))
		fire_step += 1
		fire_started = false
	return false
