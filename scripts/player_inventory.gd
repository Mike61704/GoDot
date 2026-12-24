class_name PlayerInventory
extends Node
## M10 (t_3fe67ef6): player inventory — 9 hotbar + 27 grid + 4 armor
## (layout only, empty). Orchestrator hand-finish 11-20 20:1x: logic from
## the killed lane worker's WIP (4h, NEVER pushed; engine bugs: duplicated
## static-function copy = parse error, Blocks.Id.BEDROCK = nonexistent
## member, FileAccess var assigned null = typed-assign error; original
## preserved at artifacts/m10_worker_wip_player_inventory.gd.orig).
##
## Stack model: slot = { "id": int, "count": int } or {} (empty). Max 64.
## Creative: G toggles (world_root owns the key); creative ops never
## decrement (documented M10 rule). Item ids == block ids (0 = none
## sentinel) EXCEPT ID_SAPLING = 8 (item-only, no world block yet).
##
## SAVE: NEW separate file user://player_save.json { "v":1, "inventory":
## {...} }. GDR1 regions format UNTOUCHED; PERSIST master 6936b538
## (region bytes) provably survives — gate proves it. Missing/corrupt
## file = fresh empty inventory (dev-friendly, documented).
##
## API surface pinned by tests/inventory_test.gd:
##   add(id, count=1) -> int_added   remove(id, count=1) -> bool_all
##   has(id, count=1) -> bool        count_of(id) -> int
##   consume_place(id) -> bool       selected_id()/selected_count() -> int
##   select_slot(i)/cycle_slot(dir)/selected_index()
##   hotbar_display()/grid_display()/armor_display() -> Array[{id,count}]
##   save_data()/load_data(d)  save_to_disk()/load_from_disk() -> bool
##   set_creative(b)/is_creative()   mark_dirty()/take_dirty()
##   static resolve_drop(block_id, cell) -> [item_id, count]
##   static drop_roll(block_id, cell) -> int in [0,100)
##   static item_name(id) -> String

const MAX_STACK := 64
const HOTBAR_SIZE := 9
const GRID_SIZE := 27
const ARMOR_SIZE := 4
const TOTAL_SLOTS := HOTBAR_SIZE + GRID_SIZE + ARMOR_SIZE

## Sapling: M10 item-only id (tree-farming hook for M11). NOT a block —
## Blocks.Id stops at LEAF=7, Blocks.COUNT stays 8 (atlas/geometry pins
## untouched). Blocks.color(8) reads a new SAPLING palette branch.
const ID_SAPLING := 8

const PLAYER_SAVE_PATH := "user://player_save.json"

## Optional per-instance override (set by WorldRoot right after boot).
## Gates redirect WorldConfig.save_root to res://cache/mike_<stage>/ —
## the inventory file follows that SAME redirect so battery runs never
## clobber Mike's production user://player_save.json (the first M10
## battery run would have; found 11-20 21:33 while wiring mike_repro).
var save_path_override := ""


func _path() -> String:
	return save_path_override if save_path_override != "" else PLAYER_SAVE_PATH

var _slots: Array[Dictionary] = []
var _selected := 0
var _creative := false
var equipped := {}
const SLOTS := ["head","chest","legs","feet","weapon","shield","neck","ring1","ring2","cloak","belt"]
const TIERS := ["Common","Uncommon","Rare","Epic","Legendary","Mythic"]
const TINT := ["f5eedb","83d798","85bfff","d39cfa","ffb45f","ff7570"]

static func tier(id:int) -> int:
	if id==582 or Items.royal(id): return 5
	if id in [583,584,585,204,110] or id in range(262,266): return 4
	if id in [574,575,576,203,109,635] or id in range(258,262): return 3
	if id in [202,108,570,571,634,636] or id in range(254,258): return 2
	return 1 if id>=250 or id in [201,205,107] else 0

func gear_slot(id:int) -> String:
	if Items.royal(id): return Items.prop(id,"armor",{}).get("slot","weapon")
	if id in range(250,266): return Items.prop(id,"armor",{}).get("slot","")
	if id in [568,569,570,583]: return "shield"
	if id in [634,635]: return "ring2" if equipped.has("ring1") else "ring1"
	if id==524: return "belt"
	if id==636: return "cloak"
	if id==585: return "neck"
	if id in range(200,206) or id in range(106,111) or id in range(562,568) or id in [571,574,575,576,582,584]: return "weapon"
	return ""

