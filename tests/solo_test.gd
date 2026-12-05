extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var fails := 0
	for path in ["res://levels/w0_prototipo.txt", "res://levels/w0_ecos.txt", "res://levels/w0_sombra_entrada.txt", "res://levels/w0_sombra.txt"]:
		root.get_node("Game").goto_level(path)
		for i in 60: await physics_frame
		var s = current_scene
		var ok: bool = s != null and s.get("player") != null and not root.get_node("Net").is_coop()
		if ok and s.get("coop") != null:
			ok = not s.coop
		print(("PASS " if ok else "FAIL ") + path)
		if not ok: fails += 1
	# Engranaje en solo: teletransporta al primero del stage de ecos
	root.get_node("Game").goto_level("res://levels/w0_ecos.txt")
	for i in 10: await physics_frame
	var s = current_scene
	var g = s.level._gears[0]["holder"].global_position
	s.player.global_position = g - Vector3(0, 0.5, 0)
	for i in 10: await physics_frame
	print(("PASS" if s.gears == 1 else "FAIL") + " engranaje en solo (%d)" % s.gears)
	quit()
