extends SceneTree
## Reconexión del cooperativo. Lo orquesta tests/run_reconnect_test.sh:
##   host · client1 (se corta y vuelve desde el stage; luego se mata el proceso)
##   client2 (vuelve desde el lobby con la sala guardada; luego sale a propósito)
##   client3 (entra con el código a un stage en marcha; el anfitrión cierra la sala)

var role := ""
var dir := ""
var fails := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[0]
	dir = a[1]
	_run.call_deferred()


func log_(m: String) -> void:
	print("[%s] %s" % [role, m])


func check(c: bool, m: String) -> void:
	log_(("PASS " if c else "FAIL ") + m)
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


func has_mark(name: String) -> bool:
	return FileAccess.file_exists(dir + "/" + name)


func dialog_text(s) -> String:
	if not s.hud.dialog_open():
		return ""
	return (s.hud._dialog.find_children("*", "Label", true, false)[0] as Label).text


func _run() -> void:
	var net = root.get_node("Net")
	await create_timer(0.2).timeout
	match role:
		"host":
			net.host()
			var f := FileAccess.open(dir + "/code.txt", FileAccess.WRITE)
			f.store_string(net.code)
			f.close()
			check(await wait_for(func() -> bool: return net.partner_ready, 20.0), "client1 conectada")
			net.start_level("res://levels/w0_coop.txt")
			check(await wait_for(func() -> bool: return stage() != null, 5.0), "stage")
			var s = stage()
			check(await wait_for(func() -> bool: return s.gears == 1, 10.0), "engranaje de client1")
			# B: corte del lado de la invitada (el anfitrión la expulsa sin despedida)
			net.multiplayer.multiplayer_peer.disconnect_peer(net._partner_id)
			check(await wait_for(func() -> bool: return s.hud.dialog_open(), 5.0), "ventana de espera tras el corte")
			check(not s.player.input_enabled, "anfitrión en pausa mientras espera")
			check(await wait_for(func() -> bool: return net.partner_ready and not s.hud.dialog_open(), 20.0), "client1 volvió desde el stage")
			check(s.player.input_enabled, "anfitrión vuelve a jugar")
			# A: se mata el proceso de client1 (corte sin aviso)
			await create_timer(1.0).timeout
			mark("kill1")
			check(await wait_for(func() -> bool: return s.hud.dialog_open(), 15.0), "detecta el corte por timeout")
			log_("ventana: " + dialog_text(s).replace("\n", " | "))
			check(dialog_text(s).contains("se desconectó"), "texto 'se desconectó'")
			check(await wait_for(func() -> bool: return net.partner_ready and not s.hud.dialog_open(), 25.0), "client2 volvió desde el lobby")
			await wait_for(func() -> bool: return s.partner.has_state, 3.0)
			check(s.partner.has_state and s.partner.global_position.distance_to(Vector3(25, 1.5, 0)) < 1.5, "fantasma donde se cortó (%s)" % s.partner.global_position)
			# C1: client2 sale a propósito
			check(await wait_for(func() -> bool: return s.hud.dialog_open(), 15.0), "ventana cuando sale a propósito")
			check(dialog_text(s).contains("salió"), "texto 'salió de la partida'")
			# client3 entra con el código al stage en marcha
			mark("start3")
			check(await wait_for(func() -> bool: return net.partner_ready and not s.hud.dialog_open(), 25.0), "client3 entra al stage en marcha")
			await create_timer(1.5).timeout
			net.leave()   # C2: el anfitrión cierra la sala
			await create_timer(2.0).timeout
		"client1":
			var code := ""
			while code == "":
				await create_timer(0.1).timeout
				if FileAccess.file_exists(dir + "/code.txt"):
					code = FileAccess.get_file_as_string(dir + "/code.txt").strip_edges()
			net.join(code)
			check(await wait_for(func() -> bool: return stage() != null, 20.0), "stage")
			var s = stage()
			s.player.global_position = Vector3(35, 5.6, 0)
			await create_timer(0.5).timeout
			s.player.global_position = Vector3(25, 1.6, 0)
			check(await wait_for(func() -> bool: return s.hud.dialog_open(), 10.0), "ventana 'se perdió la conexión'")
			log_("ventana: " + dialog_text(s).replace("\n", " | "))
			check(net.is_coop() and net.lost, "sigue en coop, marcada como perdida")
			s._rejoin()
			check(await wait_for(func() -> bool: return net.partner_ready and not s.hud.dialog_open(), 15.0), "vuelve a la partida")
			check(stage() == s, "mismo stage, sin recargar")
			check(s.player.global_position.distance_to(Vector3(25, 1.5, 0)) < 1.0, "conserva su posición")
			await wait_for(func() -> bool: return has_mark("kill1"), 30.0)
			log_("FIN · fallos: %d (se termina de golpe, sin despedirse)" % fails)
			OS.kill(OS.get_process_id())
		"client2":
			check(not net.saved_room().is_empty(), "hay sala guardada")
			net.rejoin()
			check(await wait_for(func() -> bool: return stage() != null and net.partner_ready, 20.0), "vuelve a la sala desde cero")
			var s = stage()
			await create_timer(0.3).timeout
			check(s.gears == 1 and s.level._gears[1] == null, "engranaje ya recogido")
			check(s.player.global_position.distance_to(Vector3(25, 1.5, 0)) < 1.0, "aparece donde se cortó (%s)" % s.player.global_position)
			check(not s.hud.dialog_open() and s.player.input_enabled, "jugando")
			await create_timer(2.0).timeout
			net.leave()
			check(net.saved_room().is_empty(), "al salir a propósito olvida la sala")
			await create_timer(1.0).timeout
		"client3":
			net.join(FileAccess.get_file_as_string(dir + "/code.txt").strip_edges())
			check(await wait_for(func() -> bool: return stage() != null and net.partner_ready, 20.0), "entra al stage en marcha")
			var s = stage()
			await create_timer(0.3).timeout
			check(s.gears == 1, "recibe los engranajes")
			check(await wait_for(func() -> bool: return s.hud.dialog_open() and not net.is_coop(), 15.0), "sala cerrada por el anfitrión")
			log_("ventana: " + dialog_text(s).replace("\n", " | "))
	log_("FIN · fallos: %d" % fails)
	quit(1 if fails > 0 else 0)
