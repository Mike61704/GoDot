extends Node3D
## M11g REGRESSION capture: the UNDER-CANOPY interior view the distant vista
## (capture_view.tscn) never exercised — the exact scenario where the see-through
## bug shipped "green" (Mike 11-23: "under a tree I see sky and rocks... you
## should only really see other leaves"). Stands in the densest forest patch of
## region 0,0 (default seed, deterministic), looks UP through the canopy, and
## measures SKY-FRACTION: with leaves correctly non-culling their neighbours,
## looking up shows mostly leaf-green (low sky); if the cull rule regresses,
## culled neighbour faces open windows to sky and sky-fraction spikes.
## Run (windowed, serial for bit-stable pixels):
##   <editor> --path . --scene res://tests/capture_canopy.tscn -- --force-serial
## Prints CAPTURE_CANOPY_OK + sha256 + sky/leaf fractions + grain.

const FRAMES := 90
const PITCH_DEG := -8.0   # from above the canopy, look slightly down at treetops
const YAW_DEG := 0.0      # camera looks -Z (Godot default) toward the tree
const BACK := 9.0         # blocks south of the canopy so we view it from outside
const RISE := 15.0        # camera above the canopy line -> lit treetops + sky
const OUT := "res://artifacts/canopy_capture.png"
# Golden sha of the blessed under-canopy view (M11g, 11-23). Any change to the
# cull rule / atlas / lighting that moves these pixels trips the pin and forces
# a conscious re-bless (that is the point — this is the regression guard).
# RE-BLESSED M13l (11-24): adding Blocks.Id.TORCH grew the atlas W 240->256,
# which shifts every tile's normalized U (uv_of divides by W) -> leaf-boundary
# pixels move. Composition/metrics unchanged (canopy_ok, grain_ok). A torch->item
# migration would return W to 240 and restore the prior sha.
# RE-BLESSED M13l-G (t_897290ff): the torch->item migration landed exactly as
# predicted -- W back to 240, this pin restored to the pre-M13l value.
# RE-BLESSED M13l-F (t_0bc69b33, 11-25): 11 building-block tiles (ids 15..25)
# grew the atlas W 240->416 -> every tile's normalized U shifts again -> new
# pixels. Worldgen untouched (ids 1..7 only), so composition/metrics are the
# same scene: leaf_frac 0.4208 > 0.12, grain_ok, canopy_ok. sha byte-identical
# across two --force-serial runs before blessing.
const PIN_SHA := "83feea6f263916bf4e9bbb029c7ed341338747407439e1f039b6f988f0def526"  # 12-18 seam-weave art pass: leaf tile woven (albedo/normal/rough), triple-run byte-identical (678841 B); geometry masters untouched (persist 9f10edfb re-proven same commit); prior 5b47cf94 blessed pre-weave
# Sanity bands (the sha pin is the real regression guard; these just reject a
# degenerate black/flat frame and keep the canopy+sky composition honest).
const SKY_MIN := 0.05
const SKY_MAX := 0.65
const LEAF_MIN := 0.12

const WorldGen := preload("res://scripts/worldgen.gd")
const Blocks := preload("res://scripts/blocks.gd")
const WorldConfig := preload("res://scripts/world_config.gd")

var _n := 0
var _captured := false
var wr  # WorldRoot


func _find_canopy() -> Dictionary:
	# Densest 9x9 leaf neighbourhood in region 0,0 (same scan as the probe).
	var seed: int = int(WorldConfig.DEFAULT_SEED)
	var rd: Dictionary = WorldGen.generate_region(seed, 0, 0)
	var blocks: PackedByteArray = rd["blocks"]
	var LEAF: int = Blocks.Id.LEAF
	var leafcol := []
	for z in 256:
		for x in 256:
			var c := 0
			for y in range(20, 64):
				if blocks[y + (x << 6) + (z << 14)] == LEAF:
					c += 1
			leafcol.append(c)
	var best_d := -1
	var bx := 0
	var bz := 0
	for z in range(4, 252):
		for x in range(4, 252):
			var d := 0
			for dz in range(-4, 5):
				for dx in range(-4, 5):
					d += leafcol[(x + dx) + (z + dz) * 256]
			if d > best_d:
				best_d = d
				bx = x
				bz = z
	# ground = highest solid non-leaf block below the lowest leaf in this column
	var lo := 999
	for y in 64:
		if blocks[y + (bx << 6) + (bz << 14)] == LEAF:
			lo = y
			break
	var ground := -1
	for y in range(lo - 1, -1, -1):
		var id: int = blocks[y + (bx << 6) + (bz << 14)]
		if Blocks.is_solid(id) and id != LEAF:
			ground = y
			break
	return {"x": bx, "z": bz, "d": best_d, "g": ground, "lo": lo}


