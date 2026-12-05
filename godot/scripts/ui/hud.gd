extends CanvasLayer
## HUD: época, engranajes, muertes, tiempo; destello al cambiar de época; indicadores de
## grabación de eco, rebobinado y energía de la linterna; fundidos; resultados.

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


func update_stats(era: String, gears: int, deaths: int, t: float) -> void:
	var parts := []
	if era != "":
		parts.append(era)
	parts.append("Engranajes %d/%d" % [gears, gears_total])
	parts.append("Muertes %d" % deaths)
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
	_energy.size.x = 256.0 * clampf(value, 0.0, 1.0)
	_energy.color = Color(1.0, 0.82, 0.4) if lantern_on else Color(0.55, 0.5, 0.4)
	if value < 0.25 and lantern_on:
		_energy.color = Color(1.0, 0.4, 0.3)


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
