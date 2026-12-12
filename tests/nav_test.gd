extends SceneTree
## Opens every zone, rebakes, then checks a walkable path exists from every window to key spots.
var t := 0.0
var game
var stage := 0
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
	"lobby by the snack bar": Vector3(3.0, -5.5, 51.0),
	"lobby by Pack-a-Punch": Vector3(0.5, -5.5, 62.5),
	"under the opened corner beside Pack-a-Punch": Vector3(-1.5, -5.5, 66.0),
	"in the cafe under the walkway": Vector3(13.9, -5.5, 41.4),
	"in the arcade under the walkway": Vector3(28.6, -5.5, 52.8),
	"lobby by the front doors": Vector3(-8, -5.5, 65.9),
	"lobby by the mall entrance": Vector3(28.0, -5.5, 59.0),
	"lobby's corner under the walkway": Vector3(27.5, -5.5, 55.0),
	"lobby below landing A": Vector3(14.0, -5.5, 60.0),
	"lobby where landing A used to be": Vector3(11.0, -5.5, 65.5),
	"arcade, at its back wall": Vector3(25.0, -5.5, 47.6),
	"under the walkway beside the down escalator": Vector3(18.3, -5.5, 43.6),
	"under the down escalator": Vector3(14.5, -5.5, 45.1),
	"lobby below landing B, by the stairs": Vector3(-7.0, -5.5, 61.5),
	"front hall by the box office": Vector3(-11.5, -5.5, 66.0),
	"snack bar bay under the walkway": Vector3(6.0, -5.5, 39.6),
}
## Player route checks: the walkway down to the lobby and back.
const ROUTES := [
	[Vector3(0, 0, 38), Vector3(3.0, -5.5, 51.0)],
	[Vector3(28.0, -5.5, 59.0), Vector3(0, 0, 14.5)],
	[Vector3(-15.5, 0, 47.8), Vector3(14.0, -5.5, 60.0)],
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
		stage = 1; t = 0.0
		return false
	if stage == 1 and t > 20.0:
		var map: RID = game.nav_region.get_navigation_map()
		var bad := 0
		for b in game.barriers:
			if b.landing != Vector3.ZERO:
				continue  # the booth window: its zombies walk the row to a stair aisle first (booth_walk_test)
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
		printerr("barriers=%d spots=%d failures=%d polys=%d" % [game.barriers.size(), SPOTS.size(), bad, game.nav_region.navigation_mesh.get_polygon_count()])
		return true
	return false