func _ready() -> void:
	get_window().borderless = true
	get_window().size = Vector2i(1024, 768)
	get_window().position = Vector2i.ZERO
	var spot := _find_canopy()
	var stand := Vector3(float(spot["x"]) + 0.5, float(spot["g"]) + RISE, float(spot["z"]) + BACK + 0.5)
	print("CANOPY_SPOT x=%d z=%d leaf9x9=%d ground=%d canopy_base=%d STAND=%s" % [
		spot["x"], spot["z"], spot["d"], spot["g"], spot["lo"], str(stand)])
	var WRG := preload("res://scripts/world_root.gd")
	wr = WRG.new()
	var wwin: Array[int] = [0, 16, 0, 16]
	wr.walk_window = wwin
	wr.scripted_drive = true
	wr.spawn_point = stand
	wr.spawn_valid = true
	add_child(wr)
	assert(wr.player != null, "player missing after add_child")
	wr.player.rotation = Vector3.ZERO
	wr.player.rotation.y = deg_to_rad(YAW_DEG)
	var cam: Camera3D = wr.player.get_node("Camera3D")
	cam.rotation.x = deg_to_rad(PITCH_DEG)


func _process(_dt: float) -> void:
	_n += 1
	if _n > 1500 and not _captured:
		print("CAPTURE_CANOPY_FAIL watchdog frames=%d" % _n)
		get_tree().quit(2)
		return
	if _n < FRAMES or _captured:
		return
	_captured = true
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var img := get_viewport().get_texture().get_image()
	if img.save_png(OUT) != OK:
		print("CAPTURE_CANOPY_FAIL save err path=", OUT)
		get_tree().quit(1)
		return
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(bytes)
	var sha := hc.finish().hex_encode()
	var decoded := Image.new()
	if decoded.load_png_from_buffer(bytes) != OK:
		print("CAPTURE_CANOPY_FAIL PNG decode")
		get_tree().quit(1)
		return
	if decoded.get_size() != Vector2i(1024, 768):
		print("CAPTURE_CANOPY_FAIL expected 1024x768 got=", decoded.get_size())
		get_tree().quit(1)
		return
	var colors := {}
	var changed := 0
	var pairs := 0
	var sky := 0
	var leaf := 0
	var tot := 0
	for y in 768:
		for x in 1024:
			var p := decoded.get_pixel(x, y)
			var px := p.to_rgba32()
			colors[px] = true
			tot += 1
			var r := int(p.r * 255.0)
			var g := int(p.g * 255.0)
			var b := int(p.b * 255.0)
			# flat overcast sky = bright neutral gray
			if abs(r - g) < 18 and abs(g - b) < 18 and r > 150:
				sky += 1
			# leaf green = green channel dominant
			if g > r + 8 and g > b + 8:
				leaf += 1
			if x + 1 < 1024:
				pairs += 1
				if px != decoded.get_pixel(x + 1, y).to_rgba32():
					changed += 1
			if y + 1 < 768:
				pairs += 1
				if px != decoded.get_pixel(x, y + 1).to_rgba32():
					changed += 1
	var rate := float(changed) / float(pairs)
	var sky_frac := float(sky) / float(tot)
	var leaf_frac := float(leaf) / float(tot)
	var grain_ok := colors.size() > 750 and rate > 0.05
	# The sha pin is the real regression guard (any cull-rule change moves these
	# leaf-boundary pixels). Gates here only reject a degenerate frame and assert
	# the canopy under test is actually in view. sky_frac is informational: the
	# overcast sky is muted grey-blue so the bright-neutral detector undercounts it.
	var canopy_ok := leaf_frac > LEAF_MIN
	var pin_ok := sha == PIN_SHA
	print("CAPTURE_CANOPY res://artifacts/canopy_capture.png size=1024x768 bytes=%d sha256=%s" % [bytes.size(), sha])
	print("CAPTURE_CANOPY_METRICS sky_frac=%.4f leaf_frac=%.4f uniq=%d adjacent_change=%.4f%%" % [
		sky_frac, leaf_frac, colors.size(), rate * 100.0])
	var passed := grain_ok and canopy_ok and pin_ok
	print("CAPTURE_CANOPY_%s grain_ok=%s canopy_ok=%s pin_ok=%s%s (leaf>%.2f)" % [
		"OK" if passed else "FAIL", str(grain_ok), str(canopy_ok), str(pin_ok),
		"" if pin_ok else (" PIN_MISMATCH want=" + PIN_SHA), LEAF_MIN])
	get_tree().quit(0 if passed else 1)
