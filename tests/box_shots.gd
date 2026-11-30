extends SceneTree
## Screenshots the Mystery Box: mid-roll, the real offer, then each weapon it can give.
## Run windowed: godot --path . --resolution 1280x720 -s res://tests/box_shots.gd -- <output dir>
const W := preload("res://scripts/weapons.gd")
var t := 0.0
var out_dir := ""
var game
var box: Node3D
var started := false
var step := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	# Test runs never count toward the live community kill counter. Set every frame: restart() clears it.
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	if box == null:
		for n in root.find_children("*", "Node3D", true, false):
			var s: Script = n.get_script()
			if s and s.resource_path == "res://scripts/mystery_box.gd":
				box = n
				break
		# Clear zombies out of the way so they don't block the view.
		for z in get_nodes_in_group("zombies"):
			z.queue_free()
		return false
	# Stand in front of the box, looking at the space above it.
	var front: Vector3 = -box.global_transform.basis.z
	p.global_position = box.global_position + front * 2.3 - Vector3(0, 0, 0)
	var d: Vector3 = (box.global_position + Vector3(0, 1.15, 0)) - (p.global_position + Vector3(0, 1.62, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	for z in get_nodes_in_group("zombies"):
		z.queue_free()
	if not started and t > 3.0:
		started = true
		game.points = 100000
		box.interact(p)
	if not started:
		return false
	# Roll is 3.5 s: one shot mid-roll, one of the real offer, then every weapon in turn.
	var shots := ["rolling", "offer"]
	for id in W.BOX_POOL:
		shots.append(id)
	if step >= shots.size():
		return true
	var due: float = [4.5, 7.0][step] if step < 2 else 7.8 + (step - 2) * 0.6
	if step >= 2 and t > due - 0.4:
		var id: String = shots[step]
		box.name_label.text = W.DATA[id]["name"]
		box._show_gun(id)
	if t > due:
		_shot("box_" + String(shots[step]))
		step += 1
	return false
