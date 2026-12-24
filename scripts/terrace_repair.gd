extends RefCounted
## Repair only the five missing columns between the two paved walks. Never
## replace a saved region: compare each candidate against the old generator
## byte for byte, and reserve supports for separately saved objects too.
const Sites=preload('res://scripts/realm_sites.gd')
const Terraces=preload('res://scripts/crown_terraces.gd')
const B=Blocks.Id

static func reserve(rd:Dictionary,taken:Dictionary,x:int,z:int,radius:int):
	var u:int=x-rd.rx*256
	var v:int=z-rd.rz*256
	for i in range(maxi(0,u-radius),mini(256,u+radius+1)):
		for k in range(maxi(0,v-radius),mini(256,v+radius+1)): taken[i+256*k]=true

static func _number(value:Variant) -> bool:
	return (value is int or value is float) and is_finite(value)

static func _position(value:Variant) -> bool:
	return value is Array and value.size()==3 and value.all(_number)

static func restore(rd:Dictionary,folder:String) -> void:
	if not rd.get('shires',false): return
	var gen:=WorldGen.new()
	gen._setup(rd.seed)
	var town:=Sites.plan(gen,rd.rx,rd.rz)
	if town.get('city',false) or Terraces.plan(town).is_empty(): return
	var c:Vector3i=town.center
	# Paired ashlar kerbs are the signature of a street already joined.
	var walks:=0
	var kerbs:=0
	for side in [-1,1]:
		for dx in range(29,58):
			var j:int=c.x+side*dx+256*(c.z-34)
			for dir in [-1,1]:
				if rd.blocks[((j+dir*768)<<8)+c.y]!=B.COBBLESTONE: continue
				walks+=1
				if rd.blocks[((j+dir*512)<<8)+c.y]==B.ASHLAR: kerbs+=1
	if not rd.has('old_spans') and (walks<4 or kerbs>=4): return
	var taken:={}
	var path:=folder.path_join('living.json')
	var state:=preload('res://scripts/living_store.gd').new().read(path)
	if state.is_empty() and (FileAccess.file_exists(path) or FileAccess.file_exists(path+'.prev')): return
	var furniture=state.get('furniture',{})
	if not furniture is Dictionary: return
	for item in furniture.values():
		if not item is Array or item.size()<4: return
		if typeof(item[1]) not in [TYPE_INT,TYPE_FLOAT] or typeof(item[3]) not in [TYPE_INT,TYPE_FLOAT]: return
		reserve(rd,taken,floori(item[1]),floori(item[3]),2)
	var steeds=state.get('steeds',{})
	if not steeds is Dictionary: return
	for horse in steeds.values():
		if not horse is Dictionary or not _position(horse.get('feet')): return
		# A hoof may be supported by the column beside the saved centre.
		reserve(rd,taken,floori(horse.feet[0]),floori(horse.feet[2]),1)
	# Read the same recoverable checkpoint as inventory boot, even without a
	# player transform. Both spoils and recovery packs live under inventory.
	path=folder.path_join('player_save.json')
	var player:=PlayerInventory._checkpoint(path)
	if player.is_empty() and (FileAccess.file_exists(path) or FileAccess.file_exists(path+'.prev')): return
	var inventory=player.get('inventory',{})
	if not inventory is Dictionary: return
	for field in ['packs','ground_stacks']:
		var drops=inventory.get(field,[])
		if not drops is Array: return
		for drop in drops:
			if not drop is Dictionary or not _number(drop.get('x')) or not _number(drop.get('z')): return
			reserve(rd,taken,floori(drop.x),floori(drop.z),1)
	# Loose gold is saved independently of packs as [x,y,z,amount].
	var coins=inventory.get('coins',{})
	if not coins is Dictionary: return
	for coin in coins.values():
		if not coin is Array or coin.size()!=4 or not coin.all(_number): return
		reserve(rd,taken,floori(coin[0]),floori(coin[2]),1)
	var torches=player.get('torches',[])
	if not torches is Array: return
	for torch in torches:
		if not _position(torch): return
		reserve(rd,taken,int(torch[0]),int(torch[2]),1)
	# Don't fill around a player resuming inside a formerly low street.
	if player.has('pos'):
		if not _position(player.pos): return
		if player.pos[1]<c.y+1.84:
			reserve(rd,taken,floori(player.pos[0]),floori(player.pos[2]),1)
	if rd.has('old_spans'):
		Terraces.join(rd,c,rd.old_spans,{},taken)
		return
	var old:=gen._generate(rd.rx,rd.rz,false)
	if rd.king_roads!=old.king_roads: return
	Terraces.join(rd,c,old.old_spans,old,taken)
