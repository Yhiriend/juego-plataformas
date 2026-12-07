extends SceneTree
## Escalada cooperativa con dos procesos: godot --headless --path godot -s coop_torre_test.gd -- host|client <dir>
## Anfitrión = Presente, invitada = Pasado. Cada una pisa el botón de su época para subir a la otra.

var role := ""
var dir := ""
var fails := 0
var s


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[0]
	dir = a[1]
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


func rides_to(y: float, label: String) -> void:
	if OS.get_environment("TRACE") != "":
		for k in 12:
			print("[%s] t%d pies %s muerta %s suelo %s ascensores %s" % [role, k, feet(), s.player.is_dead(), s.player.is_on_floor(), s.level._elevators.map(func(e) -> String: return "%.2f/%s" % [e["body"].position.y, e["wait"]])])
			await create_timer(0.25).timeout
	check(await wait_for(func() -> bool: return feet().y > y - 0.1, 6.0), "%s (y %.2f)" % [label, feet().y])
	await create_timer(0.3).timeout


func _run() -> void:
	var net = root.get_node("Net")
	await create_timer(0.2).timeout
	var floor_y := 1.5
	if role == "host":
		net.host()
		var f := FileAccess.open(dir + "/code.txt", FileAccess.WRITE)
		f.store_string(net.code)
		f.close()
		check(await wait_for(func() -> bool: return net.partner_ready, 20.0), "invitada conectada")
		net.start_level("res://levels/w0_coop_torre.txt")
		check(await wait_for(func() -> bool: return stage() != null, 5.0), "stage de la torre")
		s = stage()
		await create_timer(0.5).timeout
		# 1) Sube a la del Pasado pisando el botón del Presente
		await wait_mark("past_on_u")
		await walk(23.0)
		check(s.level._plate_on(0), "pisa el botón 4 (canal q)")
		await wait_mark("past_on_mid")
		# 2) La del Pasado la sube a ella
		await walk(19.0)
		mark("present_on_i")
		await rides_to(floor_y + 6, "el ascensor i la sube al rellano")
		check(await hop(15.5) > floor_y + 5.9, "salta al rellano del medio")
		await walk(12.0)
		mark("present_on_y")
		await rides_to(floor_y + 12, "el ascensor y la sube a la repisa de la meta")
		check(await hop(15.5) > floor_y + 11.9, "salta a la repisa de la meta")
		await walk(18.5)
		mark("present_on_top")
		# 3) Sube a la del Pasado con el botón 6
		await wait_mark("past_on_y")
		await walk(21.0)
		check(s.level._plate_on(2), "pisa el botón 6 (canal e)")
		await wait_mark("past_on_top")
		await walk(17.0)
		check(await wait_for(func() -> bool: return s.finished, 5.0), "las dos llegan a la meta")
		mark("done")
		await create_timer(1.0).timeout
	else:
		while not FileAccess.file_exists(dir + "/code.txt"):
			await create_timer(0.1).timeout
		net.join(FileAccess.get_file_as_string(dir + "/code.txt").strip_edges())
		check(await wait_for(func() -> bool: return stage() != null and net.partner_ready, 20.0), "stage")
		s = stage()
		await create_timer(0.8).timeout
		# 1) La del Presente la sube en el ascensor u
		await walk(6.0)
		mark("past_on_u")
		await rides_to(floor_y + 6, "el ascensor u la sube al rellano")
		check(await hop(10.0) > floor_y + 5.9, "salta al rellano del medio")
		mark("past_on_mid")
		# 2) Pisa el botón 2 para subirla a ella
		check(not s.level._plate_on(1), "al llegar al rellano no pisa el botón 2")
		await wait_mark("present_on_i")
		await walk(14.0)
		check(s.level._plate_on(1), "pisa el botón 2 (canal w)")
		await wait_mark("present_on_y")
		await walk(16.0)
		check(s.level._plate_on(2), "pisa el botón 3: el ascensor y sube a la del Presente")
		await wait_mark("present_on_top")
		# Al bajarse del botón 3, el ascensor y vuelve abajo: espera a que llegue antes de subirse
		await walk(15.0)
		var ey: Dictionary = s.level._elevators.filter(func(e) -> bool: return e["ch"] == 2)[0]
		check(await wait_for(func() -> bool: return absf(ey["body"].position.y - ey["base"]) < 0.01, 8.0), "el ascensor y vuelve abajo a por ella")
		await walk(12.0)
		check(absf(feet().y - (floor_y + 6)) < 0.1, "sube al ascensor y (y %.2f)" % feet().y)
		mark("past_on_y")
		await rides_to(floor_y + 12, "la del Presente la sube con el botón 6")
		check(await hop(15.5) > floor_y + 11.9, "salta a la repisa de la meta")
		await walk(17.0)
		mark("past_on_top")
		await wait_for(func() -> bool: return marked("done"), 30.0)
		check(s.finished, "stage terminado")
	print("[%s] FIN · fallos: %d" % [role, fails])
	quit(1 if fails else 0)
