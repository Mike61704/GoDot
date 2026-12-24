extends RefCounted

const B = Blocks.Id
var blocks: PackedByteArray
var hm: PackedByteArray
var center: Vector3i
var footprint := {}

# A site plan can be recovered from the seed even after a player edits its blocks.
const STONEWORK = 4
const SHIRES = 5

static func revision(rd:Dictionary) -> int:
	if rd.get('shires',false): return SHIRES
	if rd.get('stonework',false): return STONEWORK
	return rd.get('vault_version',1)

static func plan(gen, rx: int, rz: int, version:int=SHIRES) -> Dictionary:
	var roll: int = gen._hash2(gen._seed+306,rx,rz)
	var home := rx==0 and rz==0
	var hamlet:=not home and roll%5==3 and roll%2==0
	if not home and roll%5>=3 and not hamlet: return {}
	var x := 128 if home else 80+roll%91
	var z := 128 if home else 80+(roll>>9)%91
	var h: int = gen.surface_height(rx*256+x,rz*256+z)
	if h<92: return {}
	if hamlet:
		for dx in [-11,0,11]:
			for dz in [-10,0,10]:
				if absi(gen.surface_height(rx*256+x+dx,rz*256+z+dz)-h)>4: return {}
		var croft:={'center':Vector3i(x,h,z),'variety':roll,'expansion':version>=3,'hamlet':true,'town':false,'keep':false,'style':0}
		if version>=STONEWORK and h<=224: croft.charter=gen._hash2(gen._seed+517,rx,rz)%3
		if version>=SHIRES and croft.has('charter'): croft.district_seed=gen._hash2(gen._seed+51873,rx,rz)
		return croft
	var town := home or roll%5==0
	for dx in range(-28,49,8):
		for dz in range(-51 if town else -16,17,8):
			var y: int = gen.surface_height(rx*256+x+dx,rz*256+z+dz)
			if not home and (y<89 or abs(y-h)>5): return {}
	var result:={"center":Vector3i(x,h,z),"town":town,"keep":home or roll%2==0,"style":roll%3,"prototype":home}
	if home and version>=3: result.turrets=1+(roll>>11)%15
	if not home:
		result.variety=roll
		result.expansion=version>=3
		if version>=3 and town and h<=220 and gen._hash2(gen._seed+551,rx,rz)%3==0:
			var safe:=true
			for dx in range(-60,61,12):
				for dz in range(-60,61,12):
					if absi(gen.surface_height(rx*256+x+dx,rz*256+z+dz)-h)>9: safe=false
			if safe:
				result.city=true
				result.keep=true
	if version>=STONEWORK and town and not result.get('city',false) and h<=224:
		result.charter=gen._hash2(gen._seed+517,rx,rz)%3
	# Site selection has already consumed the low bits of roll. Reroll from
	# the world and signed region, independently of road and vault streams.
	if version>=SHIRES and (result.has('charter') or result.get('city',false)):
		result.district_seed=gen._hash2(gen._seed+51873,rx,rz)
	return result


func build(site: Dictionary, data: PackedByteArray, heights: PackedByteArray) -> void:
	if site.is_empty(): return
	center = site.center
	footprint.clear()
	blocks = data
	hm = heights
	if site.get('city',false):
		preload('res://scripts/city55.gd').build(self,site)
		return
	if site.get('hamlet',false):
		preload('res://scripts/borderlands.gd').hamlet(self,site)
		preload('res://scripts/local_grade.gd').apply(self,site)
		if site.has("variety"): put(0,-4,0,B.SMOOTH_STONE)
		return
	if site.town:
		var modern:bool=site.get('prototype',false)
		preload("res://scripts/guild_street.gd").new().build(self,not modern,modern or site.get('expansion',false))
		for z in range(-17,18):
			for x in range(-25,26):
				if abs(x)>21 and abs(z)>13: continue
				level(x,z,B.GRAVEL if abs(z)<=1 or abs(x)<=1 else B.GRASS)
		if not preload('res://scripts/shire_streets.gd').applies(site):
			for x in [-16,-6,6,16]:
				house(x,-7,site.style,false,modern)
			house(-16,8,site.style,false,modern)
		for x in range(-10,-2):
			for z in range(4,14):
				put(x,0,z,B.WATER if x%4==0 else B.DIRT)
		if site.keep and not modern and not site.has('district_seed'): castle()
		# Mill leat under a raised timber crossing.
		for z in range(-15,16):
			for x in range(21,24):
				if modern and z<=-14: level(x,z,B.WATER)
				else: put(x,0,z,B.PLANKS if abs(z)<3 else B.WATER)
				put(x,-1,z,B.WATER)
				put(x,-2,z,B.COBBLESTONE)
				if abs(z)==2: put(x,1,z,B.HEWN_OAK)
		for x in range(24,40):
			for z in range(-1,2): level(x,z,B.GRAVEL)
		if modern:
			if site.keep:
				var keep=preload('res://scripts/royal_keep.gd')
				keep.build(self)
				if site.has('turrets'): keep.crowns(self,site.turrets,site.style)
			preload('res://scripts/borderlands.gd').outskirts(self,site)
		if site.has("variety"):
			preload("res://scripts/borderlands.gd").town(self,site)
			put(0,-4,0,B.SMOOTH_STONE)
		if site.keep and site.has('charter') and (modern or site.has('variety')):
			preload('res://scripts/charter_keep.gd').build(self,site.charter,modern,site)
	elif site.has("variety"):
		preload("res://scripts/borderlands.gd").ruin(self,site)
	else:
		for x in [-12,0,12]:
			for dx in range(-5,6):
				for dz in range(-5,6): level(x+dx,dz,B.GRAVEL)
			house(x,0,site.style,true)
	crypt()
	if site.town: preload('res://scripts/local_grade.gd').apply(self,site)
	if site.get('prototype',false):
		preload('res://scripts/town_grade.gd').apply(self)


