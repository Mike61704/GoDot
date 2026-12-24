extends RefCounted
## Persistent XZ landmarks and pins, plus live party positions. No terrain generation.
const Home = preload('res://scripts/home_spawn.gd')
const Beds = preload('res://scripts/royal_beds.gd')
const Cycle = preload('res://scripts/vault_cycle.gd')
const Audio = preload('res://scripts/play_audio.gd')
const MAX_PINS := 32
const PLACES := ['town','hamlet','ruin','vault','mine','witch','wayhouse','port']
var atlas_book=preload('res://scripts/travel_atlas.gd').new()
var next_scan := 0.0
var book:Dictionary
var fixed:Array[Dictionary] = []
var transient := ''
var save_failed := false

func _valid(n) -> bool:
	return (n is float or n is int) and is_finite(n) and absf(n)<2147483647.0

func _label(text:String) -> String:
	return text.replace('\n',' ').replace('\r',' ').replace('\t',' ').strip_edges().left(22)

func _row(id:String, kind:String, pos:Vector2, text:String) -> Dictionary:
	return {id=id,kind=kind,pos=pos,label=text}

func _read(live) -> void:
	var src = live.state.get('wayfinder')
	if src is Dictionary and is_same(src,book): return
	if not src is Dictionary: src={}
	fixed.clear()
	transient=''
	book={pins={},places={},track=''}
	for section in ['pins','places']:
		var group = src.get(section)
		if not group is Dictionary: continue
		for id in group:
			var a = group[id]
			if not id is String or id.length()>64 or not a is Array or a.size()!=4: continue
			if not _valid(a[0]) or not _valid(a[1]) or not a[2] is String or not a[3] is String: continue
			if section=='pins':
				if book.pins.size()>=MAX_PINS: break
				if a[2]!='pin' or not id.begins_with('pin/'): continue
			elif a[2] not in PLACES or not id.begins_with(a[2]+'/'): continue
			_store(section,id,a[2],Vector2(a[0],a[1]),_label(a[3]))
	if src.get('track') is String and src.track.length()<128: book.track=src.track
	live.state.wayfinder=book

func _store(section:String,id:String,kind:String,pos:Vector2,text:String) -> void:
	book[section][id]=[pos.x,pos.y,kind,text]
	fixed.append(_row(id,kind,pos,text))

func _commit(live,pins:Dictionary,target:String) -> bool:
	# Do not publish an edit to the HUD until the new book is on disk.
	var pending := {pins=pins,places=book.places,track=target}
	live.state.wayfinder=pending
	if not live.try_save():
		live.state.wayfinder=book
		save_failed=true
		return false
	book=pending
	return true

func add_pin(live,pos:Vector2,label:String='') -> String:
	save_failed=false
	_read(live)
	if not _valid(pos.x) or not _valid(pos.y) or book.pins.size()>=MAX_PINS: return ''
	var n:=1
	while book.pins.has('pin/'+str(n)): n+=1
	var id:='pin/'+str(n)
	var text:=_label(label)
	if text.is_empty(): text='Pin '+str(n)
	var pins:Dictionary=book.pins.duplicate()
	pins[id]=[pos.x,pos.y,'pin',text]
	if not _commit(live,pins,book.track): return ''
	fixed.append(_row(id,'pin',pos,text))
	return id

func remove_pin(live,id:String) -> bool:
	save_failed=false
	_read(live)
	var pins:Dictionary=book.pins.duplicate()
	if not pins.erase(id): return false
	if not _commit(live,pins,'' if book.track==id else book.track): return false
	for i in fixed.size():
		if fixed[i].id==id:
			fixed.remove_at(i)
			break
	return true

func track(live,id:String) -> bool:
	save_failed=false
	_read(live)
	if 'writs' in live and id==live.writs.COURT:
		if live.writs.court_marker(live).is_empty(): return false
	elif id!='' and not markers(live).any(func(m): return m.id==id): return false
	var spirit:=id.begins_with('spirit/')
	if not _commit(live,book.pins,'' if spirit else id): return false
	transient=id if spirit else ''
	return true

func tracked(live) -> String:
	_read(live)
	if transient!='':
		if live.conjure.allies.any(func(s): return _spirit_id(live,s)==transient): return transient
		transient=''
	if book.track!='' and not book.pins.has(book.track) and not book.places.has(book.track):
		if not markers(live).any(func(m): return m.id==book.track):
			book.track=''
			live.mana_dirty=true
	return book.track

func _spirit_id(live,s:Dictionary) -> String:
	if not is_instance_valid(s.node) or s.node.is_queued_for_deletion() or s.hp<=0 or live.clock>=s.end: return ''
	return 'spirit/'+str(s.node.get_instance_id())

func _position(actor:Dictionary, xyz) -> Vector2:
	if is_instance_valid(actor.get('node')) and not actor.node.is_queued_for_deletion():
		return Vector2(actor.node.position.x,actor.node.position.z)
	if xyz is Array and xyz.size()==3 and _valid(xyz[0]) and _valid(xyz[1]) and _valid(xyz[2]):
		return Vector2(xyz[0],xyz[2])
	return Vector2.INF

