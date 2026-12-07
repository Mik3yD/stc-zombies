extends Node3D
## Boarded window. Local -Z points outside, +Z points into the play area, X runs along the wall.

const InteractArea := preload("res://scripts/interact_area.gd")
const MAX_BOARDS := 6
const REPAIR_TIME := 0.6

var zone := ""
var outward := Vector3.FORWARD
var boards := MAX_BOARDS
var board_meshes: Array[MeshInstance3D] = []
var board_rest: Array[Transform3D] = []
var repair_timer := 0.0
## For a window that opens over seats (the projection booth): where a zombie lands after climbing
## through, and the points it clambers along the seats to before it starts chasing. Empty = a normal
## window, climbed straight through to inside_point().
var landing := Vector3.ZERO
var row_exits: Array[Vector3] = []
## How far outside the window zombies appear (metres, min..max). The booth window's is short: the
## booth behind it is only a few metres deep.
var spawn_range := Vector2(6.0, 8.0)
## How far either side of that line they appear.
var spawn_lateral := 1.2
## Where that line starts and the way it runs, for a window whose outside is not straight out from
## it (one in the end of an auditorium room, whose zombies come in from beside the room). INF/ZERO:
## the window itself, and outward.
var spawn_from := Vector3.INF
var spawn_dir := Vector3.ZERO
## An open way in, with no boards (the ground floor's auditorium landings): zombies just walk
## through it, down to drop_to, and players can't rebuild it. Set before it enters the tree.
var open := false
## Where an open way in's zombies walk down to (INF: inside_point()).
var drop_to := Vector3.INF


func _ready() -> void:
	outward = -global_transform.basis.z
	if open:
		boards = 0
		return
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.17)
	for i in MAX_BOARDS:
		var b := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(1.75, 0.17, 0.05)
		b.mesh = m
		b.material_override = wood
		b.position = Vector3(randf_range(-0.05, 0.05), 0.8 + i * 0.24, 0.26)
		b.rotation.z = randf_range(-0.12, 0.12)
		add_child(b)
		board_meshes.append(b)
		board_rest.append(b.transform)

	# Players can never pass through a window, boarded or not.
	var blocker := StaticBody3D.new()
	blocker.collision_layer = 4
	blocker.collision_mask = 0
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 1.6, 0.4)
	var bc := CollisionShape3D.new()
	bc.shape = bs
	bc.position = Vector3(0, 1.4, 0)
	blocker.add_child(bc)
	add_child(blocker)

	InteractArea.create(self, Vector3(3.0, 2.5, 2.6), Vector3(0, 1.2, 1.5))


func outside_point() -> Vector3:
	var p := global_position + outward * 0.75
	p.y = global_position.y
	return p


func inside_point() -> Vector3:
	if drop_to != Vector3.INF:
		return drop_to
	var p := global_position - outward * 1.0
	p.y = global_position.y
	return p


func spawn_point() -> Vector3:
	var from := global_position if spawn_from == Vector3.INF else spawn_from
	var dir := outward if spawn_dir == Vector3.ZERO else spawn_dir
	var side := dir.cross(Vector3.UP).normalized()
	var p := from + dir * randf_range(spawn_range.x, spawn_range.y) + side * randf_range(-spawn_lateral, spawn_lateral)
	p.y = global_position.y + 0.1
	return p


func remove_board() -> void:
	if boards <= 0:
		return
	boards -= 1
	var b := board_meshes[boards]
	var t := create_tween()
	t.tween_property(b, "position", b.position - Vector3(0, 0, 1.2) + Vector3(randf_range(-0.4, 0.4), -0.5, 0), 0.25)
	t.tween_callback(func(): b.visible = false)


## Puts the next board back (with a hammer blow at the window unless quiet: Carpenter fixes
## every window at once and has its own sound).
func repair_board(quiet := false) -> void:
	if open or boards >= MAX_BOARDS:
		return
	var b := board_meshes[boards]
	if not quiet:
		Game.audio.board_hammer(global_position + Vector3(0, 1.0, 0))
	b.transform = board_rest[boards]
	b.visible = true
	b.scale = Vector3(1, 1, 1)
	var start := b.position + Vector3(0, 0, 0.8)
	var end := b.position
	b.position = start
	create_tween().tween_property(b, "position", end, 0.15)
	boards += 1


func repair_all() -> void:
	while not open and boards < MAX_BOARDS:
		repair_board(true)


## For joiners (Net): how many boards are up.
func net_state() -> int:
	return boards


func net_apply(n: int) -> void:
	while boards > n:
		remove_board()
	var quiet := n - boards > 1  # many at once is a Carpenter: no hammering
	while boards < n and not open:
		repair_board(quiet)


# ---- interactable
func get_prompt(_player: Node) -> String:
	if not open and boards < MAX_BOARDS:
		return "Hold E to rebuild barrier"
	return ""


func hold_interact(player: Node, delta: float) -> void:
	if open or boards >= MAX_BOARDS:
		return
	repair_timer -= delta
	if repair_timer <= 0.0:
		repair_timer = REPAIR_TIME
		repair_board()
		Game.add_points(10, player)