func put(x:int,y:int,z:int,id:int) -> void:
	var j := center.x+x+256*(center.z+z)
	var h := center.y+y
	blocks[(j<<8)+h] = id
	if id!=B.AIR and not Blocks.is_plant(id):
		hm[j] = maxi(hm[j],h)
	elif hm[j]==h:
		while hm[j]>0 and blocks[(j<<8)+hm[j]]==B.AIR:
			hm[j] -= 1


func level(x:int,z:int,id:int) -> void:
	var j := center.x+x+256*(center.z+z)
	footprint[j] = true
	for y in range(hm[j]+1,center.y,-1): put(x,y-center.y,z,B.AIR)
	for y in range(mini(hm[j]-center.y,-2),0): put(x,y,z,B.COBBLESTONE)
	put(x,0,z,id)


func house(cx:int,cz:int,style:int,ruin:bool,modern:=false) -> void:
	var roof:int = [B.THATCH,B.OAK_SHINGLES,B.BRICK][posmod(style+cx,3)]
	for x in range(-4,5):
		for z in range(-4,5):
			var u := x+cx
			var v := z+cz
			if abs(x)<=3 and abs(z)<=3:
				put(u,0,v,B.PLANKS)
				if abs(x)==3 or abs(z)==3:
					for y in range(1,5):
						if ruin and y>posmod(u*7+v,4): continue
						if x==0 and z==(-3 if cz>0 else 3) and y<=2: continue
						var wall := B.TIMBER_FRAME if y==4 else B.LIMEWASH
						if abs(x)==3 and abs(z)==3: wall = B.HEWN_OAK
						elif y==2 and (abs(x)==2 or z==0): wall = B.GLASS
						put(u,y,v,wall)
			if ruin or modern: continue
			for y in range(5,8-abs(x)):
				if abs(z)==3: put(u,y,v,B.LOG_WALL)
			put(u,8-abs(x),v,roof)
	if not ruin and not modern:
		for y in range(5,9): put(cx+2,y,cz+1,B.BRICK)


func castle() -> void:
	for x in range(3,20):
		for z in range(4,17):
			var dx := mini(x-3,19-x)
			var dz := mini(z-4,16-z)
			if dx<4 and dz<4:
				for y in range(1,12):
					if y==11 and (x+z)%2: continue
					if y==7 and dx==2: continue
					put(x,y,z,B.ASHLAR if y>=9 else B.STONE_BRICKS)
			elif dx==0 or dz==0:
				for y in range(1,7):
					if z==4 and abs(x-11)<=1 and y<5: continue
					if y==6 and (x+z)%2: continue
					put(x,y,z,B.STONE_BRICKS)
			else: put(x,0,z,B.COBBLESTONE)


func crypt() -> void:
	for x in range(39,57):
		for z in range(-6,7):
			level(x,z,B.GRAVEL)
			if x in [40,48,54] and abs(z)==3:
				for y in range(1,4+posmod(x+z,3)): put(x,y,z,B.STONE_BRICKS)
			if x>=48:
				for y in range(-9,-3):
					var wall:bool = abs(z)==6 or x==56 or y in [-9,-4]
					put(x,y,z,B.STONE_BRICKS if wall else B.AIR)
	for n in range(10):
		for z in range(-1,2):
			put(39+n,-n,z,B.COBBLESTONE)
			for y in range(1-n,1): put(39+n,y,z,B.AIR)
	put(51,-9,0,B.GRAVEL)
