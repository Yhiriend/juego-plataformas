extends SceneTree
## Torre · T6 "Pesos y contrapesos": lo recorre con empujones, saltos y cambios de época reales.
## También comprueba las salidas falsas: el botón del Presente no se pisa en el Pasado, una sola caja en
## la ranura no sirve (las zarzas te alcanzan en las dos épocas), la pila mata en el Pasado, la caja
## que se pasa del botón cae al foso y vuelve a la losa, y sin la caja la puerta final se cierra.
## godot --headless --path godot -s ../tests/t6_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/t6_pesos.txt"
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


func px() -> float:
	return s.player.global_position.x


func feet() -> float:
	return s.player.global_position.y


func hop(x: float) -> float:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press("jump")
	if absf(x - px()) > 0.2:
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
	await create_timer(0.25).timeout


func step(x: float, expect: float, label: String) -> void:
	var y := await hop(x)
	check(absf(y - expect) < 0.12 and s.deaths == 0, "%s (x %.1f, y %.2f; esperado %.1f)" % [label, px(), y, expect])


func crate(i: int) -> Vector3:
	return s.level.crate_positions()[i]


func crate_near(x: float, y: float) -> int:
	var best := -1
	var pos: Array = s.level.crate_positions()
	for i in pos.size():
		if best == -1 or Vector2(pos[i].x - x, pos[i].y - y).length() < Vector2(pos[best].x - x, pos[best].y - y).length():
			best = i
	return best


## Empuja la caja `i` hacia `x` hasta que llegue, caiga o se pare.
func push(i: int, x: float, seconds := 6.0) -> void:
	var dir := "move_right" if x > crate(i).x else "move_left"
	var y0 := crate(i).y
	Input.action_press(dir)
	await wait_for(func() -> bool:
		var c: Vector3 = crate(i)
		return absf(c.x - x) < 0.08 or c.y < y0 - 0.3, seconds)
	Input.action_release(dir)
	await create_timer(1.0).timeout   # que termine de caer


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	s.player.died.connect(func() -> void:
		print("  · muere en x %.2f y %.2f (%s)" % [px(), feet(), "Pasado" if tm.era == PAST else "Presente"]))
	await era(PRESENT)


func teleport(p: Vector3, e: int) -> void:
	tm.set_era(e)
	s.player.global_position = p
	s.player.velocity = Vector3.ZERO
	await create_timer(0.4).timeout


