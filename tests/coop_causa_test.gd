extends SceneTree
## Causalidad en coop con dos procesos: godot --headless --path godot -s coop_causa_test.gd -- host|client <dir>
## Anfitrión = Presente, invitada = Pasado (planta la semilla y empuja las cajas).

var role := ""
var dir := ""
var fails := 0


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


func crate_x(s, i: int) -> float:
	return s.level.crate_positions()[i].x


## Empuja hacia la derecha hasta que la caja `i` llegue a `x` (o se acabe el tiempo).
func push_right(s, i: int, x: float, seconds: float) -> void:
	Input.action_press("move_right")
	var t := 0.0
	while t < seconds and crate_x(s, i) < x:
		await physics_frame
		t += 1.0 / 60.0
	Input.action_release("move_right")


## Corre a la derecha saltando; devuelve la altura máxima de los pies.
func run_and_jump(s, until_x: float, frames: int) -> float:
	var since := 99
	var max_y := 0.0
	Input.action_press("move_right")
	for i in frames:
		if s.player.is_on_floor() and since > 12:
			Input.action_press("jump")
			since = 0
		if since == 24:
			Input.action_release("jump")
		since += 1
		await physics_frame
		max_y = maxf(max_y, s.player.global_position.y)
		if s.player.global_position.x > until_x:
			break
	Input.action_release("move_right")
	Input.action_release("jump")
	return max_y


