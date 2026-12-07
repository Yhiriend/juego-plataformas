extends SceneTree
## Torre · T9 "El último engranaje": el Bromista en serio. Recorre el puente de mentira, deja caer el
## bloque sobre el botón pasando por debajo en el Pasado, y sube tras la meta que huye.
## Salidas falsas: el suelo falso no aguanta, bajo el bloque en el Presente las zarzas matan, quieto
## bajo el bloque te aplasta, pisar tú el botón no basta, y sin descubrir el bloque escondido no se sube.
## godot --headless --path godot -s ../tests/t9_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/t9_ultimo.txt"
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
	Input.action_release(dir)
	Input.action_release("jump")
	await create_timer(0.08).timeout
	return feet()


func step(x: float, expect: float, label: String, e := -1) -> void:
	var y := await hop(x, e)
	check(absf(y - expect) < 0.12 and s.deaths == 0, "%s (x %.1f, y %.2f; esperado %.1f)" % [label, px(), y, expect])


func walk(x: float, seconds := 4.0) -> void:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool: return absf(px() - x) < 0.2, seconds)
	Input.action_release(dir)
	await create_timer(0.05).timeout


## Corre hacia la derecha sin soltar; `marks` = [[x, época], ...] cambia de época al pasar cada x.
func dash(to: float, marks: Array, seconds := 3.0) -> void:
	Input.action_press("move_right")
	var i := 0
	var t := 0.0
	while t < seconds and px() < to:
		while i < marks.size() and px() >= marks[i][0]:
			tm.set_era(marks[i][1])
			i += 1
		await physics_frame
		t += 1.0 / 60.0
	Input.action_release("move_right")
	await create_timer(0.05).timeout


func teleport(p: Vector3, e: int) -> void:
	tm.set_era(e)
	s.player.global_position = p
	s.player.velocity = Vector3.ZERO
	await create_timer(0.3).timeout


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
	await walk(10.0, 1.5)
	await create_timer(0.8).timeout
	check(s.deaths == 1, "el suelo falso (que en el Presente parece de verdad) no aguanta")
	await load_stage()
	await teleport(Vector3(41.0, 2.5, 0), PRESENT)
	await walk(43.0, 1.0)
	check(s.deaths == 1, "en el Presente, bajo el bloque, las zarzas matan")
	await load_stage()
	await teleport(Vector3(44.0, 2.5, 0), PAST)
	await create_timer(1.5).timeout
	check(s.deaths == 1, "quieto bajo el bloque, te aplasta")
	check(s.level._plate_on(0), "el bloque caído pisa el botón q")
	await load_stage()
	await teleport(Vector3(44.0, 2.5, 0), PAST)
	s.level.traps._drops[0]["state"] = "landed"   # (sin bloque: solo tu peso)
	check(s.level._plate_on(0), "pisando tú el botón se abre Q")
	Input.action_press("move_right")
	await create_timer(0.8).timeout
	Input.action_release("move_right")
	check(px() < 51.8, "pero se cierra antes de llegar (x %.1f)" % px())
	await load_stage()
	await teleport(Vector3(61.0, 2.5, 0), PAST)
	await hop(59.5)
	var y := await hop(62.0)
	check(y < 4.6, "sin descubrir el bloque escondido no se sube (y %.2f)" % y)

	# --- Recorrido completo ---
	await load_stage()
	# Sala 1 · el puente de mentira (en el Presente)
	await walk(8.2)
	await step(11.0, 2.5, "salta el suelo falso")
	await step(13.9, 2.5, "salta los pinchos que saltan (al Presente)")
	await dash(18.8, [[16.4, PAST]])
	check(s.deaths == 0 and absf(feet() - 2.5) < 0.1, "cruza el Presente y lo que se desmorona y pasa al Pasado")
	await step(21.6, 2.5, "salta el suelo falso del Pasado")
	check(s.gears == 1, "engranaje 1 sobre el suelo falso (%d)" % s.gears)
	await dash(26.2, [[23.6, PRESENT]])
	check(s.deaths == 0 and absf(feet() - 2.5) < 0.1, "lo que se desmorona y el Presente")
	await step(28.8, 2.5, "salta el último suelo falso")
	await walk(33.0)
	# Sala 2 · el Eco: dos bloques escondidos (se descubren golpeándolos desde abajo)
	await walk(35.0)
	await step(36.6, 3.5, "escalón")
	await walk(39.0)
	await hop(39.0)    # golpea el bloque escondido 1 desde el suelo
	await walk(38.0)
	await step(37.0, 3.5, "vuelve al escalón")
	await walk(36.1)
	await hop(36.1)    # golpea el bloque escondido 2 desde el escalón
	await walk(37.4)
	await step(39.0, 5.5, "bloque escondido 1 (descubierto)")
	await step(36.0, 7.5, "bloque escondido 2")
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco")
	await step(40.0, 2.5, "baja")
	# El bloque que cae: pasar por debajo en el Pasado, sin pararse
	await era(PAST)
	Input.action_press("move_right")
	await wait_for(func() -> bool: return px() >= 42.0, 2.0)
	Input.action_press("jump")
	await wait_for(func() -> bool: return px() >= 47.0, 2.0)
	Input.action_release("jump")
	Input.action_release("move_right")
	check(s.gears == 2, "engranaje 2 bajo el bloque (%d)" % s.gears)
	await create_timer(0.8).timeout
	check(s.deaths == 0 and s.level._plate_on(0), "el bloque cae sobre el botón q y no te aplasta")
	await walk(53.5)
	check(px() > 53.0, "cruza la puerta Q (x %.1f)" % px())
	# Sala 3 · la meta que huye
	check(await wait_for(func() -> bool: return s.level.traps.fake_goal_state() != "wait", 1.0), "la meta huye al acercarte")
	await era(PRESENT)   # (en el Pasado, S1 tapa el paso por abajo)
	await walk(62.0)
	await hop(62.0)
	await era(PAST)
	await walk(60.8)
	await step(59.6, 4.5, "S1 (Pasado)")
	await step(62.0, 6.5, "S2: el bloque escondido descubierto")
	await era(PRESENT)
	await step(65.0, 8.5, "S3 (Presente)")
	await step(68.6, 10.5, "S4 (se desmorona)")
	await step(71.5, 12.5, "S5, saltando antes de que caiga")
	await hop(71.6)
	check(s.gears == 3, "engranaje 3 junto a los pinchos (%d)" % s.gears)
	await step(68.2, 14.5, "S6 (Pasado)", PAST)
	await step(64.0, 16.5, "S7 (Presente)", PRESENT)
	await step(59.6, 18.5, "S8 (se desmorona)")
	await step(56.0, 20.5, "la repisa de la meta")
	await walk(55.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("T9: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
