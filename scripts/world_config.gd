class_name WorldConfig
extends RefCounted
## M3b scope 1: tiny world-identity module — the world seed and the save root
## directory live in exactly one place so every system (streaming, RegionIO,
## future HUD/M4 save-on-quit) agrees on WHERE a world's bytes go.
##
## Seed-scoping FIX (M3 backlog, W4 warning): RegionIO.region_path used to put
## every world's r_<rx>_<rz>.gdr in one flat base dir, so two different seeds
## streaming the same coords clobbered each other. region_path now inserts a
## seed_<N>/ subdirectory. The GDR1 file format itself is UNTOUCHED (the
## header always stored the seed; only the on-disk directory layout changed).
##
## Convention: tests/interactive drivers set WorldConfig.set_world(seed, root)
## BEFORE the first WorldRoot is added to the tree, or override WorldRoot's
## own seed_val / save_root exports (which win when set).

const DEFAULT_SEED := 1337
const DEFAULT_SAVE_ROOT := "user://saves/living_v1"

static var seed: int = DEFAULT_SEED
static var save_root: String = DEFAULT_SAVE_ROOT


static func set_world(s: int, root: String = DEFAULT_SAVE_ROOT) -> void:
	seed = s
	save_root = root


## Region file path for this world (res:// or user:// agnostic, via RegionIO).
static func region_path(rx: int, rz: int) -> String:
	return RegionIO.region_path(save_root, seed, rx, rz)
