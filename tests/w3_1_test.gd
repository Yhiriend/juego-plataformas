extends SceneTree
## Mundo 3 · 1 "El primer eco": grabar con ⌛ (mantener), y el eco pisa el botón mientras se cruza.
## Salidas falsas: sola no se llega a la puerta a tiempo; un eco grabado en el Presente no pisa el
## botón del Pasado; en el Pasado las zarzas no se cruzan.
## godot --headless --path godot -s ../tests/w3_1_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w3_1_eco.txt"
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


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	check(s.player.echoes_enabled, "ecos activados")
	await walk(7.0)
	check(s.level.door_open(0) if s.level.has_method("door_open") else true, "pisando el botón la puerta se abre")
	await walk(13.0, 2.0)
	check(px() < 10.7, "sola no se llega a la puerta a tiempo (x %.2f)" % px())
	await load_stage()
	await teleport(Vector3(38.0, 0.5, 0), PRESENT)
	await record(func() -> void:
		await walk(39.0)
		await create_timer(2.0).timeout)
	check(s.echo != null and s.echo.era == PRESENT, "eco grabado en el Presente")
	await walk(52.0, 4.0)
	check(px() < 49.7, "un eco del Presente no pisa el botón del Pasado (x %.2f)" % px())
	await load_stage()
	await teleport(Vector3(40.0, 0.5, 0), PAST)
	await walk(46.0, 2.0)
	check(s.deaths == 1, "en el Pasado las zarzas no se cruzan")

	# --- Recorrido ---
	await load_stage()
	await record(func() -> void:
		await walk(7.0)
		await create_timer(2.5).timeout)
	check(s.echo != null, "graba el eco pisando el botón")
	await walk(13.0, 6.0)
	check(px() > 12.5, "el eco sostiene la puerta: cruza (x %.2f)" % px())
	# Sala 2
	await record(func() -> void:
		await walk(15.0)
		await create_timer(4.3).timeout)
	await walk(19.3)
	var y := await hop(21.0)
	check(s.gears == 1 and absf(y - 2.5) < 0.1, "engranaje 1 (%d)" % s.gears)
	y = await hop(24.6)
	check(s.gears == 2 and absf(y - 4.5) < 0.1, "engranaje 2 (%d)" % s.gears)
	await walk(32.0, 3.0)
	check(px() > 31.5 and s.deaths == 0, "el eco aguanta la puerta lejana (x %.2f)" % px())
	# Sala 3: Eco perdido sobre el pilar, subiéndose al eco (quieta junto al pilar y luego se aparta)
	await walk(33.8)
	await record(func() -> void:
		await create_timer(2.6).timeout
		await walk(32.0))
	await wait_for(func() -> bool: return s.echo._pause <= 0.0, 2.0)
	await create_timer(0.1).timeout
	var y3 := await hop(33.8)
	check(absf(y3 - 2.0) < 0.1, "de pie sobre la cabeza del eco (y %.2f)" % y3)
	y3 = await hop(35.5)
	check(absf(y3 - 4.5) < 0.1 and s.level._eco.get("area") == null, "al pilar: rescata al Eco (y %.2f)" % y3)
	await walk(37.5)
	await create_timer(0.3).timeout
	# Botón del Pasado
	await era(PAST)
	await record(func() -> void:
		await walk(39.0)
		await create_timer(3.0).timeout)
	check(s.echo.era == PAST, "eco grabado en el Pasado")
	await era(PRESENT)
	await walk(44.0)
	await hop(44.0)
	check(s.gears == 3 and s.deaths == 0, "en el Presente sobre las zarzas: engranaje 3 (%d)" % s.gears)
	await walk(56.0, 6.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "el eco del Pasado sostiene la puerta: meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W3-1: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