func compatible(slot:String,id:int) -> bool:
	return slot in SLOTS and (slot==gear_slot(id) or (slot in ["ring1","ring2"] and id in [634,635]))

func wear(slot:String,id:int,source:int = -1) -> bool:
	var old := int(equipped.get(slot,0))
	if _creative or old==id or slot not in SLOTS: return false
	var before := _slots.duplicate(true)
	if id!=0:
		if not compatible(slot,id): return false
		if source == -1:
			if not remove(id): return false
		else:
			if source < 0 or source >= _slots.size(): return false
			var stack := _slots[source]
			if stack.get("id") != id or stack.get("count",0) <= 0: return false
			stack.count -= 1
			if stack.count == 0: stack.clear()
	if old and add(old)!=1:
		_slots.assign(before)
		return false
	if id: equipped[slot] = id
	else: equipped.erase(slot)
	_dirty = true
	return true

# The rune sword stays equipped when a spellbook is selected on the hotbar.
func mana_saving() -> int:
	var saving := 0
	for slot in ["head", "weapon"]:
		saving += int(Items.prop(equipped.get(slot,0), "mana_saving", 0))
	return saving

func active_item() -> int:
	var hand := selected_id()
	return int(equipped.get("weapon",0)) if hand==0 and not _creative else hand


# Drawing is a separate choice from equipping: never silently rearrange a
# player's hotbar. Move the whole stack, including wear and inscriptions.
func draw_equipped() -> bool:
	if _creative or not equipped.has('weapon'): return false
	if selected_id()==0: return true
	var empty:=first_empty_slot()
	if empty>=0:
		select_slot(empty)
		return true
	for i in range(HOTBAR_SIZE,TOTAL_SLOTS):
		if _slots[i].is_empty():
			_slots[i]=_slots[_selected]
			_slots[_selected]={}
			_dirty=true
			return true
	return false


# Unassigned Creative slots mirror the player's normal hotbar until customized.
var _picks := {}
var garden := {}
var gold := 0
var shops := {}
var rewards := {}
var coins := {}
var packs:Array = []
# Manual drops travel with this seed's inventory, including saves mid-flight.
signal drops_loaded
var ground_stacks: Array[Dictionary] = []

func release_stack(index: int, whole: bool, target: Vector3) -> Dictionary:
	if _creative or index < 0 or index >= TOTAL_SLOTS: return {}
	var stack := _slots[index]
	if stack.is_empty(): return {}
	var record := {"id":stack.id, "count":stack.count if whole else 1,
		"x":target.x, "y":target.y, "z":target.z}
	stack.count -= record.count
	if stack.count == 0: stack.clear()
	ground_stacks.append(record)
	mark_dirty()
	return record

func _load_ground_stacks(rows: Variant) -> void:
	ground_stacks.clear()
	if rows is Array:
		for row in rows:
			if not row is Dictionary: continue
			var valid := true
			for field in ["id", "count", "x", "y", "z"]:
				if typeof(row.get(field)) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(row[field]):
					valid = false
					break
			if not valid: continue
			if row.id != floorf(row.id) or row.count != floorf(row.count): continue
			var id := int(row.id)
			if id <= 0 or not (Items.is_block(id) or Items.is_item(id)): continue
			if row.count < 1 or row.count > MAX_STACK: continue
			ground_stacks.append({"id":id, "count":int(row.count), "x":row.x, "y":row.y, "z":row.z})
	drops_loaded.emit()


## Plain pickups must not inherit the wear or runes of a withdrawn item.
static func _plain_stack(slot: Dictionary, id: int) -> bool:
	return slot.size() == 2 and slot.get("id") == id


func fits(id:int,n:int) -> bool:
	for slot in _slots:
		if slot.is_empty() or _plain_stack(slot, id):
			n -= MAX_STACK-int(slot.get("count",0))
			if n<=0: return true
	return false


func reset_pick() -> void:
	if not _creative: return
	_picks.erase(_selected)
	_dirty = true


func pick(id: int) -> void:
	if not _creative or Items.royal(id): return
	if id == 0 or Items.is_block(id) or Items.is_item(id):
		_picks[_selected] = id
	_dirty = true
var _dirty := false


func _ready() -> void:
	_reset_slots()


