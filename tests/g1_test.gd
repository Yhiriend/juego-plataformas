extends SceneTree
## Torre · G1 "Guardián: el Autómata del Péndulo". Pone los tres frenos con saltos, cambios de época
## y empujones reales, esperando cada vez el hueco entre dos pasadas del péndulo (como haría alguien
## que lo mira venir). Comprueba también las salidas falsas: tu peso no pone el freno, el péndulo
## mata en las copas, en el Pasado no ataca, por el suelo se pasa por debajo, y cambiar al Pasado en
## una copa te tira a las zarzas.
## godot --headless --path godot -s ../tests/g1_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/g1_automata.txt"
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
	await create_timer(0.05).timeout
	return feet()


func step(x: float, expect: float, label: String, e := -1, delay := 0.15) -> void:
	var y := await hop(x, e, delay)
	check(absf(y - expect) < 0.12 and s.deaths == 0, "%s (x %.1f, y %.2f; esperado %.1f)" % [label, px(), y, expect])


func walk(x: float, seconds := 5.0) -> void:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool: return absf(px() - x) < 0.2, seconds)
	Input.action_release(dir)
	await create_timer(0.05).timeout


func plant_here() -> void:
	Input.action_press("move_down")
	await create_timer(0.3).timeout
	Input.action_release("move_down")
	await create_timer(0.2).timeout


func teleport(p: Vector3, e: int) -> void:
	tm.set_era(e)
	s.player.global_position = p
	s.player.velocity = Vector3.ZERO
	await create_timer(0.2).timeout


## ¿Toca el péndulo (brazo o bola) la zona [x0, x1] × [y0, y1] con el ángulo `a`?
func swept(a: float, x0: float, x1: float, y0: float, y1: float) -> bool:
	var b = s.boss
	for y in [y0, (y0 + y1) * 0.5, y1]:
		var bob_y: float = b.pivot.y - b.length * cos(a)
		if y < bob_y:
			continue   # por debajo de la bola no llega el brazo
		var ax: float = b.pivot.x + (b.pivot.y - y) * tan(a)
		if ax > x0 - 1.0 and ax < x1 + 1.0:
			return true
	var bob: Vector3 = b.pivot + Vector3(b.length * sin(a), -b.length * cos(a), 0)
	return bob.x > x0 - 1.6 and bob.x < x1 + 1.6 and bob.y > y0 - 1.6 and bob.y < y1 + 2.0


## Espera a que el péndulo deje libre la zona durante los próximos `need` segundos.
func wait_gap(x0: float, x1: float, y0: float, y1: float, need: float) -> void:
	var b = s.boss
	for i in 900:
		var ok := true
		var w: float = TAU / b.period()
		var t := 0.0
		while t < need:
			if swept(b.amplitude * sin(b.phase + w * t), x0, x1, y0, y1):
				ok = false
				break
			t += 1.0 / 60.0
		if ok:
			return
		await physics_frame


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	s.player.died.connect(func() -> void:
		print("  · muere en x %.2f y %.2f (%s)" % [px(), feet(), "Pasado" if tm.era == PAST else "Presente"]))
	await era(PRESENT)


