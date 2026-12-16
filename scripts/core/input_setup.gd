extends Node
## Registers every input action at startup (keyboard/mouse + gamepad).
## Kept in code so bindings are reviewable in one place and testable headless.

const KEY := 0
const MOUSE := 1
const JOY_BTN := 2
const JOY_AXIS := 3

## action -> list of [kind, code, (axis sign)]
const BINDINGS := {
	"move_forward": [[KEY, KEY_W], [KEY, KEY_UP], [JOY_AXIS, JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": [[KEY, KEY_S], [KEY, KEY_DOWN], [JOY_AXIS, JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": [[KEY, KEY_A], [KEY, KEY_LEFT], [JOY_AXIS, JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [[KEY, KEY_D], [KEY, KEY_RIGHT], [JOY_AXIS, JOY_AXIS_LEFT_X, 1.0]],
	"look_left": [[JOY_AXIS, JOY_AXIS_RIGHT_X, -1.0]],
	"look_right": [[JOY_AXIS, JOY_AXIS_RIGHT_X, 1.0]],
	"look_up": [[JOY_AXIS, JOY_AXIS_RIGHT_Y, -1.0]],
	"look_down": [[JOY_AXIS, JOY_AXIS_RIGHT_Y, 1.0]],
	"sprint": [[KEY, KEY_SHIFT], [JOY_BTN, JOY_BUTTON_LEFT_STICK]],
	"walk": [[KEY, KEY_ALT]],
	"dodge": [[KEY, KEY_SPACE], [JOY_BTN, JOY_BUTTON_B]],
	"jump": [[KEY, KEY_C], [JOY_BTN, JOY_BUTTON_A]],
	"attack_light": [[MOUSE, MOUSE_BUTTON_LEFT], [JOY_BTN, JOY_BUTTON_RIGHT_SHOULDER]],
	"attack_heavy": [[KEY, KEY_R], [JOY_AXIS, JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"block": [[MOUSE, MOUSE_BUTTON_RIGHT], [JOY_BTN, JOY_BUTTON_LEFT_SHOULDER]],
	"parry": [[KEY, KEY_F], [JOY_AXIS, JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"lock_on": [[MOUSE, MOUSE_BUTTON_MIDDLE], [KEY, KEY_TAB], [JOY_BTN, JOY_BUTTON_RIGHT_STICK]],
	"use_item": [[KEY, KEY_Q], [JOY_BTN, JOY_BUTTON_X]],
	"interact": [[KEY, KEY_E], [JOY_BTN, JOY_BUTTON_Y]],
	"inventory": [[KEY, KEY_I], [JOY_BTN, JOY_BUTTON_BACK]],
	"pause": [[KEY, KEY_ESCAPE], [JOY_BTN, JOY_BUTTON_START]],
	"switch_weapon": [[KEY, KEY_1], [JOY_BTN, JOY_BUTTON_DPAD_RIGHT]],
	"toggle_helmet": [[KEY, KEY_H], [JOY_BTN, JOY_BUTTON_DPAD_UP]],
}


func _ready() -> void:
	register_all()


static func register_all() -> void:
	for action: String in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		InputMap.action_erase_events(action)
		for b: Array in BINDINGS[action]:
			var ev := _make_event(b)
			if ev:
				InputMap.action_add_event(action, ev)


static func _make_event(b: Array) -> InputEvent:
	match int(b[0]):
		KEY:
			var k := InputEventKey.new()
			k.physical_keycode = b[1]
			return k
		MOUSE:
			var m := InputEventMouseButton.new()
			m.button_index = b[1]
			return m
		JOY_BTN:
			var j := InputEventJoypadButton.new()
			j.button_index = b[1]
			return j
		JOY_AXIS:
			var a := InputEventJoypadMotion.new()
			a.axis = b[1]
			a.axis_value = b[2]
			return a
	return null
