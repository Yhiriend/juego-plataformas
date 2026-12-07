extends SceneTree
## Torre · T4 "El montacargas sin red": lo recorre con palancas, saltos y cambios de época reales
## sobre los ascensores en marcha. Comprueba también las salidas falsas: sin cambiar de época las
## zarzas del hueco matan, la palanca del Pasado no se mueve en el Presente, al pilar no se sube en
## el Pasado, y al morir las palancas y los ascensores vuelven a su sitio (@palancas_reinician).
## godot --headless --path godot -s ../tests/t4_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/t4_montacargas.txt"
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
	await create_timer(0.15).timeout


func feet() -> float:
	return s.player.global_position.y


func px() -> float:
	return s.player.global_position.x


func hop(x: float) -> float:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press("jump")
	Input.action_press(dir)
	var airborne := false
	for i in 150:
		await physics_frame
		if absf(px() - x) < 0.25:
			Input.action_release(dir)
		if not s.player.is_on_floor():
			airborne = true
		elif airborne and i > 5:
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await create_timer(0.2).timeout
	return feet()


func walk(x: float, seconds := 4.0) -> void:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool: return absf(px() - x) < 0.2, seconds)
	Input.action_release(dir)
	await create_timer(0.2).timeout


func step(x: float, expect: float, label: String) -> void:
	var y := await hop(x)
	check(absf(y - expect) < 0.12 and s.deaths == 0, "%s (x %.1f, y %.2f; esperado %.1f)" % [label, px(), y, expect])


func pull() -> void:
	Input.action_press("move_down")
	await physics_frame
	await physics_frame
	Input.action_release("move_down")


func steer(tx: float) -> void:
	var d := tx - px()
	Input.action_release("move_left")
	Input.action_release("move_right")
	if absf(d) > 0.12:
		Input.action_press("move_right" if d > 0.0 else "move_left")


## Viaja en el ascensor: `plan` = [[pies >= y, época, x], ...]. Al pasar cada altura cambia de época
## y se coloca en x. Termina arriba (pies en `top`) o al morir.
func ride(plan: Array, top: float, seconds := 12.0, settle := 0.3) -> bool:
	var i := 0
	var tx := px()
	var d0: int = s.deaths
	var t := 0.0
	while t < seconds:
		if s.deaths != d0:
			break
		while i < plan.size() and feet() >= plan[i][0]:
			tm.set_era(plan[i][1])
			tx = plan[i][2]
			i += 1
		steer(tx)
		if feet() >= top - 0.05 and (s.player.is_on_floor() or settle == 0.0):
			break
		await physics_frame
		t += 1.0 / 60.0
	steer(px())
	if settle == 0.0:
		return s.deaths == d0
	await create_timer(settle).timeout
	return s.deaths == d0 and absf(feet() - top) < 0.12


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	s.player.died.connect(func() -> void:
		print("  · muere en x %.2f y %.2f (%s)" % [px(), feet(), "Pasado" if tm.era == PAST else "Presente"]))
	await era(PRESENT)


func elevator_y(ch: int) -> float:
	for e in s.level._elevators:
		if e["ch"] == ch:
			return (e["body"] as Node3D).position.y
	return INF


## Tramo 1 hasta subir al ascensor u en marcha.
func board_1() -> void:
	await walk(5.0)
	await pull()
	await walk(8.0, 1.0)


## Tramo 2: escalón del Presente, pilar, palanca del Pasado y caída al ascensor i.
func board_2() -> void:
	await walk(12.0)
	await step(12.6, 17.5, "escalón del Presente")
	await step(14.4, 19.5, "lo alto del pilar")
	await era(PAST)
	await pull()
	check(s.level.lever_on[1], "la palanca del Pasado se mueve en el Pasado")
	await era(PRESENT)   # para caer a través de la zarza del Pasado del hueco
	await walk(17.0, 1.5)


