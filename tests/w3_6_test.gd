extends SceneTree
## Mundo 3 · 6 "Las prensas": prensas a compás; el eco las sostiene arriba pisando su botón.
## godot --headless --path godot -s ../tests/w3_6_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/w3_6_prensas.txt"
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
		print("  · muere en x %.2f y %.2f (%s)" % [px(), feet(), "Pasado" if tm.era == PAST else "Presente"]))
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




## ¿La prensa en x está bajando, abajo o aún baja (no se puede estar debajo) dentro de dt s?
func blocked_at(x: float, dt: float) -> bool:
	var pr = s.level.presses
	var local := fposmod(pr.clock + dt - x * pr.step, pr.period)
	return local > s.level.presses.WARN - 0.05 and local < s.level.presses.WARN + 0.25 + s.level.presses.HOLD + 0.5


## ¿Se puede ir corriendo desde x0 pasando bajo las prensas `xs` empezando dentro de `delay` s?
func path_clear(xs: Array, x0: float, delay := 0.0) -> bool:
	for x in xs:
		var dt: float = delay + 0.08 + absf(float(x) - x0) / 7.0
		for e in [-0.12, 0.0, 0.12]:
			if blocked_at(x, dt + e):
				return false
	return true


## Prueba todas las fases del compás: ¿hay alguna en que se cruce corriendo?
func ever_clear(xs: Array, x0: float) -> bool:
	var d := 0.0
	while d < s.level.presses.period:
		if path_clear(xs, x0, d):
			return true
		d += 0.02
	return false


## Saltito (toque breve de salto) hasta x: para subirse a un escalón de 1.
func short_hop(x: float) -> float:
	Input.action_press("jump")
	Input.action_press("move_right" if x > px() else "move_left")
	var airborne := false
	for i in 90:
		await physics_frame
		if i == 5:
			Input.action_release("jump")
		if absf(px() - x) < 0.2:
			Input.action_release("move_right")
			Input.action_release("move_left")
		if not s.player.is_on_floor():
			airborne = true
		elif airborne:
			break
	release_all()
	return feet()


func cross(xs: Array, to: float) -> void:
	await wait_for(func() -> bool: return path_clear(xs, px()), 6.0)
	await walk(to)


func press_at_top(xs: Array) -> bool:
	for p in s.level.presses._presses:
		if xs.has(int(p["x"])) and (p["body"] as Node3D).position.y < p["top"] - 0.01:
			return false
	return true


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""
	await load_stage()
	check(s.level.presses.count() == 24, "24 prensas (%d)" % s.level.presses.count())

	# --- Sala 1: al compás ---
	await walk(5.5)
	await cross([7], 8.5)
	await cross([10, 11], 12.5)
	await cross([14], 15.5)
	check(s.deaths == 0 and px() > 15.0, "pasa las prensas sueltas al compás (x %.2f)" % px())
	# Engranaje en el hoyo bajo la prensa 17
	await wait_for(func() -> bool: return path_clear([17, 17, 17, 17, 17], 16.0, 0.0) and path_clear([17], 17.0, 1.3), 6.0)
	await walk(17.0)
	await create_timer(0.15).timeout
	await hop(18.6)
	check(s.gears == 1 and s.deaths == 0, "engranaje 1 del hoyo, sin aplastarse")
	# Eco: a la cabeza de la prensa 20 cuando está abajo y de ahí a la repisa
	var pr = s.level.presses
	await wait_for(func() -> bool:
		var l := fposmod(pr.clock - 20.0 * pr.step, pr.period)
		return absf(l - (s.level.presses.WARN + 0.25)) < 0.03, 4.0)
	var y := await short_hop(20.0)
	check(absf(y - 2.5) < 0.15, "sobre la cabeza de la prensa (y %.2f)" % y)
	await wait_for(func() -> bool: return feet() > 4.2, 2.0)
	y = await hop(22.8)
	check(absf(y - 5.5) < 0.1 and s.deaths == 0, "la prensa la sube y salta a la repisa del Eco (y %.2f)" % y)
	await walk(23.0)
	check(s.level._eco.get("area") == null, "Eco perdido rescatado")
	await walk(25.0)

	# --- Sala 2: la ola ---
	var wave := range(30, 40)
	check(not ever_clear(wave, 28.5), "sola, la ola de 10 prensas no se cruza en ningún momento")
	await walk(27.0)
	await record(func() -> void: await create_timer(0.8).timeout)
	check(await wait_for(func() -> bool: return press_at_top(wave), 3.0), "con el eco en q, las prensas suben y se quedan")
	await walk(41.0)
	check(px() > 40.5 and s.deaths == 0 and s.gears == 2, "cruza la ola con el engranaje 2 (x %.2f)" % px())

	# --- Sala 3: un eco para dos cosas ---
	var row := range(49, 57)
	check(not ever_clear(row, 47.5), "sola, las prensas de la sala 3 no se cruzan")
	await walk(44.0)
	await record(func() -> void:
		await create_timer(3.2).timeout
		await walk(46.0)
		await create_timer(0.8).timeout)
	check(await wait_for(func() -> bool: return press_at_top(row), 2.0), "el eco en w sube las prensas")
	await walk(58.0)
	check(px() > 57.5 and s.deaths == 0 and s.gears == 3, "cruza con el engranaje 3 (x %.2f)" % px())
	check(not s.level._doors[2][0]["open"], "la puerta E sigue cerrada mientras el eco está en w")
	check(await wait_for(func() -> bool: return s.level._doors[2][0]["open"], 6.0), "el eco pasa a e y abre la puerta")
	await walk(60.0)
	check(s.finished, "llega a la meta")
	check(s.deaths == 0, "sin muertes")
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