## Raw new() (headless gates/probes) never gets _ready — hosts that build
## an inventory WITHOUT add_child must call this first (else OOB on _slots).
func ensure_ready() -> void:
	if _slots.is_empty():
		_reset_slots()


func _reset_slots() -> void:
	_slots.clear()
	for i in TOTAL_SLOTS:
		_slots.append({})
	_selected = 0


## Add `count` of `id`; merge into partial stacks first, then empties.
## Returns the number actually added (0 if inv full / id invalid).
func add(id: int, count: int = 1) -> int:
	if id <= 0 or count <= 0:
		return 0
	var remaining := count
	for s in _slots:
		if remaining <= 0:
			break
		if _plain_stack(s, id):
			var take := mini(MAX_STACK - int(s["count"]), remaining)
			if take > 0:
				s["count"] = int(s["count"]) + take
				remaining -= take
	for s in _slots:
		if remaining <= 0:
			break
		if s.is_empty():
			var take := mini(MAX_STACK, remaining)
			s["id"] = id
			s["count"] = take
			remaining -= take
	var added := count - remaining
	if added > 0:
		_dirty = true
	return added


## Remove `count` of `id` across slots. ALL-OR-NOTHING (place path must
## never half-consume on failure): true iff the full amount was present
## and removed.
func remove(id: int, count: int = 1) -> bool:
	if id <= 0 or count <= 0:
		return true
	if not has(id, count):
		return false
	var remaining := count
	for s in _slots:
		if remaining <= 0:
			break
		if int(s.get("id", 0)) == id:
			var take := mini(int(s["count"]), remaining)
			s["count"] = int(s["count"]) - take
			remaining -= take
			if int(s["count"]) <= 0:
				s.clear()
	_dirty = true
	return true


func has(id: int, count: int = 1) -> bool:
	return count_of(id) >= count


func count_of(id: int) -> int:
	if id <= 0:
		return 0
	var total := 0
	for s in _slots:
		if int(s.get("id", 0)) == id:
			total += int(s["count"])
	return total


## Issue #31 crafting transaction substrate: exact per-slot snapshot and
## restore. A REFUSED operation must leave every slot byte-for-byte as
## it was (totals-matching is not enough — see craft_test), so the
## commit-or-nothing guarantee lives on these two functions.
func snapshot_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in _slots:
		out.append(s.duplicate(true))
	return out


func restore_slots(a: Array[Dictionary]) -> void:
	_slots.clear()
	for s in a:
		_slots.append(s.duplicate(true))
	_dirty = true


## Consume 1 of `id` for a place op. Creative => succeeds, no decrement.
## M10 hotfix 11-21 (Mike): sapling is now a REAL block (Blocks.Id.SAPLING) —
## normal place semantics: creative consumes nothing, survival consumes one.
func consume_place(id: int) -> bool:
	if _creative:
		return true
	if id <= 0:
		return false
	return remove(id, 1)


# Unassigned Creative positions mirror ordinary items, never a royal award.
# Do not change the underlying Survival slots when changing modes.
func _hotbar_id(i: int) -> int:
	var id := int(_slots[i].get("id", 0))
	if not _creative: return id
	if _picks.has(i): return _picks[i]
	return 0 if Items.royal(id) else id


func selected_id() -> int:
	if _selected < 0 or _selected >= HOTBAR_SIZE:
		return 0
	return _hotbar_id(_selected)


func selected_count() -> int:
	if _selected < 0 or _selected >= HOTBAR_SIZE:
		return 0
	if _creative and _hotbar_id(_selected)==0: return 0
	if _creative and _picks.has(_selected): return 1
	return int(_slots[_selected].get("count", 0))


func select_slot(i: int) -> void:
	var n := clampi(i, 0, HOTBAR_SIZE - 1)
	if n != _selected:
		_selected = n
		_dirty = true


func selected_index() -> int:
	return _selected


## Wheel cycle (M10: mouse wheel up/down = prev/next hotbar slot, wraps).
func cycle_slot(dir: int) -> void:
	select_slot((_selected + dir + HOTBAR_SIZE) % HOTBAR_SIZE)


## M13l: select the first HOTBAR slot holding `id`; true if found+selected.
func select_item(id: int) -> bool:
	for i in HOTBAR_SIZE:
		if int(_slots[i].get("id", 0)) == id:
			select_slot(i)
			return true
	return false


