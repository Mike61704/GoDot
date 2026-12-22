extends SceneTree

class School extends RefCounted:
	var accepts := false
	var casts := 0
	func clear(): casts=0
	func cast(_live, _key, _rank):
		casts += 1
		return accepts

class Apprentice extends RefCounted:
	var state := {}
	var level := 1
	var health := 15
	var guarding := false
	var mana := 100.0
	var mana_dirty := false
	var regen_delay := 0.0
	var field = null
	var school_magic := School.new()
	var bound_magic := School.new()
	var conjure = preload('res://scripts/conjure.gd').new()
	var arcana
	var mage_hall
	var nearby := false
	func near_master(_live): return nearby
	var world := {'_inventory':PlayerInventory.new(), 'player_held_by_stream':false}
	var saves := 0
	func save(): saves += 1
	func say(_s): pass
	func spend_mana(n):
		if mana < n: return false
		mana -= n
		return true

func _initialize():
	var path := 'res://scripts/arcana.gd'
	if not ResourceLoader.exists(path):
		print('FAIL: guild has no spendable skills')
		quit(1)
		return
	var a = load(path).new()
	var l := Apprentice.new()
	l.arcana = a
	assert(a.points(l)==0 and not a.learn(l,'blade') and not a.cast(l,'heal'))
	l.state.conjuration = {'level':1,'joined':true}
	assert(a.points(l)==3 and a.catalog(l).size()==11)
	assert(not a.learn(l,'summon') and not a.learn(l,'unknown'))
	assert(a.learn(l,'duration') and a.learn(l,'cohort'))
	assert(a.points(l)==0 and not a.learn(l,'heal'))
	l.state.conjuration.level = 2
	l.level = 2
	assert(a.points(l)==3 and a.learn(l,'heal') and a.learn(l,'heal') and a.learn(l,'heal'))
	l.level = 30
	assert(not a.learn(l,'heal') and not a.cast(l,'cohort'))
	l.mana = 0
	assert(not a.cast(l,'heal') and l.school_magic.casts==0)
	l.mana = 100
	assert(not a.cast(l,'heal') and l.mana==100 and l.school_magic.casts==1)
	l.school_magic.accepts = true
	assert(a.cast(l,'heal') and l.mana<100)
	var paid := l.mana
	assert(not a.cast(l,'heal') and l.mana==paid and l.school_magic.casts==2)
	l.mana_dirty = false
	a.tick(l,1.0)
	assert(l.mana_dirty)
	l.state=JSON.parse_string(JSON.stringify(l.state))
	assert(a.rank(l,'cohort')==1 and a.rank(l,'heal')==3 and not a.cast(l,'heal'))
	a.tick(l,60.0)
	assert(a.cast(l,'heal'))
	l.state.arcana = {'heal':'3','armor':1.2,'fire':true,'duration':15,'unknown':1}
	assert(a.rank(l,'heal')==0 and a.rank(l,'armor')==0 and a.rank(l,'fire')==0 and a.rank(l,'duration')==0)
	l.level = 1
	l.state.conjuration.level = 1
	l.state.arcana = {'cohort':2,'heal':3}
	assert(a.rank(l,'cohort')==0 and a.rank(l,'heal')==3 and a.points(l)==0)
	l.mage_hall=l
	assert(not a.retrain(l))
	l.nearby=true
	assert(not a.retrain(l),'no retraining during recovery')
	a.tick(l,60)
	assert(a.retrain(l) and a.points(l)==3 and a.rank(l,'heal')==0)
	assert(a.joined(l) and not a.retrain(l))
	l.mage_hall=null
	l.world._inventory.free()
	print('ARCANA_RULES_OK')
	quit(0)
