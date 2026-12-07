extends SceneTree
## Mundo 2 · Jefe "El Leviatán": las agallas están acorazadas bajo el agua y se rompen al tocarlas
## al aire. Comprueba las reglas (coraza, alcance en cada época, el coletazo mata) y vence al jefe
## con los ataques apagados (son aleatorios en el tiempo; se prueban aparte).
## godot --headless --path godot -s ../tests/w2_jefe_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w2_jefe.txt"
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


func boss():
	return s.boss


## Índice de la agalla en la columna `x` (el orden del mapa es de arriba abajo).
func gill(x: float) -> int:
	var ps: Array = boss().gill_positions()
	for i in ps.size():
		if absf(ps[i].x - x) < 0.1:
			return i
	return -1


func jump_up(seconds := 1.0) -> void:
	Input.action_press("jump")
	await create_timer(seconds).timeout
	release_all()


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Reglas ---
	await load_stage()
	check(boss() != null and boss().has_method("gills_total") and boss().gills_total() == 4, "4 agallas")
	check(not boss().exposed(gill(12)) and boss().exposed(gill(20)), "en el Presente la agalla baja está bajo el agua y la alta al aire")
	await era(PAST)
	check(boss().exposed(gill(12)), "en el Pasado el agua baja y la deja al aire")
	await load_stage()
	boss().attacks = false
	await teleport(Vector3(12.0, 6.3, 0), PRESENT)
	await create_timer(0.3).timeout
	check(boss().broken == 0, "acorazada bajo el agua: tocarla no hace nada")
	await load_stage()
	boss().attacks = false
	await teleport(Vector3(20.0, 0.5, 0), PAST)
	await jump_up(1.2)
	check(boss().broken == 0, "en el Pasado la agalla alta no se alcanza")
	await load_stage()
	boss().attacks = false
	await teleport(Vector3(34.6, 8.0, 0), PRESENT)
	await jump_up(1.2)
	check(boss().broken == 0, "saltando desde el agua no se llega a la más alta")
	await load_stage()
	await teleport(Vector3(15.0, 0.5, 0), PAST)
	check(await wait_for(func() -> bool: return s.deaths >= 1, 6.0), "quedarse quieta: el coletazo mata")

	# --- Combate (sin ataques) ---
	await load_stage()
	boss().attacks = false
	await walk(6.6)
	await create_timer(0.4).timeout
	check(s.player.in_water(), "al agua del Presente")
	await swim_to(12.0, 6.3, 4.0)
	check(boss().broken == 0, "junto a la agalla 1, acorazada")
	await era(PAST)
	check(await wait_for(func() -> bool: return boss().broken == 1, 0.5), "al Pasado: el agua baja y la rompe")
	await create_timer(0.5).timeout
	await era(PRESENT)
	await swim_to(20.0, 8.0, 4.0)
	await jump_up(1.0)
	check(boss().broken == 2, "agalla 2 saltando fuera del agua")
	await create_timer(0.6).timeout
	await swim_to(20.0, 8.0, 2.0)
	await swim_to(28.0, 8.0, 4.0)
	await swim_to(28.0, 6.3, 2.0)
	check(boss().broken == 2 and s.deaths == 0, "baja entre las medusas hasta la agalla 3")
	await era(PAST)
	check(await wait_for(func() -> bool: return boss().broken == 3, 0.5), "al Pasado: rota la agalla 3")
	await create_timer(0.5).timeout
	await era(PRESENT)
	await swim_to(33.3, 8.0, 4.0)
	var y := await leap(35.5)
	check(absf(y - 9.3) < 0.15 and s.deaths == 0, "sube a la balsa (y %.2f)" % y)
	await hop(35.5)
	check(boss().broken == 4, "agalla 4 saltando desde la balsa")
	check(await wait_for(func() -> bool: return s.finished, 4.0), "el Leviatán se calma: fin del stage")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W2-J: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
