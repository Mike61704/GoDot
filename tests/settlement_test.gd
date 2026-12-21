extends SceneTree
const Sites=preload('res://scripts/realm_sites.gd')
const B=Blocks.Id
func _initialize():
	call_deferred('run')
func run():
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.setup()
	var live=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var site=Sites.plan(live.gen,0,0)
	var c:Vector3i=site.center
	for post in [Vector2i(-31,-5),Vector2i(30,-5),Vector2i(-5,-54),Vector2i(-5,24)]:
		assert(w.get_block_world(c.x+post.x,c.y+6,c.z+post.y)==B.PLANKS,'missing lookout '+str(post))
	var hamlets:=0
	for x in range(-10,11):
		for z in range(-10,11):
			var s=Sites.plan(live.gen,x,z)
			if not s.get('hamlet',false): continue
			assert(not s.keep and not s.town and s==Sites.plan(live.gen,x,z))
			if hamlets==0:
				var r=WorldGen.generate_region(1337,x,z)
				assert(WorldGen.block_at(r,s.center.x,s.center.y,s.center.z)==B.GRAVEL)
				assert(WorldGen.block_at(r,s.center.x-6,s.center.y+5,s.center.z-5)==B.THATCH)
			hamlets+=1
	assert(hamlets>0)
	var base:=Vector3(c)+Vector3(.5,1,.5)
	# Social play needs an observer within the village activation radius.
	w.player.global_position=base+Vector3.UP*.85
	live.populate(base)
	var key:='(0, 0)/'
	assert(live.actors.has(key+'watch0'),'missing guards')
	assert(live.homes[key].has_meta('royal_beds'),'missing castle')
	var mattress=live.homes[key].get_meta('royal_beds').guest
	live.state.royal_bed=[base.x+mattress.x,base.y+mattress.y,base.z+mattress.z]
	assert(preload('res://scripts/royal_beds.gd').spawn(live)!=null,'unsafe guest room')
	assert(live.actors.has(key+'court/king'))
	assert(live.actors.has(key+'court/archer3') and live.actors.has(key+'court/knight1'))
	var west=live.actors[key+'watch0']
	var child=live.actors[key+'child0']
	var start:Vector3=child.node.position
	var excursion:=0.0
	var patron=live.actors[key+'traveler0']
	var dining:=false
	var left:=false
	var merchant=live.actors[key+'merchant']
	var tending:=false
	for i in 1800:
		live.clock+=.05
		live.resident(merchant,.05)
		for a in [west,child,patron]: live.resident(a,.05)
		excursion=maxf(excursion,child.node.position.distance_to(start))
		if merchant.get('tending',false): tending=true
		if patron.get('activity','')=='Supper' and patron.node.position.distance_to(base+Vector3(-7,0,-44))<3: dining=true
		if patron.activity=='Supper': assert(patron.get('meal')!=null and patron.meal.visible,'missing tavern fare')
		if dining and not patron.node.visible:
			assert(not patron.meal.visible)
			left=true
	print('Child excursion=',excursion,' final=',child.node.position.distance_to(start),' activity=',child.activity,' watch=',west.node.position.distance_to(west.home))
	# Counting takes the seeker back to home; verify both the trip and return.
	assert(excursion>3 and child.activity=='Counting' and child.node.position.distance_to(start)<1)
	assert(west.node.position!=west.home)
	assert(tending and dining and left,'shop and tavern routines')
	live.add_actor('invader','enemy','zombie',west.node.position+Vector3(2,0,0))
	var ally=live.actors[key+'watch1']
	ally.node.position=west.node.position+Vector3(0,0,13)
	live.resident(west,.05)
	live.resident(ally,.05)
	assert(ally.goal==live.actors.invader.node.position,'no help')
	var cottage=preload('res://scripts/village_homes.gd').new()
	root.add_child(cottage)
	assert(preload('res://scripts/borderlands.gd').new().has_method('dress_hamlet'),'no hamlet furnishings')
	var kit=load('res://scripts/borderlands.gd')
	kit.dress_hamlet(cottage)
	assert(cottage.get_child_count()>20)
	cottage.free()
	print('SETTLEMENT_OK hamlets=',hamlets)
	quit()
