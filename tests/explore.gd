extends SceneTree
## Walk round the level with no zombies: none spawn, the player can't be hurt, every buyable door and
## debris is open, the power is on (escalators running, perks lit) and there are points to spend.
## Not a test; for looking at the environment.
## Run: godot --path . -s res://tests/explore.gd
var opened := false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func _process(_delta: float) -> bool:
	var game = root.get_node_or_null("/root/Game")
	if game == null:
		return false
	# Never count toward the live community kill counter.
	game.cheats_used = true
	if game.player == null or not game.running:
		return false
	game.player.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 1000.0
	for z in get_nodes_in_group("zombies"):
		z.remove_from_group("zombies")
		z.queue_free()
	game.zombies_alive = 0
	if not opened:
		opened = true
		game.points = 100000
		for n in game.nav_region.find_children("*", "", true, false):
			if "opens_zone" in n:
				n.interact(game.player)
		game.power_on = true
		game.power_turned_on.emit()
		game.points = 100000
	return false
