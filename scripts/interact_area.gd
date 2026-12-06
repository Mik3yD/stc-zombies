extends Area3D
## Proximity trigger. Tells the player when they are near something they can use.
## The target node implements get_prompt(player) and interact(player) and/or hold_interact(player, delta).

var target: Node


static func create(owner_node: Node3D, size: Vector3, offset: Vector3) -> Area3D:
	var a: Area3D = load("res://scripts/interact_area.gd").new()
	a.target = owner_node
	a.collision_layer = 32
	a.collision_mask = 16
	a.monitorable = false
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	a.add_child(col)
	a.position = offset
	owner_node.add_child(a)
	return a


func _ready() -> void:
	Game.net.register_object(target)  # numbered in build order, the same on every device
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body: Node) -> void:
	if body.has_method("add_interactable"):
		body.add_interactable(target)


func _on_exit(body: Node) -> void:
	if body.has_method("remove_interactable"):
		body.remove_interactable(target)
