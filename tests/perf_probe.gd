extends SceneTree
## Performance probe: loads the level, counts what it draws (lights, shadowed lights, meshes,
## environment effects) and samples frame time and draw calls from the player's view for a few
## seconds. Not a pass/fail test: it prints numbers to compare before and after a change.
## Run the way a phone renders (not headless):
##   godot --path . --rendering-method gl_compatibility --resolution 1600x720 -s res://tests/perf_probe.gd
## Optional: -- --quality=low|medium|high  (data/graphics_quality.json; applied by Game at startup)

var t := 0.0
var game
var stage := 0
var frames := 0
var ms_total := 0.0
var ms_worst := 0.0
var draw_max := 0
var prims_max := 0
var turns := 0
var proc_ms := 0.0
var phys_ms := 0.0
var cpu_ms := 0.0
var gpu_ms := 0.0


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # true frame times, not 16/33 ms steps
	Engine.max_fps = 0
	change_scene_to_file("res://scenes/main.tscn")


func _count(n: Node, c: Dictionary) -> void:
	if n is Light3D:
		c["lights"] += 1
		if n.visible and n.shadow_enabled:
			c["shadowed"] += 1
		if n is OmniLight3D:
			c["omni"] += 1
		elif n is SpotLight3D:
			c["spot"] += 1
		if not n.visible:
			c["hidden_lights"] += 1
	elif n is MeshInstance3D:
		c["meshes"] += 1
	elif n is Label3D:
		c["labels"] += 1
	elif n is GPUParticles3D or n is CPUParticles3D:
		c["particles"] += 1
	for ch in n.get_children():
		_count(ch, c)


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	if game.player == null or not game.running:
		return false
	match stage:
		0:
			game.zombies_frozen = true
			game.cheats_used = true
			Engine.max_fps = 0  # the preset may cap it
			var c := {"lights": 0, "shadowed": 0, "omni": 0, "spot": 0, "hidden_lights": 0, "meshes": 0, "particles": 0, "labels": 0}
			_count(current_scene, c)
			if "--probe-tris" in OS.get_cmdline_user_args():
				var by := {}
				for mi: MeshInstance3D in current_scene.find_children("*", "MeshInstance3D", true, false):
					if mi.mesh == null or not mi.is_visible_in_tree():
						continue
					var tris := 0
					for s in mi.mesh.get_surface_count():
						var arr: Array = mi.mesh.surface_get_arrays(s)
						var idx = arr[Mesh.ARRAY_INDEX]
						tris += (idx.size() if idx != null and idx.size() > 0 else arr[Mesh.ARRAY_VERTEX].size()) / 3
					var src: String = mi.mesh.resource_path.get_file() if mi.mesh.resource_path != "" else mi.mesh.get_class()
					var top: Node = mi
					while top.get_parent() != current_scene:
						top = top.get_parent()
					var key := "%s | %s %d" % [top.name.left(24), src.left(40), tris]
					by[key] = by.get(key, 0) + tris
				var keys := by.keys()
				keys.sort_custom(func(a, b): return by[a] > by[b])
				for k in keys.slice(0, 15):
					print("TRIS %8d  %s" % [by[k], k])
			for a: String in OS.get_cmdline_user_args():
				if a.begins_with("--probe-far="):
					game.player.camera.far = float(a.trim_prefix("--probe-far="))
			var penv: Environment = current_scene._env
			if "--probe-nosky" in OS.get_cmdline_user_args():
				penv.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
				penv.sky = null
			if "--probe-nohud" in OS.get_cmdline_user_args():
				game.hud.visible = false
			if "--probe-classes" in OS.get_cmdline_user_args():
				var cls := {}
				for n in current_scene.find_children("*", "", true, false):
					cls[n.get_class()] = cls.get(n.get_class(), 0) + 1
				var ks: Array = cls.keys()
				ks.sort_custom(func(a, b): return cls[a] > cls[b])
				print("CLASSES ", ks.slice(0, 18).map(func(k): return "%s=%d" % [k, cls[k]]))
			for a: String in OS.get_cmdline_user_args():
				if a.begins_with("--probe-hide="):
					for cname: String in a.trim_prefix("--probe-hide=").split(","):
						for n in root.find_children("*", cname, true, false):
							if n is Node3D:
								n.visible = false
							elif n is CanvasItem:
								n.visible = false
			for a: String in OS.get_cmdline_user_args():
				if a.begins_with("--probe-scale="):
					root.scaling_3d_scale = float(a.trim_prefix("--probe-scale="))
			# Experiments: -- --probe-nolights / --probe-nolabels hide them, to see what they cost.
			var args := OS.get_cmdline_user_args()
			for n in current_scene.find_children("*", "Light3D", true, false):
				if "--probe-nolights" in args and not n is DirectionalLight3D:
					n.visible = false
			for n in current_scene.find_children("*", "Label3D", true, false):
				if "--probe-nolabels" in args:
					n.visible = false
			print("SCENE ", c)
			var env: Environment = root.get_viewport().world_3d.environment
			if env == null:
				for n in current_scene.find_children("*", "WorldEnvironment", true, false):
					env = n.environment
			if env:
				print("ENV glow=%s ssao=%s ssr=%s sdfgi=%s fog=%s vol_fog=%s tonemap=%d" % [env.glow_enabled,
					env.ssao_enabled, env.ssr_enabled, env.sdfgi_enabled, env.fog_enabled, env.volumetric_fog_enabled, env.tonemap_mode])
			var vp := root.get_viewport()
			print("VIEW quality=%s size=%s scale3d=%.2f msaa=%d far=%.0f renderer=%s" % [game.quality, vp.get_visible_rect().size,
				vp.scaling_3d_scale, vp.msaa_3d, game.player.camera.far,
				RenderingServer.get_current_rendering_method()])
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
			stage = 1
			t = 0.0
		1:
			if t < 2.0:  # let shaders compile and the first frames settle
				return false
			stage = 2
			t = 0.0
		2:
			# Sample while turning a full circle, so every direction counts.
			frames += 1
			var ms := delta * 1000.0
			ms_total += ms
			ms_worst = maxf(ms_worst, ms)
			proc_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			phys_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) 				+ RenderingServer.get_frame_setup_time_cpu()
			gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			draw_max = maxi(draw_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			prims_max = maxi(prims_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
			game.player.rotate_y(TAU * delta / 6.0)
			if t >= 6.0:
				print("PERF avg %.1f ms (%.0f fps)  worst %.1f ms  draw calls max %d  primitives max %d  video mem %.0f MB" % [
					ms_total / frames, 1000.0 * frames / ms_total, ms_worst, draw_max, prims_max,
					Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
				print("SPLIT game code %.1f ms  physics %.1f ms  render cpu %.1f ms  render gpu %.1f ms" % [
					proc_ms / frames, phys_ms / frames, cpu_ms / frames, gpu_ms / frames])
				quit()
	return false
