class_name Blocks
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
}

const COUNT := 8

const NAMES: PackedStringArray = [
	"air", "grass", "dirt", "stone", "sand", "water", "log", "leaf",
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
]

# ASCII symbols for debug dumps (tests, dev HUD).
const CHARS: String = ".gd#s~l*"

static func color(id: int) -> Color:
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
