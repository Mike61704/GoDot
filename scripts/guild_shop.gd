extends RefCounted

const Shop = preload('res://scripts/guild_shop_panel.gd')
const LEDGER := 'mages_guild'

func open(live) -> void:
	if not live.mage_hall.near_master(live): return
	var check := _available.bind(live,live.mage_hall.room)
	Shop.start(live,'Mages Guild',check,-1,LEDGER,'mage')

func _available(live,room:Node3D) -> bool:
	return is_instance_valid(room) and not room.is_queued_for_deletion() \
		and live.mage_hall.room == room and live.mage_hall.near_master(live)
