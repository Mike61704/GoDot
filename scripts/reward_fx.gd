extends Sprite3D
## Cosmetic only. LivingWorld credits and saves XP before these arrive.
const Audio = preload('res://scripts/play_audio.gd')
const LIMIT := 24
static var glow:Texture2D
var player:Node3D
var start:Vector3
var scatter:Vector3
var age := 0.0
var lead := false

static func burst(host:Node3D, target:Node3D, origin:Vector3, count:int) -> void:
	if not is_instance_valid(target) or not host.is_inside_tree(): return
	var room := LIMIT - host.get_tree().get_node_count_in_group('reward_orb')
	for i in mini(count,room):
		var orb := new()
		orb.player = target
		orb.start = origin + Vector3.UP*.85
		orb.position = orb.start
		orb.scatter = Vector3(.48, -.22, .29).rotated(Vector3.UP,TAU*i/count)
		orb.age = -.055*i
		orb.lead = i == 0
		host.add_child(orb)
		orb.add_to_group('reward_orb')

func _ready() -> void:
	if not glow:
		# Stepped pearl core and soft halo, even without post-process bloom.
		var image := Image.create(48,48,false,Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var p := Vector2(x-23.5,y-23.5)
				var r := p.length()/24.0
				var c := Color(.15,1,.62,.62*pow(maxf(0,1-r),2))
				var facet := (p/3).round().length()
				if facet <= 3: c = Color('0cb999')
				if facet <= 2.3: c = Color('83ff97')
				if (p/3).round().distance_to(Vector2(-.5,-.5)) < 1.6: c = Color('ffffc1')
				image.set_pixel(x,y,c)
		glow = ImageTexture.create_from_image(image)
	texture = glow
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	modulate = Color(1.35,1.65,1.4)
	pixel_size = .009

func _process(delta:float) -> void:
	age += delta
	if not is_instance_valid(player) or not player.is_inside_tree():
		queue_free()
		return
	if age >= 1.22:
		if lead: Audio.pickup(get_parent(),true)
		queue_free()
		return
	var drop := clampf(age/.41,0,1)
	var fly := smoothstep(.76,1.22,age)
	position = start + scatter*drop
	position.y += .42*sin(PI*drop) + .085*sin(maxf(0,age-.41)*TAU*2.6)
	position = position.lerp(get_parent().to_local(player.global_position)+Vector3.UP*.45,fly)
	position.y += .31*sin(PI*fly)
	pixel_size = .009 * smoothstep(-.02,.09,age) * (1.0-.9*fly)
