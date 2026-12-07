extends SceneTree
## Mundo 3 · 2 "Subirse al eco": el eco es una plataforma. Muros que sola no se suben (4 y 6 de alto)
## y, en la sala 3, un solo eco que primero es escalón y después pisa el botón de la puerta.
## godot --headless --path godot -s ../tests/w3_2_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w3_2_subirse.txt"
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
	await walk(8.0)
	var y := await hop(9.5)
	check(y < 1.0, "sola no se sube el muro de 4 (y %.2f)" % y)
	await teleport(Vector3(19.0, 2.5, 0), PRESENT)
	y = await hop(22.5)
	check(y < 3.0, "desde el escalón, sola no se sube el muro de 6 (y %.2f)" % y)
	# Eco al pie del muro de 6 (sin escalón): no basta
	await teleport(Vector3(21.1, 0.5, 0), PRESENT)
	await record(func() -> void:
		await create_timer(2.0).timeout
		await walk(20.3))
	await echo_ready()
	y = await hop(21.1)
	check(absf(y - 2.0) < 0.1, "en la cabeza del eco (y %.2f)" % y)
	y = await hop(22.5)
	check(y < 3.0, "el eco en el suelo no basta para el muro de 6 (y %.2f)" % y)
	# Sala 3: si el eco solo pisa el botón, el muro no se sube
	await teleport(Vector3(34.0, 0.5, 0), PRESENT)
	await record(func() -> void:
		await create_timer(2.0).timeout)
	await walk(37.0)
	y = await hop(38.5)
	check(y < 1.0, "con el eco en el botón, el muro de la sala 3 no se sube (y %.2f)" % y)

	# --- Recorrido ---
	await load_stage()
	await walk(8.1)
	await record(func() -> void:
		await create_timer(2.0).timeout
		await walk(6.5))
	await echo_ready()
	y = await hop(8.1)
	check(absf(y - 2.0) < 0.1, "sala 1: en la cabeza del eco (y %.2f)" % y)
	y = await hop(9.8)
	check(absf(y - 4.5) < 0.1 and s.gears == 1, "sala 1: sobre el muro, engranaje 1 (y %.2f, %d)" % [y, s.gears])
	await walk(13.0)
	# Sala 2
	await walk(16.5)
	y = await hop(18.0)
	check(absf(y - 2.5) < 0.1, "sala 2: al escalón (y %.2f)" % y)
	await walk(19.2)
	await record(func() -> void:
		await create_timer(2.0).timeout
		await walk(18.1))
	await echo_ready()
	y = await hop(19.2)
	check(absf(y - 4.0) < 0.1, "sala 2: en la cabeza del eco, sobre el escalón (y %.2f)" % y)
	y = await hop(22.8)
	check(absf(y - 6.5) < 0.1 and s.gears == 2, "sala 2: sobre el muro de 6, engranaje 2 (y %.2f, %d)" % [y, s.gears])
	await walk(27.0, 3.0)
	check(s.deaths == 0, "sala 2: baja del muro")
	# Sala 3: el eco hace de escalón y después pisa el botón
	await walk(37.1)
	await record(func() -> void:
		await create_timer(2.0).timeout
		await walk(34.0)
		await create_timer(2.3).timeout)
	await echo_ready()
	y = await hop(37.1)
	check(absf(y - 2.0) < 0.1, "sala 3: en la cabeza del eco (y %.2f)" % y)
	y = await hop(39.0)
	check(absf(y - 4.5) < 0.1 and s.gears == 3, "sala 3: sobre el muro, engranaje 3 (y %.2f, %d)" % [y, s.gears])
	await walk(48.0, 4.0)
	check(px() > 47.5, "el eco ya pisa el botón: cruza la puerta (x %.2f)" % px())
	# Eco perdido: el eco de pie en el escalón, a la izquierda de la repisa
	await walk(48.3)
	y = await hop(49.5)
	check(absf(y - 2.5) < 0.1, "al escalón del Eco (y %.2f)" % y)
	await walk(50.3)
	await record(func() -> void:
		await create_timer(2.0).timeout
		await walk(49.3))
	await echo_ready()
	y = await hop(50.3)
	check(absf(y - 4.0) < 0.1, "en la cabeza del eco, sobre el escalón (y %.2f)" % y)
	y = await hop(52.6)
	check(absf(y - 6.5) < 0.1 and s.level._eco.get("area") == null, "a la repisa: rescata al Eco (y %.2f)" % y)
	await walk(56.0, 4.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W3-2: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
