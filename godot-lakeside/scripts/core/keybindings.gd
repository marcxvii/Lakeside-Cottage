class_name Keybindings
extends RefCounted

# Logical keyboard actions that can be rebound from the pause/settings panel.
# System keys (Esc / Enter / F1-F3 / Shift+Backspace) stay fixed on purpose.
const DEFAULT_KEYS: Dictionary = {
	"move_forward": KEY_W,
	"move_backward": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"interact": KEY_E,
	"open_backpack": KEY_B,
	"open_wish": KEY_TAB,
	"open_phone": KEY_N,
	"rotate_left": KEY_Q,
	"rotate_right": KEY_E,
	"toggle_time": KEY_T,
	"cycle_weather": KEY_R,
	"cycle_biome": KEY_M,
	"photo_mode": KEY_P,
	"cabin_edit": KEY_H,
	"relocate": KEY_F,
	"dismantle": KEY_X,
	"recolor": KEY_C,
	"stoke": KEY_G,
	"toggle_mop": KEY_6,
	"toggle_roller": KEY_8,
	"toggle_hammer": KEY_7,
}

const REBINDABLE_ACTIONS: Array[Dictionary] = [
	{"id": "move_forward", "label": "向前移动"},
	{"id": "move_backward", "label": "向后移动"},
	{"id": "move_left", "label": "向左移动"},
	{"id": "move_right", "label": "向右移动"},
	{"id": "jump", "label": "跳跃"},
	{"id": "interact", "label": "互动或确认"},
	{"id": "open_backpack", "label": "背囊"},
	{"id": "open_wish", "label": "建造图鉴"},
	{"id": "open_phone", "label": "手机"},
	{"id": "rotate_left", "label": "左旋转（家具或房屋）"},
	{"id": "rotate_right", "label": "右旋转（家具或房屋）"},
	{"id": "toggle_time", "label": "昼夜切换"},
	{"id": "cycle_weather", "label": "切换天气"},
	{"id": "cycle_biome", "label": "切换地形"},
	{"id": "photo_mode", "label": "摄影模式"},
	{"id": "cabin_edit", "label": "移动房屋"},
	{"id": "relocate", "label": "重摆家具"},
	{"id": "dismantle", "label": "拆解家具"},
	{"id": "recolor", "label": "家具换色"},
	{"id": "stoke", "label": "添柴生火"},
	{"id": "toggle_hammer", "label": "拿起或收起修补锤"},
	{"id": "toggle_roller", "label": "拿起或收起滚筒"},
	{"id": "toggle_mop", "label": "拿起或收起拖把"},
]

const RESERVED_KEYS: Array[int] = [
	KEY_ESCAPE,
	KEY_ENTER,
	KEY_KP_ENTER,
	KEY_F1,
	KEY_F2,
	KEY_F3,
	KEY_BACKSPACE,
	KEY_SHIFT,
	KEY_CTRL,
	KEY_ALT,
	KEY_META,
]

const ARROW_FALLBACKS: Dictionary = {
	"move_forward": [KEY_UP],
	"move_backward": [KEY_DOWN],
	"move_left": [KEY_LEFT],
	"move_right": [KEY_RIGHT],
}

const GAMEPAD_BUTTON_ACTIONS: Dictionary = {
	JOY_BUTTON_A: "jump",
	JOY_BUTTON_B: "pause",
	JOY_BUTTON_X: "interact",
	JOY_BUTTON_Y: "open_wish",
	JOY_BUTTON_RIGHT_STICK: "open_phone",
	JOY_BUTTON_BACK: "open_backpack",
	JOY_BUTTON_START: "pause",
	JOY_BUTTON_LEFT_SHOULDER: "rotate_left",
	JOY_BUTTON_RIGHT_SHOULDER: "rotate_right",
}

static var _keys: Dictionary = {}


static func _ensure_loaded() -> void:
	if _keys.is_empty():
		for action: String in DEFAULT_KEYS:
			_keys[action] = int(DEFAULT_KEYS[action])


static func reset_defaults() -> void:
	_keys.clear()
	_ensure_loaded()


static func load_from_save(data: Variant) -> void:
	reset_defaults()
	if data is Dictionary:
		var d: Dictionary = data
		for action: String in DEFAULT_KEYS:
			var v: Variant = d.get(action, null)
			if v is int or v is float:
				var kc := int(v)
				if kc > 0 and kc < 0x20000000 and not is_reserved_key(kc):
					_keys[action] = kc


