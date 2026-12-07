extends SceneTree
## Mundo 2 · 2 "Barriles a flote": las balsas flotan en la superficie de la época y llevan a Lía.
## Recorre el stage con los controles reales y comprueba las salidas falsas: saliendo del agua no se
## llega a la repisa (desde el barril sí), en el Pasado el puente de balsas queda a alturas que no se
## saltan, y nadar entre medusas mata.
## godot --headless --path godot -s ../tests/w2_2_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w2_2_barriles.txt"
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


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	check(s.level.tide.raft_positions().size() == 7, "7 balsas")
	check(absf(raft_y(13.5) - 6.8) < 0.05, "en el Presente la balsa flota (y %.2f)" % raft_y(13.5))
	await era(PAST)
	await create_timer(1.2).timeout
	check(absf(raft_y(13.5) - 1.0) < 0.05, "en el Pasado se apoya en el fondo (y %.2f)" % raft_y(13.5))
	await teleport(Vector3(13.5, 1.5, 0), PAST)
	var y := await hop(17.0)
	check(y < 2.0, "en el Pasado, desde el barril no se llega a la repisa (y %.2f)" % y)
	await load_stage()
	await teleport(Vector3(15.0, 4.0, 0), PRESENT)
	await swim_to(15.0, 5.5, 2.0)
	y = await leap(17.5)
	check(y < 9.0 and s.deaths == 0, "saliendo del agua no se llega a la repisa (y %.2f)" % y)
	await load_stage()
	await teleport(Vector3(28.5, 7.3, 0), PAST)
	await create_timer(1.5).timeout
	y = await hop(32.5)
	check(y < 3.0, "en el Pasado las balsas quedan a otra altura: no se salta a la siguiente (y %.2f)" % y)
	await load_stage()
	await teleport(Vector3(27.0, 5.0, 0), PRESENT)
	check(await wait_for(func() -> bool: return s.deaths == 1, 1.0), "nadar entre medusas mata")

	# --- Recorrido completo ---
	await load_stage()
	await walk(7.6)
	await create_timer(0.3).timeout
	check(await swim_to(8.0, 0.6, 4.0) and s.gears == 1, "engranaje 1 en el fondo (%d)" % s.gears)
	await swim_to(12.0, 5.5, 3.0)
	y = await leap(13.5)
	check(absf(y - 7.3) < 0.12 and s.deaths == 0, "sube al barril desde el agua (y %.2f)" % y)
	await step(17.0, 9.5, "desde el barril se llega a la repisa")
	# Sala 2 · puente de balsas
	await walk(22.3)
	await step(24.5, 7.3, "balsa 1")
	await step(28.6, 7.3, "balsa 2")
	# Eco: bajar con la balsa en el Pasado y volver a subir con ella en el Presente
	await era(PAST)
	await create_timer(1.3).timeout
	check(absf(feet() - 1.5) < 0.12 and s.deaths == 0, "en el Pasado la balsa baja contigo (y %.2f)" % feet())
	await walk(31.0)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco")
	await hop(28.5)
	await era(PRESENT)
	check(await wait_for(func() -> bool: return absf(feet() - 7.3) < 0.1, 3.0) and s.deaths == 0, "la marea sube la balsa contigo (y %.2f)" % feet())
	await create_timer(0.2).timeout
	await step(32.5, 7.3, "balsa 3")
	await step(36.5, 7.3, "balsa 4")
	check(s.gears == 2, "engranaje 2 en lo alto del salto (%d)" % s.gears)
	await step(40.5, 7.3, "balsa 5")
	await step(45.0, 7.5, "repisa tras el puente")
	# Sala 3 · ascensor de marea
	await era(PAST)
	await walk(52.0)
	await create_timer(0.6).timeout
	check(absf(feet() - 0.5) < 0.1 and s.deaths == 0, "en el Pasado se baja al fondo seco")
	await walk(54.8)
	await step(56.5, 1.5, "sube a la balsa en el Pasado", -1)
	await era(PRESENT)
	check(await wait_for(func() -> bool: return absf(feet() - 7.3) < 0.1, 3.0) and s.deaths == 0, "en el Presente la balsa te sube entre las medusas (y %.2f)" % feet())
	await create_timer(0.2).timeout
	await hop(57.0)
	check(s.gears == 3, "engranaje 3 sobre la balsa (%d)" % s.gears)
	await step(60.5, 9.5, "salta a la repisa de la meta")
	await walk(70.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W2-2: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
