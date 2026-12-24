extends SceneTree
const Sites=preload('res://scripts/realm_sites.gd')
const Vault=preload('res://scripts/writ_vault.gd')
const B=Blocks.Id
const CELL=Vector2i(1,2)
class Realm extends 'res://tests/settlement_variety.gd'.RegionWorld:
	var _save_base:='user://stone_legacy_'+str(Time.get_ticks_usec())

func _initialize(): run.call_deferred()

func run():
	var gen:=WorldGen.new()
	gen._setup(1337)
	for version in [1,2,3,4]:
		var layout:=Sites.plan(gen,CELL.x,CELL.y,version)
		var old=preload('res://tests/settlement_variety.gd').fixture()
		old.build(layout,old.blocks,old.hm)
		var c:Vector3i=layout.center
		var rd:={blocks=old.blocks,heightmap=old.hm,size=256,height=256,sea=90,seed=1337,rx=CELL.x,rz=CELL.y,
			sites53=true,vault_version=mini(version,3),stonework=version==4}
		WorldGen.set_block(rd,c.x+8,c.y+2,c.z+3,B.PLANKS)
		var w:=Realm.new()
		root.add_child(w)
		w.add_child(w.player)
		w.add_child(w._inventory)
		var live:=preload('res://scripts/living_world.gd').new()
		w.add_child(live)
		live.set_physics_process(false)
		var path:=RegionIO.region_path(w._save_base,1337,CELL.x,CELL.y)
		assert(RegionIO.save_region(path,rd)==OK)
		assert(Vault.revision(live,CELL)==mini(3,version))
		w.regions[CELL]=RegionIO.load_region(path)
		var base:=Vector3(c)+Vector3(CELL.x*256+.5,1,CELL.y*256+.5)
		w.player.position=base+Vector3.UP*.86
		live.populate(base)
		var v=live.homes[str(CELL)+'/']
		assert(live.sites[CELL].has('charter')==(version==4))
		assert(v.has_node('Vesper')==(version==4))
		assert(v.standards.size()==2 and not v.standards[0].visible and v.standards[1].visible)
		assert(rd.blocks==w.regions[CELL].blocks)
		WorldGen.set_block(w.regions[CELL],c.x+14,c.y+3,c.z+4,B.AIR)
		v.refresh(w)
		assert(not v.standards[1].visible)
		assert(RegionIO.save_region(path,w.regions[CELL])==OK)
		var again:=RegionIO.load_region(path)
		assert(again.blocks==w.regions[CELL].blocks and again.stonework==(version==4))
		w.free()
	print('STONE_LEGACY_OK 53 54 55 56')
	quit()
