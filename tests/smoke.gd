extends SceneTree
## Proof the headless test harness works (per AGENTS.md verify loop).

func _initialize() -> void:
	print("SMOKE_OK godot=", Engine.get_version_info().string)
	quit()
