extends SceneTree
## ¿El muro de w0_coop_ecos se puede cruzar con el eco del Pasado y no sin él?
## Simula entradas reales: mantener derecha y saltar (salto completo) al tocar suelo.

func _initialize() -> void:
	_run.call_deferred()


func attempt(era: int, start: Vector3, with_echo: bool, echo_pos := Vector3(27, 3.5, 0)) -> float:
	root.get_node("Game").goto_level("res://levels/w0_coop_ecos.txt")
	for i in 5: await process_frame
	var s = current_scene
	root.get_node("TimeManager").set_era(era)
	if with_echo:
		var frames := []
		for i in 300:
			frames.append({"pos": echo_pos, "facing": 1.0})
		s.on_partner_echo(frames)
		for i in 40: await physics_frame   # pausa inicial del eco
	s.player.respawn(start)
	for i in 10: await physics_frame
	var since_jump := 99
	var max_x := 0.0
	Input.action_press("move_right")
	for f in 200:
		if s.player.is_on_floor() and since_jump > 12:
			Input.action_press("jump")
			since_jump = 0
		if since_jump == 22:
			Input.action_release("jump")
		since_jump += 1
		await physics_frame
		max_x = maxf(max_x, s.player.global_position.x)
		if max_x > 32.0:
			break   # cruzó; no seguir hasta la meta
	Input.action_release("move_right")
	Input.action_release("jump")
	return max_x


func _run() -> void:
	var fails := 0
	var cases := [
		["Pasado con eco", 1, Vector3(25.4, 3.5, 0), true, true],
		["Presente con eco", 0, Vector3(24.0, 2.5, 0), true, true],
		["Pasado sin eco", 1, Vector3(25.4, 3.5, 0), false, false],
		["Presente sin eco", 0, Vector3(24.0, 2.5, 0), false, false],
		["Presente con su eco en su escalón", 0, Vector3(22.5, 1.5, 0), true, false, Vector3(24, 2.5, 0)],
		["Presente con su eco junto al muro", 0, Vector3(24.0, 2.5, 0), true, false, Vector3(27, 1.5, 0)],
	]
	for c in cases:
		var echo_pos: Vector3 = c[5] if c.size() > 5 else Vector3(27, 3.5, 0)
		var x: float = await attempt(c[1], c[2], c[3], echo_pos)
		var crossed := x > 31.0
		var ok: bool = crossed == c[4]
		print("%s %s: x máx %.1f (%s)" % ["PASS" if ok else "FAIL", c[0], x, "cruza" if crossed else "no cruza"])
		if not ok:
			fails += 1
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)
