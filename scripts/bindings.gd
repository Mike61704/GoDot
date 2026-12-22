class_name Bindings
extends RefCounted

# The first six are project input actions. Preserve their secondary arrow keys.
const ACTIONS := {
	"move_forward": ["Forward", KEY_W], "move_back": ["Backwards", KEY_S],
	"move_left": ["Strafe left", KEY_A], "move_right": ["Strafe right", KEY_D],
	"jump": ["Jump / swim up", KEY_SPACE], "sprint": ["Sprint", KEY_SHIFT],
	"dive": ["Dive", KEY_CTRL], "inventory": ["Inventory / catalog", KEY_E],
	"creative": ["Toggle Creative", KEY_G], "torch": ["Toggle torch", KEY_T],
	"interact": ["Trade / open chest", KEY_F], "character": ["Character", KEY_K],
	"craft": ["Crafting", KEY_C], "map": ["World map", KEY_M],
	"rotate": ["Rotate build piece", KEY_B], "summon": ["Call spirit", KEY_V],
	"guard": ["Shield / bag drop", KEY_Q], "eat": ["Eat / drink / nock", KEY_R],
	"debug": ["Debug overlay", KEY_F3], "pointer": ["Mouse look mode", KEY_F8],
}
const RESERVED := [KEY_ESCAPE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN,
	KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN, KEY_X, KEY_META, KEY_ALT, KEY_NONE]

static func key(action: String) -> int:
	return int(SettingsStore.current().get("keys/"+action, ACTIONS[action][1]))

static func pickup(pad := false) -> void:
	# Station pickup polls Shift during Interact; keep a real held Shift down.
	var shifted := Input.is_key_pressed(KEY_SHIFT)
	var interact := key("interact")
	for code in [KEY_SHIFT, interact, -interact, -KEY_SHIFT]:
		if shifted and absi(code) == KEY_SHIFT: continue
		var event := InputEventKey.new()
		if pad: event.set_meta("pad_key", true)
		event.keycode = absi(code)
		event.pressed = code > 0
		event.shift_pressed = code != -KEY_SHIFT
		Input.parse_input_event(event)

static func conflict(action: String, code: int) -> String:
	if code in RESERVED or (code >= KEY_1 and code <= KEY_9):
		return "Reserved key"
	for other in ACTIONS:
		if other != action and key(other) == code:
			return "Already assigned to " + ACTIONS[other][0]
	return ""

static func apply() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action): continue
		for e in InputMap.action_get_events(action):
			if e is InputEventKey and e.keycode not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
				InputMap.action_erase_event(action,e)
		var event := InputEventKey.new()
		event.keycode = key(action)
		InputMap.action_add_event(action, event)

static func save(edits: Dictionary) -> bool:
	var cfg := SettingsStore.current().duplicate(true)
	for action in edits:
		cfg["keys/"+action] = edits[action]
	if SettingsStore.save_cfg(cfg) != OK: return false
	apply()
	return true
