extends SceneTree
## Phone performance work: the level's still meshes are batched (far fewer of them), collision and
## the scripted props (doors, barriers, the box, perks) are left as they were, the escalators draw
## their steps as one batch that still moves, and the quality presets apply.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/graphics_test.gd   (prints DONE fails=N)

var t := 0.0
var game
var stage := 0
var fails := 0
var esc
var before := []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	if game.player == null or not game.running:
		return false
	var main = current_scene
	match stage:
		0:
			game.cheats_used = true
			game.zombies_frozen = true
			var batched = main.get_node_or_null("BatchedGeometry")
			check(batched != null and batched.get_child_count() > 50, "the level's meshes are batched (%d batches)" % (batched.get_child_count() if batched else 0))
			var meshes: int = main.find_children("*", "MeshInstance3D", true, false).size()
			check(meshes < 1500, "far fewer separate meshes than the ~3,800 built (%d)" % meshes)
			# Collision stays: every static body still has its shape.
			var bodies: Array = main.find_children("*", "StaticBody3D", true, false)
			var shapeless := bodies.filter(func(b): return b.find_children("*", "CollisionShape3D", false, false).is_empty())
			check(bodies.size() > 300 and shapeless.is_empty(), "static bodies keep their collision (%d bodies, %d without)" % [bodies.size(), shapeless.size()])
			# Scripted props keep their own meshes (they change at runtime).
			var door = main.find_children("*", "Node3D", true, false).filter(func(n): return n.get_script() and n.get_script().resource_path.ends_with("door.gd"))
			check(not door.is_empty() and not door[0].find_children("*", "MeshInstance3D", true, false).is_empty(), "doors keep their own meshes")
			var box = main.find_children("*", "Node3D", true, false).filter(func(n): return n.get_script() and n.get_script().resource_path.ends_with("mystery_box.gd"))
			check(not box.is_empty() and not box[0].find_children("*", "MeshInstance3D", true, false).is_empty(), "the mystery box keeps its own meshes")
			# Escalator: steps drawn as one batch, still moving.
			esc = main.get_node_or_null("EscalatorUp")
			if esc == null:
				esc = main.find_children("EscalatorUp", "", true, false)[0] if not main.find_children("EscalatorUp", "", true, false).is_empty() else null
			check(esc != null and esc._batch != null and esc._batch.multimesh.instance_count == esc.steps.size(),
				"the escalator draws its %d steps as one batch" % (esc.steps.size() if esc else 0))
			check(esc != null and (esc.steps[0][0] as Node3D).find_children("*", "MeshInstance3D", true, false).is_empty(),
				"the steps' own meshes are gone")
			if esc:
				game.turn_power_on(false)
				for i in esc.steps.size():
					before.append(_step_pos(i))
			stage = 1
			t = 0.0
		1:
			if t < 1.0:
				return false
			if esc:
				var moved := 0
				for i in esc.steps.size():
					if _step_pos(i).distance_to(before[i]) > 0.1:
						moved += 1
				check(moved > esc.steps.size() / 2, "with the power on the batched steps move (%d of %d)" % [moved, esc.steps.size()])
			# Presets: the screen-wide settings apply at once.
			var keep: String = game.quality
			game.set_quality("low", false)
			var vp: Viewport = root
			check(game.quality == "low" and vp.msaa_3d == Viewport.MSAA_DISABLED and Engine.max_fps == 60,
				"low preset: no MSAA, 60 fps cap")
			game.set_quality("high", false)
			check(vp.msaa_3d == Viewport.MSAA_2X and Engine.max_fps == 0 and is_equal_approx(vp.mesh_lod_threshold, 1.0),
				"high preset: 2x MSAA, no cap, default LOD")
			game.set_quality("nonsense", false)
			check(game.quality == "high", "an unknown preset falls back to high")
			game.set_quality(keep, false)
			check(game.player.camera.far == float(game.graphics.get("view_distance", 4000.0)), "the camera draws to the preset's view distance")
			game.show_fps = true  # not set_show_fps: that saves to this PC's settings
			stage = 2
			t = 0.0
		2:
			if t < 0.7:
				return false
			check(game.hud.fps_label.visible and game.hud.fps_label.text.contains("FPS"), "the FPS counter shows (%s)" % game.hud.fps_label.text)
			game.show_fps = false
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false


## Where step i is drawn: read from the batch when there's a renderer; headless has none (its batch
## data reads back empty), so there the step node it is copied from.
func _step_pos(i: int) -> Vector3:
	if DisplayServer.get_name() == "headless":
		return (esc.steps[i][0] as Node3D).global_position
	return esc._batch.multimesh.get_instance_transform(i).origin