func crate_y(i: int) -> float:
	return s.level.crate_positions()[i].y


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""

	# --- Salidas falsas ---
	await load_stage()
	check(s.boss != null and s.boss.brakes_total() == 3, "Guardián con 3 frenos")
	await teleport(Vector3(5, 0.5, 0), PRESENT)
	await create_timer(0.3).timeout
	check(s.level._plate_on(0) and s.boss.brakes == 0, "pisar tú el freno no basta")
	await teleport(Vector3(26.5, 0.5, 0), PRESENT)
	await create_timer(7.0).timeout
	check(s.deaths == 0, "por el suelo, el péndulo pasa por encima")
	s.level.plant(0, false)
	await teleport(Vector3(14.5, 5.5, 0), PRESENT)
	check(await wait_for(func() -> bool: return s.deaths >= 1, 7.0), "quieto en una copa, el péndulo te barre")
	await load_stage()
	await teleport(Vector3(8.0, 9.5, 0), PAST)
	await create_timer(7.0).timeout
	check(s.deaths == 0, "en el Pasado el autómata está en construcción: no ataca")
	s.level.plant(0, false)
	await teleport(Vector3(14.5, 5.5, 0), PRESENT)
	await era(PAST)
	check(await wait_for(func() -> bool: return s.deaths >= 1, 2.0), "cambiar al Pasado en una copa te tira a las zarzas")

	# --- Recorrido completo ---
	await load_stage()
	var p0: float = s.boss.period()
	# Freno 1 · copas (izquierda)
	await era(PAST)
	await hop(26.6)
	await walk(22.6)
	await step(20.8, 1.5, "escalón de la semilla 1")
	await plant_here()
	check(s.level._seeds[0]["planted"], "planta la semilla 1")
	await era(PRESENT)
	await wait_gap(5.0, 22.0, 3.5, 12.0, 3.0)
	await step(17.5, 3.5, "copa 1")
	await step(14.5, 5.5, "copa 2")
	await step(11.5, 7.5, "copa 3")
	await step(8.6, 9.5, "repisa de la caja 1")
	await era(PAST)
	Input.action_press("move_left")
	await wait_for(func() -> bool: return crate_y(1) < 9.8, 4.0)
	Input.action_release("move_left")
	check(await wait_for(func() -> bool: return s.boss.brakes == 1, 2.0), "caja 1 sobre el freno 1")
	check(s.boss.period() < p0, "el péndulo se acelera (%.1f → %.1f s)" % [p0, s.boss.period()])
	await walk(10.6)     # baja en el Pasado (sin copas) junto a las zarzas
	await create_timer(0.6).timeout
	check(s.deaths == 0 and feet() < 0.6, "baja de la repisa en el Pasado")
	await era(PRESENT)   # las zarzas del suelo son del Pasado
	await walk(19.4)
	await era(PAST)      # (saltar los escalones en el Pasado: el péndulo no ataca)
	await hop(22.6)
	await walk(27.2)
	await hop(30.6)
	await walk(32.0)
	await step(33.3, 1.5, "escalón de la semilla 2")
	# Freno 2 · copa, andamio del Pasado y copa (derecha)
	await plant_here()
	check(s.level._seeds[2]["planted"], "planta la semilla 2")
	await era(PRESENT)
	await wait_gap(33.0, 41.0, 1.5, 8.0, 1.4)
	await step(36.5, 3.5, "copa 1")
	await step(39.5, 5.5, "andamio del Pasado (cambio en el aire)", PAST)
	await wait_gap(41.0, 49.0, 5.5, 12.0, 1.6)
	await step(42.5, 7.5, "copa 2 (cambio al Presente en el aire)", PRESENT)
	await step(45.6, 9.5, "repisa de la caja 2")
	await era(PAST)
	Input.action_press("move_right")
	await wait_for(func() -> bool: return crate_y(2) < 9.8, 4.0)
	Input.action_release("move_right")
	check(await wait_for(func() -> bool: return s.boss.brakes == 2, 2.0), "caja 2 sobre el freno 2")
	await walk(43.4)
	await create_timer(0.6).timeout
	check(s.deaths == 0 and feet() < 0.6, "baja de la repisa en el Pasado")
	await era(PRESENT)
	await walk(35.3)
	await era(PAST)
	await hop(31.8)
	await walk(30.4)
	await step(28.6, 1.5, "escalón de la semilla 3")
	# Freno 3 · la columna del centro
	await plant_here()
	check(s.level._seeds[1]["planted"], "planta la semilla 3")
	await era(PRESENT)
	await wait_gap(22.0, 32.0, 1.5, 8.0, 1.4)
	await step(25.0, 3.5, "copa A")
	await walk(26.2)
	await step(28.0, 5.5, "andamio B (Pasado, cambio en lo alto del salto)", PAST, 0.3)
	await walk(27.2)
	await step(25.0, 7.5, "andamio C")
	await walk(26.2)
	await step(30.0, 9.5, "andamio D")
	await walk(29.2)
	await wait_gap(21.0, 32.0, 9.0, 16.0, 1.3)
	await step(25.0, 11.5, "copa E (cambio al Presente en el aire)", PRESENT)
	await step(22.8, 13.5, "repisa de la caja 3")
	await era(PAST)
	Input.action_press("move_left")
	await wait_for(func() -> bool: return crate_y(0) < 13.8, 4.0)
	Input.action_release("move_left")
	check(await wait_for(func() -> bool: return s.boss.brakes == 3, 2.0), "caja 3 sobre el freno 3")
	check(await wait_for(func() -> bool: return s.finished, 4.0), "el autómata se detiene: stage superado")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("G1: %d fallos" % fails)
	quit(1 if fails > 0 else 0)
