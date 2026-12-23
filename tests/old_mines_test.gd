extends SceneTree

const Plan = preload("res://scripts/old_mines_plan.gd")
const Mines = preload("res://scripts/old_mines.gd")
const B = Blocks.Id

func _initialize() -> void:
	var region := WorldGen.generate_region(1337,0,0)
	var mine:Dictionary = region.old_mine
	assert(not mine.is_empty() and mine==Mines.recover(region))
	assert(mine.cart==Vector3i(210,58,44))
	var gen := WorldGen.new()
	gen._setup(1337)
	var main:Array = mine.runs[0]
	for i in 2:
		var c:Vector3i = mine.mouth-main[1]*i
		assert(Plan._cave(gen,c) and WorldGen.block_at(region,c.x,c.y,c.z)==B.AIR)
		assert(Blocks.is_solid(WorldGen.block_at(region,c.x,c.y-1,c.z)))
	var chunks := {}
	var frames := 0
	for run in mine.runs:
		for j in range(-1,run[2]):
			var c:Vector3i = run[0]+run[1]*j
			chunks[Vector2i(c.x>>4,c.z>>4)] = true
			assert(Blocks.is_solid(WorldGen.block_at(region,c.x,c.y-1,c.z)))
			for h in 3: assert(WorldGen.block_at(region,c.x,c.y+h,c.z)==B.AIR)
			assert(WorldGen.block_at(region,c.x,0,c.z)==B.STONE)
			if WorldGen.block_at(region,c.x,c.y+3,c.z)==B.HEWN_OAK:
				frames+=1
				for s in [-1,1]: assert(WorldGen.block_at(region,c.x+s*run[1].z,c.y,c.z-s*run[1].x)==B.LOG)
	assert(frames>=6 and chunks.size()>=3)
	# Emulate a pre-mine v3 layout with four player planks, including cart support.
	for run in mine.runs:
		for j in run[2]:
			var c:Vector3i = run[0]+run[1]*j
			WorldGen.set_block(region,c.x,c.y-1,c.z,B.STONE)
	for x in range(210,214): WorldGen.set_block(region,x,57,44,B.PLANKS)
	var path := "user://legacy_mine.gdr"
	assert(RegionIO.save_region(path,region)==OK)
	var file := FileAccess.open(path,FileAccess.READ_WRITE)
	file.seek(6) # Formerly reserved header bytes were zero.
	file.store_16(0)
	file.close()
	var legacy := RegionIO.load_region(path)
	assert(legacy.vault_version==3 and Mines.clear_tile(legacy.blocks,mine.cart,true))
	assert(Mines.recover(legacy).is_empty())
	var found := 0
	var start := Time.get_ticks_usec()
	for seed_value in [1337,1234]:
		gen._setup(seed_value)
		for rx in range(-4,4):
			for rz in range(-4,4):
				var town := preload("res://scripts/realm_sites.gd").plan(gen,rx,rz)
				var vault := preload("res://scripts/deep_vault.gd").plan(gen,rx,rz)
				var m := Plan.plan(gen,rx,rz,town,vault)
				assert(m==Plan.plan(gen,rx,rz,town,vault))
				if seed_value==1234 and rx==0 and rz==0: assert(m!=mine)
				if m.is_empty(): continue
				found+=1
				for run in m.runs:
					for j in run[2]:
						var c:Vector3i = run[0]+run[1]*j
						assert(c.x>1 and c.x<254 and c.z>1 and c.z<254 and c.y>2)
						assert(gen.surface_height(rx*256+c.x,rz*256+c.z)>=c.y+12)
						if not town.is_empty(): assert(maxi(absi(c.x-town.center.x),absi(c.z-town.center.z))>65)
						if not vault.is_empty(): assert(absi(c.x-vault.entry.x)>32 or c.z<vault.entry.z-16 or c.z>vault.entry.z+102)
	assert(found>0 and found<100)
	print("OLD_MINES_OK sites=",found,"/128 sweep_ms=",(Time.get_ticks_usec()-start)/1000," chunks=",chunks.size()," frames=",frames)
	quit()
