extends SceneTree
## Coop · Causalidad: la ruta de la Lía del Pasado jugada en solo (en el Pasado). Sube su escalera,
## baja a plantar la semilla y vuelve a salir hasta lo alto del muro (antes se quedaba encerrada).
## godot --headless --path godot -s ../tests/causa_pasado_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w0_coop_causa.txt"
var fails := 0
var s
var tm


func check(c: bool, m: String) -> void:
	print("%s %s" % ["PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func wait_for(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await physics_frame
		t += 1.0 / 60.0
	return cond.call()


func era(e: int) -> void:
	tm.set_era(e)
	await create_timer(0.1).timeout


func px() -> float:
	return s.player.global_position.x


func feet() -> float:
	return s.player.global_position.y


func release_all() -> void:
	for a in ["move_left", "move_right", "jump", "move_down"]:
		Input.action_release(a)


func hop(x: float, e := -1, delay := 0.15) -> float:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press("jump")
	if absf(x - px()) > 0.2:
		Input.action_press(dir)
	var airborne := false
	var t := 0.0
	var switched := e < 0
	for i in 150:
		await physics_frame
		t += 1.0 / 60.0
		if not switched and t >= delay:
			tm.set_era(e)
			switched = true
		if absf(px() - x) < 0.25:
			Input.action_release(dir)
		if not s.player.is_on_floor():
			airborne = true
		elif airborne and i > 5:
			break
	release_all()
	await create_timer(0.05).timeout
	return feet()


func walk(x: float, seconds := 5.0) -> void:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool: return absf(px() - x) < 0.2, seconds)
	Input.action_release(dir)
	await create_timer(0.05).timeout


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	await era(PAST)


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""
	await load_stage()
	var y := await hop(6.0)
	check(absf(y - 3.5) < 0.1, "sube al primer escalón del Pasado (y %.2f)" % y)
	await walk(8.3)
	await walk(13.0)
	check(absf(px() - 13.0) < 0.3 and feet() < 2.0, "baja hasta la semilla (x %.2f)" % px())
	Input.action_press("move_down")
	await wait_for(func() -> bool: return s.level._seeds[0]["planted"], 1.0)
	Input.action_release("move_down")
	check(s.level._seeds[0]["planted"], "planta la semilla")
	await walk(8.3)
	check(px() < 8.6, "vuelve a la izquierda por el suelo (x %.2f)" % px())
	for st in [[7.0, 3.5], [9.3, 5.5], [11.0, 5.5], [13.5, 7.5], [16.5, 7.5]]:
		y = await hop(st[0])
		check(absf(y - st[1]) < 0.1, "salto a x %.1f (x %.2f, y %.2f; esperado %.1f)" % [st[0], px(), y, st[1]])
	check(s.deaths == 0, "sin muertes")
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
