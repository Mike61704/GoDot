extends SceneTree

const B = Blocks.Id
const Sites = preload("res://scripts/realm_sites.gd")
var data := PackedByteArray()
var failures := 0

func get_block_world(x:int,y:int,z:int) -> int:
	return data[((x+256*z)<<8)+y]

func check(ok:bool,message:String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var path := "res://scripts/street_details.gd"
	if not ResourceLoader.exists(path):
		push_error("Missing street dressing for existing towns")
		quit(1)
		return
	var details = load(path)
	data.resize(256*256*256)
	var heights := PackedByteArray()
	heights.resize(256*256)
	heights.fill(100)
	Sites.new().build({"town":true,"center":Vector3i(128,100,128),"style":0,"keep":true},data,heights)
	var village := Node3D.new()
	root.add_child(village)
	village.position = Vector3(128.5,101,128.5)
	details.sync(village,self)
	var garden := village.get_node("StreetDetails")
	var skyline:=village.get_node_or_null("Townscape")
	check(skyline!=null and skyline.has_node("WestTurret") and skyline.has_node("Cottage0"),"Missing keep and cottage roofwork")
	check(skyline.get_node('WestTurret').visible and skyline.get_node('Gate').visible,'Missing supported keep')
	check(skyline.has_node('Verge0') and skyline.has_node('Fair0'),'Missing road trim and guild pennants')
	var roof_cell:=((112+256*121)<<8)+108
	var tile:=data[roof_cell]
	data[roof_cell]=B.AIR
	details.sync(village,self)
	check(not skyline.get_node('Cottage0').visible,'Trim floating above removed roof')
	data[roof_cell]=tile
	details.sync(village,self)
	check(skyline.get_node('Cottage0').visible,'Roof trim not restored')
	check(garden.get_child_count()>=100,'Expected planted lanes and work yards')
	var kinds := {}
	var occupied:={}
	for i in [0,1,3,4,5]: check(skyline.get_node('Guild'+str(i)).visible,'Missing guild roof '+str(i))
	for item in garden.get_children():
		check(not occupied.has(item.position),'Duplicate street prop '+str(item.position))
		occupied[item.position]=true
		var pos:Vector3 = item.position
		check(item.visible and abs(pos.x)>1 and abs(pos.z)>1 and abs(pos.z+34)>2,"Road or obstruction at %s" % pos)
		for door in [-16,-6,6,16]:
			check(abs(pos.z)>4 or abs(pos.x-door)>1,"Cottage approach at %s" % pos)
		for door in [-21,-7,7,21]:
			check(abs(pos.z+34)>7 or abs(pos.x-door)>1,"Guild approach at %s" % pos)
		kinds[item.get_meta("kind")] = true
	for kind in ["tree","bush","flowers","barrel","crate"]:
		check(kinds.has(kind),"Missing "+kind)
	var tree := garden.get_child(0)
	var cell := Vector3i(tree.global_position.floor())
	var index := ((cell.x+256*cell.z)<<8)+cell.y
	for offset in [-1,0,2]:
		var original := data[index+offset]
		data[index+offset] = B.STONE
		details.sync(village,self)
		check(not tree.visible,"Clipped edit at height %s" % offset)
		data[index+offset] = original
		details.sync(village,self)
		check(tree.visible and village.get_node_or_null("StreetDetails")==garden and village.get_node_or_null("Townscape")==skyline,"Failed to restore existing town")
	print("Street details: ",garden.get_child_count()," failures: ",failures)
	if failures==0: print("STREET_OK")
	village.free()
	quit(int(failures>0))
