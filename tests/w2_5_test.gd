extends SceneTree
## Mundo 2 · 5 "Las esclusas": cada esclusa guarda el agua de la época en que se cerró.
## Salidas falsas: sin cerrar no se llega; cerrada en la época equivocada no sirve (y se reabre);
## el túnel ahoga en el Presente y tiene un muro del Pasado; en el Presente la meta tiene pinchos.
## godot --headless --path godot -s ../tests/w2_5_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w2_5_esclusas.txt"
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


func step(x: float, expect: float, label: String, e := -1) -> void:
	var y := await hop(x, e)
	check(absf(y - expect) < 0.12 and s.deaths == 0, "%s (x %.1f, y %.2f; esperado %.1f)" % [label, px(), y, expect])


## Altura de la balsa más cercana a `x`.
func raft_y(x: float) -> float:
	var best := Vector3.INF
	for p in s.level.tide.raft_positions():
		if best == Vector3.INF or absf(p.x - x) < absf(best.x - x):
			best = p
	return best.y


func pull() -> void:
	Input.action_press("move_down")
	await physics_frame
	await physics_frame
	Input.action_release("move_down")
	await create_timer(0.15).timeout


func surf(x: float, e: int) -> float:
	return s.water.surface_at(x, e)


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	check(s.water.locks.size() == 3, "3 esclusas")
	await walk(9.0)
	await create_timer(0.3).timeout
	await swim_to(16.5, 6.5, 3.0)
	var y := await leap(19.5)
	check(y < 9.0, "en el Presente no se llega a la repisa nadando (y %.2f)" % y)
	await load_stage()
	await era(PAST)
	await walk(5.0)
	await pull()
	check(s.water.is_closed(0) and surf(12.0, PRESENT) == 1.0, "cerrada en el Pasado, guarda el agua baja también en el Presente")
	await era(PRESENT)
	await create_timer(0.3).timeout
	check(surf(12.0, PRESENT) == 1.0 and surf(3.0, PRESENT) == 8.0, "fuera de la esclusa el agua sí sube")
	await pull()
	check(not s.water.is_closed(0) and surf(12.0, PRESENT) == 8.0, "la palanca la vuelve a abrir")
	await load_stage()
	await teleport(Vector3(27.0, 1.0, 0), PRESENT)
	check(await swim_to(53.0, 0.6, 7.0) == false and s.deaths == 1, "esclusa abierta: en el Presente el túnel ahoga (%d)" % s.deaths)
	await load_stage()
	await teleport(Vector3(30.0, 0.5, 0), PAST)
	await walk(40.0, 2.0)
	check(px() < 35.7, "en el Pasado el muro del túnel no deja pasar (x %.1f)" % px())
	await load_stage()
	await teleport(Vector3(70.0, 9.6, 0), PAST)
	y = await hop(80.0)
	check(y < 9.0, "desde el bloque de la palanca no se llega a la meta (y %.2f)" % y)
	await load_stage()
	await teleport(Vector3(74.5, 8.5, 0), PRESENT)
	await create_timer(0.3).timeout
	await hop(79.0)
	check(s.deaths == 1, "en el Presente la meta tiene pinchos")
	await load_stage()
	await teleport(Vector3(74.5, 8.5, 0), PRESENT)
	await era(PAST)
	await create_timer(1.5).timeout
	check(absf(raft_y(74.5) - 1.0) < 0.05, "esclusa abierta: en el Pasado la balsa baja al fondo (y %.2f)" % raft_y(74.5))

	# --- Recorrido completo ---
	await load_stage()
	# Sala 1
	await walk(5.0)
	await pull()
	check(s.water.is_closed(0) and surf(12.0, PAST) == 8.0, "cierra la esclusa 1 en el Presente: guarda el agua alta")
	await era(PAST)
	check(surf(3.0, PAST) == 1.0, "fuera, en el Pasado, el agua está baja")
	await walk(8.5)
	await create_timer(0.4).timeout
	check(s.player.in_water(), "en el Pasado se nada en la esclusa")
	await swim_to(10.0, 7.0, 3.0)
	Input.action_press("jump")
	await create_timer(0.9).timeout
	release_all()
	check(s.gears == 1, "engranaje 1 saltando fuera del agua (%d)" % s.gears)
	await swim_to(13.5, 6.8, 3.0)
	y = await leap(15.5)
	check(absf(y - 9.5) < 0.1 and s.deaths == 0, "al escalón del Pasado (y %.2f)" % y)
	await step(19.0, 11.5, "a la repisa")
	# Sala 2: primero el Eco (agua alta), luego cerrar en seco
	await era(PRESENT)
	await walk(25.5, 2.0)
	await create_timer(0.6).timeout
	await swim_to(26.8, 6.5, 3.0)
	y = await leap(29.0)
	check(absf(y - 8.5) < 0.1 and s.deaths == 0, "nada hasta el nicho del Eco (y %.2f)" % y)
	await walk(29.0, 1.0)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco")
	await era(PAST)
	await walk(26.0, 3.0)
	await create_timer(0.6).timeout
	check(absf(feet() - 0.5) < 0.1, "en el Pasado se baja al fondo seco")
	await pull()
	check(s.water.is_closed(1), "cierra la esclusa 2 en el Pasado")
	await era(PRESENT)
	await create_timer(0.4).timeout
	check(not s.player.in_water() and surf(40.0, PRESENT) == 1.0, "en el Presente la esclusa sigue seca")
	await walk(52.0, 8.0)
	check(s.gears == 2 and s.deaths == 0, "cruza el túnel en el Presente: engranaje 2 (%d)" % s.gears)
	await step(53.5, 2.5, "escalón 1 del Presente")
	await step(56.5, 4.5, "escalón 2")
	await step(59.5, 6.5, "escalón 3")
	await step(62.0, 8.5, "repisa de la sala 3")
	# Sala 3
	await step(69.5, 9.5, "bloque de la palanca")
	await pull()
	check(s.water.is_closed(2) and surf(72.0, PAST) == 8.0, "cierra la esclusa 3 con el agua alta")
	await step(74.5, 8.3, "salta a la balsa")
	await era(PAST)
	await create_timer(1.0).timeout
	check(absf(feet() - 8.3) < 0.1 and s.deaths == 0, "en el Pasado la balsa sigue arriba (y %.2f)" % feet())
	await hop(74.5)
	check(s.gears == 3, "engranaje 3 sobre la balsa (%d)" % s.gears)
	await step(79.0, 10.5, "salta a la meta en el Pasado (sin pinchos)")
	await walk(87.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W2-5: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
