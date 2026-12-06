extends SceneTree
## Vidas: al morir con vidas se vuelve al checkpoint; sin vidas, el stage empieza de nuevo.
## godot --headless --path godot -s ../tests/lives_test.gd

var fails := 0


func check(c: bool, m: String) -> void:
	print("%s %s" % ["PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = root.get_node("Game")
	game.stage_key = ""
	game.goto_level("res://levels/w1_2_zarzas.txt")
	await create_timer(0.6).timeout
	var s = current_scene
	check(s.lives == 3, "empieza con 3 vidas")
	check(not InputMap.has_action("rewind"), "ya no existe la acción de rebobinar")
	var cp := Vector3(9.0, 1.5, 0)
	s._on_checkpoint(cp)
	s.gears = 1
	for i in 3:
		s.player.respawn(Vector3(20.0 + i, 1.5, 0))
		await physics_frame
		s.player.die()
		await create_timer(0.7).timeout
		check(not s.player.is_dead() and s.player.global_position.distance_to(cp) < 0.3, \
			"muerte %d: vuelve al checkpoint sin rebobinar (x %.1f)" % [i + 1, s.player.global_position.x])
		check(s.lives == 2 - i, "quedan %d vidas" % (2 - i))
	check(s.gears == 1 and current_scene == s, "con vidas no se reinicia el stage")
	s.player.die()
	await create_timer(2.2).timeout
	var s2 = current_scene
	check(s2 != s and is_instance_valid(s2), "sin vidas, el stage empieza de nuevo")
	check(s2.lives == 3 and s2.gears == 0, "vuelve con 3 vidas y sin engranajes")
	check(s2.player.global_position.distance_to(s2.level.spawn) < 0.6, "desde el inicio del stage")
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
