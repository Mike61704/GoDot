extends RefCounted
## Use the character sheet's input, capture, scaling and focus lifecycle.
var source := {}
var selected := ''
var receipt := {}
var note := ''
const Voices=preload('res://scripts/writ_voices.gd')
const Recorded=preload('res://scripts/writ_audio.gd')
var current_line:=''
var heard:={}
var voice:AudioStreamPlayer
var withdrawing := ''
var history := -1
const FILTERS := ['All','Easy','Medium','Hard','Legendary']
var tier := -1
var jump_to_offer := false

func silence():
	current_line=''
	if not is_instance_valid(voice): return
	Recorded.retire(voice)
	voice=null

func audience(sheet,margin:String):
	var live=sheet.live
	if not source.get('royal',false) or not margin.begins_with('King: ') or live.speech.danger or live.clock<live.speech.quiet_until or not live.writs.in_reach(live,source):
		silence()
		return
	if current_line==margin: return
	silence()
	current_line=margin
	if heard.has(margin): return
	heard[margin]=true
	voice=Recorded.speak(sheet,'court','King',margin.trim_prefix('King: '))

func begin(sheet,issuer:Dictionary) -> void:
	source=issuer
	var live=sheet.live
	if not source.get('royal',false) and source.get('channel','board')=='board': note=live.writs.read_post(live,source)

func text(sheet,s:String,x:int,y:int,width:int,px:int,color:Color,height:=0) -> void:
	# Set the wrap constraint before assigning text; an unwrapped Label
	# otherwise retains its old minimum width until the next idle frame.
	sheet.label('',x,y,px,color)
	var l:Label=sheet.card.get_child(-1)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.size.x=width
	l.text=s
	# Keep longer names and terms inside their allotted rows without clipping.
	while height>0 and px>15 and l.get_combined_minimum_size().y>height:
		px-=1
		l.add_theme_font_size_override('font_size',px)

func action(sheet,id:String,title:String,x:int,y:int,width:int,callback:Callable,on:=false) -> void:
	var b:Button=sheet.btn(title,x,y,width,callback,on)
	b.name=id
	b.size.y=54
	b.add_theme_font_size_override('font_size',20)

func filter_offers(sheet,level:int) -> void:
	if tier!=level: sheet.live.Audio.emit(sheet.live.field,'ui.select',Vector3.INF,.5)
	tier=level
	jump_to_offer=true
	turn(sheet,'')
	sheet.focus_button('Offers'+FILTERS[tier+1])

func filters(sheet) -> void:
	for i in FILTERS.size():
		var title:String=FILTERS[i]
		var x:=359+133*i
		var on:=tier==i-1
		action(sheet,'Offers'+title,title,x,92,125,filter_offers.bind(sheet,i-1),on)
		if on: sheet.box(x+4,142,117,4,'ebc582')

func focus(sheet) -> void:
	for id in ['Keep','Accept','Deliver','EquipPrize','Exile','Rose','Track','Next','BackToJobs','Court','Offers'+FILTERS[tier+1],'Chronicle','Journal']:
		if sheet.card.has_node(id):
			var primary:Button=sheet.card.get_node(id)
			if sheet.card.has_node('OffersAll') and not id.begins_with('Offers'):
				# The main action isn't directly below every difficulty button.
				for title in FILTERS:
					var button:Button=sheet.card.get_node('Offers'+title)
					button.focus_neighbor_bottom=button.get_path_to(primary)
				primary.focus_neighbor_top=primary.get_path_to(sheet.card.get_node('Offers'+FILTERS[tier+1]))
			primary.grab_focus()
			return

func find_court(sheet) -> void:
	var live=sheet.live
	var stop:bool=live.wayfinder.tracked(live)==live.writs.COURT
	if live.wayfinder.track(live,'' if stop else live.writs.COURT):
		note='Compass cleared.' if stop else 'Follow the compass to court. Map  ›  Find writ.'
		live.Audio.emit(live.field,'ui.select',Vector3.INF,.5)
	else: note='Could not save tracking.'
	withdrawing=''
	sheet.paint()
	sheet.focus_button('Court')

func turn(sheet,id:String) -> void:
	withdrawing=''
	selected=id
	note=''
	receipt={}
	sheet.paint()
	focus(sheet)

