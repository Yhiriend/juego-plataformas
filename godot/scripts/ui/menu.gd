extends Control
## Menú de prototipo: elige uno de los stages de prueba.


func _ready() -> void:
	if Net.is_coop():
		Net.leave()
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.14, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	add_child(box)

	var title := Label.new()
	title.text = "La Aprendiz del Relojero"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45))
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Prototipo · Fase 2"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	box.add_child(sub)

	var first: Button
	for lv in Game.LEVELS:
		var b := Button.new()
		b.text = lv["title"]
		b.custom_minimum_size = Vector2(620, 84)
		b.add_theme_font_size_override("font_size", 30)
		var path: String = lv["path"]
		b.pressed.connect(func() -> void: Game.goto_level(path))
		box.add_child(b)
		if first == null:
			first = b
	var coop := Button.new()
	coop.text = "4 · Cooperativo — 2 teléfonos"
	coop.custom_minimum_size = Vector2(620, 84)
	coop.add_theme_font_size_override("font_size", 30)
	coop.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45))
	coop.pressed.connect(Game.goto_lobby)
	box.add_child(coop)
	first.grab_focus.call_deferred()
