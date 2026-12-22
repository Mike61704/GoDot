extends RefCounted
## The bonded wolf owns one seed-local container, never a placed object.
const Store = preload('res://scripts/chest_store.gd')
const Hunt = preload('res://scripts/hunt_rewards.gd')
const Packs = preload('res://scripts/trail_packs.gd')
const Audio = preload('res://scripts/play_audio.gd')
var next_scan := 0.0

func _active(live) -> bool:
	var friend = live.wolf_friend
	return not friend.wolf.is_empty() and friend._present(live,friend._data(live))

func can_access(live, p := Vector3.INF) -> bool:
	if not _active(live) or live.guarding or live.horse_ride.mounted or live.rowboat.mounted: return false
	var friend = live.wolf_friend
	if p==Vector3.INF: p=live.world.player.global_position-Vector3.UP*.84
	return is_same(friend._aim(live,p),friend.wolf)

func hint(live, p: Vector3, use: bool) -> String:
	if not can_access(live,p): return ''
	var bind := 'Interact' if live.world.player.touch_mode else OS.get_keycode_string(Bindings.key('interact'))
	if use and live.world.hud:
		live.world.hud.open_chest(live,Store.WOLF)
		_wait_for_owner(live)
	return bind+'   Open wolf pack'

# Keep the wolf from starting its idle circuit under a drag. No saved order
# change: combat, knockback and interrupted line of sight still take priority.
func _wait_for_owner(live) -> void:
	var hud = live.world.hud
	if hud and hud._station and hud._station.get('key')==Store.WOLF:
		live.wolf_friend._pause_patrol(live.clock)

# Both sides belong to the same PlayerInventory save. Only subtract accepted
# quantities, never borrowing a player slot or replacing a recovery pack.
func _fill(chest: Array, goods: Dictionary) -> int:
	var moved := 0
	for key in goods.keys():
		if not str(key).is_valid_int() or not Items.exists(int(key)): continue
		var count = goods[key]
		if not Store.is_integer(count) or count<1 or count>2147483647: continue
		var moving := {'id':int(key),'count':int(count)}
		Store.insert(chest,Store.CAPACITY,moving)
		var left := int(moving.get('count',0))
		if left==count: continue
		moved += int(count)-left
		if left: goods[key] = left
		else: goods.erase(key)
	return moved

func _commit(live, chest: Array, moved: int, p: Vector3) -> void:
	if moved: Store.store(live.world._inventory,Store.WOLF,chest)
	live.sync_packs(p)
	live.save()
	if not moved: return
	live.say('Wolf pack   +%d' % moved)
	Audio.emit(live.field,'trade.pickup',live.wolf_friend.wolf.node.position)

func tick(live, p: Vector3) -> void:
	if live.wolf_friend.wolf.is_empty(): return
	var inv: PlayerInventory = live.world._inventory
	if live.world.player.inventory_open:
		_wait_for_owner(live)
		return
	if inv.packs.is_empty() or live.clock<next_scan or not _active(live): return
	next_scan = live.clock+.25
	var here: Vector3 = live.wolf_friend.wolf.node.position
	var chest := []
	var moved := 0
	for i in range(inv.packs.size()-1,-1,-1):
		var pack: Dictionary = inv.packs[i]
		if not is_same(pack.recovery,false): continue
		var at := Packs.at(pack)
		if here.distance_to(at)>2.4 or not live.unobstructed(here+Vector3.UP*.7,at+Vector3.UP*.25): continue
		if chest.is_empty():
			chest = Store.slots(live,Store.WOLF)
			if not Store.valid(inv,Store.WOLF,chest): return
		var taken := _fill(chest,pack.goods)
		if taken and pack.goods.is_empty(): inv.packs.remove_at(i)
		moved += taken
	if moved: _commit(live,chest,moved,p)

# Called only after a lethal companion hit (not player scatter or XP).
func prey(live, a: Dictionary) -> void:
	if a.group!='animal' or a.hp>0 or a.get('no_reward',false) or a.get('wolf_looted',false): return
	if not _active(live): return
	a.wolf_looted = true
	var goods := Hunt.drops(a.kind)
	if goods.is_empty(): return
	var inv: PlayerInventory = live.world._inventory
	var chest := Store.slots(live,Store.WOLF)
	var moved := 0
	# Never change the destination under a drag. Loose spoils can be collected later.
	if not live.world.player.inventory_open and Store.valid(inv,Store.WOLF,chest):
		moved = _fill(chest,goods)
	if not goods.is_empty(): Packs.leave(inv,a.node.position,goods)
	_commit(live,chest,moved,live.world.player.global_position-Vector3.UP*.84)