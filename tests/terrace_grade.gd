extends 'res://tests/crown_wards_walk.gd'
const B = Blocks.Id

func check_grade(data:Dictionary,level:int) -> bool:
	var bad:=0
	for sign_x in [-1,1]:
		for dx in range(29,58 if sign_x<0 else 62):
			for z in range(92,97):
				var x:int=128+sign_x*dx
				if WorldGen.column_height(data,x,z)!=level or not Blocks.is_solid(WorldGen.block_at(data,x,level,z)) or WorldGen.block_at(data,x,level+1,z)!=B.AIR:
					if bad<6: print('COLUMN ',x,',',z,' hm=',WorldGen.column_height(data,x,z),' blocks=',data.blocks.slice(WorldGen._idx(x,level-4,z),WorldGen._idx(x,level+12,z)))
					bad+=1
	print('TERRACE_CHECK seed=',data.seed,' blocked_or_low=',bad)
	return bad==0

func run():
	visit(Vector2i.ZERO,1337)
	if not check_grade(rd,93) or not check_grade(WorldGen.generate_region(169023778,0,0),97):
		w.free()
		quit(1)
		return
	terrain(-66,-24,-54,-16)
	await physics_frame
	await physics_frame
	w.player.position=base+Vector3(-52,.86,-38)
	w.player.velocity=Vector3.ZERO
	await walk(base+Vector3(-52,0,-30))
	await walk(base+Vector3(-52,0,-38))
	await walk(base+Vector3(-52,0,-34))
	await walk(base+Vector3(-29,0,-34))
	w.free()
	print('TERRACE_GRADE_OK')
	quit()
