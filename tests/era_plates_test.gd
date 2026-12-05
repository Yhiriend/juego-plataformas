extends SceneTree
## Botones por época (1 2 3 = Pasado, 4 5 6 = Presente) en w0_coop.

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(c: bool, m: String) -> void:
	print("%s %s" % ["PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func still_echo(pos: Vector3) -> Array:
	var f := []
	for i in 300:
		f.append({"pos": pos, "facing": 1.0})
	return f


func load_stage(role: int):
	root.get_node("Net").role = role
	root.get_node("Game").goto_level("res://levels/w0_coop.txt")
	for i in 10: await physics_frame
	var s = current_scene
	s.hud.hide_dialog()
	s.player.input_enabled = true
	return s


func _run() -> void:
	var TM = root.get_node("TimeManager")
	# --- Coop, teléfono del Presente ---
	var s = await load_stage(1)
	var lv = s.level
	var door: Dictionary = lv._doors[0][0]
	check(not lv._era_only[1][0].visible and lv._era_only[0][0].visible, "el botón del Pasado no se ve; el del Presente sí")
	s.player.respawn(Vector3(21, 5.5, 0))
	for i in 20: await physics_frame
	check(door["open"], "la del Presente pisa su botón (4) y abre Q")
	s.player.respawn(Vector3(5, 1.5, 0))
	for i in 40: await physics_frame
	check(not door["open"], "al bajarse, Q se cierra")
	s._set_own_echo(still_echo(Vector3(14, 5.5, 0)))   # eco del Presente sobre el botón del Pasado
	for i in 60: await physics_frame
	check(lv._local_mask == 0 and not door["open"], "su eco no pisa el botón del Pasado (1)")
	s.on_partner_echo(still_echo(Vector3(14, 5.5, 0)))  # eco de la compañera (Pasado)
	for i in 60: await physics_frame
	check(lv._local_mask & 1 != 0 and door["open"], "el eco del Pasado sí pisa su botón (1)")
	# --- Solo: al cambiar de época cambia qué botones pisas ---
	s = await load_stage(0)
	lv = s.level
	s.player.respawn(Vector3(21, 5.5, 0))
	for i in 20: await physics_frame
	check(lv._local_mask & 1 != 0, "en solo, en el Presente pisa el botón del Presente")
	TM.set_era(1)
	check(lv._local_mask == 0, "al pasar al Pasado deja de pisarlo al instante")
	check(not lv._era_only[0][0].visible and lv._era_only[1][0].visible, "en el Pasado se ve el botón del Pasado y no el del Presente")
	TM.set_era(0)
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
