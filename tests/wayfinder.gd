extends SceneTree

const Living = preload('res://scripts/living_world.gd')
const Fixture = preload('res://tests/realms_test.gd').Fixture
const COVEN := Vector2i(-3,-4)

class FaultStore extends 'res://scripts/living_store.gd':
	var short_write:=true
	var refused:=false
	func _stage(temp:String,data:PackedByteArray) -> bool:
		return super._stage(temp,data.slice(0,data.size()-1) if short_write else data)
	func _publish(dir:DirAccess,temp:String,dest:String) -> bool:
		assert(not short_write and not dir.file_exists(dest) and dir.file_exists(dest+'.prev'))
		refused=true
		return false

func _initialize(): run.call_deferred()

func kind(live, tag:String) -> Array:
	return live.wayfinder.markers(live).filter(func(m): return m.kind==tag)

func run():
	var w := Fixture.new()
	root.add_child(w)
	w.setup()
	var live = Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	if not 'wayfinder' in live:
		push_error('Missing navigation system')
		quit(1)
		return
	var nav = live.wayfinder
	var origin := Vector3(128.5,94,128.5)
	live.populate(origin)
	nav.tick(live,origin)
	assert(kind(live,'town').size()==1)
	assert(kind(live,'mine').is_empty())
	var mine:Dictionary = w.regions[Vector2i.ZERO].old_mine
	var mouth := Vector3(mine.mouth)+Vector3(.5,0,.5)
	live.clock+=1
	live.old_mines.tick(live,mouth)
	nav.tick(live,mouth+Vector3.UP*12)
	assert(kind(live,'mine').is_empty())
	live.clock+=1
	nav.tick(live,mouth)
	assert(kind(live,'mine').size()==1)
	var vault:Dictionary=live.vaults.plans[Vector2i.ZERO]
	live.clock+=1
	nav.tick(live,Vector3(vault.boss)+Vector3.DOWN*18)
	assert(kind(live,'vault').is_empty(), 'A cave below a vault is not a visit')
	live.clock+=1
	nav.tick(live,Vector3(vault.entry))
	assert(kind(live,'vault').size()==1)
	var loc := Vector2(-777.5,606.5)
	var pin:String = nav.add_pin(live,loc,'  River camp  ')
	assert(pin!='' and nav.track(live,pin) and nav.tracked(live)==pin)
	# A directory cannot be opened as the living.json file. Refuse each edit
	# without touching the previous pin or its tracking state.
	var previous:String=live.path
	live.path=previous.get_base_dir()
	assert(not live.mana_dirty)
	assert(nav.add_pin(live,Vector2.ZERO,'Not saved')=='', 'Unwritable pin was accepted')
	assert(not nav.track(live,'') and nav.tracked(live)==pin)
	assert(not nav.remove_pin(live,pin) and nav.tracked(live)==pin)
	assert(kind(live,'pin').size()==1 and kind(live,'pin')[0].id==pin)
	assert(live.state.wayfinder.pins.keys()==[pin])
	live.path=previous
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(previous))
	assert(saved.wayfinder.track==pin and saved.wayfinder.pins.keys()==[pin])
	var original:=FileAccess.get_file_as_bytes(previous)
	var store=live.save_store
	var fault:=FaultStore.new()
	live.save_store=fault
	for short_write in [true,false]:
		fault.short_write=short_write
		assert(not nav.remove_pin(live,pin) and nav.save_failed and nav.tracked(live)==pin)
		assert(FileAccess.get_file_as_bytes(previous)==original and not FileAccess.file_exists(previous+'.tmp'))
	assert(fault.refused)
	live.save_store=store
	print('WAYFINDER_ROLLBACK_OK')
	assert(not nav.track(live,'bad') and nav.tracked(live)==pin)
	assert(nav.add_pin(live,Vector2.INF)=='')
	assert(not nav.remove_pin(live,kind(live,'mine')[0].id))
	live.state.royal_bed=[20,91,30]
	assert(nav.track(live,'home'))
	live.state.erase('royal_bed')
	assert(nav.tracked(live)=='')
	assert(nav.track(live,pin))
	live.state.steeds={'stable/1':{feet=[-14,91,9]}}
	live.state.wolf_friend={source='wild/4',feet=[5,90,6],order='Stay',post=[5,90,6]}
	live.save()
	live.free()
	# Simulate interruption between parking the old save and publishing its replacement.
	assert(DirAccess.rename_absolute(previous,previous+'.prev')==OK)
	var broken:=FileAccess.open(previous+'.tmp',FileAccess.WRITE)
	assert(broken.store_string('{"partial":'))
	broken.close()
	w.regions.clear()
	live=Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	nav=live.wayfinder
	assert(nav.tracked(live)==pin and kind(live,'pin')[0].pos==loc and kind(live,'pin')[0].label=='River camp')
	assert(kind(live,'mine').size()==1 and kind(live,'town').size()==1)
	assert(kind(live,'horse')[0].pos==Vector2(-14,9) and kind(live,'wolf')[0].pos==Vector2(5,6))
	assert(nav.remove_pin(live,pin) and nav.tracked(live)=='')
	assert(FileAccess.file_exists(previous) and not FileAccess.file_exists(previous+'.prev'))
	# If both files remain and the new primary is unreadable, recover from
	# the prior snapshot and allow the player to make a fresh save.
	assert(DirAccess.rename_absolute(previous,previous+'.prev')==OK)
	broken=FileAccess.open(previous,FileAccess.WRITE)
	assert(broken.store_string('{'))
	broken.close()
	assert(live.save_store.read(previous).get('steeds') is Dictionary)
	assert(live.try_save() and not FileAccess.file_exists(previous+'.prev'))
	assert(live.save_store.read(previous).wayfinder.pins.is_empty())
	print('WAYFINDER_RECOVER_OK')
	for i in 32: assert(nav.add_pin(live,Vector2(i,0))!='')
	assert(nav.add_pin(live,loc)=='')
	var body := Node3D.new()
	live.add_child(body)
	live.actors['stable/1']={node=body,group='steed'}
	live.wolf_friend.wolf={node=body}
	live.conjure.allies.append({node=body,hp=10,end=5.0,form='Spirit Knight'})
	for i in 3:
		body.position=Vector3(41+i,93,3)
		for k in ['horse','wolf','spirit']:
			assert(kind(live,k)[0].pos==Vector2(41+i,3))
	assert(nav.track(live,kind(live,'spirit')[0].id))
	live.clock=6
	assert(kind(live,'spirit').is_empty() and nav.tracked(live)=='')
	live.state.wayfinder={'pins':[{x=1,z='far'},null],'places':42,'track':[]}
	assert(kind(live,'pin').is_empty() and nav.tracked(live)=='')
	assert(nav.add_pin(live,loc)!='')
	w.free()
	w=preload("res://tests/wood_witch_test.gd").Region.new()
	w._cfg_seed=1234
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.regions[COVEN]=WorldGen.generate_region(1234,COVEN.x,COVEN.y)
	live=Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var hut:Vector3=live.wood_witch.find_site(live.gen,COVEN,w.regions[COVEN])
	assert(hut.is_finite())
	live.wood_witch.tick(live,hut+Vector3.BACK*5)
	live.wayfinder.tick(live,hut+Vector3.BACK*40)
	assert(kind(live,'witch').is_empty())
	for i in 3:
		live.clock+=1
		live.wayfinder.tick(live,hut+Vector3.BACK*5)
	assert(kind(live,'witch').size()==1 and kind(live,'witch')[0].pos==Vector2(hut.x,hut.z))
	print('WAYFINDER_OK ',mouth,' ',hut)
	w.free()
	quit()
