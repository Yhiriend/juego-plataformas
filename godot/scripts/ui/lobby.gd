extends Control
## Lobby del cooperativo: crear partida (muestra el código) o unirse (teclado numérico).
## Al conectar, el anfitrión lanza el stage cooperativo en los dos teléfonos.

var _box: VBoxContainer
var _info: Label
var _code_label: Label
var _typed := ""


func _ready() -> void:
	theme = UITheme.get_theme()
	add_child(UITheme.background())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_box(28.0))
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 14)
	panel.add_child(_box)

	Net.hosted.connect(_on_hosted)
	Net.peer_joined.connect(_on_peer_joined)
	Net.connected.connect(_on_connected)
	Net.failed.connect(_on_failed)
	Net.rejoin_failed.connect(_on_rejoin_failed)
	Net.partner_lost.connect(func(_on_purpose: bool) -> void: _on_hosted(Net.code))
	_show_main()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		_back()


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)   # que el panel se encoja al cambiar de pantalla
		c.queue_free()


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_box.add_child(l)
	return l


func _button(text: String, cb: Callable, parent: Control = null, w := 560.0, h := 80.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(cb)
	(parent if parent else _box).add_child(b)
	return b


# --- Pantallas ------------------------------------------------------------------

func _show_main(msg := "") -> void:
	_clear()
	_label("Cooperativo · 2 teléfonos", 46, Color(1.0, 0.82, 0.45))
	_label("Los dos en la misma red Wi-Fi.\nQuien crea la partida es la Lía del Presente; quien se une, la del Pasado.", 22, Color(0.75, 0.8, 0.9))
	if msg != "":
		_label(msg, 24, Color(1.0, 0.55, 0.45))
	var saved := Net.saved_room()
	if not saved.is_empty():
		var back := _button("Volver a la sala %s (Pasado)" % saved["code"], _rejoin)
		back.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
	var first := _button("Crear partida (Presente)", func() -> void: Net.host())
	_button("Unirse (Pasado)", _show_join)
	_button("Volver", _back)
	first.grab_focus.call_deferred()


func _on_hosted(room_code: String) -> void:
	_clear()
	_label("Código de sala", 30, Color(0.75, 0.8, 0.9))
	_label(room_code, 110, Color(1.0, 0.82, 0.45))
	_info = _label("Esperando a tu compañera…", 26)
	_label("IP %s · puerto %d" % [Net.local_ip if Net.local_ip != "" else "?", Net.PORT], 18, Color(0.55, 0.6, 0.7))
	_button("Cancelar", _cancel)


func _on_peer_joined() -> void:
	_clear()
	_label("¡Conectada!", 40, Color(0.6, 1.0, 0.7))
	_label("Elige el stage", 26, Color(0.75, 0.8, 0.9))
	var grid := GridContainer.new()   # dos columnas: todos los stages caben sin desplazarse
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_box.add_child(grid)
	var first: Button
	for lv in Game.COOP_LEVELS:
		var path: String = lv["path"]
		var b := _button(lv["title"], func() -> void:
			if Net.is_host() and Net.partner_ready:
				Net.start_level(path), grid, 520.0, 72.0)
		b.add_theme_font_size_override("font_size", 24)
		if first == null:
			first = b
	_button("Cerrar la sala", _cancel, null, 380.0, 64.0)
	first.grab_focus.call_deferred()


func _show_join() -> void:
	_clear()
	_typed = ""
	_label("Escribe el código de sala", 30, Color(0.75, 0.8, 0.9))
	_code_label = _label("_ _ _ _", 80, Color(1.0, 0.82, 0.45))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_box.add_child(grid)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "OK"]:
		var key: String = k
		_button(key, func() -> void: _on_key(key), grid, 120.0, 72.0)
	_button("Volver", func() -> void: _show_main(), null, 380.0, 64.0)


func _on_key(k: String) -> void:
	if k == "⌫":
		_typed = _typed.substr(0, maxi(0, _typed.length() - 1))
	elif k == "OK":
		if _typed.length() == 4:
			_join()
		return
	elif _typed.length() < 4:
		_typed += k
	var shown := ""
	for i in 4:
		shown += (_typed[i] if i < _typed.length() else "_") + (" " if i < 3 else "")
	_code_label.text = shown
	if _typed.length() == 4:
		_join()


func _join() -> void:
	var room := _typed
	_clear()
	_label("Buscando la sala %s…" % room, 34)
	_button("Cancelar", _cancel)
	Net.join(room)


func _rejoin() -> void:
	_clear()
	_label("Volviendo a la sala %s…" % Net.saved_room().get("code", ""), 34)
	_button("Cancelar", func() -> void:
		Net.abandon()
		_show_main())
	Net.rejoin()


func _on_rejoin_failed(msg: String) -> void:
	Net.abandon()
	_show_main(msg)


func _on_connected() -> void:
	_clear()
	_label("¡Conectada!
Esperando a que el anfitrión elija el stage…", 34, Color(0.6, 1.0, 0.7))


func _on_failed(msg: String) -> void:
	_show_main(msg)


func _cancel() -> void:
	Net.leave()
	_show_main()


func _back() -> void:
	Net.leave()
	Game.goto_menu()
