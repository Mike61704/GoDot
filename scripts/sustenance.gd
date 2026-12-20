extends RefCounted

const MEALS := {556:12,557:24,558:32,559:8,560:28,561:18}

static func eat(live) -> bool:
	var inv:PlayerInventory=live.world._inventory
	if inv.is_creative(): return false
	var id:=inv.selected_id()
	var nutrition:=int(MEALS.get(id,0))
	if id in range(350,359): nutrition=int(Items.prop(id,'food',{}).get('hunger',0))*4
	if nutrition<=0:
		live.say('Select food on the hotbar')
		return false
	var hunger:=float(live.state.get('hunger',100))
	if hunger>=100:
		live.say('Already full')
		return false
	var slots:=inv.snapshot_slots()
	var slot:=slots[inv.selected_index()]
	slot.count-=1
	if slot.count==0: slot.clear()
	inv.restore_slots(slots)
	live.state.hunger=minf(100,hunger+nutrition)
	live.say('Ate '+Items.item_name(id))
	live.save()
	return true

static func tick(live,dt:float) -> void:
	if live.world._inventory.is_creative(): return
	var s:Dictionary=live.state
	s.hunger=clampf(float(s.get('hunger',100))-dt/15.0,0,100)
	s.food_clock=float(s.get('food_clock',0))+dt
	if s.hunger>=60 and live.health<live.max_health and live.clock>=live.hurt_until:
		s.rest=float(s.get('rest',0))+dt
		if s.rest>=8:
			live.health+=1
			s.hunger-=1
			s.rest=0.0
	else: s.rest=0.0
	if s.food_clock>=30:
		s.food_clock=0.0
		live.save()