func _run() -> void:
	var net = root.get_node("Net")
	await create_timer(0.2).timeout
	if role == "host":
		net.host()
		var f := FileAccess.open(dir + "/code.txt", FileAccess.WRITE)
		f.store_string(net.code)
		f.close()
		check(await wait_for(func() -> bool: return net.partner_ready, 20.0), "invitada conectada")
		net.start_level("res://levels/w0_coop_causa.txt")
		check(await wait_for(func() -> bool: return stage() != null, 5.0), "stage de causalidad")
		var s = stage()
		check(not s.level.crate_authority, "el Presente no mueve las cajas")
		check(s.level._seeds.size() == 1 and s.level._seeds[0]["cells"].size() == 2, "una semilla con dos copas")
		# Sin árbol: cae al suelo
		s.player.respawn(Vector3(11, 5.0, 0))
		await create_timer(0.8).timeout
		check(s.player.global_position.y < 2.0, "sin semilla no hay árbol (cae al suelo, y %.1f)" % s.player.global_position.y)
		# Sin la caja, el muro de 4 no se puede saltar
		s.player.respawn(Vector3(26.0, 1.5, 0))
		await create_timer(0.3).timeout
		await run_and_jump(s, 32.0, 150)
		check(s.player.global_position.x < 30.0, "sin la caja no sube al muro (x %.1f)" % s.player.global_position.x)
		mark("host_ready")
		# 1) La compañera planta la semilla: crece el árbol y se puede subir
		check(await wait_for(func() -> bool: return s.level._seeds[0]["planted"], 15.0), "llega la semilla plantada")
		await create_timer(0.6).timeout
		s.player.respawn(Vector3(11, 5.0, 0))
		await create_timer(0.8).timeout
		check(absf(s.player.global_position.y - 3.5) < 0.2, "la copa del árbol es suelo del Presente (y %.2f)" % s.player.global_position.y)
		# Sube por el árbol hasta el muro alto
		var my := await run_and_jump(s, 16.5, 240)
		check(s.player.global_position.x > 16.0 and s.player.global_position.y > 7.0, \
			"sube por el árbol al muro (x %.1f, y %.1f)" % [s.player.global_position.x, s.player.global_position.y])
		# 2) La caja llega al muro: subirse con un salto real
		check(await wait_for(func() -> bool: return crate_x(s, 0) > 28.5, 20.0), "la caja vieja aparece junto al muro (x %.2f)" % crate_x(s, 0))
		await create_timer(0.5).timeout
		s.player.respawn(Vector3(26.0, 1.5, 0))
		await create_timer(0.4).timeout
		my = await run_and_jump(s, 32.0, 300)
		check(s.player.global_position.x > 30.0 and s.player.global_position.y > 5.0, \
			"la del Presente sube al muro por la caja (x %.1f, y %.1f)" % [s.player.global_position.x, s.player.global_position.y])
		# 3) Caja sobre el botón del Presente: la puerta W queda abierta
		check(not s.level._doors[1][0]["open"], "puerta W cerrada al principio")
		check(await wait_for(func() -> bool: return s.level._doors[1][0]["open"], 20.0), "la caja sobre el botón del Presente abre W")
		await create_timer(1.0).timeout
		check(s.level._doors[1][0]["open"], "W sigue abierta (la caja no se va)")
		# Estado de reconexión
		var data: Dictionary = s.resume_data()
		check(data["seeds"] == [0] and (data["crates"] as Array).size() == 2, "el estado de reconexión lleva semilla y cajas")
		mark("done")
		await create_timer(1.0).timeout
	else:
		while not FileAccess.file_exists(dir + "/code.txt"):
			await create_timer(0.1).timeout
		net.join(FileAccess.get_file_as_string(dir + "/code.txt").strip_edges())
		check(await wait_for(func() -> bool: return stage() != null and net.partner_ready, 20.0), "stage")
		var s = stage()
		check(s.level.crate_authority, "el Pasado mueve las cajas")
		await wait_for(func() -> bool: return marked("host_ready"), 10.0)
		# Las cajas caídas al foso vuelven a su sitio
		s.level.set_crate(1, Vector3(32.5, 2.0, 0), true)
		await create_timer(0.6).timeout
		check(absf(crate_x(s, 1) - 37.0) < 0.05, "la caja que cae al foso vuelve a su sitio")
		# 1) Pasar por encima no la planta; pulsar abajo encima sí
		s.player.respawn(Vector3(11.5, 1.5, 0))
		await create_timer(0.2).timeout
		Input.action_press("move_right")
		var hint_seen := false
		for i in 40:
			await physics_frame
			hint_seen = hint_seen or s.level._seeds[0]["hint"].visible
		Input.action_release("move_right")
		check(not s.level._seeds[0]["planted"], "pasar por encima no la planta")
		check(hint_seen, "encima de la semilla se ve «▼ plantar»")
		s.player.respawn(Vector3(13.0, 1.5, 0))
		await create_timer(0.3).timeout
		Input.action_press("move_down")
		await wait_for(func() -> bool: return s.level._seeds[0]["planted"], 2.0)
		Input.action_release("move_down")
		check(s.level._seeds[0]["planted"], "planta la semilla al pulsar abajo encima")
		check(not s.level._seeds[0]["hint"].visible, "la pista desaparece al plantar")
		check(s.level._seeds[0]["sprout"].visible, "en el Pasado se ve el brote")
		# 2) Empuja la caja hasta el muro
		await create_timer(1.0).timeout
		s.player.respawn(Vector3(22.5, 1.5, 0))
		await create_timer(0.3).timeout
		await push_right(s, 0, 28.95, 6.0)
		check(crate_x(s, 0) > 28.9, "empuja la caja hasta el muro (x %.2f)" % crate_x(s, 0))
		await push_right(s, 0, 40.0, 0.5)
		check(crate_x(s, 0) < 29.1, "el muro la para")
		# 3) Deja la otra caja sobre el botón del Presente (que no ve)
		await create_timer(3.0).timeout
		s.player.respawn(Vector3(35.5, 1.5, 0))
		await create_timer(0.3).timeout
		await push_right(s, 1, 41.9, 6.0)
		check(absf(crate_x(s, 1) - 42.0) < 0.5, "caja 2 sobre el botón (x %.2f)" % crate_x(s, 1))
		check(not s.level._plates[0]["bodies"].is_empty() or s.level._plate_on(1), "el botón detecta la caja")
		await wait_for(func() -> bool: return marked("done"), 30.0)
	print("[%s] FIN · fallos: %d" % [role, fails])
	quit(1 if fails else 0)