func markers(live) -> Array[Dictionary]:
	_read(live)
	var result := fixed.duplicate()
	if 'writs' in live: live.writs.markers(live,result)
	var herd = live.state.get('steeds')
	if herd is Dictionary:
		for key in herd:
			if not key is String or not herd[key] is Dictionary: continue
			var pos:=_position(live.actors.get(key,{}),herd[key].get('feet'))
			if pos.is_finite(): result.append(_row('horse/'+key,'horse',pos,'Stable horse' if key.begins_with('stable/') else 'Trail horse'))
	var bond = live.state.get('wolf_friend')
	if bond is Dictionary and bond.get('source') is String and not bond.source.is_empty():
		var pos:=_position(live.wolf_friend.wolf,bond.get('feet',bond.get('post')))
		if pos.is_finite(): result.append(_row('wolf','wolf',pos,'Ash'))
	for spirit in live.conjure.allies:
		var id:=_spirit_id(live,spirit)
		if id!='': result.append(_row(id,'spirit',_position(spirit,null),spirit.form))
	var anchor:=Home.anchor(live)
	var home:=Vector3(anchor)+Vector3(.5,0,.5) if anchor!=Vector3i.ZERO else Beds._saved(live)
	if home.is_finite(): result.append(_row('home','home',Vector2(home.x,home.z),'Home'))
	return result

func _visit(live,cell:Vector2i,kind:String,q:Vector3,title:String) -> void:
	var id:=kind+'/'+str(cell)
	if book.places.has(id): return
	_store('places',id,kind,Vector2(q.x,q.z),title)
	live.mana_dirty=true # share Living's deferred flush, including on exit
	if live.clock>1 and live.until<=live.clock:
		live.say('Mapped • '+title)
		Audio.emit(live.field,'ui.select',Vector3.INF,.6)

func _mine(live,cell:Vector2i,p:Vector3) -> void:
	var rd = live.world.regions.get(cell)
	if book.places.has('mine/'+str(cell)) or not rd is Dictionary or not rd.get('mine_generated',false): return
	var plan:Dictionary=rd.get('old_mine',{})
	if plan.is_empty() or absf(p.y-plan.mouth.y)>2.6: return
	var base:=Vector3(cell.x*256+.5,0,cell.y*256+.5)
	for run in plan.runs:
		var a:=base+Vector3(run[0])
		var end:Vector3=a+Vector3(run[1])*(run[2]-1)
		var rail:=Geometry3D.get_closest_point_to_segment(p,a,end)
		if p.distance_to(rail)<=3 and live.unobstructed(p+Vector3.UP,rail+Vector3.UP):
			_visit(live,cell,'mine',base+Vector3(plan.mouth),'Abandoned mine')
			return

func tick(live,p:Vector3) -> void:
	if live.clock<next_scan: return
	next_scan=live.clock+.32
	atlas_book.tick(live,p)
	_read(live)
	var cell:=Vector2i(floori(p.x)>>8,floori(p.z)>>8)
	var base:=Vector3(cell.x*256+.5,0,cell.y*256+.5)
	var site:Dictionary=live.sites.get(cell,{})
	if not site.is_empty():
		var at:=base+Vector3(site.center)+Vector3.UP
		var town:bool=site.get('town',false)
		var hamlet:bool=site.get('hamlet',false)
		var distance:=54 if site.get('city',false) else 38 if town else 20
		if absf(p.y-at.y)<16 and p.distance_to(at)<distance:
			var name:='Royal city' if site.get('city',false) else 'Castle town' if site.get('keep',false) else 'Town'
			_visit(live,cell,'town' if town else 'hamlet' if hamlet else 'ruin',at,name if town else 'Hamlet' if hamlet else 'Ruins')
	var plan:Dictionary=live.vaults.plans.get(cell,{})
	if not plan.is_empty():
		var entry:=base+Vector3(plan.entry)
		if (p.distance_to(entry)<15 and absf(p.y-entry.y)<7) or (absf(p.y-plan.boss.y)<4 and Cycle.occupied(plan,p-base)):
			_visit(live,cell,'vault',entry,'Vault %d/5'%plan.tier)
	for key in live.wood_witch.active:
		var hut:Vector3=live.wood_witch.active[key].base
		if p.distance_to(hut)<19: _visit(live,key,'witch',hut,'Briar Witch hut')
	for key in live.wayside_huts.active:
		var lodge:Dictionary=live.wayside_huts.active[key]
		if p.distance_to(lodge.base)<16: _visit(live,key,'wayhouse',lodge.base,lodge.title)
	if 'ports' in live:
		for key in live.ports.active:
			var port:Dictionary=live.ports.active[key]
			if p.distance_to(port.base)<25: _visit(live,key,'port',port.base,port.title)
	_mine(live,cell,p)

func atlas(live) -> Dictionary:
	return atlas_book.atlas(live)
