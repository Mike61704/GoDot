extends SceneTree
const Decay=preload('res://scripts/vault_decay.gd')

func _initialize():
	var bare:=0
	var kinds:={}
	for i in 64:
		var batch:=Decay.new()
		batch.rng.seed=i
		batch._web(Vector3.ZERO,Vector3.RIGHT*3)
		var occupied:=batch.colors.has(Color('ba5824').srgb_to_linear())
		if not occupied: bare+=1
		var form=batch.get('weave')
		kinds[form]=true
		if batch.transforms.size()>110:
			print('SILK_OVER_BUDGET ',batch.transforms.size())
			quit(1)
			return
	if bare==0 or bare==64 or kinds.size()<3:
		print('SILK_REPEATED bare=',bare,' forms=',kinds)
		quit(1)
		return
	print('STONE_SILK_OK bare=',bare,' forms=',kinds)
	quit()
