extends SceneTree

const Vault = preload("res://scripts/deep_vault.gd")
const Sites = preload("res://scripts/realm_sites.gd")
const B = Blocks.Id
var data := PackedByteArray()
var heights := PackedByteArray()

func _initialize() -> void:
	var gen := WorldGen.new()
	gen._setup(5531)
	var styles := {}
	var shapes := {}
	var with_site := 0
	var alone := 0
	for rx in range(-6,7):
		for rz in range(-6,7):
			var p := Vault.plan(gen,rx,rz)
			if p.is_empty(): continue
			assert(p==Vault.plan(gen,rx,rz))
			var site := Sites.plan(gen,rx,rz)
			if site.is_empty(): alone+=1
			else: with_site+=1
			if not styles.has(p.style): styles[p.style] = Vector2i(rx,rz)
			data.resize(1<<24)
			data.fill(B.AIR)
			heights.resize(1<<16)
			heights.fill(0)
			Sites.new().build(site,data,heights)
			var original := data.duplicate() if not site.is_empty() else PackedByteArray()
			assert(block(p.marker)!=p.marker_id)
			Vault.build(p,data,heights)
			if not site.is_empty():
				for j in heights.size():
					if original[(j<<8)+site.center.y]!=B.AIR:
						assert(original.slice(j<<8,(j+1)<<8)==data.slice(j<<8,(j+1)<<8))
			assert(block(p.marker)==p.marker_id)
			for dx in range(-1,2):
				for y in 3: assert(block(p.gate+Vector3i(dx,y,0))==B.AIR)
				assert(Blocks.is_solid(block(p.gate+Vector3i(dx,3,0))))
			var skyline := []
			for x in range(-8,9):
				var top := 0
				for z in range(-8,9): top = maxi(top,heights[p.entry.x+x+256*(p.entry.z+z)]-p.entry.y)
				skyline.append(top)
			shapes[p.style] = skyline
			assert(walk(p),"Vault route or gate invalid: %s"%p.entry)
	print("Seed 5531 styles ",styles," with site ",with_site," independent ",alone)
	for i in shapes:
		assert(shapes.values().count(shapes[i])==1,"Duplicate ruin silhouette")
	assert(styles.size()==4 and with_site>0 and alone>=20)
	print("VAULT_WALK_OK")
	quit()

func block(v:Vector3i) -> int:
	return data[v.y+(v.x<<8)+(v.z<<16)]

func walk(p:Dictionary) -> bool:
	var step:Vector3i = p.entry
	for n in range(25):
		step = p.entry+Vector3i(0,-mini(n,Vault.DEPTH),n)
		if not Blocks.is_solid(block(step+Vector3i.DOWN)): return false
		for h in 3:
			if block(step+Vector3i.UP*h)!=B.AIR: return false
	for sealed in [true,false]:
		var reached := {step:true}
		var queue := [step]
		while not queue.is_empty():
			var v:Vector3i = queue.pop_back()
			for d in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
				var q:Vector3i = v+d
				if reached.has(q) or block(q)!=B.AIR or block(q+Vector3i.UP)!=B.AIR: continue
				if sealed and q.z==p.gate.z and absi(q.x-p.gate.x)<=1: continue
				if not Blocks.is_solid(block(q+Vector3i.DOWN)): return false
				queue.append(q)
				reached[q] = true
		for pos in p.rooms+p.switches+p.traps+p.spawns:
			if not reached.has(pos): return false
		if reached.has(p.boss)==sealed or reached.has(p.loot)==sealed: return false
	return true