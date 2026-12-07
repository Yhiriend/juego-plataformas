extends SceneTree
## Carga cada stage de todos los mundos y comprueba que se construye sin errores
## (3 engranajes y, salvo el jefe, un Eco perdido).
## godot --headless --path godot -s ../tests/world1_load_test.gd

var fails := 0


func check(c: bool, m: String) -> void:
	print("%s %s" % ["PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = root.get_node("Game")
	var stages: Array = []
	for w in game.WORLDS:
		stages.append_array(w["stages"])
	for st in stages:
		var path: String = st["path"]
		var is_boss: bool = game.read_directives(path).get("jefe", "") != ""
		check(game.stage_has_eco(path) != is_boss, "  %s Eco perdido" % ("sin" if is_boss else "con"))
		game.stage_key = path
		game.goto_level(path)
		await create_timer(0.6).timeout
		var s = current_scene
		check(s != null and s.get("player") != null, "carga %s" % path)
		if s.get("level") != null and s.level.get("gears_total") != null and s.get("shadows") == null:
			var d: Dictionary = game.read_directives(path)
			if d.get("jefe", "") == "" and not d.has("siguiente"):
				check(s.level.gears_total == 3, "  3 engranajes (%d)" % s.level.gears_total)
		elif s.get("gears_total") != null:
			check(s.gears_total == 3, "  3 engranajes (%d)" % s.gears_total)
		# Cueva: la entrada lleva a la parte cenital
		var nxt: String = game.read_directives(path).get("siguiente", "")
		if nxt != "":
			check(FileAccess.file_exists(nxt), "  existe %s" % nxt)
			game.goto_level(nxt)
			await create_timer(0.6).timeout
			check(current_scene.get("gears_total") == 3, "  cueva con 3 engranajes (%s)" % str(current_scene.get("gears_total")))
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
