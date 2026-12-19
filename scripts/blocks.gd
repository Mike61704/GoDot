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
	# M13l-G (t_897290ff): TORCH (was id 15) MIGRATED OUT — it is not a voxel
	# (non-solid, non-opaque, entity-rendered). It now lives as the non-block
	# ITEM id 116 (items/torch.json, category "placeable"); placed torches are
	# world-level entities persisted in player_save.json, never region bytes.
	# Removing it returns the atlas to W=240 and restores the pre-M13l canopy
	# pin. Legacy region byte 15 is migrated to AIR + entity on region load.
	# ---- M13l-F (t_0bc69b33): 11 new full-cube building blocks, ids 15..25.
	# Batched into ONE atlas growth (ITEMS_PLAN §2): W 240 -> 416, canopy pin
	# re-blessed ONCE. Worldgen still emits ids 1..7 only, so region bytes +
	# persist/stream/ghost/save geometry masters stay byte-identical — only
	# player-placed cells carry the new byte values.
	# ID-15 COORDINATION: byte 15 is ALSO the legacy torch byte (see above).
	# PLANKS now legitimately owns it, so the legacy migration is version-gated
	# (region files v1 = torch era -> migrate; v2+ = 15 is planks -> leave).
	# Same gate on the inventory slot remap (player_inventory, payload v2).
	PLANKS,          # 15 oak planks (was the legacy torch byte — see note)
	COBBLESTONE,     # 16
	GLASS,           # 17 opaque pale pane (atlas alpha law: only LEAF has alpha)
	BRICK,           # 18
	STONE_BRICKS,    # 19
	SANDSTONE,       # 20
	GRAVEL,          # 21
	OBSIDIAN,        # 22
	IRON_BLOCK,      # 23
	GOLD_BLOCK,      # 24
	DIAMOND_BLOCK,   # 25
	COAL_ORE, IRON_ORE, GOLD_ORE, DIAMOND_ORE,  # 26..29, append-only save IDs
	LOG_WALL, HEWN_OAK, TIMBER_FRAME, LIMEWASH, THATCH, OAK_SHINGLES, ASHLAR,  # 30..36
}

const COUNT := 37

## Plant ids rendered as crossed quads instead of cubes (mesher branch).
const PLANT_MIN := Id.SAPLING
const PLANT_MAX := Id.FLOWER_ORANGE

const NAMES: PackedStringArray = [
	"air", "grass", "dirt", "stone", "sand", "water", "log", "leaf", "sapling",
	"grass_tuft", "flower_red", "flower_blue", "flower_yellow", "flower_pink",
	"flower_orange",
	# M13l-F building blocks (drop = self via PlayerInventory.resolve_drop `_`)
	"planks", "cobblestone", "glass", "brick", "stone_bricks", "sandstone",
	"gravel", "obsidian", "iron_block", "gold_block", "diamond_block",
	"coal_ore", "iron_ore", "gold_ore", "diamond_ore",
	"log_wall", "hewn_oak", "timber_frame", "limewash", "thatch", "oak_shingles", "ashlar",
]

# Indexed by Id. RGB + alpha (water is semi-transparent for the mesher later).
# M13l-F: the new palettes are LIGHT multipliers — the tile art carries the
# material color, the palette only tints/shades it (same split as stone).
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
	# M13l-F: light multipliers over fully-colored 16x16 tile art.
	Color(0.72, 0.62, 0.45),    # planks (warm oak)
	Color(0.62, 0.62, 0.64),    # cobblestone (neutral gray, like stone)
	Color(0.80, 0.88, 0.92),    # glass (pale blue-white; OPAQUE tile, alpha law)
	Color(0.72, 0.45, 0.38),    # brick (terracotta)
	Color(0.66, 0.66, 0.68),    # stone_bricks (neutral gray masonry)
	Color(0.82, 0.76, 0.55),    # sandstone (tan layers)
	Color(0.60, 0.57, 0.53),    # gravel (warm gray pebbles)
	Color(0.30, 0.24, 0.36),    # obsidian (deep purple-black)
	Color(0.85, 0.85, 0.88),    # iron_block (bright neutral metal)
	Color(0.90, 0.78, 0.35),    # gold_block (yellow metal)
	Color(0.55, 0.85, 0.88),    # diamond_block (cyan gem metal)
	Color("393a41"), Color("b38468"), Color("ebad3c"), Color("42cfce"),
	Color("86532e"), Color("633b24"), Color("b19471"), Color("d8c39e"), Color("ba8b42"), Color("765138"), Color("9e9685"),
]

# ASCII symbols for debug dumps (tests, dev HUD).
# M13l-F: p=planks c=cobblestone G=glass b=brick B=stone_bricks S=sandstone
# v=gravel (V-oid pebbles) o=obsidian I=iron A=gold (Aurum) D=diamond.
const CHARS: String = ".gd#s~l*tfRBYPWpcGbBSvoIADqiudLHTwhSa"

