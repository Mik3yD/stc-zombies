extends SceneTree
## Opens every zone, rebakes, then checks a walkable path exists from every window to key spots.
var t := 0.0
var game
var stage := 0
## Stages 3-5 are built in the mall frame: world position = M * the position there.
const M := Transform3D(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-5.25, -5.5, 70.14))  ## level_builder.gd MALL_XFORM (a -s script cannot preload it: it needs the Game autoload)
const SPOTS := {
	"theatre cross aisle": Vector3(0, 0, 14.5),
	"theatre top of the stair aisle (row L)": Vector3(-3.64, 4.95, 27.5),
	"west exit hallway": Vector3(-7.9, 0, 24.0),
	"east exit hallway": Vector3(7.9, 0, 24.0),
	"west exit lobby": Vector3(-5.0, 0, 31.5),
	"east exit lobby": Vector3(7.5, 0, 31.5),
	"cinema exit alcove": Vector3(0, 0, 31.0),
	"theatre stair aisle (rear)": Vector3(3.35, 1.82, 20.0),
	"theatre front (pit)": Vector3(0, -1.6, 2.5),
	"theatre side aisle (pit)": Vector3(8.5, -1.6, 6.5),
	"cineplex walkway by the alcove": Vector3(0, 0, 38),
	"cineplex walkway east end": Vector3(29, 0, 47.9),
	"cineplex walkway west end (the stub)": Vector3(-15.5, 0, 47.8),
	"auditorium 12's room": Vector3(31.56, 0, 53.0),
	"auditorium 9's room": Vector3(13.94, 0, 33.91),
	"auditorium 7's room": Vector3(-12.71, 0, 42.03),
	"ground floor under the walkway": Vector3(5, -5.5, 38),
	"ground floor by the concession": Vector3(0, -5.5, 57.9),
	"ground floor arcade": Vector3(27.5, -5.5, 50),
	"ground floor by the front doors": Vector3(-8, -5.5, 65.9),
	"ground floor by the mall entrance": Vector3(26, -5.5, 62.9),
	"corridor": M * Vector3(-46, 0, -2),
	"food court": M * Vector3(-70, 0, 0),
	"upper loop far side": M * Vector3(-131, 0, 10),
	"lower level ramp bottom": M * Vector3(-75, -5, -4.5),
	"lower level north-west corner": M * Vector3(-83, -5, -11),
	"lower level south-east corner": M * Vector3(-57.5, -5, 9),
}
## Player route checks (story 003): upper level to the bottom of the lower level and back.
const ROUTES := [
	[Vector3(0, 0, 38), M * Vector3(-46, 0, -2)],  # walkway, down an escalator, through the Mall Entrance
	[M * Vector3(-46, 0, -2), Vector3(0, 0, 14.5)],  # and back to the theatre
	[M * Vector3(-131, 0, 10), M * Vector3(-83, -5, -11)],
	[M * Vector3(-83, -5, -11), M * Vector3(-131, 0, 10)],
]
func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	# Test runs never count toward the live community kill counter. Set every frame: restart() clears it.
	game.cheats_used = true
	if game.player == null or not game.running: return false
	game.player.invulnerable = 1.0
	if stage == 0:
		game.points = 100000
		for n in game.nav_region.find_children("*", "", true, false):
			if "opens_zone" in n:
				n.interact(game.player)
		game.unlock_lower_level()  # locked gate, not for sale (story 004 unlocks it)
		stage = 1; t = 0.0
		return false
	if stage == 1 and t > 20.0:
		var map: RID = game.nav_region.get_navigation_map()
		var bad := 0
		for b in game.barriers:
			var from: Vector3 = b.inside_point()
			for name in SPOTS:
				var to: Vector3 = SPOTS[name]
				var path := NavigationServer3D.map_get_path(map, from, to, true)
				var ok := path.size() > 0 and path[path.size() - 1].distance_to(to) < 1.5 and path[0].distance_to(from) < 1.5
				if not ok:
					bad += 1
					printerr("NO PATH from %s window %s to %s (end=%s)" % [b.zone, from, name, path[path.size()-1] if path.size() else "none"])
		# Each window's zombies appear on ground and walk straight to the window (zombie.gd's
		# _do_approach): nothing solid in the way.
		seed(1)
		var space := root.get_world_3d().direct_space_state
		for b in game.barriers:
			if b.landing != Vector3.ZERO:
				continue  # the booth window: they appear on the far side of its seats (booth_walk_test)
			for k in 4:
				var sp: Vector3 = b.spawn_point()
				var out: Vector3 = b.outside_point()
				var down := PhysicsRayQueryParameters3D.create(sp + Vector3(0, 0.5, 0), sp + Vector3(0, -1.0, 0), 1 | 8)
				var ground := space.intersect_ray(down)
				var side := (out - sp).cross(Vector3.UP).normalized() * 0.35
				var blocked := {}
				for o: Vector3 in [Vector3.ZERO, side, -side]:
					var ray := PhysicsRayQueryParameters3D.create(sp + o + Vector3(0, 1.0, 0), out + o + Vector3(0, 1.0, 0), 1)
					var hit := space.intersect_ray(ray)
					if not hit.is_empty():
						blocked = hit
				if ground.is_empty() or not blocked.is_empty():
					bad += 1
					printerr("NO APPROACH to %s window %s from %s (ground %s, blocked at %s)" % [b.zone, b.global_position, sp, not ground.is_empty(), blocked.get("position", "-")])
		for r in ROUTES:
			var path := NavigationServer3D.map_get_path(map, r[0], r[1], true)
			var ok := path.size() > 0 and path[path.size() - 1].distance_to(r[1]) < 1.5
			if not ok:
				bad += 1
				printerr("NO ROUTE from %s to %s" % [r[0], r[1]])
		var lower := 0
		for b in game.barriers:
			if b.zone == "lower_level":
				lower += 1
		printerr("lower_level barriers=%d open=%s" % [lower, game.open_zones.has("lower_level")])
		printerr("barriers=%d spots=%d failures=%d polys=%d" % [game.barriers.size(), SPOTS.size(), bad, game.nav_region.navigation_mesh.get_polygon_count()])
		return true
	return false
