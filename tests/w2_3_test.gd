extends SceneTree
## Mundo 2 · 3 "El faro": escalada. Empieza en el Pasado; escalones del Pasado hasta la ventana,
## bajar a por el Eco y subir nadando en el Presente (5 s de aire), escalera de caracol con
## escalones de cada época, y el ascensor del faro (palanca solo del Pasado).
## Salidas falsas: en el Presente el pozo izquierdo ahoga, la ventana tiene medusa, la palanca no
## se mueve en el Presente y sin el escalón del Presente no se llega al faro.
## godot --headless --path godot -s ../tests/w2_3_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w2_3_faro.txt"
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


func step(x: float, expect: float, label: String, e := -1) -> void:
	var y := await hop(x, e, 0.3)
	check(absf(y - expect) < 0.12 and s.deaths == 0, "%s (x %.1f, y %.2f; esperado %.1f)" % [label, px(), y, expect])


func pull_lever() -> void:
	Input.action_press("move_down")
	await physics_frame
	await physics_frame
	Input.action_release("move_down")
	await create_timer(0.1).timeout


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	check(tm.era == PAST and not s.player.in_water(), "empieza en el Pasado, en el sótano seco")
	await era(PRESENT)
	Input.action_press("jump")
	check(await wait_for(func() -> bool: return s.deaths == 1, 7.0), "en el Presente el pozo izquierdo ahoga (techo cerrado)")
	release_all()
	await load_stage()
	await teleport(Vector3(9.0, 9.0, 0), PRESENT)
	await swim_to(15.0, 9.0, 2.0)
	check(s.deaths == 1, "la ventana tiene medusa en el Presente")
	await load_stage()
	await teleport(Vector3(4.0, 25.6, 0), PRESENT)
	await pull_lever()
	check(not s.level.lever_on[0], "en el Presente la palanca no se mueve")
	await era(PAST)
	await pull_lever()
	check(s.level.lever_on[0], "en el Pasado sí")
	await walk(1.5, 1.0)
	check(await wait_for(func() -> bool: return feet() > 35.4, 6.0), "el ascensor sube (y %.2f)" % feet())
	await create_timer(0.2).timeout
	var y := await hop(5.5)
	check(y < 35.0, "en el Pasado no está el último escalón (y %.2f)" % y)

	# --- Recorrido completo ---
	await load_stage()
	await walk(3.0)
	await step(4.5, 2.5, "escalón 1 del Pasado")
	await step(6.5, 4.5, "escalón 2")
	await step(8.5, 6.5, "escalón 3")
	await step(11.5, 8.5, "la ventana")
	await walk(14.0)
	check(absf(feet() - 8.5) < 0.1 and tm.era == PAST, "cruza la ventana en el Pasado")
	await walk(16.5, 2.0)   # cae al fondo seco del pozo derecho
	await create_timer(0.8).timeout
	check(absf(feet() - 0.5) < 0.1 and s.deaths == 0, "baja al fondo del pozo derecho")
	await walk(20.0)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco")
	await era(PRESENT)
	check(s.player.head_under(), "en el Presente, bajo el agua")
	await swim_to(16.0, 5.6, 2.0)
	check(s.gears == 1, "engranaje 1 subiendo a nado (%d)" % s.gears)
	await swim_to(16.8, 14.6, 3.0)
	print("  · aire al llegar a la superficie: %.2f s" % s.player.breath)
	y = await leap(19.5)
	check(absf(y - 17.5) < 0.1 and s.deaths == 0, "sale nadando a la repisa (y %.2f, aire %.1f)" % [y, s.player.breath])
	# Escalera de caracol
	await walk(18.2)
	await step(13.5, 19.5, "escalón del Presente")
	if s.gears < 2:
		print("  · el engranaje 2 necesita un salto aparte")
		await hop(16.0)
	check(s.gears == 2, "engranaje 2 en el aire (%d)" % s.gears)
	if feet() < 19.0:
		await walk(18.2)
		await step(13.5, 19.5, "vuelve al escalón del Presente")
	await step(10.5, 21.5, "escalón del Pasado (cambia en el aire)", PAST)
	await step(7.5, 23.5, "escalón del Presente (cambia en el aire)", PRESENT)
	await step(5.0, 25.5, "repisa de la palanca")
	# El ascensor del faro
	await era(PAST)
	await walk(2.6)
	await pull_lever()
	check(s.level.lever_on[0], "mueve la palanca en el Pasado")
	await walk(1.5, 1.0)
	check(await wait_for(func() -> bool: return feet() > 35.4, 6.0) and s.deaths == 0, "sube con el ascensor (y %.2f)" % feet())
	await create_timer(0.2).timeout
	await hop(2.0)
	check(s.gears == 3, "engranaje 3 sobre el ascensor (%d)" % s.gears)
	await step(4.5, 37.5, "último escalón, del Presente (cambia en el aire)", PRESENT)
	await step(8.0, 39.5, "sube al faro")
	await walk(18.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W2-3: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
