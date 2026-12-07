extends SceneTree
## Torre · T3 "La raíz equivocada": lo recorre con saltos, empujones y siembras reales.
## También comprueba las salidas falsas: la caja por el borde equivocado o hacia el muro vuelve a
## su sitio, y con la semilla equivocada plantada el túnel de la meta queda tapado hasta arrancarla.
## godot --headless --path godot -s ../tests/t3_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/t3_raiz.txt"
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


func hop(x: float) -> float:
	var dir := "move_right" if x > s.player.global_position.x else "move_left"
	Input.action_press("jump")
	Input.action_press(dir)
	var airborne := false
	for i in 150:
		await physics_frame
		if absf(s.player.global_position.x - x) < 0.25:
			Input.action_release(dir)
		if not s.player.is_on_floor():
			airborne = true
		elif airborne and i > 5:
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await create_timer(0.2).timeout
	return s.player.global_position.y


func walk(x: float, seconds := 4.0) -> void:
	var dir := "move_right" if x > s.player.global_position.x else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool: return absf(s.player.global_position.x - x) < 0.2, seconds)
	Input.action_release(dir)
	await create_timer(0.25).timeout


func step(x: float, expect: float, label: String) -> void:
	var y := await hop(x)
	check(absf(y - expect) < 0.12 and s.deaths == 0, "%s (x %.1f, y %.2f; esperado %.1f)" % [label, s.player.global_position.x, y, expect])


func crate_near(x: float) -> int:
	var best := -1
	var pos: Array = s.level.crate_positions()
	for i in pos.size():
		if best == -1 or absf(pos[i].x - x) < absf(pos[best].x - x):
			best = i
	return best


## Empuja la caja `i` hacia `x` hasta que llegue, caiga o se pare.
func push(i: int, x: float, seconds: float) -> void:
	var dir := "move_right" if x > s.level.crate_positions()[i].x else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool:
		var c: Vector3 = s.level.crate_positions()[i]
		return absf(c.x - x) < 0.1 or c.y < s.player.global_position.y - 0.6, seconds)
	Input.action_release(dir)
	await create_timer(1.0).timeout   # que termine de caer


func plant_here() -> void:
	Input.action_press("move_down")
	await create_timer(0.3).timeout
	Input.action_release("move_down")
	await create_timer(0.2).timeout


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	await era(PRESENT)


