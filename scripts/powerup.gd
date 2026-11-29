extends Node3D
## Floating power-up drop. Walk into it to grab it. Disappears after 25 seconds.

const Geo := preload("res://scripts/geo.gd")
const LIFETIME := 25.0
const INFO := {
	"max_ammo": {"label": "MAX AMMO", "color": Color(0.2, 0.9, 0.3)},
	"insta_kill": {"label": "INSTA-KILL", "color": Color(0.95, 0.95, 0.95)},
	"double_points": {"label": "x2", "color": Color(1.0, 0.8, 0.1)},
	"nuke": {"label": "NUKE", "color": Color(1.0, 0.35, 0.1)},
	"carpenter": {"label": "CARPENTER", "color": Color(0.6, 0.4, 0.2)},
}

var kind := "max_ammo"
var age := 0.0
var core: MeshInstance3D
var base_y := 0.0


func _ready() -> void:
	var c: Color = INFO[kind]["color"]
	core = Geo.deco(self, Vector3.ZERO, Vector3(0.45, 0.45, 0.45), c, 3.0)
	Geo.label(self, INFO[kind]["label"], Vector3(0, 0.6, 0), 48, c, true)
	Geo.light(self, Vector3.ZERO, c, 1.5, 3.5)


func _process(delta: float) -> void:
	age += delta
	core.rotation.y += delta * 2.0
	core.position.y = sin(age * 3.0) * 0.12
	if age > LIFETIME - 5.0:
		visible = fmod(age, 0.3) < 0.18
	if age > LIFETIME:
		queue_free()
		return
	var p := Game.player
	if p and p.global_position.distance_to(global_position - Vector3(0, 0.9, 0)) < 1.4:
		Game.apply_powerup(kind)
		queue_free()
