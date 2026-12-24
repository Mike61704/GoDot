extends 'res://tests/estate_live.gd'
## Resume inside real remote courts; the pre-charter save has a player block
## where the desk would normally stand. No terrain edits by the agent or sale.
const Sites=preload('res://scripts/realm_sites.gd')
var town_key:String

func listings(_live,town:String) -> Array:
	return lots if town==town_key else []

func run():
	if DisplayServer.get_name()=='headless': root.size=Vector2i(1280,720)
	var gen:=WorldGen.new()
	gen._setup(campaign_seed)
	var cells:={}
	for i in 10000:
		var cell:=Vector2i(i%100-50,floori(i/100.0)-50)
		if cell==Vector2i.ZERO: continue
		var plan:=Sites.plan(gen,cell.x,cell.y)
		if not plan.get('town',false) or not plan.keep: continue
		cells['city' if plan.get('city',false) else 'keep']=cell
		if cells.size()==2: break
	assert(cells.size()==2)
	for kind in ['keep','city','legacy']:
		var cell:Vector2i=cells['keep' if kind=='legacy' else kind]
		town_key=str(cell)+'/'
		var root_path:String=folder+kind
		var site:=Sites.plan(gen,cell.x,cell.y,1 if kind=='legacy' else 4)
		var c:Vector3i=site.center
		var rd:Dictionary
		if kind=='legacy':
			var old=preload('res://tests/settlement_variety.gd').fixture()
			site.erase('variety')
			site.erase('expansion')
			old.build(site,old.blocks,old.hm)
			rd={blocks=old.blocks,heightmap=old.hm,size=256,height=256,sea=90,seed=campaign_seed,rx=cell.x,rz=cell.y}
			WorldGen.set_block(rd,c.x+13,c.y+1,c.z+7,B.PLANKS)
		else: rd=WorldGen.generate_region(campaign_seed,cell.x,cell.y)
		var path:=RegionIO.region_path(root_path,campaign_seed,cell.x,cell.y)
		assert(RegionIO.save_region(path,rd)==OK)
		var before:=hash(rd.blocks)
		base=Vector3(c)+Vector3(256*cell.x+.5,1,256*cell.y+.5)
		var inv:=PlayerInventory.new()
		inv.ensure_ready()
		inv.gold=7500
		assert(inv.save_to_disk(path.get_base_dir().path_join('player_save.json'),base+Vector3.UP*.86,Vector2.ZERO,.42,1))
		inv.free()
		w=load('res://scenes/world.tscn').instantiate()
		w.world_seed=campaign_seed
		w.save_root=root_path
		w.load_radius=0
		root.add_child(w)
		current_scene=w
		for i in 400:
			await physics_frame
			if w._living.initialized and w.player.is_on_floor(): break
		live=w._living
		assert(w._inv_loaded and live.initialized and w.regions.has(cell))
		live.populate(base)
		var actor:Dictionary=live.actors[town_key+'court/steward']
		desk=actor.node.position
		king=live.actors[town_key+('city/king0' if kind=='city' else 'court/king')].node.position
		assert(desk.distance_to(king)>2.5)
		if kind=='legacy': assert(desk!=base+Vector3(13,0,7))
		await approach(king,-2)
		assert('King' in live.interact(w.player.position-Vector3.UP*.85,false))
		await approach(desk,-1.8)
		assert('Steward' in live.interact(w.player.position-Vector3.UP*.85,false))
		await photo(kind)
		if OS.get_cmdline_user_args().has('--wards'):
			lots=live.estates.source.call(live,town_key)
			if kind=='legacy':
				# Existing non-starter keeps have no reserved infill lawn.
				assert(lots.is_empty())
				await press(Bindings.key('interact'))
				assert(not paused and not live.has_node('Estates') and 'No vacant houses' in live.message)
				assert(not paused and hash(w.regions[cell].blocks)==before and w._inventory.gold==7500)
				print('ESTATE_SITE legacy preserved / no buildable land')
				w.queue_free()
				await process_frame
				await process_frame
				continue
			assert(not lots.is_empty(),kind+' ward not populated')
		else:
			lots=[{id=town_key+'rose',title='Rose Cottage',size=0,door=base,bed=base}]
			live.estates.source=listings
		await press(Bindings.key('interact'))
		assert(paused)
		var panel=live.get_node('Estates')
		await click(panel.review)
		await click(panel.confirm)
		assert(panel.bind.visible and w._inventory.gold==7500-PRICE[lots[0].size])
		await press(KEY_ESCAPE)
		assert(not paused and hash(w.regions[cell].blocks)==before)
		print('ESTATE_SITE ',kind,' ',cell,' desk=',desk,' king=',king,' gold=',w._inventory.gold)
		w.queue_free()
		await process_frame
		await process_frame
	print('ESTATE_SITES_OK')
	quit()
