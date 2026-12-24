extends SceneTree
const B=Blocks.Id
func _initialize():
	var source:='user://before1337.gdr'
	var old:Dictionary
	if FileAccess.file_exists(source): old=RegionIO.load_region(source)
	else:
		var g:=WorldGen.new()
		g._setup(1337)
		old=g.call('_generate',0,0,false)
	assert(old.heightmap[76+94*256]==95)
	var world:=WorldRoot.new()
	world._cfg_seed=1337
	world._save_base='user://terrace_replay'
	var p:=RegionIO.region_path(world._save_base,1337,0,0)
	WorldGen.set_block(old,78,96,94,B.BRICK)
	WorldGen.set_block(old,81,95,94,B.AIR)
	var state:={'furniture':{'chest':[507,85.5,96,94.5,0]}}
	assert(RegionIO.save_region(p,old)==OK)
	assert(preload('res://scripts/living_store.gd').new().write(p.get_base_dir().path_join('living.json'),state))
	var got=world._load_valid_region(p,Vector2i.ZERO)
	assert(got.heightmap[76+94*256]==93,'Old street still buried')
	assert(WorldGen.block_at(got,78,96,94)==B.BRICK and got.heightmap[78+94*256]==96)
	assert(WorldGen.block_at(got,81,95,94)==B.AIR and got.heightmap[81+94*256]==94)
	assert(got.heightmap[85+94*256]==95 and got.king_roads==old.king_roads)
	world._register_region(Vector2i.ZERO,got,'disk')
	assert(world.flush_dirty()==1,'Persist the repaired ground on normal save')
	var again=world._load_valid_region(p,Vector2i.ZERO)
	var second:=WorldRoot.new()
	second._cfg_seed=1337
	second._save_base='user://terrace_without_file'
	var dir:=RegionIO.region_path(second._save_base,1337,0,0).get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	assert(preload('res://scripts/living_store.gd').new().write(dir.path_join('living.json'),state))
	var fresh:=second._load_or_gen_cell(0,0)
	second._register_region(Vector2i.ZERO,fresh,'gen')
	assert(fresh.heightmap[85+94*256]==95 and fresh.heightmap[76+94*256]==93)
	second.free()
	assert(again.blocks==got.blocks and again.heightmap==got.heightmap)
	world.free()
	var disk_ok:=occupied_street(old,'disk')
	var gen_ok:=occupied_street(old,'gen')
	if not disk_ok or not gen_ok:
		quit(1)
		return
	print('TERRACE_RESTORE_OK')
	quit()

func occupied_street(old:Dictionary,src:String) -> bool:
	var world:=WorldRoot.new()
	world._cfg_seed=1337
	world._save_base='user://terrace_occupied_%s_%d'%[src,Time.get_ticks_usec()]
	var p:=RegionIO.region_path(world._save_base,1337,0,0)
	if src=='disk': assert(RegionIO.save_region(p,old)==OK)
	# Hooves straddle four columns, not just the one containing the saddle.
	var horse:={'feet':[76.8,96,94.8],'yaw':0,'xp':0,'saddle':true,'post':'','follow':false}
	var store:=preload('res://scripts/living_store.gd').new()
	assert(store.write(p.get_base_dir().path_join('living.json'),{'steeds':{'stable/0':horse}}))
	var inv:=PlayerInventory.new()
	inv.ensure_ready()
	var packs:=preload('res://scripts/trail_packs.gd')
	packs.leave(inv,Vector3(80.5,96,94.5),{B.STONE:2})
	packs.leave(inv,Vector3(90.5,96,94.5),{'gold':3},true)
	inv.coins['bandit/1']=[85.8,96,94.5,42]
	inv.add(B.STONE)
	assert(not inv.release_stack(0,true,Vector3(94.5,96,94.5)).is_empty())
	var path:=p.get_base_dir().path_join('player_save.json')
	if src=='gen':
		# An inventory-only checkpoint can be parked during replacement.
		assert(inv.save_to_disk(path))
		assert(DirAccess.rename_absolute(path,path+'.prev')==OK)
	else: assert(inv.save_to_disk(path,Vector3(128.5,94.85,128.5)))
	inv.free()
	var rd:=world._load_or_gen_cell(0,0)
	assert(world._last_src==src)
	world._register_region(Vector2i.ZERO,rd,src)
	var heights:=[]
	var preserved:=true
	var supports:=[Vector2i(76,94),Vector2i(77,94),Vector2i(76,95),Vector2i(77,95),
		Vector2i(80,94),Vector2i(90,94),Vector2i(94,94),Vector2i(85,94),Vector2i(86,94)]
	for point:Vector2i in supports:
		var j:=point.x+256*point.y
		var at:=j<<8
		heights.append(rd.heightmap[j])
		if rd.heightmap[j]!=95 or rd.blocks.slice(at,at+256)!=old.blocks.slice(at,at+256): preserved=false
	var clear:int=rd.heightmap[73+94*256]
	var beside_coin:int=rd.heightmap[87+94*256]
	print('TERRACE_OCCUPIED ',src,' hooves/spoils/recovery/drop/coin=',heights,' clear=',clear,' beside_coin=',beside_coin)
	assert(world.flush_dirty()==1)
	var again:=world._load_valid_region(p,Vector2i.ZERO)
	assert(again.blocks==rd.blocks and again.heightmap==rd.heightmap)
	world.free()
	return preserved and clear==93 and beside_coin==93
