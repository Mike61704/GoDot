extends SceneTree

func _initialize():
	var start := Time.get_ticks_msec()
	var rd := WorldGen.generate_region(1337,0,0)
	print('REGION_MS ',Time.get_ticks_msec()-start)
	var ok := true
	for id in [Blocks.Id.DIAMOND_ORE,Blocks.Id.GOLD_ORE]:
		var i:int = rd.blocks.find(id)
		var low := 0
		var total := 0
		while i >= 0:
			if (i&255)<= (12 if id==Blocks.Id.DIAMOND_ORE else 20): low+=1
			total+=1
			i=rd.blocks.find(id,i+1)
		print('ORE ',id,' deep/total ',low,'/',total)
		ok = ok and low>total*.6
	var teeth := 0
	for x in 256:
		for z in 256:
			if WorldGen.block_at(rd,x,2,z)!=0 and WorldGen.block_at(rd,x,3,z)==0: teeth+=1
	print('STONE_TEETH ',teeth)
	ok = ok and teeth>100
	print('DEEP_DEPTH_OK' if ok else 'DEEP_DEPTH_FAIL')
	quit(0 if ok else 1)
