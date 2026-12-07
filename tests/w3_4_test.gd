extends SceneTree
## Mundo 3 · 4 "La torre de engranajes": escalada con ecos. Un ascensor que baja con un botón lejano
## (el eco lo tiene abajo mientras Lía llega), muro de 4 desde la cabeza del eco, plataforma del
## Pasado cuyo eco es el escalón en el Presente y, en la cima, un eco para dos cosas.
## godot --headless --path godot -s ../tests/w3_4_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w3_4_torre.txt"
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


## Graba un eco: mantiene ⌛, hace `what` y suelta.
func record(what: Callable) -> void:
	Input.action_press("time")
	await create_timer(0.35).timeout
	await what.call()
	Input.action_release("time")
	await create_timer(0.1).timeout


## Espera a que el eco acabe la pausa del inicio (ya es sólido y está en su primer punto).
func echo_ready() -> void:
	await wait_for(func() -> bool: return s.echo != null and s.echo._pause <= 0.0, 3.0)
	await create_timer(0.05).timeout


## Altura de la cara de arriba del ascensor `i` (0 = u, 1 = i).
func lift_top() -> float:
	return (s.level._elevators[0]["body"] as Node3D).position.y + 0.5


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	await walk(1.0)
	await wait_for(func() -> bool: return lift_top() < 1.6, 6.0)
	await walk(18.0)
	var y := await hop(19.5)
	check(y < 2.0, "sola: cuando llega, el ascensor ya ha vuelto a subir (y %.2f, ascensor %.2f)" % [y, lift_top()])
	await teleport(Vector3(12.0, 6.5, 0), PRESENT)
	y = await hop(8.0)
	check(y < 7.0, "sola no se sube el muro de 4 (y %.2f)" % y)
	await teleport(Vector3(2.0, 11.5, 0), PRESENT)
	y = await hop(6.0)
	check(y < 12.0, "sin eco, del escalón del Presente no se llega a la repisa (y %.2f)" % y)
	await teleport(Vector3(13.0, 16.5, 0), PRESENT)
	y = await hop(14.5)
	check(y < 17.0, "sola no se sube el bloque de la cima (y %.2f)" % y)
	await teleport(Vector3(15.0, 20.5, 0), PRESENT)
	await walk(19.5, 1.5)
	check(px() < 17.7, "sin eco en el botón la puerta está cerrada (x %.2f)" % px())

	# --- Recorrido ---
	await load_stage()
	# Ascensor: grabarse llegando al botón, pisándolo un rato y apartándose
	await walk(3.5)
	await record(func() -> void:
		await walk(1.0)
		await create_timer(2.8).timeout
		await walk(3.5)
		await create_timer(1.0).timeout)
	await walk(18.0)
	await wait_for(func() -> bool: return lift_top() < 1.6, 6.0)
	y = await hop(19.5)
	check(absf(y - 1.5) < 0.1, "tramo 1: el eco tiene el ascensor abajo (y %.2f)" % y)
	check(await wait_for(func() -> bool: return feet() > 6.4 and s.player.is_on_floor(), 6.0), "tramo 1: el eco se aparta y el ascensor sube (y %.2f)" % feet())
	await hop(19.8)
	check(s.gears == 1, "tramo 1: engranaje 1 saltando desde lo alto del ascensor (%d)" % s.gears)
	await walk(12.0)
	check(absf(feet() - 6.5) < 0.1, "tramo 1: al rellano (y %.2f)" % feet())
	# Tramo 2: muro de 4
	await walk(9.1)
	await record(func() -> void:
		await create_timer(1.6).timeout
		await walk(10.6))
	await echo_ready()
	y = await hop(9.1)
	check(absf(y - 8.0) < 0.1, "tramo 2: en la cabeza del eco (y %.2f)" % y)
	await hop(9.1)
	check(s.gears == 2, "tramo 2: engranaje 2 (%d)" % s.gears)
	y = await hop(7.5)
	check(absf(y - 10.5) < 0.1, "tramo 2: sobre el muro (y %.2f)" % y)
	# Tramo 3: plataforma del Pasado
	await era(PAST)
	await walk(6.2)
	y = await hop(4.6)
	y = await hop(3.0)
	check(absf(y - 12.5) < 0.1, "tramo 3: a la plataforma del Pasado (y %.2f)" % y)
	await walk(3.1)
	await record(func() -> void:
		await create_timer(2.0).timeout
		await walk(1.6))
	await era(PRESENT)
	await create_timer(0.4).timeout
	check(absf(feet() - 11.5) < 0.1, "tramo 3: en el Presente cae al escalón (y %.2f)" % feet())
	await echo_ready()
	y = await hop(3.1)
	check(absf(y - 14.0) < 0.1, "tramo 3: en la cabeza del eco, en el aire (y %.2f)" % y)
	y = await hop(6.0)
	check(absf(y - 16.5) < 0.1, "tramo 3: a la repisa del Presente (y %.2f)" % y)
	await walk(13.2)
	check(s.deaths == 0, "tramo 3: sin muertes")
	# Tramo 4: un eco para dos cosas: escalón junto al bloque y luego el botón
	await record(func() -> void:
		await create_timer(1.6).timeout
		await walk(11.0)
		await create_timer(2.6).timeout)
	await walk(12.0)
	await echo_ready()
	await walk(12.3)
	y = await hop(13.2)
	check(absf(y - 18.0) < 0.1, "tramo 4: en la cabeza del eco (y %.2f)" % y)
	y = await hop(14.8)
	check(absf(y - 20.5) < 0.1, "tramo 4: sobre el bloque (y %.2f)" % y)
	# Eco perdido: grabarse subiendo con el eco viejo y quedarse arriba
	await walk(15.6)
	var ex: float = s.echo.frames[0]["pos"].x
	await wait_for(func() -> bool: return s.echo._i == 0 and s.echo._pause > 0.0, 8.0)
	await walk(12.3)
	await record(func() -> void:
		await hop(ex)
		await hop(14.3)
		await create_timer(1.6).timeout
		await walk(15.8))
	await echo_ready()
	await wait_for(func() -> bool: return s.echo.global_position.y > 20.4 and absf(s.echo.global_position.x - 14.3) < 0.15, 4.0)
	y = await hop(14.3)
	check(absf(y - 22.0) < 0.1, "tramo 4: en la cabeza del eco, en lo alto del bloque (y %.2f)" % y)
	await hop(13.0)
	check(s.level._eco.get("area") == null and s.deaths == 0, "tramo 4: Eco perdido (y %.2f)" % feet())
	# Engranaje 3: el eco de pie en el botón
	await walk(11.0)
	await record(func() -> void:
		await create_timer(1.6).timeout
		await walk(12.3))
	await echo_ready()
	y = await hop(11.0)
	check(absf(y - 18.0) < 0.1, "tramo 4: en la cabeza del eco, en el botón (y %.2f)" % y)
	await hop(11.0)
	check(s.gears == 3, "tramo 4: engranaje 3 (%d)" % s.gears)
	await walk(12.5)
	# Y otra vez el eco para dos cosas, hasta la puerta
	await walk(13.2)
	await record(func() -> void:
		await create_timer(1.6).timeout
		await walk(11.0)
		await create_timer(2.6).timeout)
	await walk(12.0)
	await echo_ready()
	await walk(12.3)
	y = await hop(13.2)
	y = await hop(14.8)
	check(absf(y - 20.5) < 0.1, "tramo 4: otra vez sobre el bloque (y %.2f)" % y)
	await walk(20.0, 4.0)
	check(px() > 19.0, "tramo 4: el eco ya pisa el botón: cruza la puerta (x %.2f)" % px())
	check(await wait_for(func() -> bool: return s.finished, 3.0), "meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W3-4: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
