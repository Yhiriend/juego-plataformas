extends SceneTree
## Stages coop F "Dos mareas" y G "Prensas a cuatro manos" con dos procesos:
## godot --headless --path godot -s coop_fg_test.gd -- host|client <dir> mareas|prensas
## Anfitrión = Presente, invitada = Pasado.

var role := ""
var dir := ""
var which := ""
var fails := 0
var s


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[0]
	dir = a[1]
	which = a[2]
	_run.call_deferred()


func check(c: bool, m: String) -> void:
	print("[%s] %s %s" % [role, "PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func wait_for(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await create_timer(0.05).timeout
		t += 0.05
	return cond.call()


func stage():
	return current_scene if current_scene and current_scene.get("player") != null else null


func mark(name: String) -> void:
	var f := FileAccess.open(dir + "/" + name, FileAccess.WRITE)
	f.store_string("1")
	f.close()


func marked(name: String) -> bool:
	return FileAccess.file_exists(dir + "/" + name)


func wait_mark(name: String) -> bool:
	return await wait_for(func() -> bool: return marked(name), 40.0)


func feet() -> Vector3:
	return s.player.global_position


func walk(x: float) -> void:
	var d := "move_right" if x > feet().x else "move_left"
	Input.action_press(d)
	for i in 240:   # se comprueba cada frame de física para no pasarse
		await physics_frame
		if (feet().x >= x - 0.1) if d == "move_right" else (feet().x <= x + 0.1):
			break
	Input.action_release(d)
	await create_timer(0.2).timeout


func hop(x: float) -> float:
	var d := "move_right" if x > feet().x else "move_left"
	Input.action_press("jump")
	Input.action_press(d)
	var airborne := false
	for i in 150:
		await physics_frame
		if absf(feet().x - x) < 0.25:
			Input.action_release(d)
		if not s.player.is_on_floor():
			airborne = true
		elif airborne and i > 5:
			break
	Input.action_release(d)
	Input.action_release("jump")
	await create_timer(0.15).timeout
	return feet().y



## Nada hacia arriba (manteniendo ▲) hasta que los pies pasen de y.
func rise(y: float) -> void:
	Input.action_press("jump")
	for i in 240:
		await physics_frame
		if feet().y > y:
			break


## Con ▲ pulsado (nada en la superficie y sale de un salto), avanza hasta x y se posa.
func swim_over(x: float) -> float:
	var d := "move_right" if x > feet().x else "move_left"
	Input.action_press("jump")
	Input.action_press(d)
	for i in 600:
		await physics_frame
		if (feet().x >= x - 0.1) if d == "move_right" else (feet().x <= x + 0.1):
			Input.action_release(d)
		if not Input.is_action_pressed(d) and s.player.is_on_floor():
			break
	Input.action_release(d)
	Input.action_release("jump")
	await create_timer(0.2).timeout
	return feet().y


func presses_locked(ch: int) -> bool:
	for p in s.level.presses._presses:
		if p["ch"] == ch and (not p["locked"] or absf(p["body"].position.y - p["top"]) > 0.05):
			return false
	return true


func _run() -> void:
	var net = root.get_node("Net")
	await create_timer(0.2).timeout
	var path := "res://levels/w0_coop_%s.txt" % which
	if role == "host":
		net.host()
		var f := FileAccess.open(dir + "/code.txt", FileAccess.WRITE)
		f.store_string(net.code)
		f.close()
		check(await wait_for(func() -> bool: return net.partner_ready, 20.0), "invitada conectada")
		net.start_level(path)
		check(await wait_for(func() -> bool: return stage() != null, 5.0), "stage %s" % which)
		s = stage()
		await create_timer(0.8).timeout
		if which == "mareas":
			await _mareas_present()
		else:
			await _prensas_present()
		check(await wait_for(func() -> bool: return s.finished, 25.0), "las dos llegan a la meta")
		check(s.deaths == 0, "sin muertes (%d)" % s.deaths)
		mark("done")
		await create_timer(1.0).timeout
	else:
		while not FileAccess.file_exists(dir + "/code.txt"):
			await create_timer(0.1).timeout
		net.join(FileAccess.get_file_as_string(dir + "/code.txt").strip_edges())
		check(await wait_for(func() -> bool: return stage() != null and net.partner_ready, 20.0), "stage")
		s = stage()
		await create_timer(1.0).timeout
		if which == "mareas":
			await _mareas_past()
		else:
			await _prensas_past()
		await wait_for(func() -> bool: return marked("done"), 40.0)
		check(s.finished, "stage terminado")
		check(s.deaths == 0, "sin muertes (%d)" % s.deaths)
	print("[%s] FIN · fallos: %d" % [role, fails])
	quit(1 if fails else 0)


# --- F · Dos mareas -------------------------------------------------------------

func _mareas_present() -> void:
	check(s.player.in_water(), "en el Presente empieza bajo el agua")
	await rise(6.6)
	var y := await swim_over(5.0)
	check(absf(y - 7.5) < 0.1 and s.level._plate_on(0), "nada a la repisa y pisa 4 (y %.2f)" % y)
	mark("q_open")
	await wait_mark("past_on_1")
	check(not s.level._doors[2][0]["open"], "la puerta E sigue cerrada")
	y = await swim_over(23.3)
	check(absf(y - 7.5) < 0.1 and feet().x > 22.5, "cruza Q, salta el muro y llega a la repisa del 6 (x %.2f y %.2f)" % [feet().x, y])
	check(s.level._plate_on(2), "pisa 6: se abre E")
	mark("e_open")
	await wait_mark("past_on_2")
	y = await swim_over(43.5)
	check(feet().x > 40.6 and absf(y - 7.5) < 0.1, "cruza W a nado y sube a la meta (x %.2f y %.2f)" % [feet().x, y])
	mark("present_top")
	await walk(44.0)


func _mareas_past() -> void:
	check(not s.player.in_water(), "en el Pasado el fondo está seco")
	await walk(8.5)
	check(feet().x < 9.4, "sola no pasa la puerta Q (x %.2f)" % feet().x)
	await wait_mark("q_open")
	await walk(12.0)
	check(feet().x > 11.5 and s.level._plate_on(0), "pasa Q y pisa 1 para la del Presente")
	mark("past_on_1")
	await wait_mark("e_open")   # la compañera ya pasó Q y pisa 6
	await walk(28.0)
	check(feet().x > 27.5 and s.level._plate_on(1), "pasa E y pisa 2: se abre W")
	mark("past_on_2")
	await wait_mark("present_top")
	await walk(35.4)
	check(feet().x > 34.0, "pasa el dique por el hueco del fondo (x %.2f)" % feet().x)
	for x in [36.0, 37.0, 38.0, 39.0, 40.0, 41.5]:
		await hop(x)
	check(absf(feet().y - 7.5) < 0.1, "sube la escalera (y %.2f)" % feet().y)
	await walk(44.0)


# --- G · Prensas a cuatro manos -------------------------------------------------

func _prensas_present() -> void:
	await walk(9.0)
	check(s.level._plate_on(0), "pisa 4")
	check(await wait_for(func() -> bool: return presses_locked(0), 4.0), "las prensas 7 suben y se quedan arriba")
	mark("p4")
	await wait_mark("past_on_1")
	await walk(24.0)
	check(feet().x > 23.5, "cruza el pasillo 1 (x %.2f)" % feet().x)
	mark("present_crossed1")
	await wait_mark("past_on_2")
	await walk(39.0)
	check(s.level._plate_on(1), "cruza el pasillo 2 y pisa 5")
	mark("present_on_5")
	await wait_mark("past_crossed2")
	await walk(46.0)


func _prensas_past() -> void:
	# Sin ayuda, las prensas la aplastan (o la cinta la devuelve): se comprueba que no estén quietas
	check(not presses_locked(0), "sin botón, las prensas 7 siguen su compás")
	await wait_mark("p4")
	check(await wait_for(func() -> bool: return presses_locked(0), 4.0), "con el 4 de la compañera, las prensas 7 están arriba")
	await walk(22.0)
	check(feet().x > 21.5 and s.level._plate_on(0), "cruza el pasillo 1 y pisa 1")
	mark("past_on_1")
	await wait_mark("present_crossed1")
	await walk(26.0)
	check(s.level._plate_on(1), "pisa 2: prensas 8 arriba")
	mark("past_on_2")
	await wait_mark("present_on_5")
	await walk(41.0)
	check(feet().x > 40.5, "cruza el pasillo 2 (x %.2f)" % feet().x)
	mark("past_crossed2")
	await walk(46.0)