func plate(ch: int) -> bool:
	return s.level._plate_on(ch)


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	await teleport(Vector3(20, 4.5, 0), PAST)
	check(not plate(2), "el botón del Presente no se pisa en el Pasado")
	await era(PRESENT)
	await create_timer(0.2).timeout
	check(plate(2), "en el Presente sí: abre la trampilla")
	# Una sola caja en la ranura: zarzas en las dos épocas
	var d := crate_near(35, 6)
	s.level.set_crate(d, Vector3(43, 4, 0), true)
	await create_timer(0.5).timeout
	check(absf(crate(d).y - 4.0) < 0.05, "una caja sola queda al ras en la ranura")
	await teleport(Vector3(43, 4.5, 0), PRESENT)
	check(s.deaths == 1, "sobre una sola caja, en el Presente, la zarza z mata")
	await create_timer(0.5).timeout
	await teleport(Vector3(43, 4.5, 0), PAST)
	check(s.deaths == 1, "en el Pasado se aguanta encima")
	await hop(44.6)
	check(s.deaths == 2, "pero al saltar, la zarza x del Pasado mata")
	await create_timer(0.5).timeout
	var c2 := crate_near(32, 6)
	s.level.set_crate(c2, Vector3(43, 5, 0), true)
	await create_timer(0.5).timeout
	await teleport(Vector3(43, 5.5, 0), PAST)
	check(s.deaths == 3, "sobre la pila, en el Pasado, la zarza x mata")
	# Sala 3: la caja que se pasa del botón cae al foso y vuelve a la losa
	await load_stage()
	var f := crate_near(46, 8)
	s.level.set_crate(f, Vector3(55, 3, 0), true)
	await teleport(Vector3(54.0, 2.5, 0), PAST)
	await push(f, 58.0, 3.0)
	await create_timer(0.3).timeout
	check(crate(f).distance_to(Vector3(46, 8, 0)) < 0.1, "la caja que cae al foso vuelve a la losa (%s)" % crate(f))
	# Sin la caja: pisar e abre E, pero se cierra antes de llegar
	await teleport(Vector3(56.0, 2.5, 0), PRESENT)
	check(plate(2), "pisando e se abre E")
	await walk(65.0, 3.0)
	check(px() < 61.7, "sin la caja, E se cierra antes de llegar (x %.1f)" % px())

	# --- Recorrido completo ---
	await load_stage()
	var a := crate_near(7, 5)
	var b := crate_near(10, 5)
	await era(PAST)
	await step(8.5, 4.5, "salta la caja A")
	await step(10.0, 5.5, "sube a la caja B")
	await hop(10.0)
	check(s.gears == 1, "engranaje 1 desde la caja (%d)" % s.gears)
	await step(8.6, 4.5, "baja entre las cajas")
	await push(b, 14.5)
	check(absf(crate(b).x - 14.5) < 0.5 and absf(crate(b).y - 5.0) < 0.05, "caja B sobre la trampilla (%s)" % crate(b))
	await walk(8.3)
	await push(a, 4.0)
	check(plate(0), "caja A sobre el botón q (%s)" % crate(a))
	await era(PRESENT)
	await walk(12.6)
	await step(16.4, 4.5, "salta la caja B (sobre la trampilla)")
	await walk(20.0)
	check(await wait_for(func() -> bool: return crate(b).y < 1.2, 2.0), "la trampilla se abre: B cae (%s)" % crate(b))
	await create_timer(0.2).timeout
	check(plate(1), "B pisa el botón w")
	await walk(28.0)
	check(px() > 27.5, "cruza las puertas Q y W (x %.1f)" % px())
	# Sala 2
	var c := crate_near(32, 6)
	d = crate_near(35, 6)
	await era(PAST)
	await step(30.7, 5.5, "sube al suelo del túnel")
	await step(32.0, 6.5, "sube a la caja C")
	await step(35.0, 6.5, "salta a la caja D")
	await hop(35.7)
	check(s.gears == 2, "engranaje 2 desde la caja (%d)" % s.gears)
	await step(33.6, 5.5, "baja entre las cajas")
	await push(d, 43.0)
	check(absf(crate(d).x - 43.0) < 0.1 and absf(crate(d).y - 4.0) < 0.05, "D cae a la ranura (%s)" % crate(d))
	await walk(34.0)
	await step(31.0, 5.5, "salta la caja C hacia atrás")
	await push(c, 43.0, 8.0)
	check(absf(crate(c).x - 43.0) < 0.1 and absf(crate(c).y - 5.0) < 0.05, "C queda sobre D: la pila (%s)" % crate(c))
	await era(PRESENT)
	await walk(43.0)
	check(s.deaths == 0 and absf(feet() - 5.5) < 0.1, "de pie sobre la pila en el Presente")
	await step(44.6, 7.5, "sube a la repisa")
	# Sala 3
	await walk(45.0)
	var fb := crate_near(46, 8)
	await era(PAST)
	await push(fb, 50.0)
	check(absf(crate(fb).x - 49.0) < 0.3 and absf(crate(fb).y - 3.0) < 0.05, "la caja cae de la losa (%s)" % crate(fb))
	await walk(49.2)   # cae de la losa sobre la caja…
	await walk(48.0)   # …y baja al suelo, a su izquierda (bajo la losa)
	check(absf(feet() - 2.5) < 0.1, "baja al suelo junto a la caja (y %.2f)" % feet())
	await push(fb, 56.0)
	check(plate(2) and absf(crate(fb).y - 3.0) < 0.05, "la caja cruza el puente del Pasado y pisa e (%s)" % crate(fb))
	await step(56.0, 3.5, "sube a la caja del botón")
	await hop(56.0)
	check(s.gears == 3, "engranaje 3 (%d)" % s.gears)
	await era(PRESENT)
	await step(57.6, 0.5, "baja al foso (Presente: las zarzas son del Pasado)")
	await walk(58.0)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco en el foso (Presente)")
	await step(59.5, 2.5, "sale del foso")
	await walk(65.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("T6: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
