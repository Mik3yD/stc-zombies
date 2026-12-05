extends SceneTree
## Headless smoke test: godot --headless --path . -s tests/smoke_test.gd --fixed-fps 60
## Lets zombies break in, then shoots them, buys a door and checks the round advances.

var t := 0.0
var next_report := 0.0
var bought := false
var game

func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")

func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	# Test runs never count toward the live community kill counter. Set every frame: restart() clears it.
	game.cheats_used = true
	var p = game.player
	if p == null:
		return false
	game.points = maxi(game.points, 0)
	var zs := get_nodes_in_group("zombies")
	# After 40s start defending: aim at the closest zombie inside and shoot.
	p.invulnerable = 1.0  # keep the test player alive
	if t > 40.0:
		var best = null
		var bd := 1e9
		for z in zs:
			if z.state == 3:
				var d: float = z.global_position.distance_to(p.global_position)
				if d < bd:
					bd = d
					best = z
		if best:
			var target: Vector3 = best.global_position + Vector3(0, 1.62, 0)
			p.look_at(Vector3(target.x, p.global_position.y, target.z), Vector3.UP)
			p.head.look_at(target, Vector3.UP)
			p.head.rotation.y = 0
			p.head.rotation.z = 0
			p.fire_cooldown = 0.0
			p.reloading = 0.0
			p.weapons[p.current]["mag"] = 8
			p._try_fire(p.weapons[p.current], preload("res://scripts/weapons.gd").DATA[p.weapons[p.current]["id"]])
	if t > 30.0 and not bought:
		bought = true
		game.points += 2000
		for n in game.nav_region.find_children("*", "", true, false):
			if n.has_method("interact") and "opens_zone" in n and n.opens_zone == "cineplex":
				n.interact(p)
				print("BUY DOOR -> points now ", game.points)
	if t >= next_report:
		next_report += 5.0
		var states := {}
		for z in zs:
			states[z.state] = states.get(z.state, 0) + 1
		var nm: NavigationMesh = game.nav_region.navigation_mesh
		print("t=%.0f round=%d alive=%d to_spawn=%d states=%s hp=%.0f pts=%d kills=%d hs=%d zones=%s navpolys=%d" % [
			t, game.current_round, game.zombies_alive, game.to_spawn, states, p.health, game.points,
			game.kills, game.headshots, game.open_zones.keys(), nm.get_polygon_count()])
	if t > 150.0:
		return true
	return false
