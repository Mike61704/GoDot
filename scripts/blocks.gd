class_name Blocks
extends RefCounted  # M9-FIX house style: static table holder = plain class,
## never autoload, never scene node (project.godot autoload law).
## Single source of truth for block ids, palette and physical flags (AGENTS.md).
## Every other system (worldgen, mesher, save, renderer) must reference these
## ids via Blocks.* — never hardcode integers.

enum Id {
	AIR = 0,   # keep 0: empty PackedByteArray regions are all-air
	GRASS,
	DIRT,
	STONE,
	SAND,
	WATER,
	LOG,
	LEAF,
	SAPLING,  # M10 hotfix 11-21 (Mike): was item-only id 8 ("2 green blocks
	          # in slot 2, can't use") — promoted to a real placeable block.
	          # Worldgen NEVER emits it (1..7 only) => region bytes + persist/
	          # stream geometry masters for seeded worlds stay byte-identical;
	          # only new player-placed cells carry the extra byte value.
}

const COUNT := 9

const NAMES: PackedStringArray = [
	"air", "grass", "dirt", "stone", "sand", "water", "log", "leaf", "sapling",
]

# Indexed by Id. RGB + alpha (water is semi-transparent for the mesher later).
const PALETTE: Array[Color] = [
	Color(0, 0, 0, 0),          # air
	Color(0.35, 0.60, 0.26),    # grass
	Color(0.42, 0.29, 0.18),    # dirt
	Color(0.50, 0.50, 0.52),    # stone
	Color(0.83, 0.77, 0.55),    # sand
	Color(0.20, 0.42, 0.78, 0.65), # water
	Color(0.34, 0.24, 0.13),    # log
	Color(0.13, 0.40, 0.13),    # leaf
	Color(0.20, 0.55, 0.22),    # sapling (brighter than leaf: young growth)
]

# ASCII symbols for debug dumps (tests, dev HUD).
const CHARS: String = ".gd#s~l*t"

## M9 (t_b6f138cb): hold-to-mine break times in SECONDS, per block class.
## Flat constants table = the single source of truth the gate hashes.
## M10 tool-speed hook: break_time() is the ONE place mining reads these —
## a tool multiplier divides the return value (see docs/M9_HANDOFF.md).
## Water is n/a (not breakable) and returns -1.
const BREAK_TIME: Dictionary = {
	"grass": 0.5,
	"dirt": 0.5,
	"stone": 1.2,
	"sand": 0.5,
	"log": 0.9,
	"leaf": 0.2,
	"water": -1.0,
	"sapling": 0.1,
}

## M9: break-chip particle count per block id (gate: spawn count == table).
const PARTICLE_COUNT: Dictionary = {
	"grass": 24,
	"dirt": 24,
	"stone": 20,
	"sand": 24,
	"log": 20,
	"leaf": 16,
	"water": 0,
	"sapling": 10,
}

## M9: crack overlay stages (deterministic 10-stage pattern).
const CRACK_STAGES := 10

static func color(id: int) -> Color:
	# M10 hotfix 11-21: sapling became a REAL block (Id.SAPLING=8, COUNT=9) —
	# its palette entry joined PALETTE so this stays the single color source
	# for world mesher, drops and HUD swatches (the item-only special-case
	# branch is gone: PALETTE is the law).
	return PALETTE[id] if id >= 0 and id < COUNT else Color.MAGENTA

static func char_of(id: int) -> String:
	return CHARS[id] if id >= 0 and id < COUNT else "?"

## Opaque to the mesher: a neighboring cell of this type culls the face.
static func is_opaque(id: int) -> bool:
	return id != Id.AIR and id != Id.WATER

## Solid for gameplay (collision / raycasts). Water is not solid.
static func is_solid(id: int) -> bool:
	return id != Id.AIR and id != Id.WATER

static func is_fluid(id: int) -> bool:
	return id == Id.WATER

## M9: seconds of continuous hold needed to break block id.
## -1 = not breakable (water/air). Single lookup for the M10 multiplier.
static func break_time(id: int) -> float:
	match id:
		Id.GRASS: return 0.5
		Id.DIRT: return 0.5
		Id.STONE: return 1.2
		Id.SAND: return 0.5
		Id.LOG: return 0.9
		Id.LEAF: return 0.2
		Id.SAPLING: return 0.1
		_: return -1.0

static func break_time_name(id: int) -> String:
	match id:
		Id.GRASS: return "grass"
		Id.DIRT: return "dirt"
		Id.STONE: return "stone"
		Id.SAND: return "sand"
		Id.LOG: return "wood"
		Id.LEAF: return "leaf"
		_: return "water"

## M9: break-chip particle count for block id (0 = none).
static func particle_count(id: int) -> int:
	match id:
		Id.GRASS: return 24
		Id.DIRT: return 24
		Id.STONE: return 20
		Id.SAND: return 24
		Id.LOG: return 20
		Id.LEAF: return 16
		_: return 0

## M9: crack stage 0..9 from hold elapsed t and break_time bt.
## Deterministic: same (t, bt) -> same stage, always.
## stage = floor(clamp(t/bt, 0, 1) * 10), clamped to [0, 9].
## bt <= 0 (non-breakable) always returns 0.
static func crack_stage(t: float, bt: float) -> int:
	if bt <= 0.0:
		return 0
	var p := clampf(t / bt, 0.0, 1.0)
	return clampi(int(floorf(p * 10.0)), 0, 9)
