extends SceneTree
## M10 gate (t_3fe67ef6): inventory + drops contract. Headless. The
## battery runs this TWICE (fresh processes); INV_DROP lines must match
## byte-for-byte across them = deterministic-drop proof (the whole point
## of the hash-keyed roll). Exits non-zero on INV_FAIL.
##
## Ledger discipline (learned 11-20 21:24): op_slot passes/mutates
## DICTIONARY REFERENCES — a caller's "before" snapshot mutates when an
## op returns `held` unchanged. Every cursor value here is frozen with
## _cur() at op time and never re-read afterwards (4.7.2 has NO
## Dictionary.deep_duplicate). Production HUD is unaffected: it always
## REPLACES _held_stack with the return.
##
## Raw new() + ensure_ready(): NO add_child (tree-mount re-runs _ready
## and clears loaded state — M10 engine behavior, bit the 20:5x probe).

const SAP_SCOPE := 1000  # leaf-break sample for the 20% pin

var _fails := 0


func _chk(cond: bool, msg: String) -> void:
	if not cond:
		_fails += 1
		print("INV_FAIL: %s" % msg)


func _sum(inv: PlayerInventory, id: int) -> int:
	var t := 0
	for e in inv.hotbar_display() + inv.grid_display() + inv.armor_display():
		if int(e.get("id", 0)) == id:
			t += int(e["count"])
	return t


## Primitive cursor copier: {id, count} ints into a NEW dict. (4.7.2
## REMOVED Dictionary.deep_duplicate — "Function deep_duplicate() not
## found in base Dictionary"; only Array/Resource have it. Banked as an
## API-removal alongside instance .join() and OS.get_pid().)
func _cur(d: Dictionary) -> Dictionary:
	return {"id": int(d.get("id", 0)), "count": int(d.get("count", 0))} if not d.is_empty() else {}


