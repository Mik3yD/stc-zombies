extends Node3D
## A running escalator. Once the power is on its steps travel along it (up from bottom to top, or
## down from top to bottom) and it carries whoever stands on it the same way: the player and
## zombies alike, who can still walk along it (or against it) as they please. Stopped until then.
## Built by cineplex_walkway.gd's _escalator, which gives it its line, its steps and its belt area.

const SPEED := 0.6  ## metres a second along the slope

var top := Vector3.ZERO     ## the line it runs along: its top end
var bottom := Vector3.ZERO  ## and its bottom end
var goes_up := true
## Each step mesh, with its offset along the line (0 at the top, 1 at the bottom) and its height
## above the line.
var steps: Array = []   # [MeshInstance3D, phase: float, lift: Vector3]
var belt: Area3D        ## the volume over the treads; bodies in it on the floor are carried
var running := false
var travel := 0.0       ## how far the steps have moved, as a fraction of the length
var edge := 0.0         ## a step this close to either end is hidden (it would poke out of the floor)


func _ready() -> void:
	running = Game.power_on
	Game.power_turned_on.connect(func() -> void: running = true)


## The way it carries things: up the slope or down it.
func flow() -> Vector3:
	return (top - bottom).normalized() if goes_up else (bottom - top).normalized()


func _physics_process(delta: float) -> void:
	if not running:
		return
	var length := top.distance_to(bottom)
	# Steps: from the bottom to the top (up) or the top to the bottom (down), round again.
	travel = fposmod(travel + (-1.0 if goes_up else 1.0) * SPEED * delta / length, 1.0)
	for s: Array in steps:
		var f := fposmod(float(s[1]) + travel, 1.0)
		var tread := s[0] as Node3D
		tread.global_position = top.lerp(bottom, f) + (s[2] as Vector3)
		tread.visible = f >= edge and f <= 1.0 - edge
	# Riders: anyone standing on it moves with it.
	if belt == null:
		return
	var step := flow() * SPEED * delta
	for body in belt.get_overlapping_bodies():
		if body is CharacterBody3D and body.is_on_floor():
			body.global_position += step
