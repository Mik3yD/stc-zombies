extends SceneTree
## Sends zombies from every open window to the player standing at each spot below, and reports any
## zombie that is chasing but has not moved 0.5 m in STUCK_TIME seconds (away from the player),
## with where it stopped, what it was steering for and what it was touching.
## Zombies start inside their window (already through). The player stands still and can't die.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/stuck_test.gd [-- <run seconds per spot>]
## Longer than a zombie takes to sidestep (1.5 s) and hop (5 s) out of trouble.
const STUCK_TIME := 7.0
const SPOTS := {
	"cross aisle": Vector3(0, 0, 14.5),
	"cross aisle by M14": Vector3(8.6, 0, 14.5),
	"cross aisle west": Vector3(-8.6, 0, 14.5),
	"pit front": Vector3(0, -1.6, 2.5),
	"pit east side aisle": Vector3(8.5, -1.6, 6.5),
	"pit west side aisle": Vector3(-8.5, -1.6, 6.5),
	"pit by double barrel": Vector3(-8.8, -1.6, 3.5),
	"rear stair aisle": Vector3(3.35, 1.82, 20.0),
	"top of the stair aisle (row L)": Vector3(-3.64, 4.95, 27.5),
	"east hallway": Vector3(7.9, 0, 24.0),
	"east exit lobby": Vector3(7.5, 0, 31.5),
	"west exit lobby": Vector3(-5.0, 0, 31.5),
}
var game
var names: Array = []
var spot := -1
var t := 0.0
var run_time := 25.0
var watch := {}  # zombie -> [last position, time since it last moved 0.5 m]
var stuck_report := {}  # "spot|rounded position" -> count
var reached := 0
var sent := 0
var stuck_total := 0
var arrived := 0  # zombies within 4 m of the player when each spot's time is up
var spot_sent := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		run_time = float(args[0])
	names = SPOTS.keys()
	change_scene_to_file("res://scenes/main.tscn")


func _send_wave() -> void:
	for z in get_nodes_in_group("zombies"):
		z.queue_free()
	watch.clear()
	game.zombies_alive = 0
	for b in game.barriers:
		if not game.open_zones.has(b.zone) or b.global_position.distance_to(SPOTS[names[spot]]) > 45.0:
			continue
		for i in 2:
			var z = game.ZombieScript.new()
			z.setup(b, 100000, "run" if i == 0 else "walk")
			game.world.add_child(z)
			z.global_position = b.inside_point() + b.global_transform.basis.x * (i - 0.5) * 0.8
			if b.row_exits.is_empty():
				z.state = z.State.CHASE
				z.collision_mask = 1 | 8
			else:
				# As in the game: booth zombies land on row L (its middle seats are ripped out) and walk to a stair aisle.
				z.global_position = b.landing + Vector3((i - 0.5) * 0.8, 0, 0)
				z.collision_mask = 0
				z._start_row_walk()
			sent += 1


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	if spot == -1:
		game.points = 100000
		for n in game.nav_region.find_children("*", "", true, false):
			if "opens_zone" in n and n.opens_zone == "cineplex":
				n.interact(p)
		if t < 6.0:
			return false
		spot = 0
		t = 0.0
		_send_wave()
	p.global_position = SPOTS[names[spot]]
	p.velocity = Vector3.ZERO
	for z in get_nodes_in_group("zombies"):
		if z.state != z.State.CHASE:
			continue
		if z.attacking:
			if not watch.has(z) or watch[z][1] >= 0.0:
				reached += 1
			watch[z] = [z.global_position, -1.0]
			continue
		if not watch.has(z):
			watch[z] = [z.global_position, 0.0]
		var w: Array = watch[z]
		if w[1] < 0.0:
			continue
		# Waiting behind other zombies next to the player is not stuck.
		if z.global_position.distance_to(w[0]) > 0.5 or z.global_position.distance_to(p.global_position) < 2.5:
			watch[z] = [z.global_position, 0.0]
			continue
		w[1] += delta
		if w[1] >= STUCK_TIME:
			var pos: Vector3 = z.global_position
			var from: Vector3 = z.barrier.global_position
			var key := "%s | from window (%.0f, %.0f) %s | stuck at (%.1f, %.1f, %.1f)" % [names[spot], from.x, from.z, z.zombie_type if "zombie_type" in z else "", pos.x, pos.y, pos.z]
			var hits := []
			for i in z.get_slide_collision_count():
				var c = z.get_slide_collision(i)
				var o = c.get_collider()
				hits.append("%s(layer %d) n=(%.1f,%.1f,%.1f)" % [o.name if o else "?", o.collision_layer if o and "collision_layer" in o else -1, c.get_normal().x, c.get_normal().y, c.get_normal().z])
			var nx: Vector3 = z.agent.get_next_path_position()
			key += " next=(%.1f, %.1f, %.1f) vel=(%.1f,%.1f) safe=(%.1f,%.1f) to_player=%.1f hits=%s" % [nx.x, nx.y, nx.z, z.velocity.x, z.velocity.z, z.safe_velocity.x, z.safe_velocity.z, pos.distance_to(SPOTS[names[spot]]), str(hits)]
			stuck_report[key] = stuck_report.get(key, 0) + 1
			stuck_total += 1
			w[1] = -1000.0  # count once
	if t > run_time:
		var near := 0
		var total := 0
		for z in get_nodes_in_group("zombies"):
			total += 1
			if z.global_position.distance_to(p.global_position) < 4.0:
				near += 1
		arrived += near
		print("SPOT %s: %d of %d zombies at the player" % [names[spot], near, total])
		spot += 1
		t = 0.0
		if spot >= names.size():
			for k in stuck_report:
				print("STUCK ", k, " x", stuck_report[k])
			var zs = game.ZombieScript
			print("UNSTICK ", zs.unstick_counts)
			print("DONE sent=%d arrived=%d stuck=%d" % [sent, arrived, stuck_total])
			return true
		_send_wave()
	return false