func _initialize() -> void:
	# ---- 1) DROP TABLE EXACT (M10 spec) ----
	var g := PlayerInventory.resolve_drop(Blocks.Id.GRASS, Vector3i(3, 61, 7))
	_chk(g == [Blocks.Id.DIRT, 1], "grass drop %s" % str(g))
	var w := PlayerInventory.resolve_drop(Blocks.Id.WATER, Vector3i(3, 60, 7))
	_chk(w == [0, 0], "water drop %s" % str(w))
	for cell in [Vector3i(0, 61, 0), Vector3i(-7, 62, 13), Vector3i(255, 63, -255)]:
		var l := PlayerInventory.resolve_drop(Blocks.Id.LEAF, cell)
		_chk(l == [0, 0] or l == [PlayerInventory.ID_SAPLING, 1], "leaf drop %s at %s" % [str(l), str(cell)])
	var st := PlayerInventory.resolve_drop(Blocks.Id.STONE, Vector3i(1, 30, 1))
	_chk(st == [Blocks.Id.STONE, 1], "stone self-drop %s" % str(st))
	var lg := PlayerInventory.resolve_drop(Blocks.Id.LOG, Vector3i(4, 62, 8))
	_chk(lg == [Blocks.Id.LOG, 1], "log self-drop %s" % str(lg))
	var sa := PlayerInventory.resolve_drop(Blocks.Id.SAND, Vector3i(9, 60, 2))
	_chk(sa == [Blocks.Id.SAND, 1], "sand self-drop %s" % str(sa))

	# ---- 2) SAPLING RATE 20% PIN + 2-PROC DETERMINISM (battery diffs) ----
	var saps := 0
	var vec: Array[int] = []
	for i in SAP_SCOPE:
		var d := PlayerInventory.resolve_drop(Blocks.Id.LEAF, Vector3i(i - 500, 63, i * 7 - 3000))
		vec.append(int(d[0]))
		if d[0] == PlayerInventory.ID_SAPLING:
			saps += 1
	print("INV_DROP scope=%d saps=%d rate=%.1f%% vec=%s" % [SAP_SCOPE, saps, 100.0 * saps / SAP_SCOPE, str(vec)])
	_chk(saps >= 150 and saps <= 250, "sapling rate out of 15-25%% band: %d/%d" % [saps, SAP_SCOPE])

	# ---- 3) STACK OPS ----
	var inv := PlayerInventory.new()
	inv.ensure_ready()
	_chk(inv.add(Blocks.Id.DIRT, 100) == 100, "add 100")
	_chk(inv.count_of(Blocks.Id.DIRT) == 100, "count 100")
	_chk(not inv.remove(Blocks.Id.DIRT, 101), "over-remove denied")
	_chk(inv.count_of(Blocks.Id.DIRT) == 100, "over-remove is all-or-nothing")
	_chk(inv.remove(Blocks.Id.STONE, 5) == false, "remove-missing denied")
	_chk(inv.add(Blocks.Id.STONE, 5) == 5, "stone 5 added")
	_chk(inv.add(Blocks.Id.SAND, 40) == 40, "sand 40 added")
	_chk(inv.remove(Blocks.Id.DIRT, 40), "remove 40 ok")
	_chk(inv.count_of(Blocks.Id.DIRT) == 60, "dirt 60 after split")
	_chk(inv.hotbar_display().size() == 9, "hotbar 9")
	_chk(inv.grid_display().size() == 27 and inv.armor_display().size() == 4, "grid/armor sizes")

	# ---- 4) PLACE CONSUME: survival decrements, creative never ----
	_chk(inv.consume_place(Blocks.Id.STONE), "survival place ok")
	_chk(inv.count_of(Blocks.Id.STONE) == 4, "survival decremented")
	inv.add(PlayerInventory.ID_SAPLING, 3)
	# M10 hotfix 11-21: sapling promoted to a real block (Blocks.Id.SAPLING) —
	# survival place consumes exactly like any block (Mike: "can't use" fixed).
	_chk(inv.consume_place(PlayerInventory.ID_SAPLING) == true, "sapling place consumes")
	_chk(inv.count_of(PlayerInventory.ID_SAPLING) == 2, "sapling decremented by place")
	inv.set_creative(true)
	_chk(inv.consume_place(Blocks.Id.LOG) == true, "creative place of UNHELD item succeeds")
	_chk(inv.count_of(Blocks.Id.LOG) == 0, "creative NEVER decrements")
	inv.set_creative(false)
	_chk(not inv.consume_place(Blocks.Id.LOG), "survival unheld denied")

	# ---- 5) SELECT: keys clamp, wheel wraps ----
	inv.select_slot(4)
	_chk(inv.selected_index() == 4, "select 4")
	inv.select_slot(99)
	_chk(inv.selected_index() == 8, "clamp high")
	inv.select_slot(-5)
	_chk(inv.selected_index() == 0, "clamp low")
	inv.cycle_slot(-1)
	_chk(inv.selected_index() == 8, "wheel wraps up->8")
	inv.cycle_slot(1)
	_chk(inv.selected_index() == 0, "wheel wraps down->0")

	# ---- 6) op_slot CHAIN. Every transition hand-derived; cursors frozen
	# via deep_duplicate. Start: DIRT 64 s0 | DIRT 10 s1 | STONE 30 s2 |
	# SAND 40 s3. Injections during chain: 6.11 introduces a SYNTHETIC
	# cursor of 30 sand (items never in slots) — the ledger accounts it:
	# sand universe = 40 + 30 = 70 at chain end.
	var iv := PlayerInventory.new()
	iv.ensure_ready()
	iv.add(Blocks.Id.DIRT, 64)
	iv.add(Blocks.Id.DIRT, 10)
	iv.add(Blocks.Id.STONE, 30)
	iv.add(Blocks.Id.SAND, 40)
	var r1: Dictionary = iv.op_slot(0, {}, 0)      # LMB pick whole
	var c1: Dictionary = _cur(r1)       # frozen: {64D}
	_chk(c1 == {"id": Blocks.Id.DIRT, "count": 64}, "6.1 pick whole %s" % str(c1))
	var r2: Dictionary = iv.op_slot(2, r1, 0)      # LMB swap w/ s2(30S)
	var c2: Dictionary = _cur(r2)       # frozen: {30S}; s2=64D
	_chk(c2 == {"id": Blocks.Id.STONE, "count": 30} and int(iv.hotbar_display()[2]["id"]) == Blocks.Id.DIRT, "6.2 swap %s" % str(c2))
	var r3: Dictionary = iv.op_slot(2, r2, 1)      # RMB drop-1 stone onto 64D: DENIED
	var c3: Dictionary = _cur(r3)
	_chk(c3 == {"id": Blocks.Id.STONE, "count": 30}, "6.3 RMB denied onto different %s" % str(c3))
	var r4: Dictionary = iv.op_slot(1, r3, 1)      # RMB drop-1 stone onto 10D: DENIED
	var c4: Dictionary = _cur(r4)
	_chk(c4 == {"id": Blocks.Id.STONE, "count": 30}, "6.4 RMB denied (2) %s" % str(c4))
	var r5: Dictionary = iv.op_slot(0, r4, 1)      # RMB onto EMPTY s0: MC deposits exactly 1 stone!
	var c5: Dictionary = _cur(r5)                  # {29S}; s0={1S}
	_chk(c5 == {"id": Blocks.Id.STONE, "count": 29} and int(iv.hotbar_display()[0]["count"]) == 1, "6.5 RMB deposit-1 into empty %s s0=%s" % [str(c5), str(iv.hotbar_display()[0])])
	var r6: Dictionary = iv.op_slot(2, r5, 1)      # onto 64D different: DENIED
	var c6: Dictionary = _cur(r6)
	_chk(c6 == {"id": Blocks.Id.STONE, "count": 29}, "6.6 RMB denial holds at 64 %s" % str(c6))
	var r7: Dictionary = iv.op_slot(0, r6, 0)      # LMB same-item cursor: MERGE branch runs before swap (MC click-to-merge): room 63 >= 29 => s0=30S, cursor EMPTY
	var c7: Dictionary = _cur(r7)
	_chk(c7.is_empty() and int(iv.hotbar_display()[0]["count"]) == 30, "6.7 LMB same-item merge-before-swap %s s0=%s" % [str(c7), str(iv.hotbar_display()[0])])
	var r8: Dictionary = iv.op_slot(0, r7, 1)      # cursor empty => RMB HALF-PICK s0(30S) -> 15/15
	var c8: Dictionary = _cur(r8)
	_chk(c8 == {"id": Blocks.Id.STONE, "count": 15} and int(iv.hotbar_display()[0]["count"]) == 15, "6.8 RMB half-pick after merge %s s0=%s" % [str(c8), str(iv.hotbar_display()[0])])
	var r9: Dictionary = iv.op_slot(2, r8, 1)      # RMB drop-1 stone onto 64D: DENIED (cursor stays 15S)
	var c9: Dictionary = _cur(r9)
	_chk(c9 == {"id": Blocks.Id.STONE, "count": 15}, "6.9 cross-item denial keeps cursor %s" % str(c9))
	var r10: Dictionary = iv.op_slot(1, r9, 1)     # RMB drop-1 stone onto 10D: DENIED
	var c10: Dictionary = _cur(r10)
	_chk(c10 == {"id": Blocks.Id.STONE, "count": 15}, "6.10 denial at partial target %s" % str(c10))
	var r11: Dictionary = iv.op_slot(0, r10, 0)    # LMB deposit-whole 15S onto EMPTY s0: cursor clears, s0=15S (total stone back to 30 in slots)
	_chk(r11.is_empty() and iv.count_of(Blocks.Id.STONE) == 30, "6.11 deposit-whole onto empty re-seats stone")
	var r12: Dictionary = iv.op_slot(2, {}, 1)     # RMB half-pick s2(64D)
	var c12: Dictionary = _cur(r12)                # {32D}; s2=32D
	_chk(c12 == {"id": Blocks.Id.DIRT, "count": 32}, "6.12 RMB half-pick %s" % str(c12))
	var r13: Dictionary = iv.op_slot(0, r12, 1)    # RMB drop-1 dirt onto 15S: DENIED
	var c13: Dictionary = _cur(r13)
	_chk(c13 == {"id": Blocks.Id.DIRT, "count": 32}, "6.13 cross-item denial at partial %s" % str(c13))
	var r14: Dictionary = iv.op_slot(1, r13, 0)    # LMB same-item merge 32D onto s1=10D: room 54 >= 32 -> s1=42D, cursor EMPTY
	_chk(r14.is_empty() and _sum(iv, Blocks.Id.DIRT) == 74, "6.14 same-item merge-before-swap: dirt intact %d" % _sum(iv, Blocks.Id.DIRT))
	var synth := {"id": Blocks.Id.SAND, "count": 30}  # 6.15 universe: +30 sand injected via cursor
	var r15: Dictionary = iv.op_slot(3, synth, 0)  # LMB merge 30S onto s3=40S: room 24 -> s3=64S, cursor {6S}
	var c15: Dictionary = _cur(r15)
	_chk(c15 == {"id": Blocks.Id.SAND, "count": 6} and int(iv.hotbar_display()[3]["count"]) == 64, "6.15 capped merge %s s3=%s" % [str(c15), str(iv.hotbar_display()[3])])
	var r16: Dictionary = iv.op_slot(3, r15, 1)    # RMB drop-1 onto FULL s3: denied
	var c16: Dictionary = _cur(r16)
	_chk(c16 == {"id": Blocks.Id.SAND, "count": 6}, "6.16 RMB denied onto full %s" % str(c16))
	# HARD CONSERVATION (slots + the ONE live cursor c16 == universe):
	_chk(_sum(iv, Blocks.Id.DIRT) == 74, "DIRT conservation: %d != 74" % _sum(iv, Blocks.Id.DIRT))
	_chk(_sum(iv, Blocks.Id.STONE) == 30, "STONE conservation: %d != 30" % _sum(iv, Blocks.Id.STONE))
	_chk(_sum(iv, Blocks.Id.SAND) + int(c16.get("count", 0)) == 40 + 30, "SAND conservation incl injected cursor: %d + %d != 70" % [_sum(iv, Blocks.Id.SAND), int(c16.get("count", 0))])

	# ---- 7) SAVE/LOAD (gate-local user:// file, JSON float sanitization,
	# raw-dump evidence) ----
	var iv2 := PlayerInventory.new()
	iv2.ensure_ready()
	iv2.add(Blocks.Id.SAND, 7)
	iv2.add(PlayerInventory.ID_SAPLING, 2)
	iv2.select_slot(5)
	# Frozen snapshot as CANONICAL TEXT: save_data()'s stringify order is
	# deterministic (insertion order), so a string compare is exact and
	# immune to JSON's int->float coercion that poisoned the first attempt
	# (parse_string copies turned nested ints to floats; Dict == then lied).
	var snap := JSON.stringify({"v": 1, "inventory": iv2.save_data()})
	var gpath := "user://inv_gate_%d.json" % Time.get_unix_time_from_system()
	_chk(iv2.save_to_disk(gpath), "7.1 save_to_disk")
	_chk(FileAccess.file_exists(gpath), "7.1b file visible on disk (user:// resolves in headless --script)")
	var rd := FileAccess.open(gpath, FileAccess.READ)
	var raw := rd.get_as_text()
	rd.close()
	print("INV_RAW %s" % raw)
	var probe := PlayerInventory.new()
	probe.ensure_ready()
	_chk(probe.load_from_disk(gpath), "7.2 load reports loaded")
	_chk(JSON.stringify({"v": 1, "inventory": probe.save_data()}) == snap, "7.3 canonical round-trip EQUAL: %s vs %s" % [JSON.stringify({"v": 1, "inventory": probe.save_data()}), snap])
	_chk(raw == snap, "7.3b file BYTES are the canonical envelope: file vs snap differ")
	_chk(probe.count_of(Blocks.Id.SAND) == 7 and probe.count_of(PlayerInventory.ID_SAPLING) == 2, "7.4 counts survive")
	_chk(probe.selected_index() == 5, "7.5 selection survives")
	var prod := PlayerInventory.new()
	prod.ensure_ready()
	prod.load_data({"v": 99, "slots": [{"i": 0, "id": 2, "n": 5}]})
	_chk(prod.count_of(Blocks.Id.DIRT) == 0, "7.6 unknown version -> fresh (doc policy)")
	var da := DirAccess.open("user://")
	if da != null:
		da.remove(gpath)
	print("INV_SAVE path=%s cleaned=%s" % [gpath, str(da != null)])

	# ---- 8) ItemDrop (off-tree: position LOCAL == world for a parentless
	# node; hosts mount drops under world_root AT ORIGIN where local ==
	# world identically — M9 origin law) ----
	var drop := ItemDrop.new()
	drop.setup(Blocks.Id.DIRT, 1, Vector3(0, 50, 0))
	var steps := 0
	while not drop.collected and steps < 600:
		drop.tick(0.016, Vector3(0.2, 50.0, 0.2))  # adjacent -> attract -> collect
		steps += 1
	_chk(drop.collected, "8.1 adjacent drop collected in %d steps" % steps)
	var drop2 := ItemDrop.new()
	drop2.setup(Blocks.Id.STONE, 1, Vector3(100, 50, 100))
	for k in 120:
		drop2.tick(0.016, Vector3.ZERO)            # ~173 m away
	_chk(not drop2.collected, "8.2 far drop NOT collected")
	# Attraction actually MOVES the cube (M10 spinning-cube pickup law):
	var drop3 := ItemDrop.new()
	drop3.setup(Blocks.Id.SAND, 1, Vector3(0, 50, 1.2))  # 1.2 m: inside attract
	var p0 := drop3.position.z
	drop3.tick(0.1, Vector3(0, 50, 0))
	# 1.2 m outside, player at origin: attract dir = -z, step = 0.8 m =>
	# z lands 0.4 (still > PICKUP_RADIUS 0.3, so NOT collected yet).
	_chk(drop3.position.z < p0 and drop3.position.z > 0.3 and not drop3.collected, "8.3 attract moves cube toward player without premature pickup: z %.3f -> %.3f" % [p0, drop3.position.z])
	var roll_a := PlayerInventory.drop_roll(Blocks.Id.LEAF, Vector3i(11, 63, 22))
	var roll_b := PlayerInventory.drop_roll(Blocks.Id.LEAF, Vector3i(11, 63, 22))
	_chk(roll_a == roll_b, "8.4 roll stateless in-proc")

	inv.free(); iv.free(); iv2.free(); probe.free(); prod.free()
	drop.free(); drop2.free(); drop3.free()
	if _fails == 0:
		print("INV_OK checks complete scope=%d" % SAP_SCOPE)
		quit(0)
	else:
		print("INV_FAILS n=%d" % _fails)
		quit(1)
