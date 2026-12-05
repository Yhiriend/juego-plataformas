extends SceneTree
## Stage de sombra cooperativo con dos procesos:
##   godot --headless --path godot -s coop_shadow_test.gd -- host|client <dir>
## host = Lía del Presente (lleva el farol) · client = Lía del Pasado (guía)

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


func mark(n: String) -> void:
	var f := FileAccess.open(dir + "/" + n, FileAccess.WRITE)
	f.store_string("1")
	f.close()


func has_mark(n: String) -> bool:
	return FileAccess.file_exists(dir + "/" + n)


func stage():
	return current_scene if current_scene and current_scene.get("player") != null else null


## Índice del farol apagado en (x, z) (se numeran por filas).
func lamp_at(s, x: int, z: int) -> int:
	for i in s._dark_lamps.size():
		var c: Vector3 = s._dark_lamps[i]["c"]
		if roundi(c.x) == x and roundi(c.z) == z:
			return i
	return -1


func put(s, x: float, z: float) -> void:
	s.player.global_position = Vector3(x, 0, z)
	s.player.velocity = Vector3.ZERO


func _run() -> void:
	var net = root.get_node("Net")
	await create_timer(0.2).timeout
	if role == "host":
		net.host()
		var f := FileAccess.open(dir + "/code.txt", FileAccess.WRITE)
		f.store_string(net.code)
		f.close()
		check(await wait_for(func() -> bool: return net.partner_ready, 20.0), "guía conectada")
		net.start_level("res://levels/w0_coop_sombra.txt")
		check(await wait_for(func() -> bool: return stage() != null, 5.0), "stage de sombra")
		var s = stage()
		check(not s.guide and not s.player.guide and not s.shadows[0].puppet, "el anfitrión lleva el farol y simula las sombras")
		check(await wait_for(func() -> bool: return s._partner_pos != Vector3.INF, 5.0), "recibe la posición de la guía")
		for sh in s.shadows:
			sh.target = null   # sombras quietas para la prueba
		# Halo: la guía debe ver su luz
		Input.action_press("time")
		await create_timer(1.0).timeout
		check(s.player.halo > 1.0, "halo encendido (%.1f)" % s.player.halo)
		mark("halo_on")
		await wait_for(func() -> bool: return has_mark("saw_halo"), 8.0)
		Input.action_release("time")
		# Faroles encendidos por la guía
		check(await wait_for(func() -> bool: return s._dark_lamps[lamp_at(s, 8, 2)]["lit"] and s._dark_lamps[lamp_at(s, 17, 4)]["lit"], 15.0), "la guía encendió dos faroles y alumbran aquí")
		check(s.near_lamp(Vector3(16, 0, 4)), "el farol encendido protege el camino (ahuyenta sombras)")
		# Señal de la guía
		check(await wait_for(func() -> bool: return s._ping_pos != Vector3.ZERO, 10.0), "llega la señal de la guía")
		# Sombra movida aquí: la guía la ve donde está
		s.shadows[0].global_position = Vector3(20, 0, 8)
		mark("shadow_moved")
		# Suelo falso: quien lleva el farol se cae
		await create_timer(0.5).timeout
		var d0: int = s.deaths
		put(s, 12, 4)
		check(await wait_for(func() -> bool: return s.deaths == d0 + 1, 3.0), "el suelo falso (%) la hace caer")
		await create_timer(1.0).timeout
		var cp: Vector3 = s.player.global_position
		check(not "#pn_=%".contains(s._cell(roundi(cp.x), roundi(cp.z))), "reaparece en celda segura junto al farol %s" % cp)
		# El camino seguro no mata
		var path := [Vector2(11,5),Vector2(12,5),Vector2(13,5),Vector2(13,4),Vector2(13,3),Vector2(14,3),Vector2(15,3),Vector2(16,3),Vector2(16,4),Vector2(16,5),Vector2(16,6),Vector2(16,7),Vector2(17,7),Vector2(18,7),Vector2(19,7),Vector2(19,6),Vector2(19,5),Vector2(20,5),Vector2(21,5),Vector2(22,5)]
		var d1: int = s.deaths
		for c in path:
			put(s, c.x, c.y)
			for i in 3: await physics_frame
		check(s.deaths == d1, "el camino seguro no la hace caer")
		# Meta para las dos
		put(s, 37, 5)
		await create_timer(0.5).timeout
		check(not s.finished, "sola en la meta no termina")
		mark("host_in_goal")
		check(await wait_for(func() -> bool: return s.finished, 10.0), "termina cuando llegan las dos")
		await create_timer(1.0).timeout
	else:
		while not FileAccess.file_exists(dir + "/code.txt"):
			await create_timer(0.1).timeout
		net.join(FileAccess.get_file_as_string(dir + "/code.txt").strip_edges())
		check(await wait_for(func() -> bool: return stage() != null and net.partner_ready, 20.0), "stage")
		var s = stage()
		check(s.guide and s.player.guide and s.shadows[0].puppet, "la invitada es la guía y sus sombras son marionetas")
		check(s._dark_lamps.size() == 3 and not s._dark_lamps[0]["lit"], "faroles apagados al empezar")
		# Ve la luz de su compañera (no a ella)
		await wait_for(func() -> bool: return has_mark("halo_on"), 15.0)
		check(await wait_for(func() -> bool: return s._partner_halo > 0.5 and s._partner_disc.visible, 5.0), "ve el halo del farol de su compañera (%.1f)" % s._partner_halo)
		mark("saw_halo")
		# Enciende dos faroles
		put(s, 8, 2)
		await create_timer(0.4).timeout
		put(s, 17, 4)
		await create_timer(0.4).timeout
		check(s._dark_lamps[lamp_at(s, 8, 2)]["lit"] and s._dark_lamps[lamp_at(s, 17, 4)]["lit"], "enciende los faroles acercándose")
		# El suelo falso no le hace nada (en el Pasado está entero)
		var d0: int = s.deaths
		put(s, 12, 1)
		await create_timer(0.5).timeout
		check(s.deaths == d0, "la guía camina sobre el suelo agrietado sin caer")
		s._on_ping()
		# La sombra se ve donde la simula el otro teléfono
		await wait_for(func() -> bool: return has_mark("shadow_moved"), 15.0)
		check(await wait_for(func() -> bool: return s.shadows[0].global_position.distance_to(Vector3(20, 0, 8)) < 0.6, 5.0), "ve la sombra donde está en el otro teléfono")
		await wait_for(func() -> bool: return has_mark("host_in_goal"), 30.0)
		put(s, 37, 5)
		check(await wait_for(func() -> bool: return s.finished, 10.0), "ve el final del stage")
		await create_timer(1.0).timeout
	print("[%s] FIN · fallos: %d" % [role, fails])
	quit(1 if fails else 0)
