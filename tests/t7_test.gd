extends SceneTree
## Torre · T7 "La carcoma sube": persecución vertical. Recorre la escalada con saltos, cambios de época
## en el aire, la palanca al pasar y el ascensor, y mide el margen mínimo con la carcoma.
## También comprueba que quedarse quieto te atrapa, que la carcoma vuelve por debajo del checkpoint y que
## aterrizar en la época equivocada (peldaño que no existe o zarza encima) falla.
## godot --headless --path godot -s ../tests/t7_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/t7_carcoma.txt"
var fails := 0
var s
var tm
var min_gap := INF
var pause := 0.0   # duda antes de cada salto (pasada "humana")


func check(c: bool, m: String) -> void:
	print("%s %s" % ["PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func _initialize() -> void:
	physics_frame.connect(func() -> void:
		if s != null and is_instance_valid(s) and s.chase and not s.finished and not s.player.is_dead():
			min_gap = minf(min_gap, s.player.global_position.y - s.chase.front))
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


## Salta hacia `x`; si `e` >= 0, cambia a esa época en el aire (tras `delay` s).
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
	if pause > 0.0:
		await create_timer(pause).timeout
	var y := await hop(x, e)
	check(absf(y - expect) < 0.12 and s.deaths == 0, "%s (x %.1f, y %.2f; esperado %.1f)" % [label, px(), y, expect])


func walk(x: float, seconds := 3.0) -> void:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool: return absf(px() - x) < 0.2, seconds)
	Input.action_release(dir)
	await create_timer(0.05).timeout


func steer(tx: float) -> void:
	var d := tx - px()
	Input.action_release("move_left")
	Input.action_release("move_right")
	if absf(d) > 0.12:
		Input.action_press("move_right" if d > 0.0 else "move_left")


## Viaje en el ascensor: `plan` = [[pies >= y, época, x], ...]. Termina al llegar a `top` o al morir.
func ride(plan: Array, top: float, seconds := 10.0, settle := true) -> bool:
	var i := 0
	var tx := px()
	var d0: int = s.deaths
	var t := 0.0
	while t < seconds and s.deaths == d0:
		while i < plan.size() and feet() >= plan[i][0]:
			tm.set_era(plan[i][1])
			tx = plan[i][2]
			i += 1
		steer(tx)
		if feet() >= top - 0.05 and (s.player.is_on_floor() or not settle):
			break
		await physics_frame
		t += 1.0 / 60.0
	steer(px())
	return s.deaths == d0


## Corre por el último peldaño, mueve la palanca al pasar (sin pararse) y salta al ascensor.
func run_lever() -> void:
	Input.action_press("move_right")
	await wait_for(func() -> bool: return px() >= 19.7, 2.0)
	Input.action_press("move_down")
	await physics_frame
	await physics_frame
	Input.action_release("move_down")
	Input.action_release("move_right")
	await hop(23.0, PRESENT)
	check(s.deaths == 0 and s.player.is_on_floor() and feet() >= 12.4 and px() > 21.6, "salta al ascensor (y %.2f)" % feet())


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	min_gap = INF
	s.player.died.connect(func() -> void:
		print("  · muere en x %.2f y %.2f (%s)" % [px(), feet(), "Pasado" if tm.era == PAST else "Presente"]))
	await era(PRESENT)


## Tramo 1 entero (escalera de épocas) hasta el último peldaño.
func climb_1(gear := false) -> void:
	await era(PAST)
	await step(3.0, 2.5, "peldaño 1 (Pasado)")
	await step(7.0, 4.5, "peldaño 2 (cambio al Presente en el aire)", PRESENT)
	await step(11.0, 6.5, "peldaño 3 (Pasado)", PAST)
	if gear:
		await hop(11.0)
		check(s.gears == 1, "engranaje 1 desde el peldaño 3 (%d)" % s.gears)
	await step(15.0, 8.5, "peldaño 4 (Presente)", PRESENT)
	await step(18.6, 10.5, "peldaño 5 (Pasado)", PAST)


func full_route(gears: bool) -> void:
	await load_stage()
	await climb_1(gears)
	await run_lever()
	check(s.level.lever_on[0], "mueve la palanca al pasar, sin pararse")
	check(await ride([[16.0, PAST, 23.0], [19.2, PAST, 22.0], [20.2, PRESENT, 22.0]], 26.5),
		"ascensor: Presente, Pasado y Presente (y %.2f)" % feet())
	if gears: check(s.gears == 2, "engranaje 2 a un lado del ascensor (%d)" % s.gears)
	await walk(19.0)
	await era(PAST)
	await step(14.0, 28.5, "plataforma con zarza del Presente: aterriza en el Pasado")
	await step(10.6, 30.5, "zarza del Pasado: aterriza en el Presente", PRESENT)
	if gears:
		await hop(11.3)
		check(s.gears == 3, "engranaje 3 desde el borde (%d)" % s.gears)
	await walk(9.5)
	await step(5.0, 32.5, "zarza del Presente: Pasado", PAST)
	await step(2.0, 34.5, "zarza del Pasado: Presente", PRESENT)
	await step(7.5, 36.5, "la repisa de la meta")
	await walk(8.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)
	print("  al llegar a la meta (%.1f s): Lía en y %.1f, la carcoma en y %.1f" % [s.elapsed, feet(), s.chase.front])
	print("  margen mínimo con la carcoma: %.1f casillas (%.1f s a %.1f/s)" % [min_gap, min_gap / s.chase.speed, s.chase.speed])
	check(min_gap > 3.0, "margen mínimo > 3 casillas")



func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	check(s.chase != null and s.chase.vertical, "la carcoma es vertical")
	var f0: float = s.chase.front
	await create_timer(3.0).timeout
	check(s.chase.front > f0 + 2.0, "la carcoma sube (%.1f → %.1f)" % [f0, s.chase.front])
	check(await wait_for(func() -> bool: return s.deaths >= 1, 10.0), "quieto en el suelo, la carcoma te atrapa")
	await create_timer(0.5).timeout
	check(s.chase.front < feet() - 5.0, "tras atraparte, la carcoma vuelve por debajo (%.1f, Lía %.1f)" % [s.chase.front, feet()])
	await load_stage()
	await era(PRESENT)
	var y := await hop(3.0)
	check(y < 1.0, "en el Presente el peldaño 1 (del Pasado) no existe (y %.2f)" % y)
	# Aterrizar en la plataforma con zarza del Presente sin cambiar al Pasado
	await load_stage()
	s.player.global_position = Vector3(18.0, 26.5, 0)
	s.chase.reset_to(Vector3(18.0, 26.5, 0))
	await create_timer(0.3).timeout
	await hop(14.0)
	check(s.deaths == 1, "aterrizar en la zarza del Presente sin cambiar al Pasado mata")

	# --- Recorrido completo ---
	await full_route(true)
	# --- Pasada lenta: 0,5 s de duda antes de cada salto ---
	pause = 0.5
	await full_route(false)
	pause = 0.0

	# --- Eco: pegado a la pared, entre la zarza x y la z ---
	await load_stage()
	await climb_1()
	await run_lever()
	check(await ride([[15.2, PRESENT, 24.1], [17.0, PAST, 23.0], [20.0, PRESENT, 23.0]], 26.5), "ascensor pegado a la pared (y %.2f)" % feet())
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco")

	print("T7: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