static func to_dict() -> Dictionary:
	_ensure_loaded()
	var out: Dictionary = {}
	for action: String in DEFAULT_KEYS:
		out[action] = int(_keys[action])
	return out


static func get_key(action: String) -> int:
	_ensure_loaded()
	return int(_keys.get(action, 0))


static func label(action: String) -> String:
	var kc := get_key(action)
	if kc <= 0:
		return "未绑定"
	return OS.get_keycode_string(kc)


static func get_rebindable_actions() -> Array[Dictionary]:
	return REBINDABLE_ACTIONS


static func is_reserved_key(keycode: int) -> bool:
	return RESERVED_KEYS.has(keycode)


static func rebind(action: String, keycode: int) -> Dictionary:
	_ensure_loaded()
	if not DEFAULT_KEYS.has(action):
		return {"ok": false, "message": "该动作不可改键"}
	if is_reserved_key(keycode):
		return {"ok": false, "message": "「%s」为系统保留键，请换一个键位" % OS.get_keycode_string(keycode)}
	if keycode <= 0:
		return {"ok": false, "message": "未识别到有效按键"}
	var old_key := get_key(action)
	if old_key == keycode:
		return {"ok": true, "message": "键位未变化"}
	var swapped: Array[String] = []
	for other: String in DEFAULT_KEYS:
		if other == action:
			continue
		if get_key(other) == keycode:
			_keys[other] = old_key
			swapped.append(other)
	_keys[action] = keycode
	if swapped.size() > 0:
		var names: Array[String] = []
		for sid: String in swapped:
			names.append(_action_label(sid))
		return {
			"ok": true,
			"message": "已绑定「%s」→ %s（原键位与该动作互换）" % [_action_label(action), OS.get_keycode_string(keycode)],
		}
	return {"ok": true, "message": "已绑定「%s」→ %s" % [_action_label(action), OS.get_keycode_string(keycode)]}


static func action_label(action: String) -> String:
	return _action_label(action)


static func _action_label(action: String) -> String:
	for meta: Dictionary in REBINDABLE_ACTIONS:
		if str(meta["id"]) == action:
			return str(meta["label"])
	return action


static func action_for_joypad_button(button_index: int) -> String:
	return str(GAMEPAD_BUTTON_ACTIONS.get(button_index, ""))


static func apply() -> void:
	_ensure_loaded()
	for action: String in DEFAULT_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		else:
			InputMap.action_erase_events(action)
			InputMap.action_set_deadzone(action, 0.25)
		_add_key_event(action, get_key(action))
		if ARROW_FALLBACKS.has(action):
			for arrow: int in ARROW_FALLBACKS[action]:
				_add_key_event(action, arrow)

	# Built-in movement / sprint actions keep their project.godot keyboard events,
	# we only append analog stick, D-pad and trigger bindings here.
	InputMap.action_set_deadzone("move_forward", 0.25)
	InputMap.action_set_deadzone("move_backward", 0.25)
	InputMap.action_set_deadzone("move_left", 0.25)
	InputMap.action_set_deadzone("move_right", 0.25)
	_add_joy_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("move_backward", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_button("move_forward", JOY_BUTTON_DPAD_UP)
	_add_joy_button("move_backward", JOY_BUTTON_DPAD_DOWN)
	_add_joy_button("move_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_button("move_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_axis("sprint", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_joy_axis("sprint", JOY_AXIS_TRIGGER_LEFT, 1.0)
	if InputMap.has_action("sprint"):
		InputMap.action_set_deadzone("sprint", 0.4)

	_add_joy_button("jump", JOY_BUTTON_A)
	_add_joy_button("interact", JOY_BUTTON_X)
	_add_joy_button("open_wish", JOY_BUTTON_Y)
	_add_joy_button("open_phone", JOY_BUTTON_RIGHT_STICK)
	_add_joy_button("open_backpack", JOY_BUTTON_BACK)
	_add_joy_button("rotate_left", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy_button("rotate_right", JOY_BUTTON_RIGHT_SHOULDER)


static func _add_key_event(action: String, keycode: int) -> void:
	if keycode <= 0:
		return
	var ev := InputEventKey.new()
	ev.device = -1
	ev.keycode = keycode
	InputMap.action_add_event(action, ev)


static func _add_joy_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		return
	var ev := InputEventJoypadMotion.new()
	ev.device = -1
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


static func _add_joy_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button
	ev.pressed = true
	InputMap.action_add_event(action, ev)
