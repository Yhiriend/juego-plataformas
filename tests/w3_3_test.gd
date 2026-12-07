extends SceneTree
## Mundo 3 · 3 "El eco del Pasado": el eco repite su camino en las dos épocas. Grabado en el Pasado
## sobre suelo del Pasado, en el Presente sigue en el aire: escalón sobre un foso, escalón hacia una
## repisa del Presente, y un eco que cruza el foso con Lía encima.
## godot --headless --path godot -s ../tests/w3_3_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w3_3_pasado.txt"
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


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	await walk(7.2)
	await hop(16.0)
	check(s.deaths == 1, "en el Presente el foso de 7 no se salta (muertes %d)" % s.deaths)
	await teleport(Vector3(12.0, 2.5, 0), PAST)
	await walk(19.0, 1.5)
	check(px() < 16.7, "en el Pasado el muro corta el puente (x %.2f)" % px())
	await teleport(Vector3(33.0, 3.5, 0), PRESENT)
	var y := await hop(37.0)
	check(y < 4.0, "sin eco, desde el escalón del Presente no se llega a la repisa (y %.2f)" % y)
	await teleport(Vector3(34.0, 4.5, 0), PAST)
	y = await hop(38.0)
	check(y < 5.0, "en el Pasado no hay repisa (y %.2f)" % y)

	# --- Recorrido ---
	await load_stage()
	# Sala 1
	await era(PAST)
	await walk(11.0)
	await record(func() -> void:
		await create_timer(2.0).timeout
		await walk(7.0))
	await era(PRESENT)
	await wait_for(func() -> bool: return s.echo._pause <= 0.0, 3.0)
	y = await hop(11.0)
	check(absf(y - 4.0) < 0.1, "sala 1: en la cabeza del eco, en el aire (y %.2f)" % y)
	await hop(11.0)
	check(s.gears == 1, "sala 1: engranaje 1 saltando desde el eco (%d)" % s.gears)
	y = await hop(15.8)
	check(absf(y - 2.5) < 0.1 and s.deaths == 0, "sala 1: al otro lado (x %.2f, y %.2f)" % [px(), y])
	await walk(20.0)
	# Sala 2
	await era(PAST)
	await walk(24.8)
	y = await hop(26.5)
	y = await hop(29.5)
	check(absf(y - 4.5) < 0.1, "sala 2: a la plataforma del Pasado (y %.2f)" % y)
	await walk(34.0)
	await record(func() -> void:
		await create_timer(2.2).timeout
		await walk(31.0))
	await era(PRESENT)
	await create_timer(0.5).timeout
	check(absf(feet() - 3.5) < 0.1, "sala 2: en el Presente cae al escalón (y %.2f)" % feet())
	await walk(33.0)
	await wait_for(func() -> bool: return s.echo._pause <= 0.0, 3.0)
	y = await hop(34.0)
	check(absf(y - 6.0) < 0.1, "sala 2: en la cabeza del eco, en el aire (y %.2f)" % y)
	y = await hop(37.5)
	check(absf(y - 8.5) < 0.1 and s.gears == 2, "sala 2: a la repisa del Presente, engranaje 2 (y %.2f, %d)" % [y, s.gears])
	await hop(41.5)
	await walk(42.5)
	check(px() > 41.0 and s.deaths == 0, "sala 2: por encima del muro (x %.2f)" % px())
	# Sala 3
	await era(PAST)
	await walk(44.0)
	await record(func() -> void:
		await create_timer(1.0).timeout
		await walk(54.2, 3.0)
		await create_timer(0.4).timeout
		await walk(43.0, 3.0))
	await era(PRESENT)
	await wait_for(func() -> bool: return s.echo._pause <= 0.0, 3.0)
	y = await hop(44.0)
	check(absf(y - 4.0) < 0.1, "sala 3: montada en el eco (y %.2f)" % y)
	await wait_for(func() -> bool: return px() > 47.5, 3.0)
	# Salta avanzando (a la par del eco) para volver a caer en su cabeza
	Input.action_press("move_right")
	Input.action_press("jump")
	await create_timer(0.25).timeout
	Input.action_release("jump")
	await wait_for(func() -> bool: return s.player.is_on_floor(), 2.0)
	Input.action_release("move_right")
	check(s.level._eco.get("area") == null and s.deaths == 0, "sala 3: salta desde el eco en marcha: Eco rescatado (x %.2f, y %.2f)" % [px(), feet()])
	await wait_for(func() -> bool: return px() > 53.8, 3.0)
	check(s.gears == 3, "sala 3: engranaje 3 al pasar (%d)" % s.gears)
	y = await hop(56.5)
	check(absf(y - 2.5) < 0.1 and s.deaths == 0, "sala 3: al otro lado (x %.2f)" % px())
	await walk(57.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W3-3: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
