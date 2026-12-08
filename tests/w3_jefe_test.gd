extends SceneTree
## Mundo 3 · Jefe "El Maestro Relojero": 3 muelles que se rompen al tocarlos, ninguno al alcance
## sin el eco; la copia de cuerda sigue al eco con retraso y mata; caen engranajes donde está Lía.
## godot --headless --path godot -s ../tests/w3_jefe_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w3_jefe.txt"
var fails := 0
var s
var tm
var b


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
		print("  · muere en x %.2f y %.2f " % [px(), feet()]))
	await era(PRESENT)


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
	await load_stage()
	b = s.boss
	check(b != null and b.has_method("springs_total") and b.springs_total() == 3, "el Maestro Relojero con 3 muelles")
	check(s.hud.counter_text == "Muelles 0/3", "contador de muelles (%s)" % s.hud.counter_text)
	b.attacks = false

	# --- Muelle 1: sola no llega; desde la cabeza del eco sí ---
	await walk(8.0)
	await hop(8.0)
	check(b.broken == 0, "sola no alcanza el muelle 1")
	await record(func() -> void: await create_timer(0.6).timeout)
	await walk(9.3)
	await echo_ready()
	var y := await hop(8.0)
	check(absf(y - 3.0) < 0.15, "sobre la cabeza del eco (y %.2f)" % y)
	await hop(8.0)
	check(b.broken == 1, "muelle 1 roto")

	# --- La copia de cuerda: sigue al eco con retraso; su cabeza no, la del eco sí es segura ---
	check(await wait_for(func() -> bool: return b.copy_on, 3.0), "aparece la copia de cuerda")
	check(b.copy.global_position.distance_to(s.echo.global_position) < 0.3, "la copia está donde estaba el eco")
	check(s.deaths == 0, "de pie en la cabeza del eco, la copia no la toca")

	# --- Muelle 2: escalón al pie del andamio y después el botón q ---
	await walk(17.6)
	await hop(18.0)
	check(feet() < 2.0, "sola no sube al andamio (y %.2f)" % feet())
	await walk(24.4, 3.0)
	await record(func() -> void:
		await create_timer(2.4).timeout
		await walk(14.0)
		await create_timer(0.4).timeout)
	# Al soltar, el eco espera al pie del andamio: volver corriendo y subirse antes de que eche a andar
	await walk(23.4)
	y = await hop(24.4)
	check(absf(y - 3.0) < 0.15, "sobre el eco al pie del andamio (y %.2f)" % y)
	y = await hop(22.8)
	check(absf(y - 5.5) < 0.1, "sube al andamio (y %.2f)" % y)
	await walk(20.0)
	check(not s.level._doors[0][0]["open"], "la jaula está cerrada")
	await hop(20.0)
	check(b.broken == 1, "con la reja cerrada no llega")
	check(await wait_for(func() -> bool: return s.level._doors[0][0]["open"], 6.0), "el eco pisa q y abre la jaula")
	await hop(20.0)
	check(b.broken == 2, "muelle 2 roto")
	check(s.deaths == 0, "sin muertes hasta aquí")

	# --- Muelle 3: a lo alto de la torre y un eco de pie en ella ---
	await walk(23.2)
	await walk(26.8, 3.0)
	y = await hop(28.0)
	check(absf(y - 3.5) < 0.1, "en el escalón (y %.2f)" % y)
	y = await hop(31.0)
	check(absf(y - 5.5) < 0.1, "en la torre (y %.2f)" % y)
	await walk(30.9)
	await hop(30.9)
	check(b.broken == 2, "desde la torre, sola no llega")
	await record(func() -> void:
		await create_timer(0.6).timeout
		await walk(32.15))
	await echo_ready()
	y = await hop(30.9)
	check(absf(y - 7.0) < 0.15, "sobre el eco en la torre (y %.2f)" % y)
	await hop(30.95)
	check(b.broken == 3, "muelle 3 roto")
	check(await wait_for(func() -> bool: return s.finished, 5.0), "el Maestro se queda sin cuerda: stage superado")
	check(s.deaths == 0, "sin muertes")

	# --- Ataques, aparte ---
	await load_stage()
	b = s.boss
	b.attacks = false
	await walk(10.0)
	await record(func() -> void:
		await walk(14.0)
		await create_timer(0.3).timeout)
	await walk(16.0)
	check(await wait_for(func() -> bool: return b.copy_on and b.copy.global_position.x > 11.0, 6.0), "la copia recorre el camino del eco")
	var d0: int = s.deaths
	s.player.global_position = b.copy.global_position + Vector3(0.1, 0, 0)
	check(await wait_for(func() -> bool: return s.deaths > d0, 1.0), "tocar la copia mata")
	await create_timer(1.0).timeout
	s.echo.queue_free()
	await create_timer(0.2).timeout
	check(not b.copy_on, "sin eco no hay copia")
	b.attacks = true
	b._drop_t = 0.2
	d0 = s.deaths
	await walk(5.0)
	check(await wait_for(func() -> bool: return s.deaths > d0, 3.0), "el engranaje que cae mata si te quedas quieta")
	await create_timer(1.5).timeout
	b._drop_t = 0.2
	d0 = s.deaths
	var x0 := px()
	await create_timer(0.5).timeout
	await walk(x0 + 2.5)
	await create_timer(1.5).timeout
	check(s.deaths == d0, "apartarse tras el aviso la salva")
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
