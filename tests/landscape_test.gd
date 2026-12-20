extends SceneTree


func _initialize() -> void:
	for world_seed in [1337,4242,72039]:
		var gen := WorldGen.new()
		gen._setup(world_seed)
		var counts := PackedInt32Array()
		counts.resize(WorldGen.BIOME_NAMES.size())
		var sites := 0
		var peak := Vector3i.ZERO
		var low := 255
		for z in range(-4096,4096,16):
			for x in range(-4096,4096,16):
				var sample := gen.landscape(x,z)
				counts[sample.y] += 1
				low = mini(low,sample.x)
				if sample.x > peak.y:
					peak = Vector3i(x,sample.x,z)
				if x%96 == 0 and z%96 == 0 and sample.y == WorldGen.Biome.MEADOW:
					sites += int(gen.settlement_candidate(x,z))
		print("LAND seed=",world_seed," distribution=",counts," min=",low," peak=",peak," sites=",sites)
		if counts.has(0) or peak.y<172 or sites<10:
			quit(1)
			return
		var rd := WorldGen.generate_region(world_seed,0,0)
		var spawn := WorldRoot.find_spawn(rd)
		print("SPAWN ",spawn)
		if spawn.y <= WorldGen.SEA_LEVEL:
			quit(1)
			return
		# Check the final layer, its collision mesh and reload without touching player data.
		WorldGen.set_block(rd,128,255,128,Blocks.Id.BRICK)
		var geometry := WorldRoot.build_column_geometry(rd,8,8)
		if geometry.mesh.get_aabb().end.y != 256 or geometry.shape == null or Lighting.column_light(rd.heightmap,128,250,128) >= Lighting.SKY:
			quit(1)
			return
		var path := "user://landscape_test.gdr"
		if RegionIO.save_region(path,rd)!=OK:
			quit(1)
			return
		var loaded := RegionIO.load_region(path)
		if loaded.biomes != rd.biomes or loaded.blocks != rd.blocks or loaded.heightmap != rd.heightmap:
			quit(1)
			return
		WorldGen.set_block(loaded,128,255,128,Blocks.Id.AIR)
		if loaded.heightmap[128+128*256] >= 255:
			quit(1)
			return
	print("LANDSCAPE_OK")
	quit()
