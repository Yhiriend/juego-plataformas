extends SceneTree
## En coop con @ecos: tocar ⌛ = señal (sin cambiar de época), mantener = grabar eco.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fails := 0
	root.get_node("Net").role = 1   # anfitrión simulado, sin red
	root.get_node("Game").goto_level("res://levels/w0_coop_ecos.txt")
	for i in 10: await physics_frame
	var s = current_scene
	s.hud.hide_dialog()   # sin red: el anfitrión simulado abriría la espera
	s.player.input_enabled = true
	var pings := [0]
	s.player.pinged.connect(func() -> void: pings[0] += 1)
	var era: int = root.get_node("TimeManager").era
	Input.action_press("time")
	for i in 4: await physics_frame
	Input.action_release("time")
	for i in 4: await physics_frame
	var ok: bool = pings[0] == 1 and root.get_node("TimeManager").era == era and not is_instance_valid(s.echo)
	print("%s toque corto = señal (señales %d, época fija)" % ["PASS" if ok else "FAIL", pings[0]])
	if not ok: fails += 1
	Input.action_press("time")
	for i in 60: await physics_frame
	var rec: bool = s.player.recording
	Input.action_release("time")
	for i in 4: await physics_frame
	ok = rec and is_instance_valid(s.echo) and pings[0] == 1
	print("%s mantener = graba eco (grabando %s, eco %s)" % ["PASS" if ok else "FAIL", rec, is_instance_valid(s.echo)])
	if not ok: fails += 1
	# Las Lías no se ven entre sí; las señales sí
	s.on_partner_state(Vector3(s.player.global_position.x + 1.0, 1.5, 0), 1.0, 0)
	for i in 10: await process_frame
	ok = s.partner.has_state and not s.partner._visual.visible
	print("%s la compañera no se ve (aunque se sigue su posición)" % ("PASS" if ok else "FAIL"))
	if not ok: fails += 1
	for i in 10: await process_frame
	ok = not s.hud._marker.visible
	print("%s sin señal no hay flecha que la delate" % ("PASS" if ok else "FAIL"))
	if not ok: fails += 1
	var before: int = s.get_child_count()
	s.on_partner_ping(Vector3(s.player.global_position.x + 40.0, 1.5, 0))   # fuera de cámara
	for i in 5: await process_frame
	ok = s.get_child_count() > before and s.hud._marker.visible
	print("%s su señal se ve (anillo) y, fuera de cámara, aparece la flecha" % ("PASS" if ok else "FAIL"))
	if not ok: fails += 1
	await create_timer(3.0).timeout
	ok = not s.hud._marker.visible
	print("%s la flecha se apaga a los pocos segundos" % ("PASS" if ok else "FAIL"))
	if not ok: fails += 1
	root.get_node("Net").role = 0
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
