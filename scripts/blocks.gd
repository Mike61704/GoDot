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
	GRASS_TUFT,   # ---- M11 MEADOW (Mike: "grass and flowers of a few
	FLOWER_RED,   # different colors"): X-plane decoration blocks, MC-style.
	FLOWER_BLUE,  # Rendered as two crossed quads by the mesher, walk-through
	FLOWER_YELLOW,# (is_solid false), scatter from the deterministic column
	FLOWER_PINK,  # hash. MASTERS REBASE at this milestone ON PURPOSE: the
	FLOWER_ORANGE,# seeded world's geometry genuinely changes (new faces in
	          # every hashed column window). Persist/stream pins move to the
	          # M11 goldens with fresh cross-process determinism proof.
	TORCH,      # ---- M13l (Mike: "test the torch and the lighting"): a held
	          # light source. Worldgen NEVER emits it => seeded-world region bytes
	          # and persist/stream/capture masters stay byte-identical (same law as
	          # SAPLING). Solid+opaque for now (a placed torch is a warm cube); a
	          # proper torch model + block-light propagation is phase 2.
}

const COUNT := 16  # ids 0..15 INCLUSIVE (M13l adds TORCH=15). COUNT is array
# SIZE here: air 0 + stone..orange flower 14 + torch 15 = 16 kinds. (M11 shipped
# 14 by off-by-one; nothing indexed counts[14] until the M11b sparse law did.)

## Plant ids rendered as crossed quads instead of cubes (mesher branch).
const PLANT_MIN := Id.GRASS_TUFT
const PLANT_MAX := Id.FLOWER_ORANGE

const NAMES: PackedStringArray = [
	"air", "grass", "dirt", "stone", "sand", "water", "log", "leaf", "sapling",
	"grass_tuft", "flower_red", "flower_blue", "flower_yellow", "flower_pink",
	"flower_orange", "torch",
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
	# M11 plants: these colors drive HUD/drop identity; the WORLD look is
	# the tile art on the X-plane surface (full-bright, untinted).
	Color(0.32, 0.66, 0.31),    # grass_tuft
	Color(0.78, 0.24, 0.24),    # flower_red
	Color(0.32, 0.45, 0.85),    # flower_blue
	Color(0.92, 0.79, 0.24),    # flower_yellow
	Color(0.90, 0.48, 0.70),    # flower_pink
	Color(0.92, 0.53, 0.18),    # flower_orange
	Color(0.85, 0.55, 0.20),    # torch (warm flame-brown: HUD swatch / drop id)
]

# ASCII symbols for debug dumps (tests, dev HUD).
const CHARS: String = ".gd#s~l*tfRBYPWT"  # f=tuft, R/B/Y/P/W(ild orange) flowers, T=torch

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
	# M11: plants pop like MC's — instant-ish, and never "unbreakable".
	"grass_tuft": 0.05,
	"flower_red": 0.05, "flower_blue": 0.05, "flower_yellow": 0.05,
	"flower_pink": 0.05, "flower_orange": 0.05,
	"torch": 0.3,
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
	"grass_tuft": 12,
	"flower_red": 8, "flower_blue": 8, "flower_yellow": 8,
	"flower_pink": 8, "flower_orange": 8,
	"torch": 8,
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
## M11: plants are NOT opaque — an X-plane must never erase a cube face.
## M11g (Mike 11-23 09:02 "I can see the sky/rocks THROUGH leaves; you should
## only really see other leaves"): LEAF is NON-OPAQUE too. A see-through block
## must not erase its neighbours' faces. If a leaf counted opaque, the mesher
## culls the grass top under a tree and every rock/hill face bordering the
## canopy, so once the leaf renders its cutout you stare THROUGH the culled
## face into buried rock / open sky. Emitting those faces means a leaf hole
## reveals the leaf (or solid block) actually behind it. Collision is UNAFFECTED
## — is_solid(LEAF) stays true (below), so leaves remain solid blocks (ruling).
static func is_opaque(id: int) -> bool:
	# M13l: TORCH is non-opaque -> the mesher emits NO cube for it; a placed
	# torch is rendered as a small model + light entity (world_root), not a voxel.
	return id != Id.AIR and id != Id.WATER and id != Id.LEAF and id != Id.TORCH and not is_plant(id)

## Solid for gameplay (collision / raycasts). Water is not solid; M11
## plants are walk-through, so nothing consumes their (absent) geometry.
## M11g: LEAF stays SOLID here even though it is no longer OPAQUE for the
## mesher cull — see-through is a RENDER property (atlas alpha + scissor),
## solidity is a GAMEPLAY property (Mike 11-23 07:20 ruling). The two are
## deliberately decoupled: is_opaque drives faces, is_solid drives collision.
static func is_solid(id: int) -> bool:
	# M13l: TORCH is walk-through (non-solid) so it can light a 1-wide tunnel
	# without blocking the player. It stays breakable/targetable because
	# raycast_voxel special-cases TORCH (world_root).
	return id != Id.AIR and id != Id.WATER and id != Id.TORCH and not is_plant(id)

## M11: crossed-quad decoration (tuft + flowers). The MESHER renders these
## as X-planes; sapling (id 8) is deliberately NOT a plant — Mike signed
## off on its cube look at M10 ship, and re-topping it would churn that
## milestone's ruling for nothing.
static func is_plant(id: int) -> bool:
	return id >= Id.GRASS_TUFT and id <= Id.FLOWER_ORANGE

## M11b: the six decor ids in ascending order (per-id material tables,
## boot warming, scissor mat cloning — Mesher._materials consumes this).
static func plant_ids() -> Array:
	var out: Array = []
	for i in range(Id.GRASS_TUFT, Id.FLOWER_ORANGE + 1):
		out.append(i)
	return out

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
		Id.GRASS_TUFT, Id.FLOWER_RED, Id.FLOWER_BLUE, Id.FLOWER_YELLOW, \
		Id.FLOWER_PINK, Id.FLOWER_ORANGE: return 0.05  # M11: plants pop
		Id.TORCH: return 0.3  # M13l: torch snaps quickly
		_: return -1.0

static func break_time_name(id: int) -> String:
	match id:
		Id.GRASS: return "grass"
		Id.DIRT: return "dirt"
		Id.STONE: return "stone"
		Id.SAND: return "sand"
		Id.LOG: return "wood"
		Id.LEAF: return "leaf"
		Id.TORCH: return "torch"
		_: return "water"

## M13l: the tool type that grants a mining-speed bonus on this block ("" = hand
## only, no tool helps). Minecraft-style affinity: pickaxe on stone, axe on wood,
## shovel on dirt/sand/grass. world_root's hold-to-mine reads this to apply the
## held tool's speed multiplier (data-driven, see docs/ITEMS_PLAN.md §5).
static func required_tool(id: int) -> String:
	match id:
		Id.STONE: return "pickaxe"
		Id.LOG: return "axe"
		Id.DIRT, Id.GRASS, Id.SAND: return "shovel"
		_: return ""

## M9: break-chip particle count for block id (0 = none).
static func particle_count(id: int) -> int:
	match id:
		Id.GRASS: return 24
		Id.DIRT: return 24
		Id.STONE: return 20
		Id.SAND: return 24
		Id.LOG: return 20
		Id.LEAF: return 16
		Id.TORCH: return 8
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
