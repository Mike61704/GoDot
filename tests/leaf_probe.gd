extends SceneTree
# M11c LEAF-CUTOUT PROBE (informational law-check; own file, golden pins do
# not ride on it - the stream/persist batteries prove those). Real generated
# trees -> real column geometry -> interrogate the ACTUAL ArrayMesh:
#   1. the leaf render surface is identified by its UV COLUMN in the shared
#      7-tile cutout strip (col 6 band: u in [96.5/112, 111.5/112]) - there
#      is NO unique leaf material (all _mat_plant ids share one strip tex;
#      material-based IDle was 12 false-RED hours, 11-22 13:20-23).
#   2. exactly ONE leaf-column surface per column, agreeing with the
#      pvid LEAF runs (M11d: runs ride the per-id merge, no pl channel).
#   3. every scissor surface (leaf or billboard): nv % 4 == 0 and
#      ni == nv*3/2 with indices in [0, nv); the leaf surface holds
#      EXACTLY 4 verts per recorded run vert (no opaque-speckle
#      double-draw riding surface 0 — that was the M11c bug).
#   4. the leaf surface is never surface 0 (opaque law slot).
# Run headless like the other probes AFTER a clean import.
const WorldGen := preload("res://scripts/worldgen.gd")
const WR := preload("res://scripts/world_root.gd")
const Blocks := preload("res://scripts/blocks.gd")

static func _band(u: float) -> int:
	if u < 0.5:
		return -1  # atlas/atlas-adjacent uvs ride the low band or shared tiles
	return int(u * 112.0) / 16

func _init() -> void:
	var seed := 1337
	var leaf_cols := 0
	var checked := 0
	var bad := 0
	var leaf_verts_seen := 0
	for rx in 2:
		for rz in 2:
			var rd: Dictionary = WorldGen.generate_region(seed, rx, rz)
			for cz in 16:
				for cx in 16:
					checked += 1
					var a2: Dictionary = WR.build_column_arrays(rd, cx, cz, {})
					var runs: Array = a2["pvid"].get(Blocks.Id.LEAF, [])  # M11d: runs ride pvid
					var g: Dictionary = WR.build_column_geometry(rd, cx, cz, {})
					var mesh: ArrayMesh = g["mesh"]
					var s0n: int = int(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size())
					var leaf_surfs := 0
					for si in mesh.get_surface_count():
						var m: Material = mesh.surface_get_material(si)
						if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
							continue
						var va: Array = mesh.surface_get_arrays(si)
						var nvi: int = va[Mesh.ARRAY_VERTEX].size()
						var nix: int = va[Mesh.ARRAY_INDEX].size()
						if nvi == 0 and nix == 0:
							continue  # M11b empty per-id placeholder law
						if nvi % 4 != 0 or nix != nvi * 3 / 2:
							bad += 1
							print("LEAFBAD ratio col=%d,%d r%d,%d surf=%d nv=%d ni=%d s0n=%d"
							% [cx, cz, rx, rz, si, nvi, nix, s0n])
							continue
						var ia: PackedInt32Array = va[Mesh.ARRAY_INDEX]
						var oob := 0
						for k in ia.size():
							if int(ia[k]) < 0 or int(ia[k]) >= nvi:
								oob += 1
						if oob > 0:
							bad += 1
							print("LEAFBAD idx-oob=%d col=%d,%d r%d,%d surf=%d"
								% [oob, cx, cz, rx, rz, si])
							continue
						var ua: PackedVector2Array = va[Mesh.ARRAY_TEX_UV]
						var is_leaf: bool = ua.size() > 0
						for k in ua.size():
							if _band(ua[k].x) != 6:
								is_leaf = false
								break
						if is_leaf:
							var qn: int = 0
							for _r in runs:
								qn += int(_r["n"])
							if nvi != qn:
								bad += 1
								print("LEAFBAD runmismatch nv=%d qn=%d col=%d,%d r%d,%d"
									% [nvi, qn, cx, cz, rx, rz])
							leaf_surfs += 1
							leaf_verts_seen += nvi
							if si == 0:
								bad += 1
								print("LEAFBAD surf0 col=%d,%d r%d,%d" % [cx, cz, rx, rz])
					if leaf_surfs > 1:
						bad += 1
						print("LEAFDUP leaf-surfaces=%d col=%d,%d r%d,%d"
							% [leaf_surfs, cx, cz, rx, rz])
					elif (runs.size() > 0) != (leaf_surfs == 1):
						bad += 1
						print("LEAFORACLE runs=%d leafsurfs=%d col=%d,%d r%d,%d"
							% [runs.size(), leaf_surfs, cx, cz, rx, rz])
					elif leaf_surfs == 1:
						leaf_cols += 1
					else:
						# M11d surface-0 PURITY: the opaque stream must equal
						# surface 0 byte-count AND carry ZERO strip-band (6) uvs -
						# leaf faces no longer ride surface 0 at all; if this fires,
						# the speckle double-draw is back (Mike's dotted cubes, 22:05).
						if int(a2["ov"].size()) != s0n:
							bad += 1
							print("LEAFBAD s0-shrink col=%d,%d r%d,%d a=%d s0=%d"
								% [cx, cz, rx, rz, a2["ov"].size(), s0n])
							continue
						var u0: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
						for k0 in u0.size():
							if _band(u0[k0].x) == 6:
								bad += 1
								print("LEAFBAD speckle-on-s0 col=%d,%d r%d,%d" % [cx, cz, rx, rz])
								break
	print("LEAFPROBE cols_checked=%d leaf_cols=%d leaf_verts=%d bad=%d"
		% [checked, leaf_cols, leaf_verts_seen, bad])
	print("LEAFPROBE_OK" if bad == 0 and leaf_cols > 0 else "LEAFPROBE_RED")
	quit(0 if bad == 0 and leaf_cols > 0 else 1)