func commit(sheet,q:Dictionary,command:String) -> void:
	var live=sheet.live
	selected=q.id
	var confirmed:bool=withdrawing==q.id
	withdrawing=''
	match command:
		'Rose','Reed','Star': note=live.writs.Bowl.choose(live,source,q,command)
		'Exile','Service': note=live.writs.judge(live,source,q,command)
		'Redirect':
			if is_same(live.writs.active(live).get(q.id),q) and live.writs.field.pending(q):
				note=live.writs.field.Vault.redirect(live,q)
		'Abandon':
			withdrawing=q.id
			note='Lose field progress? Restart at the issuer only while still offered.'
		'Confirm':
			if confirmed: note=live.writs.abandon(live,q)
		'Keep': note='Writ kept.'
		'Accept': note=live.writs.accept(live,source,q)
		'Deliver':
			note=live.writs.deliver(live,source,q)
			if note.begins_with('Received '): receipt=q
		'Track':
			var target:String='' if live.wayfinder.tracked(live)=='writ/'+q.id else 'writ/'+q.id
			note='Compass updated.' if live.wayfinder.track(live,target) else 'Could not save tracking.'
	sheet.paint()
	focus(sheet)

func equip_prize(sheet,id:int) -> void:
	if sheet.inv.is_creative() or not sheet.inv.has(id): return
	sheet.slot=sheet.inv.gear_slot(id)
	sheet.page='Equipment'
	sheet.equip(id)

func recall(sheet,index:int) -> void:
	history=index
	withdrawing=''
	sheet.paint()
	focus(sheet)

func category(live,id:String,kind:String,q:Dictionary={}) -> String:
	var service=live.writs
	if kind in service.ROYAL: return 'Crown   •   Chapter %d of %d'%[service.ROYAL.find(kind)+1,service.ROYAL.size()]
	var district:String=service.Letters.district(live.gen._seed,id.get_slice('/',1)+'/')
	var result:='%s   •   Week %d'%[district,int(id.get_slice('/',2))+1]
	# Legacy tiers describe vaults. Only new receipts can recover difficulty
	# from the catalogue once the accepted job itself is gone.
	var level:=-1
	if q.has('channel'):
		level=int(q.tier)
		result+='   •   '+q.channel.capitalize()
	elif q.is_empty() and id.begins_with('job/'): level=int(service.BOOK[kind].get('tier',-1))
	if level>=0 and level<4: result+='   •   '+FILTERS[level+1]
	return result

# Only read existing settlement receipts. Never reconstruct a payable job.
func chronicle(sheet,done:Dictionary) -> void:
	var live=sheet.live
	var service=live.writs
	var ids:=done.keys().filter(func(k): return k is String and service.BOOK.has(done[k]))
	ids.sort_custom(func(a,b):
		var left:int=service.ROYAL.find(done[a])
		var right:int=service.ROYAL.find(done[b])
		if left!=right: return left>right
		return int(a.get_slice('/',2))>int(b.get_slice('/',2)))
	action(sheet,'BackToJobs','Back to journal',41,412,262,recall.bind(sheet,-1))
	if ids.is_empty(): return
	history=posmod(history,ids.size())
	var id:String=ids[history]
	var key:String=done[id]
	var entry:Dictionary=service.Letters.read_letter(live,key,id)
	sheet.label('CHRONICLE',42,114,23,sheet.GOLD)
	sheet.label('%d settled'%ids.size(),42,158,20,sheet.IVORY)
	text(sheet,'The King’s orders, then local work. Newest first in each.',42,205,260,19,sheet.SOFT)
	if id.begins_with('job/') and entry.has('issuer'):
		text(sheet,entry.issuer,42,308,260,19,sheet.GOLD)
	sheet.label(category(live,id,key),359,107,19,sheet.SOFT)
	text(sheet,entry.title,357,145,662,30,sheet.GOLD,48)
	sheet.box(358,195,657,2,'745e41')
	text(sheet,entry.story,359,215,657,21,sheet.IVORY)
	text(sheet,entry.ending,359,331,657,21,sheet.GOLD)
	if key=='assize': text(sheet,service.VERDICTS.get(live.state.get('verdict',''),''),359,435,657,21,sheet.IVORY)
	var prize:String='    •    '+Items.item_name(entry.item) if entry.has('item') else ''
	text(sheet,'Paid    /    %d gold    •    %d XP'%[entry.gold,entry.xp]+prize,359,550,657,20,sheet.SOFT)
	sheet.label('Page %d of %d'%[history+1,ids.size()],43,480,18,sheet.SOFT)
	if ids.size()>1:
		action(sheet,'Previous','Previous',40,528,128,recall.bind(sheet,posmod(history-1,ids.size())))
		action(sheet,'Next','Next',181,528,122,recall.bind(sheet,history+1))