## M13l: index of the first empty HOTBAR slot, or -1 if all are occupied.
func first_empty_slot() -> int:
	for i in HOTBAR_SIZE:
		if _slots[i].is_empty():
			return i
	return -1


## Only ordinary stacks can combine. Wear and nested runes belong to a single item.
static func can_merge(a: Dictionary, b: Dictionary) -> bool:
	return a.size() == 2 and b.size() == 2 and a.id == b.id


func return_cursor(held: Dictionary) -> Dictionary:
	if held.size() > 2:
		for i in _slots.size():
			if _slots[i].is_empty(): return op_slot(i, held, 0)
		return held
	var remaining := int(held.count) - add(held.id, held.count)
	return {"id":held.id, "count":remaining} if remaining > 0 else {}


## Click-manipulation primitive for the inventory panel (HUD holds the
## "cursor stack"; this applies one click to slot `i`):
##   button 0 (LMB): empty held -> pick whole stack up; held empty ->
##     deposit whole held; same item -> merge up to MAX_STACK, remainder
##     stays held; different item -> swap held<->slot.
##   button 1 (RMB): held empty -> pick half (ceil) up; held else -> drop
##     exactly 1 into slot (merge respecting stack cap).
## Returns the NEW held stack (caller stores it; may be {}). Invalid slot
## index returns held unchanged.
func op_slot(i: int, held: Dictionary, button: int) -> Dictionary:
	if i < 0 or i >= TOTAL_SLOTS or not (held is Dictionary):
		return held
	var s: Dictionary = _slots[i]
	var hid := int(held.get("id", 0))
	var hn := int(held.get("count", 0))
	if hid > 0 and hn > MAX_STACK:
		return held  # nonsense cursor: no-op
	# Treat an instance as indivisible. Right-click may move a single instance,
	# but cannot split one, copy its attributes or swap occupied slots.
	if held.size() > 2 or s.size() > 2:
		if button == 1 and (not held.is_empty() and not s.is_empty() or hn > 1 or int(s.get("count",0)) > 1):
			return held
		_slots[i] = held.duplicate(true)
		_dirty = true
		return s
	if button == 1:
		if hid <= 0:
			if s.is_empty():
				return held
			var half := ceili(int(s["count"]) / 2.0)
			var out := {"id": int(s["id"]), "count": half}
			s["count"] = int(s["count"]) - half
			if int(s["count"]) <= 0:
				s.clear()
			_dirty = true
			return out
		else:
			if s.is_empty():
				s["id"] = hid
				s["count"] = 1
				hn -= 1
			elif hid == int(s["id"]) and int(s["count"]) < MAX_STACK:
				s["count"] = int(s["count"]) + 1
				hn -= 1
			else:
				return held  # different item or full stack: denied
			_dirty = true
			if hn <= 0:
				return {}
			return {"id": hid, "count": hn}
	# --- LMB ---
	if hid <= 0:
		if s.is_empty():
			return held
		var out := {"id": int(s["id"]), "count": int(s["count"])}
		s.clear()
		_dirty = true
		return out
	if s.is_empty():
		s["id"] = hid
		s["count"] = hn
		_dirty = true
		return {}
	if hid == int(s["id"]):
		var room := MAX_STACK - int(s["count"])
		if room > 0:
			var mv := mini(room, hn)
			s["count"] = int(s["count"]) + mv
			hn -= mv
			_dirty = true
			if hn <= 0:
				return {}
			return {"id": hid, "count": hn}
		return held  # same item, slot already full: nothing to merge
	var old := {"id": int(s["id"]), "count": int(s["count"])}
	s["id"] = hid
	s["count"] = hn
	_dirty = true
	return old


func set_creative(on: bool) -> void:
	if on != _creative:
		_creative = on
		_dirty = true


func is_creative() -> bool:
	return _creative


func hotbar_display() -> Array:
	var out: Array = []
	for i in HOTBAR_SIZE:
		var id:=_hotbar_id(i)
		var count:=1 if _creative and _picks.has(i) else int(_slots[i].get("count",0))
		out.append({"id":id, "count":count if id else 0})
	return out


func grid_display() -> Array:
	var out: Array = []
	for i in range(HOTBAR_SIZE, HOTBAR_SIZE + GRID_SIZE):
		out.append({"id": int(_slots[i].get("id", 0)), "count": int(_slots[i].get("count", 0))})
	return out


