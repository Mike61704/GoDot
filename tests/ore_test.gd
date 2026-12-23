extends SceneTree
## Compare real regions and prove voxel ownership across a negative border.
func _initialize() -> void:
	var ok := true
	for seed_val in [1337,4242,72039]:
		var a := WorldGen.generate_region(seed_val,-1,0)
		var b := WorldGen.generate_region(seed_val,-1,0)
		ok = ok and a.blocks == b.blocks
		var counts := []
		for spec in WorldGen.DEPOSITS:
			var id: int = spec[0]
			var i: int = a.blocks.find(id)
			var total := 0
			var linked := 0
			while i >= 0:
				var y := i & 255
				var x := (i >> 8) & 255
				var z := i >> 16
				if y < spec[3] or y > spec[4]:
					ok = false
				total += 1
				for offset in WorldGen.STEPS:
					if WorldGen.block_at(a,x+offset.x,y+offset.y,z+offset.z) == id:
						linked += 1
						break
				i = a.blocks.find(id,i+1)
			ok = ok and total > 0 and linked > .75*total
			counts.append(total)
		print("seed=",seed_val," diamond/gold/iron/coal=",counts)
		ok = ok and counts[0] < counts[1] and counts[1] < counts[2] and counts[2] < counts[3]
		var east := WorldGen.generate_region(seed_val,0,0)
		var joints := 0
		for z in 256:
			for y in range(1,35):
				var left := WorldGen.block_at(a,255,y,z)
				if left >= Blocks.Id.COAL_ORE and WorldGen.block_at(east,0,y,z) == left:
					joints += 1
		print("connected ore cells across border=",joints)
		ok = ok and joints > 0
	print("ORE_OK" if ok else "ORE_FAIL")
	quit(0 if ok else 1)
