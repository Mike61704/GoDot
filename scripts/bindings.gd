class_name Bindings
extends RefCounted

# The first six are project input actions. Preserve their secondary arrow keys.
const ACTIONS := {
	"move_forward": ["Forward", KEY_W], "move_back": ["Backwards", KEY_S],
	"move_left": ["Strafe left", KEY_A], "move_right": ["Strafe right", KEY_D],
	"jump": ["Jump / swim up", KEY_SPACE], "sprint": ["Sprint", KEY_SHIFT],
	"dive": ["Dive", KEY_CTRL], "inventory": ["Inventory / catalog", KEY_E],
	"creative": ["Toggle Creative", KEY_G], "torch": ["Toggle torch", KEY_T],
	"interact": ["Interact / ride", KEY_F], "character": ["Character", KEY_K],
	"craft": ["Crafting", KEY_C], "map": ["World map", KEY_M],
	"rotate": ["Rotate build piece", KEY_B],
	"summon": ["Conjure spirit", KEY_V], "grimoire": ["Grimoire", KEY_P],
	"heal": ["Healing Light", KEY_H], "ward": ["Sanctuary", KEY_J],
	"blade": ["Bound Blade", KEY_L], "bow": ["Bound Bow", KEY_O],
	"armor": ["Bound Armor", KEY_U], "trap": ["Rune Trap", KEY_N],
	"fire": ["Flame Fan", KEY_Z], "frost": ["Frost Nova", KEY_Y],
	"guard": ["Shield / bag drop", KEY_Q], "eat": ["Eat / drink / nock", KEY_R],
	"debug": ["Debug overlay", KEY_F3], "pointer": ["Mouse look mode", KEY_F8],
	"call_horse": ["Call Horse", KEY_I],
}
const RESERVED := [KEY_ESCAPE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN,
	KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN, KEY_X, KEY_META, KEY_ALT, KEY_NONE]
const MAGIC := ["summon", "grimoire", "heal", "ward", "blade", "bow", "armor", "trap", "fire", "frost"]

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

static func _allowed(action: String, code: Variant) -> bool:
	if not code is int: return false
	# Pickup sends a real Shift press even when Sprint has been remapped.
	if code == KEY_SHIFT and (action in MAGIC or action == "call_horse"): return false
	return code > 0 and code < KEY_UNKNOWN and code not in RESERVED \
		and not (code >= KEY_1 and code <= KEY_9) and not OS.get_keycode_string(code).is_empty()

# 5.13 files can contain just overrides OR every default after a reset. Give
# real remaps first claim, then keep every default that still fits.
static func reconcile(cfg: Dictionary) -> void:
	var used := {}
	var displaced := []
	for action in ACTIONS:
		var path := "keys/" + String(action)
		var code: Variant = cfg.get(path)
		if not _allowed(action, code) or code == ACTIONS[action][1] or used.has(code):
			cfg.erase(path)
		else:
			used[code] = true
	for action in ACTIONS:
		if cfg.has("keys/" + action): continue
		var code: int = ACTIONS[action][1]
		if used.has(code):
			displaced.append(action)
		else:
			used[code] = true
	if displaced.is_empty(): return
	# F7 replaces Shift in the pool if Sprint vacated the only spare default.
	var candidates := ACTIONS.values().map(func(entry): return entry[1])
	candidates.append(KEY_F7)
	for code in candidates:
		if displaced.is_empty(): break
		if not used.has(code) and _allowed(displaced.front(), code):
			cfg["keys/" + displaced.pop_front()] = code

static func conflict(action: String, code: int) -> String:
	if not _allowed(action, code):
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
		if not ACTIONS.has(action) or not _allowed(action, edits[action]): return false
		cfg["keys/"+action] = edits[action]
	var used := {}
	for action in ACTIONS:
		var code: int = cfg.get("keys/"+action, ACTIONS[action][1])
		if used.has(code): return false
		used[code] = true
	if SettingsStore.save_cfg(cfg) != OK: return false
	apply()
	return true