func armor_display() -> Array:
	var out: Array = []
	for i in range(HOTBAR_SIZE + GRID_SIZE, TOTAL_SLOTS):
		out.append({"id": int(_slots[i].get("id", 0)), "count": int(_slots[i].get("count", 0))})
	return out


## Item display name (HUD label + gate surface).
static func item_name(id: int) -> String:
	if id == ID_SAPLING:
		return "sapling"
	if id > 0 and id < Blocks.COUNT:
		return Blocks.NAMES[id]
	if id >= Items.ITEM_BASE and Items.exists(id):  # M13l: non-block item registry
		return Items.item_name(id)
	return "?"


# ---------------------------------------------------------------------------
# DROP TABLE (M10 card spec; gate asserts this table EXACTLY):
#   WATER -> none | LEAF -> 20% SAPLING else none (deterministic)
#   GRASS -> DIRT | default (DIRT/STONE/SAND/LOG...) -> itself x1
#   (y==0 floor shell never breaks = M9 law, so it can never drop.)
# Roll reuses WorldGen._hash2 VERBATIM (spec: "same hash family as
# worldgen") — block_id rides the seed slot, y joins x. Literally the
# same constants: zero drift risk. Stateless => identical across
# processes (gate: 2-proc same-vector test).
#
# GDScript LITERAL LAW (proven 11-20 20:28, cost 20 min): hex literals
# >= 2^63 DO NOT EXIST for int64 — the engine errors "Cannot represent
# 0x9E37... as a 64-bit signed integer" every call and the operand
# silently degrades to garbage. Splitmix constants MUST be written as
# their signed decimal forms (as WorldGen itself does).
# ---------------------------------------------------------------------------
static func drop_roll(block_id: int, cell: Vector3i) -> int:
	var h := WorldGen._hash2(block_id, cell.x + 61 * cell.y, cell.z)
	return ((h >> 8) % 100)


## Returns [item_id, count]; [0, 0] = no drop.
static func resolve_drop(block_id: int, cell: Vector3i) -> Array:
	match block_id:
		Blocks.Id.WATER:
			return [0, 0]
		Blocks.Id.LEAF:
			if drop_roll(block_id, cell) < 20:
				return [ID_SAPLING, 1]
			return [0, 0]
		Blocks.Id.GRASS:
			return [Blocks.Id.DIRT, 1]
		_:
			if block_id > 0:
				return [block_id, 1]
			return [0, 0]


# ---------------------------------------------------------------------------
# SAVE (separate JSON; region format untouched)
# ---------------------------------------------------------------------------
var storage:={}
var kilns:={}
func save_data() -> Dictionary:
	var slots_out: Array = []
	for i in TOTAL_SLOTS:
		var s: Dictionary = _slots[i]
		if not s.is_empty():
			var entry := {"i": i, "id": int(s["id"]), "n": int(s["count"])}
			# Keep plain v2 rows compact; instance fields travel with the item, not its slot.
			if s.size() > 2:
				var meta := s.duplicate(true)
				meta.erase("id")
				meta.erase("count")
				meta.erase("slot")
				if not meta.is_empty(): entry["meta"] = meta
			slots_out.append(entry)
	# M13l-F (t_0bc69b33): payload v2 -- slot id 15 is PLANKS now. v1 payloads
	# (torch era) stored the torch as block id 15; load_data remaps ONLY v1.
	return {"ground_stacks":ground_stacks.duplicate(true), "packs":packs.duplicate(true),"equipped":equipped.duplicate(),"gold":gold,"shops":shops.duplicate(true),"rewards":rewards.duplicate(true),"coins":coins.duplicate(true),
		"kilns": kilns.duplicate(true), "storage": storage.duplicate(true), "v": 2, "sel": _selected, "creative": _creative, "slots": slots_out, "picks": _picks.duplicate(), "garden": garden.duplicate(true)}


