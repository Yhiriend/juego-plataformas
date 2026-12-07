extends SceneTree
## Mundo 2 · 6 "Corrientes": empujan más de lo que se nada y solo existen en una época.
## Salidas falsas: el túnel ahoga en el Pasado (sin corriente); no se nada contra una corriente;
## en el Presente la sala 3 no deja llegar al surtidor.
## godot --headless --path godot -s ../tests/w2_6_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w2_6_corrientes.txt"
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


## Cruza un tramo de la piscina: cambia a `e` en la columna neutra y nada hasta la siguiente.
func cross(e: int, to_x: float, y: float) -> void:
	await era(e)
	await swim_to(to_x, y, 3.0)


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	await teleport(Vector3(6.5, 4.0, 0), PAST)
	check(await swim_to(30.0, 1.0, 8.0) == false and s.deaths == 1, "en el Pasado (sin corriente) el túnel ahoga")
	await load_stage()
	await teleport(Vector3(37.0, 5.5, 0), PRESENT)
	await swim_to(43.0, 5.5, 3.0)
	check(px() < 38.0, "no se nada contra la corriente (x %.2f)" % px())
	await load_stage()
	await teleport(Vector3(74.0, 5.5, 0), PRESENT)
	await swim_to(83.0, 5.5, 3.0)
	check(px() < 74.5, "en el Presente la corriente no deja llegar al surtidor (x %.2f)" % px())

	# --- Recorrido completo ---
	await load_stage()
	await walk(6.6)
	await create_timer(0.3).timeout
	check(s.player.in_water(), "al agua")
	await swim_to(10.0, 1.0, 3.0)
	await swim_to(28.5, 1.0, 3.0)
	check(s.gears == 1 and s.deaths == 0, "la corriente cruza el túnel: engranaje 1 (%d, aire %.1f)" % [s.gears, s.player.breath])
	await swim_to(29.5, 6.0, 2.0)
	var y := await leap(33.0)
	check(absf(y - 8.5) < 0.1 and s.deaths == 0, "el surtidor sube a la salida (y %.2f)" % y)
	# Sala 2
	await walk(37.3)
	await create_timer(0.4).timeout
	await cross(PAST, 41.0, 4.4)
	check(absf(px() - 41.0) < 0.3, "tramo 1 (del Presente) cruzado en el Pasado (x %.2f)" % px())
	await cross(PRESENT, 45.0, 5.0)
	check(absf(px() - 45.0) < 0.3, "tramo 2 (del Pasado) cruzado en el Presente (x %.2f)" % px())
	await cross(PAST, 49.0, 4.4)
	await cross(PRESENT, 53.0, 5.5)
	await cross(PAST, 57.0, 4.4)
	await era(PRESENT)
	await swim_to(59.0, 3.6, 2.0)
	check(s.gears == 2, "engranaje 2 al fondo del último tramo (%d)" % s.gears)
	await swim_to(61.0, 5.0, 2.0)
	check(absf(px() - 61.0) < 0.3 and s.deaths == 0, "cruza la piscina (x %.2f)" % px())
	await swim_to(65.0, 6.5, 2.0)
	y = await leap(69.0)
	check(absf(y - 8.5) < 0.1 and s.deaths == 0, "sale a la repisa (y %.2f)" % y)
	# Sala 3
	await era(PAST)
	await walk(73.4, 2.0)
	await create_timer(0.6).timeout
	await swim_to(82.4, 4.6, 4.0)
	Input.action_press("move_left")
	await wait_for(func() -> bool: return s.player.is_on_floor() and px() < 81.4, 3.0)
	release_all()
	await create_timer(0.3).timeout
	check(absf(feet() - 9.5) < 0.1 and s.level._eco.get("area") == null, "el surtidor sube al nicho del Eco (y %.2f)" % feet())
	await walk(82.5, 1.0)
	check(await wait_for(func() -> bool: return s.gears == 3, 3.0), "engranaje 3 en lo alto del surtidor (%d)" % s.gears)
	Input.action_press("move_right")
	await wait_for(func() -> bool: return s.player.is_on_floor() and px() > 84.0, 3.0)
	release_all()
	check(absf(feet() - 10.5) < 0.1 and s.deaths == 0, "a la meta desde el surtidor (y %.2f)" % feet())
	await walk(93.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W2-6: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
