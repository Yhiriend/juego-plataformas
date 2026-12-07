extends SceneTree
## Mundo 2 · 1 "La marea": el agua según la época. Nada, bucea y salta fuera del agua con los
## controles reales (mantener salto = subir, abajo = bucear). Comprueba también las salidas falsas:
## en el Pasado no se llega a la repisa, en el túnel del Presente te ahogas, en el Pasado la poza de
## pinchos es un foso, y el muro hundido no se salta por encima.
## godot --headless --path godot -s ../tests/w2_1_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w2_1_marea.txt"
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


## Nada hasta (x, pies y) con los controles: mantener salto sube, abajo bucea.
func swim_to(x: float, y: float, seconds := 4.0) -> bool:
	var t := 0.0
	while t < seconds:
		var dx := x - px()
		var dy := y - feet()
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(dx) > 0.15:
			Input.action_press("move_right" if dx > 0.0 else "move_left")
		Input.action_release("jump")
		Input.action_release("move_down")
		if dy > 0.25:
			Input.action_press("jump")
		elif dy < -0.25:
			Input.action_press("move_down")
		if absf(dx) < 0.2 and absf(dy) < 0.35:
			release_all()
			return true
		await physics_frame
		t += 1.0 / 60.0
	release_all()
	return false


## Desde el agua: sube manteniendo salto y sale de un salto hacia `x`; cambia a `e` tras `delay`
## (contado desde que deja el agua). Termina al aterrizar.
func leap(x: float, e := -1, delay := 0.3) -> float:
	Input.action_press("jump")
	var t := -1.0
	for i in 400:
		await physics_frame
		var dx := x - px()
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(dx) > 0.2:
			Input.action_press("move_right" if dx > 0.0 else "move_left")
		if t < 0.0 and not s.player.in_water():
			t = 0.0
		if t >= 0.0:
			t += 1.0 / 60.0
			if e >= 0 and t >= delay:
				tm.set_era(e)
				e = -1
			if s.player.is_on_floor() and t > 0.1:
				break
	release_all()
	await create_timer(0.1).timeout
	return feet()


func teleport(p: Vector3, e: int) -> void:
	tm.set_era(e)
	s.player.global_position = p
	s.player.velocity = Vector3.ZERO
	await create_timer(0.2).timeout


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	s.player.died.connect(func() -> void:
		print("  · muere en x %.2f y %.2f (%s)" % [px(), feet(), "Pasado" if tm.era == PAST else "Presente"]))
	await era(PRESENT)


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	check(s.water != null and s.player.water_levels == [8.0, 1.0], "agua: 8 en el Presente, 1 en el Pasado")
	await teleport(Vector3(12, 0.5, 0), PAST)
	check(not s.player.in_water(), "en el Pasado el fondo está seco")
	await walk(19.5)
	var y := await hop(22.0)
	check(y < 2.0, "en el Pasado no se llega a la repisa (y %.2f)" % y)
	await era(PRESENT)
	check(s.player.in_water() and s.player.head_under(), "en el Presente el fondo está bajo el agua")
	await load_stage()
	await teleport(Vector3(33, 0.5, 0), PRESENT)
	check(await swim_to(60.0, 0.6, 9.0) == false and s.deaths == 1, "en el túnel del Presente te ahogas (%d)" % s.deaths)
	await load_stage()
	await teleport(Vector3(75, 9.5, 0), PAST)
	await walk(80.0, 2.0)
	check(await wait_for(func() -> bool: return s.deaths == 1, 2.0), "en el Pasado la poza es un foso de pinchos")
	await load_stage()
	await teleport(Vector3(79, 7.0, 0), PRESENT)
	Input.action_press("move_right")
	Input.action_press("jump")
	await create_timer(2.5).timeout
	release_all()
	check(px() < 81.6, "el muro hundido no se salta por encima (x %.1f)" % px())

	# --- Recorrido completo ---
	await load_stage()
	await walk(9.5)
	await create_timer(0.3).timeout
	check(s.player.in_water(), "cae al agua desde el muelle")
	check(await swim_to(14.0, 0.6, 4.0) and s.gears == 1, "bucea hasta el engranaje 1 (%d)" % s.gears)
	await swim_to(15.0, 4.0, 3.0)
	y = await leap(15.6, PAST, 0.3)
	check(absf(y - 9.5) < 0.1 and s.deaths == 0, "salta del agua y cambia al Pasado en lo alto: repisa del Eco (y %.2f)" % y)
	await walk(16.0)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco")
	await walk(17.5, 2.0)   # cae al fondo seco
	await create_timer(0.8).timeout
	await era(PRESENT)
	check(s.player.head_under(), "al volver al Presente, bajo el agua")
	await swim_to(19.8, 6.5, 3.0)
	y = await leap(22.0)
	check(absf(y - 9.5) < 0.1 and s.deaths == 0, "nada hasta la repisa (y %.2f)" % y)
	# Sala 2 · el túnel, en el Pasado
	await walk(29.5)
	await create_timer(0.4).timeout
	await era(PAST)
	await create_timer(0.8).timeout
	check(absf(feet() - 0.5) < 0.1, "en el Pasado el pozo está seco")
	await walk(46.5)
	await hop(46.5)
	check(s.gears == 2, "engranaje 2 en el hueco del techo (%d)" % s.gears)
	await walk(65.0)
	await era(PRESENT)
	await swim_to(68.5, 6.5, 4.0)
	y = await leap(71.5)
	check(absf(y - 9.5) < 0.1 and s.deaths == 0, "en el Presente el agua sube por el pozo (y %.2f)" % y)
	# Sala 3 · la poza de pinchos y el muro hundido
	await walk(77.5)
	await create_timer(0.3).timeout
	check(await swim_to(80.5, 2.6, 3.0), "bucea antes del muro")
	await swim_to(85.0, 2.6, 3.0)   # pegada al fondo del muro, por encima de los pinchos
	await swim_to(85.0, 1.6, 1.5)
	check(s.gears == 3 and s.deaths == 0, "engranaje 3 junto a los pinchos (%d)" % s.gears)
	await swim_to(87.5, 6.5, 3.0)
	y = await leap(91.0)
	check(absf(y - 9.5) < 0.1 and s.deaths == 0, "sale a la repisa de la meta (y %.2f)" % y)
	await walk(92.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W2-1: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