func load_data(d: Dictionary) -> void:
	_reset_slots()
	_load_ground_stacks(d.get("ground_stacks") if int(d.get("v",0)) == 2 else null)
	storage=d.storage.duplicate(true) if d.get('storage') is Dictionary else {}
	kilns=preload('res://scripts/kiln.gd').load_jobs(d.get('kilns'))
	equipped.clear()
	if d.get("equipped") is Dictionary:
		for slot in SLOTS:
			var gear_id := int(d.equipped.get(slot,0))
			if compatible(slot,gear_id): equipped[slot] = gear_id
	gold = maxi(0,int(d.get("gold",0)))
	shops = d.shops.duplicate(true) if d.get("shops") is Dictionary else {}
	rewards = d.rewards.duplicate(true) if d.get("rewards") is Dictionary else {}
	coins = d.coins.duplicate(true) if d.get("coins") is Dictionary else {}
	packs.clear()
	if d.get('packs') is Array:
		for pack in d.packs:
			if pack is Dictionary and pack.has_all(['x','y','z','recovery','goods']) and pack.goods is Dictionary:
				packs.append(pack.duplicate(true))
	_creative = false
	_picks.clear()
	garden.clear()
	if d.is_empty():
		return
	var ver := int(d.get("v", 0))
	if ver < 1 or ver > 2:
		return  # unknown version: fresh start (documented policy)
	_selected = clampi(int(d.get("sel", 0)), 0, HOTBAR_SIZE - 1)
	_creative = bool(d.get("creative", false))
	var timers = d.get("garden", {})
	if timers is Dictionary:
		for key in timers:
			var job = timers[key]
			if job is Array and job.size() == 5 and int(job[3]) in [Blocks.Id.SAPLING,Blocks.Id.LEAF]:
				garden[key] = job.duplicate()
	var picks = d.get("picks", {})
	if picks is Dictionary:
		for slot in picks:
			if not str(slot).is_valid_int(): continue
			var id := int(picks[slot])
			if Items.royal(id): continue
			if int(slot) in range(HOTBAR_SIZE) and (id == 0 or Items.is_block(id) or Items.is_item(id)):
				_picks[int(slot)] = id
	for entry in d.get("slots", []):
		if not (entry is Dictionary):
			continue
		var idx := int(entry.get("i", -1))
		var id := int(entry.get("id", 0))
		var n := int(entry.get("n", 0))
		# M13l-G MIGRATION: pre-migration saves hold the torch as BLOCK id 15
		# (it was never a real voxel). 15 is no longer a block and no item uses
		# it -> remap to the torch ITEM so hotbar + drops keep working.
		# M13l-F: id 15 is PLANKS in v2 payloads -- remap fires ONLY for v1.
		if ver == 1 and id == 15:
			id = Items.find_entity("torch")
		if idx < 0 or idx >= TOTAL_SLOTS or id <= 0 or n <= 0:
			continue
		_slots[idx] = entry.meta.duplicate(true) if entry.get("meta") is Dictionary else {}
		_slots[idx].erase("slot")
		_slots[idx]["id"] = id
		_slots[idx]["count"] = mini(n, MAX_STACK)


## Dirty-flush plumbing (world_root autosaves inventory alongside the
## 20 s region flush cadence + on world teardown).
func mark_dirty() -> void:
	_dirty = true


func take_dirty() -> bool:
	var d := _dirty
	_dirty = false
	return d


func save_to_disk(path: String = "", pos: Variant = null, rot: Variant = null, time: float = -1.0, day: int = -1, torches: Variant = null) -> bool:
	path = path if path != "" else _path()
	# RegionIO house pattern: the FIRST flush creates the save dir (gate
	# caches res://cache/mike_<stage>/ may not exist yet at autosave tick;
	# production user:// always does — make_dir_parent is a silent no-op
	# then). Without it the deferred-load run threw err 7 writing.
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())  # (make_dir_parent_absolute DOES NOT EXIST in 4.7.2; probed)
	# M13f (Mike: "the game should remember my last position"): the player
	# transform rides in the SAME seed-scoped file as the inventory. pos is
	# the body origin, rot is (view_yaw, view_pitch). Absent for a fresh
	# world or a legacy v1 file -> read_saved_transform returns {} and the
	# boot falls back to find_spawn exactly as before.
	var env := {"v": 1, "inventory": save_data()}
	if pos is Vector3:
		env["pos"] = [pos.x, pos.y, pos.z]
	if rot is Vector2:
		env["rot"] = [rot.x, rot.y]
	# M13h (Mike: "save game state, like time and date"): the day/night clock
	# and day counter ride the same per-seed file. time is the 0..1 cycle phase,
	# day is full cycles elapsed. Sentinel -1 => omitted (pure inventory save).
	if time >= 0.0:
		env["time"] = time
	if day >= 0:
		env["day"] = day
	# M13l-G (t_897290ff): placed torches are WORLD-level entities, not region
	# bytes — they ride this same per-seed file as "torches": [[x,y,z],...].
	# null => key omitted (pure inventory save, pre-M13lG files unchanged).
	if torches is Array:
		env["torches"] = torches
	# Goods and the one-time reward receipt must land together. Use the same
	# checked temporary write and previous-file recovery as living.json.
	return preload('res://scripts/living_store.gd').new().write(path,env)


