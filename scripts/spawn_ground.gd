extends RefCounted

const B = Blocks.Id
const TERRAIN := [B.GRASS,B.DIRT,B.SAND,B.SANDSTONE,B.GRAVEL,B.STONE]

# Heightmaps include chimneys, walls and player edits. Check the live column
# at both ends of a patrol, never scripted underground encounter positions.
static func allowed(live, pos:Vector3) -> bool:
	if not pos.is_finite(): return false
	var x := floori(pos.x)
	var z := floori(pos.z)
	var y := roundi(pos.y)
	if y < 2 or not is_equal_approx(pos.y,float(y)) or live.ground(x,z) != y: return false
	if live.world.get_block_world(x,y-1,z) not in TERRAIN: return false
	# Even ordinary stone can be a roof. Require buried support and reject
	# columns raised above the seeded terrain (including solid towers).
	if y > live.gen.surface_height(x,z)+1: return false
	if not Blocks.is_solid(live.world.get_block_world(x,y-2,z)): return false
	return live.clear_body(pos,.36)
