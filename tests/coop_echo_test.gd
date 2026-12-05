extends SceneTree
## Ecos en coop con dos procesos: godot --headless --path godot -s coop_echo_test.gd -- host|client <dir>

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


func still_echo(pos: Vector3) -> Array:
	var frames := []
	for i in 300:
		frames.append({"pos": pos, "facing": 1.0})
	return frames


func _run() -> void:
	var net = root.get_node("Net")
	await create_timer(0.2).timeout
	if role == "host":
		net.host()
		var f := FileAccess.open(dir + "/code.txt", FileAccess.WRITE)
		f.store_string(net.code)
		f.close()
		check(await wait_for(func() -> bool: return net.partner_ready, 20.0), "invitada conectada")
		net.start_level("res://levels/w0_coop_ecos.txt")
		check(await wait_for(func() -> bool: return stage() != null, 5.0), "stage de ecos")
		var s = stage()
		check(s.player.echoes_enabled, "ecos activos en coop")
		# 1) Botón del PRESENTE ante la puerta: el eco del Pasado no lo pisa; el del Presente sí
		check(await wait_for(func() -> bool: return is_instance_valid(s.partner_echo), 10.0), "llega el eco de la compañera")
		await create_timer(1.5).timeout
		check(not s.level._doors[0][0]["open"], "el eco del Pasado no pisa el botón del Presente")
		s.player.echo_recorded.emit(still_echo(Vector3(8, 1.5, 0)))
		check(await wait_for(func() -> bool: return s.level._doors[0][0]["open"], 5.0), "el eco del Presente lo pisa y abre la puerta")
		# 2) Eco de la invitada junto al muro: la del Presente lo usa de escalón
		check(await wait_for(func() -> bool: return is_instance_valid(s.partner_echo) and s.partner_echo.frames[0]["pos"].x > 26.0, 10.0), "llega el eco del muro")
		await create_timer(1.0).timeout
		s.player.respawn(Vector3(24.0, 2.5, 0))
		await create_timer(0.3).timeout
		var since := 99
		var max_x := 0.0
		Input.action_press("move_right")
		for i in 200:
			if s.player.is_on_floor() and since > 12:
				Input.action_press("jump")
				since = 0
			if since == 22:
				Input.action_release("jump")
			since += 1
			await physics_frame
			max_x = maxf(max_x, s.player.global_position.x)
			if max_x > 32.0:
				break
		Input.action_release("move_right")
		Input.action_release("jump")
		check(max_x > 31.0, "la del Presente cruza el muro sobre el eco de la compañera (x %.1f)" % max_x)
		# 3) El eco viaja en el estado de reconexión
		var data: Dictionary = s.resume_data()
		check((data["echo_guest"] as Dictionary).get("pos", PackedVector3Array()).size() == 300, "el estado de reconexión incluye su eco")
		var mf := FileAccess.open(dir + "/done", FileAccess.WRITE)
		mf.store_string("1")
		mf.close()
		await create_timer(1.0).timeout
	else:
		while not FileAccess.file_exists(dir + "/code.txt"):
			await create_timer(0.1).timeout
		net.join(FileAccess.get_file_as_string(dir + "/code.txt").strip_edges())
		check(await wait_for(func() -> bool: return stage() != null and net.partner_ready, 20.0), "stage")
		var s = stage()
		await create_timer(0.5).timeout
		s.player.echo_recorded.emit(still_echo(Vector3(8, 1.5, 0)))
		check(is_instance_valid(s.echo), "eco propio creado")
		await create_timer(2.0).timeout
		await create_timer(2.5).timeout
		check(s.level._doors[0][0]["open"], "la puerta también se abre aquí (eco del anfitrión)")
		s.player.echo_recorded.emit(still_echo(Vector3(27, 3.5, 0)))
		await wait_for(func() -> bool: return FileAccess.file_exists(dir + "/done"), 30.0)
	print("[%s] FIN · fallos: %d" % [role, fails])
	quit(1 if fails else 0)
