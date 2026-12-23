extends SceneTree

const Rewards := preload("res://scripts/hunt_rewards.gd")
const Animals := preload("res://scripts/fauna.gd")
const Foes := preload("res://scripts/monsters.gd")

func _init() -> void:
	seed(33)
	var failed := false
	var geared := 0
	var market := preload("res://scripts/economy.gd").new()
	for kind in ["witch", "sorcerer"]:
		if market.roll(kind) < 1: failed = true
	for invalid in [null, [], [5], [9,2], ["bad",4]]:
		market.data.drops["unlisted"] = invalid
		if market.roll("unlisted") != 0: failed = true
	if market.roll("absent") != 0: failed = true
	for kind in Animals.SPECIES + Foes.KINDS:
		for i in 64:
			var loot := Rewards.drops(kind)
			var valid := not loot.is_empty()
			for key in loot:
				valid = valid and loot[key] is int and loot[key] > 0
				if key is int:
					valid = valid and Items.is_item(key) and loot[key] <= Items.stack_size(key)
				else:
					valid = valid and key == "gold" and kind in Foes.KINDS
			match kind:
				"cow": valid = valid and loot.has_all([352, 311]) and Items.item_name(311) == "Leather"
				"skeleton":
					valid = valid and loot.has(312) and Items.item_name(312) == "Bone"
					if _has_gear(kind, loot): geared += 1
				"bandit": valid = valid and loot.has("gold") and _has_gear(kind, loot)
			if not valid:
				push_error("Invalid %s drops: %s" % [kind, loot])
				failed = true
				break
	if geared == 0 or geared == 64 or not Rewards.drops("villager").is_empty():
		push_error("Expected occasional skeleton gear and no villager drops")
		failed = true
	if not failed: print("HUNT_REWARDS_OK")
	quit(1 if failed else 0)

func _has_gear(kind: String, loot: Dictionary) -> bool:
	for id in Foes.LOADOUTS[kind]:
		if loot.has(id): return true
	return false
