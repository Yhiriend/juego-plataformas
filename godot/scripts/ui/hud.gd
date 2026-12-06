extends CanvasLayer
## HUD: época, engranajes, muertes, tiempo; destello al cambiar de época; indicadores de
## grabación de eco y energía de la linterna; fundidos; resultados.

var gears_total := 0

var _stats: Label
var _title: Label
var _status: Label
var _energy_bg: ColorRect
var _energy: ColorRect
var _flash: ColorRect
var _tint: ColorRect
var _fade: ColorRect
var _results: Label
var _role: Label
var _marker: Control
var _dialog: CanvasLayer
var _marker_color := Color.WHITE
var _marker_dir := Vector2.RIGHT


func _ready() -> void:
	layer = 4
	_tint = _rect(Color(0.9, 0.7, 0.4, 0.0))

	_stats = Label.new()
	_stats.position = Vector2(24, 16)
	_style(_stats, 26)
	add_child(_stats)

	_title = Label.new()
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.position.y = 90
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_style(_title, 34)
	add_child(_title)

	_status = Label.new()
	_status.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_status.position.y = 20
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_style(_status, 28)
	add_child(_status)

	_energy_bg = ColorRect.new()
	_energy_bg.color = Color(0, 0, 0, 0.5)
	_energy_bg.position = Vector2(24, 60)
	_energy_bg.size = Vector2(260, 16)
	_energy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_bg.visible = false
	add_child(_energy_bg)
	_energy = ColorRect.new()
	_energy.color = Color(1.0, 0.82, 0.4)
	_energy.position = Vector2(2, 2)
	_energy.size = Vector2(256, 12)
	_energy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_bg.add_child(_energy)

	_flash = _rect(Color(1, 1, 1, 0))

	_results = Label.new()
	_results.set_anchors_preset(Control.PRESET_FULL_RECT)
	_results.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style(_results, 40)
	_results.visible = false
	add_child(_results)

	_role = Label.new()
	_role.position = Vector2(24, 52)
	_style(_role, 22)
	add_child(_role)

	_marker = Control.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	_marker.draw.connect(_draw_marker)
	add_child(_marker)

	_fade = _rect(Color(0, 0, 0, 0))


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = c
	add_child(r)
	return r


func _style(l: Label, size: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.12))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


## `lives` < 0: sin vidas (coop), se muestran las muertes.
func update_stats(era: String, gears: int, deaths: int, t: float, lives := -1) -> void:
	var parts := []
	if era != "":
		parts.append(era)
	parts.append("Engranajes %d/%d" % [gears, gears_total])
	parts.append(("Vidas %d" % lives) if lives >= 0 else ("Muertes %d" % deaths))
	parts.append(_fmt(t))
	_stats.text = "     ".join(parts)


func set_title(text: String) -> void:
	if text == "":
		return
	_title.text = text
	_title.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(2.2)
	t.tween_property(_title, "modulate:a", 0.0, 0.6)


func set_recording(active: bool, progress: float) -> void:
	if active:
		var left := (1.0 - progress) * 5.0
		_status.text = "REC  GRABANDO ECO  %.1f s" % left
		_status.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	elif _status.text.begins_with("REC"):
		_status.text = ""


func set_rewinding(active: bool) -> void:
	_status.text = "<< REBOBINANDO" if active else ""
	_status.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	create_tween().tween_property(_tint, "color:a", 0.22 if active else 0.0, 0.12)


func set_energy(value: float, lantern_on: bool) -> void:
	_energy_bg.visible = true
	_role.position.y = 84   # deja sitio a la barra de energía
	_energy.size.x = 256.0 * clampf(value, 0.0, 1.0)
	_energy.color = Color(1.0, 0.82, 0.4) if lantern_on else Color(0.55, 0.5, 0.4)
	if value < 0.25 and lantern_on:
		_energy.color = Color(1.0, 0.4, 0.3)


## Ventana modal (cooperativo: desconexiones). `buttons` = [[texto, Callable], ...].
## Va en su propia capa, por encima de los controles táctiles.
func show_dialog(text: String, buttons: Array = []) -> void:
	hide_dialog()
	_dialog = CanvasLayer.new()
	_dialog.layer = 10
	add_child(_dialog)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.14, 0.2, 0.96)
	sb.border_color = Color(1.0, 0.82, 0.45)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	dim.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	panel.add_child(box)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(l)
	if not buttons.is_empty():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 20)
		box.add_child(row)
		for b in buttons:
			var btn := Button.new()
			btn.text = b[0]
			btn.custom_minimum_size = Vector2(300, 76)
			btn.add_theme_font_size_override("font_size", 28)
			btn.pressed.connect(b[1])
			row.add_child(btn)
		(row.get_child(0) as Button).grab_focus.call_deferred()


func hide_dialog() -> void:
	if is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null


func dialog_open() -> bool:
	return is_instance_valid(_dialog)


## Cooperativo: qué Lía eres (texto fijo bajo las estadísticas).
func set_role(text: String, c: Color) -> void:
	_role.text = text
	_role.add_theme_color_override("font_color", c)


func set_status(text: String, c: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", c)


## Flecha en el borde de la pantalla que apunta a la compañera fuera de cámara.
## `screen_pos` ya viene pegado al borde; `dir` es hacia dónde está.
func set_partner_marker(on: bool, screen_pos: Vector2, c: Color, dir := Vector2.RIGHT) -> void:
	_marker.visible = on
	if on:
		_marker.position = screen_pos
		_marker_color = c
		_marker_dir = dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
		_marker.queue_redraw()


func _draw_marker() -> void:
	var d := _marker_dir
	var n := Vector2(-d.y, d.x)
	var tip := d * 30.0
	var pts := PackedVector2Array([tip, -d * 6.0 + n * 20.0, -d * 6.0 - n * 20.0])
	var outline := PackedVector2Array([tip * 1.2, -d * 10.0 + n * 25.0, -d * 10.0 - n * 25.0])
	_marker.draw_colored_polygon(outline, Color(0.08, 0.08, 0.12, 0.85))
	_marker.draw_colored_polygon(pts, _marker_color)
	_marker.draw_circle(-d * 24.0, 13.0, Color(0.08, 0.08, 0.12, 0.85))
	_marker.draw_circle(-d * 24.0, 9.0, _marker_color)


func flash(c: Color) -> void:
	_flash.color = Color(c, 0.35)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.25)


func fade_in(dur := 0.5) -> void:
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, dur)


func fade_out(dur := 0.5) -> void:
	create_tween().tween_property(_fade, "color:a", 1.0, dur)


func show_results(t: float, deaths: int, gears: int, again := "Salta para repetir") -> void:
	_results.text = "¡Stage completado!\n\nTiempo %s   ·   Muertes %d   ·   Engranajes %d/%d\n\n%s  ·  botón menú para salir" \
		% [_fmt(t), deaths, gears, gears_total, again]
	_results.visible = true


func _fmt(t: float) -> String:
	return "%02d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]
