extends SceneTree
## Mundo 2 · 7 "¡El tsunami!": persecución. La ola (5,5) persigue a Lía; se corre (7) en el
## Pasado y se nada (4,5) en el Presente solo donde hace falta, mejor con corrientes y surtidores.
## Salidas falsas: nadar el muelle en el Presente deja que la ola te alcance; el canal y la dársena
## tienen zarzas en el Pasado; los muelles, peligros del Presente.
## godot --headless --path godot -s ../tests/w2_7_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w2_7_tsunami.txt"
var fails := 0
var s
var tm


func check(c: bool, m: String) -> void:
	var g := ""
	if s != null and is_instance_valid(s) and s.chase != null:
		g = "  [ola a %.1f]" % (s.player.global_position.x - s.chase.front)
	print("%s %s%s" % ["PASS" if c else "FAIL", m, g])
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


var min_gap := 99.0


func gap() -> float:
	return px() - s.chase.front


func track() -> void:
	while is_instance_valid(s) and not s.finished:
		if not s.player.is_dead() and s.chase._wait <= 0.0:
			min_gap = minf(min_gap, gap())
		await physics_frame


## En una corriente: se deja llevar hacia la derecha hasta `x`, subiendo o bajando hacia `y`.
func ride(x: float, y: float, seconds := 3.0) -> void:
	var t := 0.0
	Input.action_press("move_right")
	while px() < x and t < seconds:
		Input.action_release("jump")
		Input.action_release("move_down")
		if y - feet() > 0.25:
			Input.action_press("jump")
		elif y - feet() < -0.25:
			Input.action_press("move_down")
		await physics_frame
		t += 1.0 / 60.0
	release_all()


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	check(s.chase != null and s.chase.wave, "hay ola")
	check(s.player.in_water(), "en el Presente el muelle está inundado: se nada")
	Input.action_press("move_right")
	check(await wait_for(func() -> bool: return s.deaths == 1, 9.0), "nadando por el muelle, la ola te alcanza (x %.1f)" % px())
	release_all()
	await load_stage()
	await era(PAST)
	await walk(20.5)
	await hop(26.0)
	check(s.deaths == 1, "en el Pasado el canal tiene zarzas")
	await load_stage()
	await teleport(Vector3(30.0, 5.5, 0), PRESENT)
	await swim_to(34.0, 5.6, 2.0)
	check(s.deaths == 1, "en el Presente el muelle tiene peligros")
	await load_stage()
	await teleport(Vector3(38.0, 5.5, 0), PAST)
	await walk(44.0, 1.5)
	check(px() < 39.7, "en el Pasado el muro no deja pasar (x %.1f)" % px())
	await load_stage()
	await teleport(Vector3(46.0, 5.5, 0), PAST)
	var y := await hop(50.0)
	check(y < 9.0, "en el Pasado no se sube al espigón (y %.2f)" % y)

	# --- Recorrido completo ---
	await load_stage()
	await era(PAST)
	track()
	await walk(19.8, 4.0)
	await era(PRESENT)
	await swim_to(24.0, 6.4, 2.0)
	Input.action_press("jump")
	Input.action_press("move_right")
	await wait_for(func() -> bool: return px() > 29.7, 2.5)
	release_all()
	check(s.gears == 1 and s.deaths == 0, "engranaje 1 sobre la corriente del canal (%d)" % s.gears)
	await era(PAST)
	await create_timer(0.3).timeout
	check(absf(feet() - 5.5) < 0.1, "en el Pasado, al muelle")
	await walk(38.3, 3.0)
	check(s.deaths == 0, "corre en el Pasado entre los peligros del Presente")
	await era(PRESENT)
	await swim_to(42.6, 6.4, 2.0)
	await era(PAST)
	await create_timer(0.2).timeout
	await walk(46.3, 2.0)
	check(s.deaths == 0 and px() > 42.0, "nada el muro del Pasado en el Presente")
	await era(PRESENT)
	Input.action_press("move_right")
	await wait_for(func() -> bool: return px() > 46.9, 1.0)
	Input.action_release("move_right")
	await wait_for(func() -> bool: return feet() > 10.0, 3.0)
	Input.action_press("move_right")
	await wait_for(func() -> bool: return s.player.is_on_floor() and px() > 49.0, 2.0)
	release_all()
	check(absf(feet() - 9.5) < 0.1 and s.gears == 2, "el surtidor sube al espigón: engranaje 2 (y %.2f, %d)" % [feet(), s.gears])
	await walk(64.6, 3.0)
	await create_timer(0.2).timeout
	await ride(69.5, 1.5)
	check(s.gears == 3, "engranaje 3 en la zambullida (%d)" % s.gears)
	await ride(74.2, 0.5)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco en el fondo")
	await ride(87.4, 6.5)
	await era(PAST)
	await create_timer(0.2).timeout
	check(absf(feet() - 5.5) < 0.1 and s.deaths == 0, "sale de la dársena al último muelle (y %.2f)" % feet())
	await walk(112.0, 5.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)
	print("  · ventaja mínima sobre la ola: %.2f" % min_gap)
	check(min_gap > 1.0, "la ola no llega a rozarla (%.2f)" % min_gap)

	print("W2-7: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
