extends Node3D
## Buyable door or debris pile. Opening it unlocks a zone and rebakes zombie navigation.
## Local -Z is the direction the door faces; X runs along the wall.
## A door with locked_text set cannot be bought: it shows that text and opens only via force_open().

const Geo := preload("res://scripts/geo.gd")
const InteractArea := preload("res://scripts/interact_area.gd")

var cost := 750
var opens_zone := ""
var title := "Door"
## Non-empty: the door is locked (not for sale) and shows this text instead of a cost.
var locked_text := ""
var width := 2.4
var height := 3.0
var color := Color(0.35, 0.25, 0.2)
var body: StaticBody3D
var area: Area3D
var opened := false


func _ready() -> void:
	body = Geo.box(self, Vector3(0, height * 0.5, 0), Vector3(width, height, 0.3), color)
	var sign_text := "%s\n%s" % [title, locked_text] if locked_text != "" else "%s\n%d" % [title, cost]
	for side in [-1, 1]:
		var l := Geo.label(self, sign_text, Vector3(0, height * 0.6, 0.2 * side), 40, Color(1, 0.9, 0.6))
		if side == -1:
			l.rotation.y = PI
	area = InteractArea.create(self, Vector3(width + 1.0, 2.5, 3.6), Vector3(0, 1.2, 0))


func get_prompt(_player: Node) -> String:
	if opened:
		return ""
	if locked_text != "":
		return "%s — %s" % [title, locked_text]
	return "Press E to %s [Cost: %d]" % ["clear debris" if title.begins_with("Debris") else "open door", cost]


func interact(player: Node) -> void:
	if opened or locked_text != "" or not Game.spend(cost, player):
		return
	player.remove_interactable(self)
	_open()


## Opens the door for free, locked or not (e.g. when the community unlocks the lower level).
func force_open() -> void:
	if opened:
		return
	for p: Node3D in Game.players:
		p.remove_interactable(self)
	_open()


## For joiners (Net): open or not.
func net_state() -> bool:
	return opened


func net_apply(o: bool) -> void:
	if o and not opened:
		force_open()


func _open() -> void:
	opened = true
	var t := create_tween()
	t.tween_property(body, "position:y", body.position.y + height + 0.5, 0.8).set_ease(Tween.EASE_IN)
	await t.finished
	for c in get_children():
		c.queue_free()
	await get_tree().process_frame
	Game.open_zone(opens_zone)