func _run() -> void:
	tm = root.get_node("TimeManager")
	root.get_node("Game").stage_key = ""
	await load_stage()
	check(s.level.allow_uproot, "en solitario se pueden arrancar brotes")
	# --- Sala 1 · desde arriba ---
	await walk(5.0)
	await era(PAST)
	await plant_here()
	check(s.level._seeds[0]["planted"], "planta la semilla 1")
	await era(PRESENT)
	await walk(6.0)
	await step(7.6, 3.5, "copa +2")
	await walk(8.2)
	await step(10.5, 5.5, "copa +4")
	await walk(11.2)
	await step(14.0, 7.5, "sube a la repisa de la caja")
	await era(PAST)
	await step(18.0, 7.5, "salta por encima de la caja (en el Pasado)")
	var a := crate_near(16.0)
	await push(a, 11.0, 4.0)
	var ca: Vector3 = s.level.crate_positions()[a]
	check(absf(ca.x - 12.0) < 0.6 and absf(ca.y - 2.0) < 0.1, "la caja cae por el borde izquierdo (x %.2f, y %.2f)" % [ca.x, ca.y])
	await era(PRESENT)
	check(s.level._plate_on(0), "en el Presente la caja pisa el botón 4 y abre Q")
	await walk(19.8)
	await step(24.0, 1.5, "salta desde la repisa por encima del foso")
	await walk(23.4)
	await hop(19.6)
	check(s.gears == 1 and s.deaths == 0, "engranaje sobre el foso, saltando desde el suelo (%d)" % s.gears)
	await hop(23.8)
	await walk(28.0)
	check(s.player.global_position.x > 27.0, "cruza la puerta Q (x %.1f)" % s.player.global_position.x)
	# --- Sala 2 · una caja, dos usos ---
	await era(PAST)
	await walk(42.6)
	await step(45.8, 1.5, "salta la caja hasta el pie del muro")
	var b := crate_near(44.0)
	await push(b, 38.0, 6.0)
	check(absf(s.level.crate_positions()[b].x - 38.0) < 0.2, "caja sobre el botón 5 (x %.2f)" % s.level.crate_positions()[b].x)
	await walk(39.1)
	await step(38.2, 2.5, "sube a la caja")
	await hop(38.2)
	check(s.gears == 2, "engranaje alto: solo desde la caja (%d)" % s.gears)
	await walk(42.0)
	await plant_here()
	check(s.level._seeds[1]["planted"], "planta la semilla 2")
	await era(PRESENT)
	check(s.level._plate_on(1), "botón 5 pisado: W abierta")
	await walk(44.2)
	await step(45.6, 3.5, "copa +2 junto al muro")
	await step(49.5, 5.5, "sube a la meseta")
	await walk(58.0)
	check(s.player.global_position.x > 56.0, "cruza la puerta W (x %.1f)" % s.player.global_position.x)
	await walk(63.0)
	check(absf(s.player.global_position.y - 1.5) < 0.1 and s.deaths == 0, "baja de la meseta")
	# --- Sala 3 · la raíz equivocada ---
	await era(PAST)
	await walk(68.0)
	await plant_here()
	await walk(85.0)
	await plant_here()
	check(s.level._seeds[2]["planted"] and s.level._seeds[3]["planted"], "planta las dos semillas (A y la equivocada B)")
	# Las copas tapan el paso por el suelo en el Presente: se vuelve por el Pasado
	await walk(70.3)
	await era(PRESENT)
	await step(71.6, 3.5, "copa +2 de A")
	await walk(71.0)
	await hop(71.0)
	check(s.gears == 3, "engranaje sobre la primera copa (%d/3)" % s.gears)
	await walk(73.3)
	await step(75.2, 5.5, "copa +4 de A")
	await walk(75.9)
	await step(79.0, 7.5, "sube a la repisa del túnel")
	await walk(90.0, 2.0)
	check(s.player.global_position.x < 84.8, "la copa de B tapa el túnel (x %.1f)" % s.player.global_position.x)
	# Arrancar B: en el Pasado ese tramo no tiene suelo y se cae junto a la semilla
	await era(PAST)
	await walk(85.2)
	await wait_for(func() -> bool: return s.player.is_on_floor() and s.player.global_position.y < 2.0, 2.0)
	await walk(85.0)
	Input.action_press("move_down")
	await create_timer(0.4).timeout
	check(not s.level._seeds[3]["planted"], "arranca el brote de B")
	await create_timer(0.4).timeout
	check(not s.level._seeds[3]["planted"], "mantener abajo no lo vuelve a plantar")
	Input.action_release("move_down")
	# Eco: por el suelo del Pasado sobre los pinchos
	await walk(96.0)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco (suelo del Pasado)")
	await walk(70.3)
	await era(PRESENT)
	await step(71.6, 3.5, "otra vez a la copa +2")
	await walk(73.3)
	await step(75.2, 5.5, "copa +4")
	await walk(75.9)
	await step(79.0, 7.5, "repisa del túnel")
	await walk(97.0)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "sin la copa de B, cruza el túnel y llega a la meta")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)
	print("  muertes %d, x %.1f" % [s.deaths, s.player.global_position.x])
	# --- Salidas falsas: la caja vuelve a su sitio ---
	await load_stage()
	s.level.plant(0, false)
	s.player.respawn(Vector3(14.5, 7.5, 0))   # a la izquierda de la caja
	await era(PAST)
	a = crate_near(16.0)
	await push(a, 22.0, 4.0)
	await create_timer(0.5).timeout
	var back: Vector3 = s.level.crate_positions()[a]
	check(absf(back.x - 16.0) < 0.1 and absf(back.y - 8.0) < 0.1, "por el borde derecho cae a los pinchos y vuelve a la repisa (%.1f, %.1f)" % [back.x, back.y])
	s.player.respawn(Vector3(43.0, 1.5, 0))
	await create_timer(0.3).timeout
	b = crate_near(44.0)
	await push(b, 48.0, 4.0)
	await create_timer(0.5).timeout
	check(absf(s.level.crate_positions()[b].x - 44.0) < 0.1, "hacia el muro cae en la ranura y vuelve a su sitio (x %.1f)" % s.level.crate_positions()[b].x)
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
