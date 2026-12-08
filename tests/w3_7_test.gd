extends SceneTree
## Mundo 3 · 7 "¡La cadena de montaje!": persecución con cintas transportadoras; el eco abre el
## paso (botón lejos de su puerta, escalón al pie de un muro, y un eco para las dos cosas).
## godot --headless --path godot -s ../tests/w3_7_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w3_7_cadena.txt"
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
		print("  · muere en x %.2f y %.2f (cadena en %.2f)" % [px(), feet(), s.chase.front]))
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




## Segundos que tarda en llegar caminando a x.
func timed_walk(x: float) -> float:
	var t0 := Time.get_ticks_msec()
	await walk(x)
	return (Time.get_ticks_msec() - t0) / 1000.0


## Para la cadena (para comprobar salidas falsas sin que alcance a Lía) o la vuelve a soltar.
func hold_chase(on: bool) -> void:
	s.chase._wait = 999.0 if on else 0.0


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""
	await load_stage()
	check(s.chase != null and s.chase.chain, "persecución con aspecto de cadena")

	# --- Tramo 1: cintas ---
	await walk(4.5)
	var t := await timed_walk(16.5)
	check(t < 1.4, "la cinta a favor acelera (%.2f s para 12 casillas)" % t)
	await walk(19.5)
	t = await timed_walk(25.0)
	check(t > 1.2, "la cinta en contra frena (%.2f s para 5,5 casillas)" % t)
	var x0 := px()
	await create_timer(0.5).timeout
	check(px() < x0 - 1.0, "quieta, la cinta en contra la lleva hacia atrás (%.2f -> %.2f)" % [x0, px()])
	await walk(25.0)
	await hop(25.0)
	check(s.gears == 1, "engranaje 1 sobre la cinta en contra")

	# --- Tramo 2: botón lejos de la puerta ---
	await walk(34.0)
	hold_chase(true)
	await walk(43.5, 2.5)
	check(px() < 41.7, "sola, la puerta Q se cierra antes de llegar (x %.2f)" % px())
	await walk(34.0)
	hold_chase(false)
	await record(func() -> void: await create_timer(0.3).timeout)
	await walk(44.0)
	check(px() > 43.5 and s.deaths == 0, "con el eco en q cruza la puerta corriendo (x %.2f)" % px())

	# --- Tramo 3: el eco como escalón ---
	await walk(48.6, 2.0)
	await hop(49.2)
	check(s.gears == 2, "engranaje 2 sobre la cinta a favor")
	await walk(51.1, 2.0)
	await record(func() -> void:
		await create_timer(0.8).timeout
		await walk(49.5))
	await echo_ready()
	var y := await hop(51.1)
	check(absf(y - 3.0) < 0.15, "sobre la cabeza del eco al pie del muro (y %.2f)" % y)
	y = await hop(53.0)
	check(absf(y - 5.5) < 0.1, "a lo alto del muro (y %.2f)" % y)
	y = await hop(55.6)
	await walk(56.0)
	check(absf(y - 8.5) < 0.1 and s.level._eco.get("area") == null, "Eco perdido en la repisa (y %.2f)" % y)
	await walk(57.6)
	await walk(62.0)

	# --- Tramo 4: un eco para dos cosas ---
	await walk(65.1, 2.0)
	await record(func() -> void:
		await create_timer(1.2).timeout
		await walk(62.0)
		await create_timer(2.0).timeout)
	await echo_ready()
	y = await hop(65.1)
	check(absf(y - 3.0) < 0.15, "el eco, escalón al pie del muro (y %.2f)" % y)
	y = await hop(66.8)
	check(absf(y - 5.5) < 0.1, "sobre el muro (y %.2f)" % y)
	await walk(70.0)
	await hop(70.0)
	await walk(73.3)
	check(s.gears == 3, "engranaje 3 (%d)" % s.gears)
	check(await wait_for(func() -> bool: return s.level._doors[1][0]["open"], 5.0), "el eco pasa a w y abre la puerta")
	await walk(76.0)
	check(px() > 75.0, "cruza la puerta W (x %.2f)" % px())
	await walk(80.0)
	check(s.finished, "llega a la meta")
	check(s.deaths == 0, "sin muertes (la cadena no la alcanza)")
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
