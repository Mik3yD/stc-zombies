extends RefCounted
## Factory for buyable things: doors/debris, wall buys, perk machines, power switch, Pack-a-Punch.
## Each returns a Node3D whose script implements get_prompt(player) and interact(player).

const DoorScript := preload("res://scripts/door.gd")
const WallBuyScript := preload("res://scripts/wall_buy.gd")
const PerkScript := preload("res://scripts/perk_machine.gd")
const PowerScript := preload("res://scripts/power_switch.gd")
const PapScript := preload("res://scripts/pack_a_punch.gd")
const BoxScript := preload("res://scripts/mystery_box.gd")


static func door(parent: Node, pos: Vector3, facing: Vector3, width: float, height: float, cost: int, opens: String, title: String, color: Color) -> Node3D:
	var d = DoorScript.new()
	d.cost = cost
	d.opens_zone = opens
	d.title = title
	d.width = width
	d.height = height
	d.color = color
	d.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), pos)
	parent.add_child(d)
	return d


static func wall_buy(parent: Node, pos: Vector3, facing: Vector3, weapon_id: String, cost: int) -> Node3D:
	var w = WallBuyScript.new()
	w.weapon_id = weapon_id
	w.cost = cost
	w.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), pos)
	parent.add_child(w)
	return w


static func perk(parent: Node, pos: Vector3, facing: Vector3, perk_id: String) -> Node3D:
	var p = PerkScript.new()
	p.perk_id = perk_id
	p.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), pos)
	parent.add_child(p)
	return p


static func power_switch(parent: Node, pos: Vector3, facing: Vector3) -> Node3D:
	var p = PowerScript.new()
	p.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), pos)
	parent.add_child(p)
	return p


static func pack_a_punch(parent: Node, pos: Vector3, facing: Vector3) -> Node3D:
	var p = PapScript.new()
	p.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), pos)
	parent.add_child(p)
	return p


## locations: Array of [position, facing] pairs. start_index picks the first spot.
static func mystery_box(parent: Node, locations: Array, start_index: int) -> Node3D:
	var b = BoxScript.new()
	b.locations = locations
	b.current = start_index
	parent.add_child(b)
	return b
