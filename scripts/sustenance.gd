extends RefCounted

const MEALS := {556:12,557:24,558:32,559:8,560:28,561:18}

const POTIONS := [577, 578]
const SWALLOW := .4
const DURATION := .84
var elapsed := 0.0
var bottle := 0
var slot := -1

static func full(live, id: int) -> bool:
	return live.health >= live.max_health if id == 577 else live.mana >= live.max_mana

static func prompt(live, id: int) -> String:
	if live.world._inventory.is_creative(): return "Potions require Survival"
	if full(live, id): return "Health full" if id == 577 else "Mana full"
	var action := "Tap Drink" if live.world.player.touch_mode else OS.get_keycode_string(Bindings.key("eat")) + "  Drink"
	return action + ("  ·  up to 10 HP" if id == 577 else "  ·  up to 50 mana")

func begin(live) -> void:
	var w = live.world
	var inv: PlayerInventory = w._inventory
	var id := inv.selected_id()
	if bottle or id not in POTIONS or w.player.inventory_open or not w.player.captured(): return
	if w.get_tree().paused or not is_instance_valid(w._arm_view) or inv.selected_count() <= 0: return
	if inv.is_creative() or full(live, id):
		live.say(prompt(live, id))
		return
	if live.guarding or w._lmb_held or w._swing.is_swinging() or w._arm_view._eat_left > 0: return
	bottle = id
	slot = inv.selected_index()

func cancel() -> void:
	bottle = 0
	elapsed = 0.0

func advance(live, dt: float) -> void:
	var w = live.world
	var inv: PlayerInventory = w._inventory
	if w._swing.is_swinging() or inv.is_creative() or inv.selected_index() != slot or elapsed + dt >= DURATION:
		cancel()
		return
	var raising := elapsed < SWALLOW
	elapsed += dt
	if not raising: return
	if inv.selected_id() != bottle or live.health <= 0:
		cancel()
		return
	if full(live, bottle):
		live.say(prompt(live, bottle))
		cancel()
		return
	if elapsed < SWALLOW: return
	var slots := inv.snapshot_slots()
	if slots[slot].get("count", 0) <= 0:
		cancel()
		return
	slots[slot].count -= 1
	if slots[slot].count == 0: slots[slot].clear()
	inv.restore_slots(slots)
	if bottle == 577:
		var hp := mini(10, live.max_health - live.health)
		live.health += hp
		live.say("Healing Potion  +%d HP" % hp)
	else:
		var mp := minf(50, live.max_mana - live.mana)
		live.mana += mp
		live.say("Mana Potion  +%s mana" % String.num(mp, 2))
	live.save()
	preload("res://scripts/play_audio.gd").emit(live.field, "potion.drink", Vector3.INF, .1, false, _gulp())

# A pair of short, rising liquid bubbles. Only the committed swallow plays.
static var gulp: AudioStreamWAV
static func _gulp() -> AudioStreamWAV:
	if gulp: return gulp
	gulp = AudioStreamWAV.new()
	gulp.format = AudioStreamWAV.FORMAT_16_BITS
	gulp.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(11026)
	for i in 5513:
		var t := float(i) / gulp.mix_rate
		var hz := 235.0 if t < .11 else 155.0
		if t >= .11: t -= .11
		var phase := TAU * hz * t * (1.0 + 4.0 * t)
		var env := smoothstep(0, .009, t) * (1 - smoothstep(.015, .11, t))
		data.encode_s16(i * 2, int(13000 * env * (sin(phase) + .24 * sin(2 * phase))))
	gulp.data = data
	return gulp

static func eat(live) -> bool:
	var inv:PlayerInventory=live.world._inventory
	if inv.is_creative(): return false
	var id:=inv.selected_id()
	var nutrition:=int(MEALS.get(id,0))
	if id in range(350,359): nutrition=int(Items.prop(id,'food',{}).get('hunger',0))*4
	if nutrition<=0:
		live.say('Select food or a potion on the hotbar')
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