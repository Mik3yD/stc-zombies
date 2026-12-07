extends RefCounted
## One player's controls, as the player reads them each physics frame: from this device's keyboard
## and mouse (poll_local), or set from outside for a player driven by something else (a teammate's
## device over the network, or a test).

## Buttons a player uses. Each is an InputMap action (Game._setup_input).
const ACTIONS := ["jump", "sprint", "reload", "interact", "melee", "fire", "aim", "switch_weapon",
	"weapon_1", "weapon_2"]

## Walk direction: x right, y back (as Input.get_vector("move_left", "move_right", "move_forward", "move_back")).
var move := Vector2.ZERO
## action -> held down this frame.
var held := {}
## action -> pressed since the last frame.
var pressed := {}
## False while this device's mouse is free (Esc): clicks then don't shoot. Always true on touch.
var can_fire := true


## Reads this device's keyboard and mouse.
func poll_local() -> void:
	move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	for a: String in ACTIONS:
		held[a] = Input.is_action_pressed(a)
		pressed[a] = Input.is_action_just_pressed(a)
	can_fire = Game.touch_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func is_held(action: String) -> bool:
	return held.get(action, false)


func just(action: String) -> bool:
	return pressed.get(action, false)


## For controls set from outside: action goes down (and counts as pressed next frame).
func press(action: String) -> void:
	if not is_held(action):
		pressed[action] = true
	held[action] = true


## For controls set from outside: action comes up.
func release(action: String) -> void:
	held[action] = false


## Nothing held or pressed (this frame's input is ignored).
func clear() -> void:
	move = Vector2.ZERO
	held.clear()
	pressed.clear()


## For controls set from outside: the presses have been read; clear them for the next frame.
func end_frame() -> void:
	pressed.clear()
