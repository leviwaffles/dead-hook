class_name Controls
## Keyboard, mouse and gamepad bindings, created in code so the list stays readable in one place.

const KEYS := {
	"fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT], "shove": [KEY_F], "interact": [KEY_E], "handbrake": [KEY_SPACE], "horn": [KEY_H], "lights": [KEY_L], "weapon": [KEY_X], "pocket": [KEY_G],
	"camera": [KEY_C], "map": [KEY_M], "radio": [KEY_R], "reload": [KEY_R], "look_back": [KEY_Q], "pause": [KEY_ESCAPE], "punch": [], "block": [],
	"ask1": [KEY_1], "ask2": [KEY_2], "yes": [KEY_Y], "no": [KEY_N],
	"view1": [KEY_1], "view2": [KEY_2], "view3": [KEY_3], "view4": [KEY_4], "view5": [KEY_5], "view6": [KEY_6],
	"look_l": [], "look_r": [], "look_u": [], "look_d": [], "gas": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN],
}
const MOUSE := {"punch": MOUSE_BUTTON_LEFT, "block": MOUSE_BUTTON_RIGHT}
const PAD := {
	"ask1": JOY_BUTTON_LEFT_SHOULDER, "ask2": JOY_BUTTON_RIGHT_SHOULDER,
	"sprint": JOY_BUTTON_LEFT_STICK, "shove": JOY_BUTTON_X, "interact": JOY_BUTTON_Y, "handbrake": JOY_BUTTON_A,
	"horn": JOY_BUTTON_B, "camera": JOY_BUTTON_BACK, "radio": JOY_BUTTON_DPAD_RIGHT, "reload": JOY_BUTTON_DPAD_RIGHT, "map": JOY_BUTTON_DPAD_UP, "lights": JOY_BUTTON_DPAD_LEFT, "weapon": JOY_BUTTON_DPAD_DOWN, "look_back": JOY_BUTTON_RIGHT_STICK,
	"pause": JOY_BUTTON_START, "pocket": JOY_BUTTON_B,
}
const AXES := {
	"fwd": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0], "left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"look_l": [JOY_AXIS_RIGHT_X, -1.0], "look_r": [JOY_AXIS_RIGHT_X, 1.0], "look_u": [JOY_AXIS_RIGHT_Y, -1.0], "look_d": [JOY_AXIS_RIGHT_Y, 1.0],
	"punch": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "block": [JOY_AXIS_TRIGGER_LEFT, 1.0], "gas": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}
const LABELS := {"fwd": ["W", "UP"], "back": ["S", "DOWN"], "pocket": ["G", "B"], "ask1": ["1", "LB"], "ask2": ["2", "RB"], "left": ["A", "LEFT"], "right": ["D", "RIGHT"], "interact": ["E", "Y"], "shove": ["F", "X"], "punch": ["LMB", "RT"], "block": ["RMB", "LT"], "camera": ["C", "VIEW"], "handbrake": ["SPACE", "A"], "sprint": ["SHIFT", "L3"], "map": ["M", "D-PAD UP"], "lights": ["L", "D-PAD LEFT"], "weapon": ["X", "D-PAD DOWN"], "reload": ["R", "D-PAD RIGHT"]}


static func install() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.18)
		for key: Key in KEYS[action]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
		if MOUSE.has(action):
			var m := InputEventMouseButton.new()
			m.button_index = MOUSE[action]
			InputMap.action_add_event(action, m)
		if PAD.has(action):
			var b := InputEventJoypadButton.new()
			b.button_index = PAD[action]
			InputMap.action_add_event(action, b)
		if AXES.has(action):
			var a := InputEventJoypadMotion.new()
			a.axis = AXES[action][0]
			a.axis_value = AXES[action][1]
			InputMap.action_add_event(action, a)


static var muted := false
static var held := {}

## While somebody types, no key belongs to the game.
static func mute(on: bool) -> void:
	if on == muted:
		return
	muted = on
	if on:
		for action: String in KEYS:
			held[action] = InputMap.action_get_events(action)
			InputMap.action_erase_events(action)
			Input.action_release(action)
	else:
		for action: String in held:
			for e: InputEvent in held[action]:
				InputMap.action_add_event(action, e)
		held.clear()


static func label(action: String) -> String:
	return LABELS[action][1 if Game.using_pad else 0]
