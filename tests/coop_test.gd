extends SceneTree
## Prueba del cooperativo con dos procesos: godot --headless --path godot -s coop_test.gd -- host|client <archivo_codigo>

var role := ""
var code_file := ""
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0]
	code_file = args[1]
	_run.call_deferred()


func log_(msg: String) -> void:
	print("[%s] %s" % [role, msg])


func check(cond: bool, msg: String) -> void:
	log_(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Espera hasta que cond() sea true (o se acabe el tiempo). Devuelve el resultado.
func wait_for(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 60.0
		await create_timer(1.0 / 60.0).timeout
	return cond.call()


func stage():
	return current_scene if current_scene and current_scene.get("player") != null else null


func feet_at(x: float, y: float) -> void:
	var s = stage()
	s.player.global_position = Vector3(x, y, 0)
	s.player.velocity = Vector3.ZERO


func _run() -> void:
	var net = root.get_node("Net")
	await frames(5)
	if role == "host":
		net.host()
		log_("código %s ip %s" % [net.code, net.local_ip])
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(net.code)
		f.close()
		check(await wait_for(func() -> bool: return net.partner_ready, 20.0), "invitado conectado con el código")
		net.start_level("res://levels/w0_coop.txt")
		check(await wait_for(func() -> bool: return stage() != null, 5.0), "stage cargado")
		var s = stage()
		check(s.coop and root.get_node("TimeManager").era == 0, "anfitrión es PRESENTE en coop")
		check(await wait_for(func() -> bool: return s.partner.has_state, 5.0), "recibe la posición de la compañera")
		# El invitado pisa el botón q: la puerta Q se abre aquí
		check(await wait_for(func() -> bool: return s.level.remote_plate_mask & 1 != 0, 8.0), "botón q de la compañera llega")
		await frames(3)
		check(s.level._doors[0][0]["open"], "puerta Q abierta en el teléfono del anfitrión")
		check(s.partner.global_position.distance_to(Vector3(14, 5.5, 0)) < 1.0, "fantasma junto al botón (%s)" % s.partner.global_position)
		# Engranaje recogido por la compañera
		check(await wait_for(func() -> bool: return s.gears == 1, 8.0), "engranaje de la compañera cuenta aquí")
		# Meta: primero solo el anfitrión (no debe terminar), luego llegan las dos
		feet_at(66, 1.6)
		await frames(20)
		check(not s.finished, "con una sola en la meta no termina")
		check(await wait_for(func() -> bool: return s.finished, 10.0), "termina cuando llegan las dos")
		# Reinicio pedido por la invitada
		check(await wait_for(func() -> bool: return stage() != null and stage() != s, 10.0), "reinicio ordenado por el anfitrión")
		var s2 = stage()
		check(not s2.finished and s2.gears == 0, "stage nuevo limpio")
		check(await wait_for(func() -> bool: return s2.partner.has_state, 5.0), "compañera visible tras reiniciar")
		# La invitada se va
		check(await wait_for(func() -> bool: return not net.partner_ready and s2.hud.dialog_open(), 10.0), "detecta que la compañera se fue y la espera")
	else:
		var code := ""
		var t := 0
		while code == "" and t < 200:
			await create_timer(0.1).timeout
			if FileAccess.file_exists(code_file):
				code = FileAccess.get_file_as_string(code_file).strip_edges()
			t += 1
		log_("uniendo con código %s" % code)
		net.join(code)
		check(await wait_for(func() -> bool: return net.partner_ready, 15.0), "conectada a la sala")
		check(await wait_for(func() -> bool: return stage() != null, 8.0), "stage cargado por orden del anfitrión")
		var s = stage()
		check(root.get_node("TimeManager").era == 1, "invitada es PASADO en coop")
		check(await wait_for(func() -> bool: return s.partner.has_state, 5.0), "ve al anfitrión")
		# Sube a la repisa del Pasado y pisa q
		feet_at(14, 5.5)
		await frames(30)
		check(s.level._local_mask & 1 != 0, "pisa el botón q (repisa del Pasado)")
		check(s.level._doors[0][0]["open"], "puerta Q abierta en su teléfono")
		await create_timer(1.5).timeout
		# Recoge el engranaje del foso (índice 1, en x=35)
		feet_at(35, 5.6)
		await frames(10)
		check(s.gears == 1, "recoge engranaje")
		await create_timer(1.5).timeout
		feet_at(66, 1.6)
		check(await wait_for(func() -> bool: return s.finished, 10.0), "ve el final del stage")
		await create_timer(0.5).timeout
		net.request_restart()
		check(await wait_for(func() -> bool: return stage() != null and stage() != s, 10.0), "reinicia")
		await create_timer(1.5).timeout
		net.leave()
		await create_timer(0.5).timeout
	log_("FIN · fallos: %d" % fails)
	quit(1 if fails > 0 else 0)