## Tramo 3: puente del Pasado, palanca del Presente en la isla y ascensor y.
func board_3() -> void:
	await era(PAST)
	await walk(26.0)
	check(s.deaths == 0 and absf(feet() - 31.5) < 0.1, "cruza el puente del Pasado")
	await era(PRESENT)
	await walk(27.0, 1.0)
	await pull()
	check(s.level.lever_on[2], "la palanca del Presente se mueve en el Presente")
	await walk(29.0, 1.0)
	await era(PAST)   # la primera zarza (del Presente) llega enseguida


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""
	await load_stage()
	check(s.level.lever_era == [-1, PAST, PRESENT], "palancas: q en las dos épocas, w del Pasado, e del Presente")

	# --- Salidas falsas ---
	await board_1()
	var survived := await ride([], 15.5, 8.0)
	check(not survived and s.deaths == 1, "sin cambiar de época, la zarza del hueco 1 mata")
	await create_timer(0.8).timeout
	check(not s.level.lever_on[0] and absf(elevator_y(0) - 1.0) < 0.01, "al morir, palanca abajo y ascensor en su sitio (%s, y %.2f)" % [s.level.lever_on, elevator_y(0)])
	await load_stage()
	# En el Presente la palanca del Pasado no se mueve
	s.player.global_position = Vector3(14.4, 19.5, 0)
	await create_timer(0.3).timeout
	await pull()
	await create_timer(0.1).timeout
	check(not s.level.lever_on[1], "la palanca del Pasado no se mueve en el Presente")
	check(s.level._levers[1]["hint"].text.begins_with("⌛"), "pista: solo en el Pasado")
	# En el Pasado no se sube al pilar (el escalón es del Presente)
	s.player.global_position = Vector3(12.0, 15.5, 0)
	await era(PAST)
	await create_timer(0.3).timeout
	await hop(12.6)
	var y := await hop(14.4)
	check(y < 19.0, "en el Pasado no se llega a lo alto del pilar (y %.2f)" % y)
	# Saltar del pilar al ascensor sin volver al Presente: la zarza del Pasado mata
	await load_stage()
	s.player.global_position = Vector3(11.0, 15.5, 0)
	await create_timer(0.3).timeout
	await walk(12.0)
	await hop(12.6)
	await hop(14.4)
	await era(PAST)
	await pull()
	await walk(17.0, 1.5)
	await create_timer(0.5).timeout
	check(s.deaths == 1, "caer al ascensor 2 en el Pasado: la zarza mata")

	# --- Recorrido completo ---
	await load_stage()
	await board_1()
	check(await ride([[6.0, PAST, 8.0], [10.0, PRESENT, 8.0]], 15.5), "tramo 1: Pasado y Presente sobre el ascensor (y %.2f)" % feet())
	await walk(11.0)
	await board_2()
	check(s.deaths == 0 and s.player.is_on_floor() and absf(px() - 17.0) < 0.6, "cae al ascensor 2 en el Presente (x %.1f y %.2f)" % [px(), feet()])
	check(await ride([[19.0, PAST, 17.0], [27.0, PRESENT, 17.0]], 31.5), "tramo 2: fila mixta en el centro y fila final (y %.2f)" % feet())
	# Eco: repisa del Pasado sobre el hueco 2
	await era(PAST)
	await step(12.6, 33.5, "repisa del Pasado del Eco")
	await walk(12.0)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco")
	await step(17.0, 31.5, "vuelve al ascensor 2")
	await era(PRESENT)
	await walk(20.0)
	await board_3()
	check(await ride([[34.5, PRESENT, 29.0], [38.0, PAST, 28.8]], 45.5), "tramo 3: cambios seguidos (y %.2f)" % feet())
	await walk(23.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	# --- Engranajes: saltando desde el ascensor en marcha ---
	await load_stage()
	await board_1()
	await ride([[6.0, PAST, 8.0], [10.0, PRESENT, 8.0]], 10.3, 8.0, 0.0)   # pasada la fila z
	await step(2.6, 11.5, "salta al nicho del engranaje 1")
	check(s.gears == 1, "engranaje 1 (%d)" % s.gears)
	await load_stage()
	s.player.global_position = Vector3(11.0, 15.5, 0)
	await create_timer(0.3).timeout
	await board_2()
	await ride([[19.0, PAST, 17.0]], 22.3, 12.0, 0.0)
	await step(11.6, 25.5, "salta a la repisa del engranaje 2")
	await walk(11.0)
	check(s.gears == 1, "engranaje 2 (%d)" % s.gears)
	await load_stage()
	s.player.global_position = Vector3(20.0, 31.5, 0)
	await create_timer(0.3).timeout
	await board_3()
	await ride([[34.5, PRESENT, 29.0], [38.0, PAST, 28.8]], 38.2, 12.0, 0.0)
	await step(24.4, 39.5, "salta a la repisa del engranaje 3")
	check(s.gears == 1, "engranaje 3 (%d)" % s.gears)

	print("T4: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
