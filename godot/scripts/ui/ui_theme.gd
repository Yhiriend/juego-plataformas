class_name UITheme
## Tema de la interfaz (menús, lobby, HUD y ventanas): paneles azules de consola con marco
## metálico, botones con esquinas cortadas y acentos naranjas. Ver SciBox.

const CYAN := Color(0.27, 0.72, 1.0)
const ORANGE := Color(1.0, 0.62, 0.15)
const TEXT := Color(0.88, 0.96, 1.0)
const TEXT_DIM := Color(0.6, 0.72, 0.85)
const GOLD := Color(1.0, 0.8, 0.35)
const DISABLED := Color(0.45, 0.5, 0.58)

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## Panel grande (ventanas, menú): marco metálico, pestañas y remaches naranjas.
static func panel_box(margin := 36.0) -> SciBox:
	var b := SciBox.new()
	b.chamfer = 22.0
	b.frame_width = 9.0
	b.tabs = true
	b.side_bolts = true
	b.set_content_margin_all(margin)
	return b


## Panel pequeño del HUD (estadísticas, barra): solo la pantalla, semitransparente.
static func hud_box() -> SciBox:
	var b := SciBox.new()
	b.chamfer = 10.0
	b.fill_top = Color(0.05, 0.2, 0.38, 0.82)
	b.fill_bottom = Color(0.02, 0.08, 0.18, 0.82)
	b.border_color = Color(CYAN, 0.8)
	b.gloss = false
	b.content_margin_left = 18
	b.content_margin_right = 18
	b.content_margin_top = 6
	b.content_margin_bottom = 8
	return b


static func _button_box(top: Color, bottom: Color, border: Color, bw := 2.0) -> SciBox:
	var b := SciBox.new()
	b.chamfer = 12.0
	b.fill_top = top
	b.fill_bottom = bottom
	b.border_color = border
	b.border_width = bw
	b.scanlines = false
	b.content_margin_left = 24
	b.content_margin_right = 24
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 28
	# Botón azul (normal)
	t.set_stylebox("normal", "Button", _button_box(Color(0.1, 0.36, 0.62), Color(0.04, 0.16, 0.33), CYAN))
	t.set_stylebox("hover", "Button", _button_box(Color(0.16, 0.46, 0.76), Color(0.06, 0.22, 0.42), CYAN.lightened(0.3)))
	t.set_stylebox("pressed", "Button", _button_box(Color(0.03, 0.13, 0.27), Color(0.06, 0.24, 0.45), ORANGE, 3.0))
	t.set_stylebox("disabled", "Button", _button_box(Color(0.2, 0.23, 0.28), Color(0.12, 0.14, 0.18), Color(0.35, 0.39, 0.45)))
	t.set_stylebox("focus", "Button", _button_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), ORANGE, 3.0))
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", TEXT)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", DISABLED)
	t.set_color("font_outline_color", "Button", Color(0.01, 0.05, 0.12))
	t.set_constant("outline_size", "Button", 6)
	# Botón naranja (acción principal): variación "AccentButton"
	t.set_type_variation("AccentButton", "Button")
	t.set_stylebox("normal", "AccentButton", _button_box(Color(1.0, 0.72, 0.25), Color(0.85, 0.42, 0.06), Color(1.0, 0.88, 0.55)))
	t.set_stylebox("hover", "AccentButton", _button_box(Color(1.0, 0.8, 0.4), Color(0.95, 0.52, 0.12), Color(1, 0.95, 0.75)))
	t.set_stylebox("pressed", "AccentButton", _button_box(Color(0.8, 0.4, 0.05), Color(1.0, 0.65, 0.2), Color.WHITE, 3.0))
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(k, "AccentButton", Color(0.12, 0.06, 0.0))
	t.set_color("font_outline_color", "AccentButton", Color(1, 0.9, 0.6, 0.6))
	t.set_constant("outline_size", "AccentButton", 2)
	# Botón verde (WhatsApp): variación "ShareButton"
	t.set_type_variation("ShareButton", "Button")
	t.set_stylebox("normal", "ShareButton", _button_box(Color(0.16, 0.62, 0.36), Color(0.05, 0.32, 0.18), Color(0.5, 1.0, 0.65)))
	t.set_stylebox("hover", "ShareButton", _button_box(Color(0.22, 0.72, 0.44), Color(0.08, 0.4, 0.22), Color(0.7, 1.0, 0.8)))
	t.set_stylebox("pressed", "ShareButton", _button_box(Color(0.04, 0.28, 0.15), Color(0.12, 0.55, 0.3), ORANGE, 3.0))
	# Etiquetas
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0.01, 0.04, 0.1))
	t.set_constant("outline_size", "Label", 6)
	# Paneles
	t.set_stylebox("panel", "PanelContainer", panel_box())
	# Barra de desplazamiento fina y cian
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(CYAN, 0.6)
	grab.set_corner_radius_all(4)
	grab.content_margin_left = 6
	grab.content_margin_right = 6
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.25)
	track.set_corner_radius_all(4)
	track.content_margin_left = 6
	track.content_margin_right = 6
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(k, "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", track)
	return t


## Fondo de los menús: degradado oscuro con una rejilla tenue y un brillo central.
static func background() -> Control:
	var bg := Control.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.draw.connect(func() -> void:
		var s := bg.size
		bg.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([Color(0.1, 0.12, 0.16), Color(0.1, 0.12, 0.16), Color(0.03, 0.04, 0.07), Color(0.03, 0.04, 0.07)]))
		var step := 48.0
		var x := fmod(s.x * 0.5, step)
		while x < s.x:
			bg.draw_line(Vector2(x, 0), Vector2(x, s.y), Color(CYAN, 0.04), 1.0)
			x += step
		var y := fmod(s.y * 0.5, step)
		while y < s.y:
			bg.draw_line(Vector2(0, y), Vector2(s.x, y), Color(CYAN, 0.04), 1.0)
			y += step
		for i in 6:
			bg.draw_circle(s * 0.5, s.y * (0.75 - i * 0.1), Color(0.2, 0.5, 0.9, 0.018))
		# Engranaje decorativo en las esquinas
		_gear_outline(bg, Vector2(s.x - 70, 70), 120.0, Color(ORANGE, 0.08))
		_gear_outline(bg, Vector2(70, s.y - 60), 90.0, Color(CYAN, 0.07)))
	bg.resized.connect(bg.queue_redraw)
	return bg


static func _gear_outline(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var teeth := 12
	for i in teeth * 4 + 1:
		var a := TAU * float(i) / float(teeth * 4)
		var rr := r if (i % 4) in [0, 1] else r * 0.84
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_polyline(pts, col, 4.0, true)
	ci.draw_arc(c, r * 0.35, 0, TAU, 32, col, 4.0, true)


## Título con una barra naranja debajo (cabecera de panel).
static func title(text: String, size := 44, color := GOLD) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	box.add_child(l)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 8)
	bar.draw.connect(func() -> void:
		var w := minf(bar.size.x * 0.6, 420.0)
		var x0 := (bar.size.x - w) * 0.5
		bar.draw_rect(Rect2(x0, 2, w, 3), Color(ORANGE, 0.9))
		bar.draw_rect(Rect2(x0 - 18, 2, 10, 3), Color(CYAN, 0.9))
		bar.draw_rect(Rect2(x0 + w + 8, 2, 10, 3), Color(CYAN, 0.9)))
	box.add_child(bar)
	return box
