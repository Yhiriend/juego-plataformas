extends SceneTree
## Recorre la escalada "El roble hueco" con saltos reales: épocas, palanca + ascensor, semilla + árbol.
## godot --headless --path godot -s ../tests/climb_test.gd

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


## Salta hacia `x` (opcional: cambia a `era` en el aire) y devuelve la altura de los pies al aterrizar.
func hop(x: float, era := -1) -> float:
	var dir := "move_right" if x > s.player.global_position.x else "move_left"
	Input.action_press("jump")
	Input.action_press(dir)
	var airborne := false
	for i in 150:
		await physics_frame
		if absf(s.player.global_position.x - x) < 0.25:
			Input.action_release(dir)
		if not s.player.is_on_floor():
			if not airborne and era >= 0:
				tm.set_era(era)
			airborne = true
		elif airborne and i > 5:
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await create_timer(0.15).timeout
	return s.player.global_position.y


func walk(x: float) -> void:
	var dir := "move_right" if x > s.player.global_position.x else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool: return absf(s.player.global_position.x - x) < 0.2, 3.0)
	Input.action_release(dir)
	await create_timer(0.2).timeout


func step(x: float, expect: float, label: String, era := -1) -> void:
	var y := await hop(x, era)
	check(absf(y - expect) < 0.12 and not s.player.is_dead(), "%s (x %.1f, y %.2f; esperado %.1f)" % [label, s.player.global_position.x, y, expect])


func _run() -> void:
	var game = root.get_node("Game")
	tm = root.get_node("TimeManager")
	game.stage_key = ""
	game.goto_level("res://levels/w1_3_roble.txt")
	await create_timer(0.6).timeout
	s = current_scene
	var floor_y := 1.5
	# Tramo 1: épocas alternas
	tm.set_era(1)
	await walk(4.4)
	await step(7.0, floor_y + 2, "escalón del Pasado")
	await walk(8.1)
	await step(12.0, floor_y + 4, "escalón del Presente (cambio en el aire)", 0)
	await walk(13.1)
	await step(15.5, floor_y + 6, "rellano de la palanca")
	# Palanca + ascensor
	await walk(20.0)
	check(not s.level.lever_on[0], "palanca apagada al principio")
	Input.action_press("move_down")
	await physics_frame
	await physics_frame
	Input.action_release("move_down")
	check(s.level.lever_on[0], "la palanca se mueve pulsando abajo")
	await walk(23.0)
	check(await wait_for(func() -> bool: return s.player.global_position.y > floor_y + 10.9, 5.0), "el ascensor la sube (y %.2f)" % s.player.global_position.y)
	await create_timer(0.3).timeout
	# Tramo 2
	await walk(21.9)
	await step(18.0, floor_y + 13, "repisa 1 del tramo 2")
	await walk(17.0)
	await step(13.0, floor_y + 15, "repisa 2 del tramo 2")
	await walk(12.0)
	await step(7.0, floor_y + 17, "rellano de la semilla")
	await walk(5.0)
	tm.set_era(1)
	await create_timer(0.1).timeout
	Input.action_press("move_down")
	await wait_for(func() -> bool: return s.level._seeds[0]["planted"], 1.0)
	Input.action_release("move_down")
	check(s.level._seeds[0]["planted"], "planta la semilla")
	tm.set_era(0)
	await create_timer(0.8).timeout
	await walk(3.2)
	await step(1.6, floor_y + 19, "copa 1")
	await walk(2.2)
	await step(5.5, floor_y + 21, "copa 2")
	await walk(6.2)
	await step(9.5, floor_y + 23, "copa 3")
	await walk(10.2)
	await step(14.0, floor_y + 25, "repisa de la meta")
	await walk(22.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.gears >= 1, "recoge engranajes por el camino (%d/3)" % s.gears)
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