func paint(sheet) -> void:
	var live=sheet.live
	var service=live.writs
	var jobs:Dictionary=service.active(live)
	sheet.box(23,96,302,511,'193039')
	var done=live.state.get('writ_done',{})
	if done is Dictionary and not done.is_empty():
		if history>=0:
			silence()
			chronicle(sheet,done)
			return
		action(sheet,'Chronicle','Chronicle',41,412,262,recall.bind(sheet,0))
	var tracking:String=live.wayfinder.tracked(live)
	if selected=='' and source.is_empty() and tracking.begins_with('writ/'): selected=tracking.trim_prefix('writ/')
	var royal:bool=source.get('royal',false)
	var browsing:=not source.is_empty() and not royal
	var offers:=[]
	if royal:
		var order:Dictionary=service.offer(live,source)
		if not order.is_empty(): offers.append(order)
	elif browsing:
		offers=service.offers(live,source,tier)
		filters(sheet)
	var pages:=[]
	var unfinished:=[]
	if not receipt.is_empty(): pages.append(receipt)
	for job in jobs.values():
		if not service.valid(job) or not service.matches(source,job): continue
		if service.field.pending(job) or service.needs_contact(job): unfinished.append(job)
		else: pages.append(job)
	pages.append_array(offers)
	pages.append_array(unfinished)
	# The King still speaks his epilogue even if a village job remains open.
	for job in jobs.values():
		if not service.valid(job) or service.matches(source,job): continue
		if royal and pages.is_empty() and job.kind not in service.ROYAL: continue
		pages.append(job)
	# A difficulty choice opens the first matching offer, not an unrelated job.
	# Default entry still puts local turn-ins before fresh offers.
	if jump_to_offer and not offers.is_empty(): selected=offers.front().id
	jump_to_offer=false
	var at:=0
	for i in pages.size():
		if pages[i].id==selected: at=i
	var heading:='FIELD JOURNAL'
	if royal: heading='ROYAL AUDIENCE'
	elif browsing:
		heading={'guild':'GUILD CONTRACTS','shop':'SHOP REQUESTS','resident':'LOCAL REQUESTS'}.get(source.get('channel'),'NOTICE BOARD')
	var next_day:int=service.week(live.world._day)*7+8
	var guide_to_court:bool=source.is_empty() and not service.court_marker(live).is_empty()
	sheet.label(heading,42,114,23,sheet.GOLD)
	if browsing:
		var count:='%d offer%s'%[offers.size(),'' if offers.size()==1 else 's']
		sheet.label('%s    /    %d active'%[count,jobs.size()],42,153,20,sheet.IVORY)
		var subhead:String=source.get('issuer','Next week: day %d'%next_day)
		text(sheet,subhead,42,187,263,19,sheet.SOFT,60)
		sheet.box(42,248,262,2,'375158')
	else:
		sheet.label('%d active    /    Day %d'%[jobs.size(),live.world._day],42,158,20,sheet.IVORY)
		var schedule:='New notices: day %d'%next_day
		if not guide_to_court: schedule+='\nAccepted work stays.'
		text(sheet,schedule,42,191,263,19,sheet.SOFT)
	var access:String='Hero' if live.world.player.touch_mode else sheet.PanelTheme.shortcut('character','Character')
	if guide_to_court:
		var guiding:bool=tracking==service.COURT
		action(sheet,'Court','Untrack court' if guiding else 'Track royal court',41,348,262,find_court.bind(sheet),guiding)
	if pages.is_empty():
		silence()
		if browsing:
			var title:String='No open offers' if tier<0 else 'No '+FILTERS[tier+1]+' offers'
			sheet.label(title,359,189,30,sheet.GOLD)
			text(sheet,'Choose All to check other difficulties.' if tier>=0 else 'Check another issuer or return next week.',359,245,650,21,sheet.IVORY)
			text(sheet,note,359,543,662,19,sheet.GOLD)
			return
		var farewell:=access+'  ›  Journal'
		if royal and service.paid(live,'royal/assize'):
			farewell='King: '+('Vale takes the wet watch now.' if live.state.get('verdict')=='Service' else 'I still set a place for Vale.')+' Come sit with me, Keeper.'
		text(sheet,farewell,42,263,258,19,sheet.IVORY)
		sheet.label('The King’s Writ',362,147,34,sheet.GOLD)
		var message:='Seek the crowned King in a castle hall or courtyard. Visit the market or watch post for village work.'
		if royal:
			if service.paid(live,'royal/assize'):
				message=service.BOOK.assize.ending+'\n\n'+service.VERDICTS.get(live.state.get('verdict',''),'')+'\n\nThe village boards still need you.'
			elif service.paid(live,'royal/fires'):
				message='No safe route here. Seek the King at another keep.'
			else:
				message='The watch has no safe route here. Try another keep, or return when nearby vaults have reopened.'
			if service.paid(live,'royal/sealbreak') and not service.paid(live,'royal/toll'):
				message='No intact bell passage has been found here. Seek an audience at another keep.'
		elif service.paid(live,'royal/assize'): message='The watch calls you Keeper of the Beacons. Look to the village boards for new work.'
		elif guide_to_court: message+='\n\nStarter gate   •   X 139   Z 132\nMarket board   •   X 133   Z 89'
		text(sheet,message,363,225,627,23,sheet.IVORY)
		text(sheet,note,359,543,662,19,sheet.GOLD)
		return
	var q:Dictionary=pages[at]
	var entry:Dictionary=service.Letters.read_letter(live,q.kind,q.id,q.get('thread'))
	var pending:=q in offers
	var finished:=q==receipt
	var tracked:bool=tracking=='writ/'+q.id
	var status:='SETTLED' if finished else ('OFFER' if pending else ('TRACKING' if tracked else 'ACTIVE'))
	sheet.label('%s     /     %s'%[status,category(live,q.id,q.kind,q)],359,151 if browsing else 102,18,sheet.SOFT)
	var issuer:='King' if q.kind in service.ROYAL else 'Notice board'
	var home:Vector3=service.point(q.origin)
	if service.ward_request(q) and not service.field.pending(q): home=service.destination(q,live)
	var coords:='X %d    Z %d'%[floori(home.x),floori(home.z)]
	if q.has('channel'):
		var place:=('Paid' if finished else 'Turn in')+'   /   '+coords
		if source.get('issuer')!=q.issuer: place+='\n'+q.issuer
		text(sheet,place,42,223 if guide_to_court else 255,260,18,sheet.GOLD,88)
	else:
		text(sheet,issuer+'   /   Turn in\n'+coords,42,258,260,19,sheet.GOLD)
	var hint_text:=access+'  ›  Journal\n'+('Map  ›  Find writ' if tracked else 'Track for compass & map')
	if pending: hint_text=access+'  ›  Journal\nAccept to start tracking'
	if finished: hint_text='Read again in Chronicle.'
	var margin:=Voices.margin(live,q,pending,finished,note) if not q.has('channel') and service.matches(source,q) else ''
	audience(sheet,margin)
	if margin!='': hint_text=margin
	if guide_to_court: hint_text='Map  ›  Find writ' if tracked or tracking==service.COURT else 'Track for compass & map'
	text(sheet,hint_text,42,346 if q.has('channel') and not guide_to_court else 317,263,17,sheet.IVORY)
	text(sheet,entry.title,357,179 if browsing else 132,662,30,sheet.GOLD,43)
	sheet.box(358,222 if browsing else 179,657,2,'745e41')
	var story:String=entry.ending if finished else entry.story
	if finished and q.kind=='assize': story=service.VERDICTS[q.verdict]
	var field:bool=service.awaiting_seal(q) or service.needs_contact(q)
	if not pending and not finished:
		if q.kind=='bowl': story=service.Bowl.clue(q)
		elif not field: story=entry.get('clue',entry.story)
	if service.field.pending(q):
		field=true
		if not pending: story=service.field.clue(q)
	text(sheet,story,359,229 if browsing else 191,660,19 if browsing else 21,sheet.IVORY,88 if browsing else 104)
	if not finished:
		text(sheet,service.objective(q,live),359,319 if browsing else 297,655,21 if browsing else 23,sheet.GOLD,32 if browsing else 37)
		sheet.label(service.where(service.destination(q,live)),359,352 if browsing else 335,20,sheet.IVORY)
		var needs:=PackedStringArray()
		for need in entry.needs:
			needs.append('%s   %d / %d'%[Items.item_name(need[0]).capitalize(),sheet.inv.count_of(need[0]),need[1]])
		if not needs.is_empty(): text(sheet,'Pack:    '+'      '.join(needs),359,383 if browsing else 375,666,20,sheet.IVORY,37)
		elif q.has('field'):
			var steps:int=service.field.END[q.field]
			var guide:='Follow the compass' if tracked else 'Track for directions'
			if pending: guide='Accept to begin'
			text(sheet,'Fieldwork   %d / %d    •    %s'%[q.stage,steps,'Proof secured' if not field else guide],359,383 if browsing else 375,666,20,sheet.IVORY,37)
	var pay:='%d gold    •    %d XP'%[entry.gold,entry.xp]
	if entry.has('item'):
		var id:int=entry.item
		var stats:String=sheet.prize_stats(id)
		var icon:=TextureRect.new()
		icon.name='Prize'
		icon.texture=Items.icon(id)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.position=Vector2(360,412)
		icon.size=Vector2(52,52)
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		sheet.card.add_child(icon)
		text(sheet,Items.item_name(id)+'   /   '+stats,425,424,396,19,sheet.GOLD)
		if finished:
			var slot:String=sheet.inv.gear_slot(id)
			var title:String=sheet.LABELS[sheet.P.SLOTS.find(slot)]
			var hint:='Equipment  ›  '+title
			var old:int=sheet.inv.equipped.get(slot,0)
			if old==id:
				hint+='    •    Already equipped'
			elif sheet.inv.has(id) and not sheet.inv.is_creative():
				hint+='    •    '+('Replaces '+Items.item_name(old) if old else 'Slot empty')
				# Away from Turn in, so double clicks never swap out a weapon.
				action(sheet,'EquipPrize','Equip now',359,476,208,equip_prize.bind(sheet,id),true)
			if slot=='weapon': hint+='\nOnce equipped, choose Draw or select an empty hotbar slot.'
			text(sheet,hint,359,322 if browsing else 314,650,21,sheet.IVORY,88)
		else: text(sheet,pay,831,424,205,19,sheet.IVORY)
	elif not finished:
		if q.has('channel'): pay='Reward    /    '+pay
		text(sheet,pay,359,424,660,21,sheet.GOLD)
	if finished and q.kind=='assize':
		text(sheet,entry.ending,359,314,650,21,sheet.GOLD)
	elif q.kind=='bowl' and q.stage==2 and service.matches(source,q):
		for i in 3:
			var rim:String=service.Bowl.RIMS[i]
			action(sheet,rim,rim,359+221*i,476,205,commit.bind(sheet,q,rim))
	elif q.kind=='assize' and not field and service.matches(source,q):
		for i in 2:
			var choice:String=['Exile','Service'][i]
			action(sheet,choice,choice,359+225*i,476,205,commit.bind(sheet,q,choice),q.get('verdict')==choice)
		if q.has('verdict'): action(sheet,'Deliver','Turn in',810,476,195,commit.bind(sheet,q,'Deliver'),true)
	elif pending:
		action(sheet,'Accept','Accept',359,476,208,commit.bind(sheet,q,'Accept'),true)
		if browsing:
			# A large deck must not put a turn-in a dozen page flips away.
			for job in pages:
				if jobs.has(job.id):
					action(sheet,'ActiveJobs','Active jobs',810,476,195,turn.bind(sheet,job.id))
					break
	elif withdrawing==q.id and not finished:
		action(sheet,'Keep','Keep writ',359,476,205,commit.bind(sheet,q,'Keep'),true)
		action(sheet,'Confirm','Confirm loss',585,476,208,commit.bind(sheet,q,'Confirm'))
	elif not finished:
		action(sheet,'Track','Stop tracking' if tracked else 'Track',359,476,205,commit.bind(sheet,q,'Track'),tracked)
		if service.matches(source,q) and not field:
			action(sheet,'Deliver','Turn in',585,476,208,commit.bind(sheet,q,'Deliver'),true)
		elif service.field.pending(q) or service.needs_contact(q):
			if q.get('field')=='vault': action(sheet,'Redirect','Another vault',585,476,208,commit.bind(sheet,q,'Redirect'))
			action(sheet,'Abandon','Abandon',810,476,195,commit.bind(sheet,q,'Abandon'))
	text(sheet,note,359,543,662,19,sheet.GOLD)
	sheet.label('Page %d of %d'%[at+1,pages.size()],43,480,18,sheet.SOFT)
	if pages.size()>1:
		action(sheet,'Previous','Previous',40,528,128,turn.bind(sheet,pages[posmod(at-1,pages.size())].id))
		action(sheet,'Next','Next',181,528,122,turn.bind(sheet,pages[(at+1)%pages.size()].id))
