extends SceneTree
## Validate several offer rotations in resident terrain; assignment must not
## generate neighbouring regions, claim props or modify the ground.
const Live=preload('res://scripts/living_world.gd')
const Region=preload('res://tests/settlement_variety.gd').RegionWorld
const S=preload('res://scripts/writ_sites.gd')

func _initialize(): run.call_deferred()

func run():
	var count:=0
	for seed_value in [1337,4747,9,-1]:
		var world:=Region.new()
		world._cfg_seed=seed_value
		root.add_child(world)
		world.setup()
		var live:=Live.new()
		world.add_child(live)
		live.set_physics_process(false)
		var field=live.writs.field
		var blocks:PackedByteArray=world.regions[Vector2i.ZERO].blocks
		var before:=hash(blocks)
		var town:=Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
		var hall:Vector3=town+live.mage_hall.LOT
		for kind in field.Trials.BOOK:
			for week in 3:
				var id:String='guild/%s/%d'%[kind,week]
				var q:Dictionary={id=id,town='(0, 0)/',kind=kind,stage=0,origin=S.pack(hall)}
				if not field.prepare(live,q,'trial'):
					print('TRIAL_UNAVAILABLE ',seed_value,' ',id)
					quit(1)
					return
				assert(field.valid(q,'trial'))
				var copy:=q.duplicate(true)
				assert(field.prepare(live,copy,'trial') and copy.route==q.route)
				count+=1
		assert(hash(world.regions[Vector2i.ZERO].blocks)==before and world.regions.size()==1)
		world.free()
	print('CHARTER_TRIALS_SITES_OK ',count)
	quit()