## Survival seconds without a matching tool. Water, air and y=0 are protected.
const BREAK_TIME := {
	"grass": 1.20, "dirt": 1.05, "stone": 4.8, "sand": .85, "water": -1.0,
	"log": 3.2, "leaf": .35, "sapling": .2, "grass_tuft": .12,
	"flower_red": .12, "flower_blue": .12, "flower_yellow": .12,
	"flower_pink": .12, "flower_orange": .12,
	"planks": 2.4, "cobblestone": 4.25, "glass": .6, "brick": 4.4,
	"stone_bricks": 5.0, "sandstone": 2.7, "gravel": 1.35, "obsidian": 12.0,
	"iron_block": 6.5, "gold_block": 5.5, "diamond_block": 8.5,
	"coal_ore": 5.1, "iron_ore": 5.8, "gold_ore": 6.4, "diamond_ore": 7.5,
	"log_wall": 3.2, "hewn_oak": 3.1, "timber_frame": 2.6, "limewash": 1.8, "thatch": 0.6, "oak_shingles": 2.1, "ashlar": 5.2,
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
	# M13l-F: chunky masonry/wood = stone-class 20; glass = fine 12;
	# loose gravel/sandstone = sand-class 24; metal/gem blocks = dense 16.
	"planks": 20,
	"cobblestone": 20,
	"glass": 12,
	"brick": 20,
	"stone_bricks": 20,
	"sandstone": 22,
	"gravel": 24,
	"obsidian": 16,
	"iron_block": 16,
	"gold_block": 16,
	"diamond_block": 16,
	"coal_ore": 20, "iron_ore": 20, "gold_ore": 20, "diamond_ore": 20,
	"log_wall": 20, "hewn_oak": 20, "timber_frame": 18, "limewash": 16, "thatch": 12, "oak_shingles": 18, "ashlar": 20,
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
## M13l-F: every new block is a FULLY OPAQUE cube (glass included — its tile
## is an opaque pale pane, so neighbour faces cull against it exactly like
## MC glass). The default below already covers ids 15..25: no change needed.
static func is_opaque(id: int) -> bool:
	return id != Id.AIR and id != Id.WATER and id != Id.LEAF and not is_plant(id)

## Solid for gameplay (collision / raycasts). Water is not solid; M11
## plants are walk-through, so nothing consumes their (absent) geometry.
## M11g: LEAF stays SOLID here even though it is no longer OPAQUE for the
## mesher cull — see-through is a RENDER property (atlas alpha + scissor),
## solidity is a GAMEPLAY property (Mike 11-23 07:20 ruling). The two are
## deliberately decoupled: is_opaque drives faces, is_solid drives collision.
## M13l-F: all 11 new blocks are solid cubes (default covers them).
static func is_solid(id: int) -> bool:
	return id != Id.AIR and id != Id.WATER and not is_plant(id)

## Walk-through foliage rendered on crossed planes.
static func is_plant(id: int) -> bool:
	return id >= Id.SAPLING and id <= Id.FLOWER_ORANGE

## M11b: the six decor ids in ascending order (per-id material tables,
## boot warming, scissor mat cloning — Mesher._materials consumes this).
static func plant_ids() -> Array:
	var out: Array = []
	for i in range(Id.SAPLING, Id.FLOWER_ORANGE + 1):
		out.append(i)
	return out

static func is_fluid(id: int) -> bool:
	return id == Id.WATER

## M9: seconds of continuous hold needed to break block id.
## -1 = not breakable (water/air). Single lookup for the M10 multiplier.
static func break_time(id: int) -> float:
	return float(BREAK_TIME.get(NAMES[id], -1.0)) if id > 0 and id < COUNT else -1.0


static func break_time_name(id: int) -> String:
	return NAMES[id] if id > 0 and id < COUNT else "air"


## M13l: the tool type that grants a mining-speed bonus on this block ("" = hand
## only, no tool helps). Minecraft-style affinity: pickaxe on stone, axe on wood,
## shovel on dirt/sand/grass. world_root's hold-to-mine reads this to apply the
## held tool's speed multiplier (data-driven, see docs/ITEMS_PLAN.md §5).
## M13l-F: MC affinity for the new blocks — pickaxe on every stone/metal,
## axe on planks, shovel on gravel; glass is a hand block (no correct tool).
static func required_tool(id: int) -> String:
	match id:
		Id.STONE, Id.COAL_ORE, Id.IRON_ORE, Id.GOLD_ORE, Id.DIAMOND_ORE: return "pickaxe"
		Id.LOG: return "axe"
		Id.DIRT, Id.GRASS, Id.SAND: return "shovel"
		Id.ASHLAR, Id.LIMEWASH: return "pickaxe"
		Id.PLANKS, Id.LOG_WALL, Id.HEWN_OAK, Id.TIMBER_FRAME, Id.OAK_SHINGLES: return "axe"
		Id.COBBLESTONE, Id.BRICK, Id.STONE_BRICKS, Id.SANDSTONE, \
		Id.OBSIDIAN, Id.IRON_BLOCK, Id.GOLD_BLOCK, Id.DIAMOND_BLOCK: return "pickaxe"
		Id.GRAVEL: return "shovel"
		_: return ""

## M9: break-chip particle count for block id (0 = none).
static func particle_count(id: int) -> int:
	return int(PARTICLE_COUNT.get(NAMES[id], 0)) if id > 0 and id < COUNT else 0


## M9: crack stage 0..9 from hold elapsed t and break_time bt.
## Deterministic: same (t, bt) -> same stage, always.
## stage = floor(clamp(t/bt, 0, 1) * 10), clamped to [0, 9].
## bt <= 0 (non-breakable) always returns 0.
static func crack_stage(t: float, bt: float) -> int:
	if bt <= 0.0:
		return 0
	var p := clampf(t / bt, 0.0, 1.0)
	return clampi(int(floorf(p * 10.0)), 0, 9)