static func _checkpoint(path:String) -> Dictionary:
	# Use the writer's recovery order for BOTH boot passes. A truncated
	# destination must not hide a parked inventory or its spawn position.
	return preload('res://scripts/living_store.gd').new().read(path)


## Missing/corrupt file -> fresh empty inventory. True iff a v1 payload
## was actually loaded. `path` is overridable so GATES stay hermetic —
## a gate writing the default PLAYER_SAVE_PATH clobbers Mike's real
## player_save.json (bit the first gate run 11-20 21:10: --user-dir is
## IGNORED on this Windows build, the write landed in the production
## app_userdata dir despite the flag).
func load_from_disk(path: String = "") -> bool:
	var checkpoint := _checkpoint(path if path != "" else _path())
	if checkpoint.is_empty():
		load_data({})
		_dirty = false
		return false
	# Envelope: save_to_disk writes {"v":1,"inventory":<save_data>} — the
	# PAYLOAD lives under "inventory". Handing the OUTER dict to load_data
	# was a REAL GAME BUG (found by this gate 11-20 21:28): version check
	# read the outer "v" fine, then "slots"/"sel" came up empty => every
	# quit-and-rejoin silently WIPED the inventory. inv_probe missed it
	# because it round-tripped bare save_data/load_data, never the file
	# wrappers. Law: gates must exercise the WRAPPER, not just the core.
	var payload: Variant = checkpoint.get("inventory", {})
	if not (payload is Dictionary):
		load_data({})
		return false
	print("INVLOADENV slots=%d v=%s sel=%s" % [
		(payload as Dictionary).get("slots", []).size(),
		str((payload as Dictionary).get("v", "?")),
		str((payload as Dictionary).get("sel", "?"))])
	load_data(payload)
	print("INVLOADPOST dirt=%d nonempty=%d" % [count_of(2), save_data()["slots"].size()])
	_dirty = false
	return true


## M13f: read ONLY the saved player transform from a player_save.json,
## without touching the inventory instance. Called from WorldRoot boot
## (before the deferred inventory load) so the spawn can anchor on the
## last position and the whole boot-hold / _mount_col / stream-anchor
## pipeline works on it unchanged. Returns {} when the file is absent,
## corrupt, or predates M13f (no "pos" key) -> caller falls back to
## find_spawn. Pure static: no scene/renderer touch, safe on any thread.
static func read_saved_transform(path: String) -> Dictionary:
	var checkpoint := _checkpoint(path)
	var pv: Variant = checkpoint.get("pos", null)
	if not (pv is Array) or (pv as Array).size() != 3:
		return {}  # legacy v1 file or fresh world: no stored position
	var out := {"pos": Vector3(pv[0], pv[1], pv[2]), "yaw": 0.0, "pitch": 0.0}
	var rv: Variant = checkpoint.get("rot", null)
	if rv is Array and (rv as Array).size() == 2:
		out["yaw"] = float(rv[0])
		out["pitch"] = float(rv[1])
	# M13h (Mike: "save game state, like time and date"): clock phase + day
	# counter. Absent on pre-M13h files -> sentinel -1, caller keeps the
	# settings start_time / Day 1. JSON numbers arrive as float.
	var tv: Variant = checkpoint.get("time", null)
	out["time"] = float(tv) if (tv is float or tv is int) else -1.0
	var dv: Variant = checkpoint.get("day", null)
	out["day"] = int(dv) if (dv is float or dv is int) else -1
	# M13l-G: world-level torch entity list (item 116 placements). Absent on
	# pre-migration files -> [] (the caller keeps an empty cell set).
	var tv2: Variant = checkpoint.get("torches", null)
	out["torches"] = tv2 if tv2 is Array else []
	return out