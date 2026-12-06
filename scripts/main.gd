extends Node3D
## Entry point: sets up lighting, builds the map, spawns the player and HUD, bakes zombie navigation.

const Builder := preload("res://scripts/level_builder.gd")
const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")
const P := preload("res://scripts/purchasables.gd")
const Batcher := preload("res://scripts/mesh_batcher.gd")

const PLAYER_START := Vector3(0, 0.1, 14.5)

var _env: Environment


func _ready() -> void:
	Game.reset()
	Game.world = self
	_setup_environment()

	var nav := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	# Keep the navmesh outline within a cell or two of the real edges. At the 1.3 m default, paths cut
	# across ledge and wall corners (beside the seating block, by the hallway walls) and zombies
	# walked into them.
	nm.edge_max_error = 0.3
	# Drop walkable scraps that connect to nothing (up to 1 m², 4 x 4 cells), such as the top of
	# a row of seat backs. A zombie knocked onto the seats snapped its path to one and had nowhere
	# to go; without them, its nearest navmesh is the aisle beside it.
	nm.region_min_size = 4.0
	nav.navigation_mesh = nm
	add_child(nav)
	Game.nav_region = nav

	var builder = Builder.new()
	builder.build(self, nav)
	P.mystery_box(self, builder.box_locations(), 0)
	if Game.graphics.get("batch_geometry", true) and not "--no-batch" in OS.get_cmdline_user_args():
		var cell := float(Game.graphics.get("batch_cell", 16.0))
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--batch-cell="):
				cell = float(a.trim_prefix("--batch-cell="))
		Batcher.debug_reasons = "--batch-stats" in OS.get_cmdline_user_args()
		var stats := Batcher.batch(self, cell)
		if Batcher.debug_reasons:
			print("MeshBatcher: %s" % stats)
			var ks: Array = Batcher.reasons.keys()
			ks.sort_custom(func(a, b): return Batcher.reasons[a] > Batcher.reasons[b])
			for k in ks.slice(0, 14):
				print("  kept %4d  %s" % [Batcher.reasons[k], k])
	Game.apply_world_graphics(self, _env)

	var hud = HudScript.new()
	add_child(hud)
	Game.hud = hud

	if Game.net.in_session:
		Game.net.add_session_players(self)  # a co-op game: one per device in it
	else:
		add_player(0, true)

	nav.bake_finished.connect(_on_first_bake, CONNECT_ONE_SHOT)
	nav.bake_finished.connect(Game.on_bake_finished)
	nav.bake_navigation_mesh(true)


## Where each join slot starts: side by side across the theatre's cross aisle.
const START_OFFSETS := [Vector3.ZERO, Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(2.4, 0, 0)]


## Adds the player in join slot (0-3) at its start spot. local: this device's player. puppet: a
## teammate on another device, shown where the network says.
func add_player(slot: int, local: bool, puppet := false) -> Node3D:
	var p = PlayerScript.new()
	p.slot = slot
	p.is_local = local
	p.puppet = puppet
	p.name = "Player%d" % (slot + 1)
	add_child(p)
	p.global_position = PLAYER_START + START_OFFSETS[slot % START_OFFSETS.size()]
	return p


func _on_first_bake() -> void:
	if Game.net.in_session:
		Game.net.world_ready()  # the host starts once every device is ready
	else:
		Game.start_game()


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.44, 0.36, 0.33)  # warm, like the lobby photos
	env.ambient_light_energy = 0.5
	# Shiny metal reflects a dim, warm lobby instead of black (the background stays a plain colour).
	env.sky = preload("res://scripts/cine_textures.gd").lobby_sky()
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.ssao_enabled = true
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
