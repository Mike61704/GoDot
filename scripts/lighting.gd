class_name Lighting
extends RefCounted
## M13 (phase 1): per-voxel SKYLIGHT — the foundation for dark caves /
## underground and (later) torch block-light.
##
## Phase-1 model is an ON-THE-FLY column light: a cell's skylight is 15 above
## the column's surface (heightmap), falling off FALLOFF levels per block below
## it. No light array is stored or propagated — the mesher samples the heightmap
## at the air cell each face points into. That makes it FREE (zero gen cost,
## zero re-mesh cost on dig/place, no frame-budget hit), trivially deterministic,
## and seam-free (the heightmap is global, so border columns agree by
## construction).
##
## It also approximates cave-mouth glow for the common case: a horizontal cave
## under a rising hillside is bright at the entrance (low surface) and dark
## deeper in (surface rises above it), because light tracks depth-below-surface.
## What it can't do is pool light horizontally through a fully-buried tunnel or
## shade under flat overhangs — that needs a BFS flood (the phase-1 BFS lives in
## git history) and returns with block-light/torches, where a real propagation
## field is worth its cost. The BFS measured 516 ms/region and blew the 500 ms
## streaming frame budget; the column model costs nothing.
##
## The mesher multiplies a face's vertex color by light_curve(level of the air
## cell it points into). Sky-exposed faces => 15 => factor 1.0 => byte-identical
## color, so surface geometry (and the canopy capture) is untouched; only
## enclosed faces darken.

const SKY := 15
const FALLOFF := 2  # light levels lost per block below the column surface


# Skylight level (0..15) of cell (x,y,z) given the column's surface height.
# On-the-fly: no array, no propagation. Above the surface = full sky; below it
# falls off FALLOFF per block. The mesher samples the heightmap at the air cell
# each face points into, so this costs nothing at gen, dig, or place time.
static func column_light(hm: PackedByteArray, x: int, y: int, z: int) -> int:
	if y >= WorldGen.REGION_HEIGHT:
		return SKY
	if y < 0:
		return 0
	var h: int = hm[x + z * 256]
	if y > h:
		return SKY  # above the surface = open sky
	var l: int = SKY - (h - y) * FALLOFF
	return l if l > 0 else 0


# Light level -> vertex-color multiplier. Non-linear so caves read dark but a
# low floor keeps them torch-able (a held OmniLight multiplies albedo; pure
# black albedo could never be lit). level 15 => exactly 1.0 (surface untouched).
# The floor is Lighting.cave_floor (a settings knob, see below).
static func light_curve(level: int) -> float:
	var f := float(level) / float(SKY)
	var fl := cave_floor
	return fl + (1.0 - fl) * (f * f * (1.6 - 0.6 * f))  # smoothstep-ish


# M13b (Mike 11-23: "underground still not very dark"): minimum brightness of a
# fully-enclosed face, driven by graphics/cave_darkness (floor = 0.30*(1-d)).
# Default 0.045 == darkness 0.85, so a headless run with no settings file bakes
# the same look the shipped default shows (masters stay deterministic). world_root
# sets this from settings at startup; the mesher reads it when building its curve
# LUT. Read-only during builds, so worker threads are safe.
static var cave_floor := 0.045
