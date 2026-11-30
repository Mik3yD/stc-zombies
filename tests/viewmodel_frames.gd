extends SceneTree
## Screenshots a first-person model's animation frame by frame (10 a second), for picking frames.
## Run windowed: godot --path . --resolution 480x360 -s res://tests/viewmodel_frames.gd -- <glb> <out dir> [fov]
var model: Node3D
var anim: AnimationPlayer
var out_dir := ""
var t := 0.0
var f := 0
var frames := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cam := Camera3D.new()
	cam.fov = float(args[2]) if args.size() > 2 else 80.0
	cam.near = 0.001
	root.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	root.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.35, 0.4, 0.45)
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	root.add_child(env)
	model = (load(args[0]) as PackedScene).instantiate()
	model.scale = Vector3.ONE * 30.0
	root.add_child(model)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	var name: String = anim.get_animation_list()[0]
	anim.play(name)
	anim.pause()
	frames = int(anim.get_animation(name).length * 10.0 + 0.5)
	print("ANIMS ", anim.get_animation_list(), " length ", anim.get_animation(name).length)


func _process(delta: float) -> bool:
	t += delta
	if t < 0.15:
		anim.seek(f / 10.0, true)
		return false
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("f%03d.png" % f))
	f += 1
	t = 0.0
	return f > frames
