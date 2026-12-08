extends Control
## Menú. Todo cabe en una pantalla (720 de alto lógico) sin desplazarse:
##   principal  → tarjetas grandes (Campaña, Taller, Cooperativo) + fila pequeña (Prototipos, WhatsApp)
##   campaña    → un mundo por tarjeta, con su progreso
##   mundo      → los stages en cuadrícula (número, nombre, engranajes, Eco y mejor tiempo)
##   prototipos → botones en dos columnas
##   sonido     → volumen de la música y de los efectos

const GOLD := UITheme.GOLD
const DIM := UITheme.TEXT_DIM
const LOCKED := Color(0.5, 0.54, 0.6)

var _box: VBoxContainer
var _share_status: Label


func _ready() -> void:
	if Net.is_coop():
		Net.leave()
	Sfx.music("menu")
	theme = UITheme.get_theme()
	add_child(UITheme.background())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_box(30.0))
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	panel.add_child(_box)
	match Game.menu_page:
		"mundo":
			_world_page(Game.menu_world)
		"campana":
			_campaign_page()
		"prototipos":
			_prototypes_page()
		"sonido":
			_sound_page()
		_:
			_main_page()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		match Game.menu_page:
			"mundo":
				_campaign_page()
			"campana", "prototipos", "sonido":
				_main_page()


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _label(text: String, size: int, c: Color, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	(parent if parent else _box).add_child(l)
	return l


func _button(text: String, action: Callable, size: Vector2, parent: Control = null, variation := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", 26)
	if variation != "":
		b.theme_type_variation = variation
	b.pressed.connect(action)
	if parent == null:
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	(parent if parent else _box).add_child(b)
	return b


func _row(sep := 14) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", sep)
	_box.add_child(r)
	return r


func _grid(cols: int, sep := 12) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(g)
	return g


## Tarjeta: un botón con contenido propio (icono o número, título y líneas de detalle).
func _tile(size: Vector2, action: Callable, parent: Control, variation := "") -> Array:
	var b := Button.new()
	b.custom_minimum_size = size
	if variation != "":
		b.theme_type_variation = variation
	b.pressed.connect(action)
	parent.add_child(b)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 14)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	return [b, v]


func _tile_label(v: Control, text: String, size: int, c: Color, wrap := false) -> Label:
	var l := _label(text, size, c, v)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Icono dibujado (sin fuentes de emoji): "gear", "clock", "duo", "lock".
func _icon(kind: String, parent: Control, c: Color, s := 54.0) -> void:
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(s, s)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(_draw_icon.bind(ic, kind, c, s))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(ic)


func _draw_icon(ic: Control, kind: String, c: Color, s: float) -> void:
	var o := ic.size * 0.5
	var r := s * 0.42
	match kind:
		"gear":
			var pts := PackedVector2Array()
			for i in 41:
				var a := TAU * i / 40.0
				pts.append(o + Vector2(cos(a), sin(a)) * (r if (i % 4) < 2 else r * 0.78))
			ic.draw_polyline(pts, c, 3.0, true)
			ic.draw_arc(o, r * 0.32, 0, TAU, 24, c, 3.0, true)
		"clock":
			ic.draw_arc(o, r, 0, TAU, 40, c, 3.0, true)
			ic.draw_line(o, o + Vector2(0, -r * 0.7), c, 3.0, true)
			ic.draw_line(o, o + Vector2(r * 0.5, 0), c, 3.0, true)
		"duo":
			ic.draw_arc(o + Vector2(-r * 0.4, 0), r * 0.55, 0, TAU, 32, c, 3.0, true)
			ic.draw_arc(o + Vector2(r * 0.4, 0), r * 0.55, 0, TAU, 32, Color(UITheme.ORANGE, c.a), 3.0, true)
		"lock":
			ic.draw_rect(Rect2(o + Vector2(-r * 0.55, -r * 0.05), Vector2(r * 1.1, r * 0.8)), c)
			ic.draw_arc(o + Vector2(0, -r * 0.05), r * 0.38, PI, TAU, 16, c, 4.0, true)


## Engranajes conseguidos: `total` ruedas, las `got` primeras doradas.
func _gear_dots(parent: Control, got: int, total: int) -> void:
	var d := Control.new()
	d.custom_minimum_size = Vector2(total * 22, 20)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.draw.connect(func() -> void:
		for i in total:
			var c := Vector2(11 + i * 22, 10)
			if i < got:
				d.draw_circle(c, 8, GOLD)
				d.draw_circle(c, 3, Color(0.3, 0.2, 0.05))
			else:
				d.draw_arc(c, 7, 0, TAU, 20, Color(DIM, 0.6), 2.0, true))
	parent.add_child(d)


# --- Páginas --------------------------------------------------------------------

func _main_page() -> void:
	_clear()
	Game.menu_page = ""
	_box.add_child(UITheme.title("La Aprendiz del Relojero", 50))
	_label("Fase 3 · niveles con cubos", 22, DIM)
	var big := _row(18)
	var gears := _campaign_gears()
	var t := _tile(Vector2(300, 230), _campaign_page, big, "AccentButton")
	_icon("gear", t[1], Color(0.25, 0.12, 0.0))
	for l in [_tile_label(t[1], "Campaña", 34, Color(0.15, 0.07, 0.0)),
			_tile_label(t[1], "%d mundos · engranajes %d/%d" % [Game.WORLDS.size(), gears[0], gears[1]], 20, Color(0.3, 0.15, 0.02))]:
		(l as Label).add_theme_constant_override("outline_size", 0)   # texto oscuro sobre naranja
	var first: Button = t[0]
	var ec: Array = Game.ecos_count()
	t = _tile(Vector2(300, 230), Game.play_taller, big)
	_icon("clock", t[1], UITheme.CYAN)
	_tile_label(t[1], "Taller del Relojero", 28, UITheme.TEXT)
	_tile_label(t[1], "Ecos rescatados %d/%d" % [ec[0], ec[1]], 20, DIM)
	t = _tile(Vector2(300, 230), Game.goto_lobby, big)
	_icon("duo", t[1], UITheme.CYAN)
	_tile_label(t[1], "Cooperativo", 30, UITheme.TEXT)
	_tile_label(t[1], "2 teléfonos · misma Wi-Fi", 20, DIM)
	var small := _row(18)
	_button("Prototipos", _prototypes_page, Vector2(230 if Share.available() else 400, 64), small)
	_button("Sonido", _sound_page, Vector2(200, 64), small)
	if Share.available():
		_button("Compartir por WhatsApp", _share, Vector2(470, 64), small, "ShareButton")
		_share_status = _label("", 20, DIM)
		_share_status.visible = false
		# Prueba desde la PC (MIUI no deja simular toques): crear el archivo y abrir el juego
		# adb shell run-as com.yirien.aprendizrelojero touch files/probar_compartir
		if FileAccess.file_exists("user://probar_compartir"):
			DirAccess.remove_absolute("user://probar_compartir")
			_share.call_deferred()
	first.grab_focus.call_deferred()


## Envía el APK instalado por WhatsApp (ver Share).
func _share() -> void:
	_share_status.visible = true
	_share_status.text = "Preparando el APK…"
	await get_tree().process_frame   # que se vea el mensaje antes de copiar el APK
	await get_tree().process_frame
	var err := Share.share_apk()
	_share_status.text = err
	_share_status.visible = err != ""


func _campaign_gears() -> Array:
	var got := 0
	var total := 0
	for w in Game.WORLDS:
		for st in w["stages"]:
			var info := Game.stage_info(st["path"])
			got += int(info["gears"])
			total += int(info["gears_total"])
	return [got, total]


func _campaign_page() -> void:
	_clear()
	Game.menu_page = "campana"
	_box.add_child(UITheme.title("Campaña", 44))
	var n: int = Game.WORLDS.size()
	var grid := _grid(mini(n, 4), 16)
	var tile := Vector2(330, 250) if n <= 3 else Vector2(262, 250)
	var first: Button
	for w in n:
		var world: Dictionary = Game.WORLDS[w]
		var open := Game.world_unlocked(w)
		var parts: PackedStringArray = (world["title"] as String).split(" · ", true, 1)
		var t := _tile(tile, _world_page.bind(w), grid)
		var b: Button = t[0]
		b.disabled = not open
		_tile_label(t[1], parts[0], 22, UITheme.ORANGE if open else LOCKED)
		_tile_label(t[1], parts[1] if parts.size() > 1 else "", 28, GOLD if open else LOCKED, true)
		if not open:
			_icon("lock", t[1], LOCKED, 40)
			_tile_label(t[1], "Completa %s" % world.get("requires_title", ""), 18, LOCKED, true)
			continue
		var done := 0
		var got := 0
		var total := 0
		var ecos := 0
		var ecos_total := 0
		for st in world["stages"]:
			var info := Game.stage_info(st["path"])
			done += int(info["done"])
			got += int(info["gears"])
			total += int(info["gears_total"])
			if Game.stage_has_eco(st["path"]):
				ecos_total += 1
				ecos += int(Game.eco_rescued(st["path"]))
		_tile_label(t[1], "Stages %d/%d" % [done, world["stages"].size()], 20, UITheme.TEXT)
		_tile_label(t[1], "Engranajes %d/%d · Ecos %d/%d" % [got, total, ecos, ecos_total], 20 if n <= 3 else 17, DIM)
		if first == null or (w == Game.menu_world):
			first = b
	_button("← Volver", _main_page, Vector2(320, 60))
	if first:
		first.grab_focus.call_deferred()


func _world_page(w: int) -> void:
	_clear()
	Game.menu_page = "mundo"
	Game.menu_world = w
	var world: Dictionary = Game.WORLDS[w]
	_box.add_child(UITheme.title(world["title"], 40))
	var stages: Array = world["stages"]
	var cols := 5 if stages.size() > 4 else stages.size()
	var tile_w := 208.0 if cols == 5 else 240.0
	var grid := _grid(cols, 12)
	var got := 0
	var total := 0
	var ecos := 0
	var ecos_total := 0
	var first: Button
	for i in stages.size():
		var st: Dictionary = stages[i]
		var path: String = st["path"]
		var info := Game.stage_info(path)
		got += int(info["gears"])
		total += int(info["gears_total"])
		var has_eco := Game.stage_has_eco(path)
		var eco := has_eco and Game.eco_rescued(path)
		ecos_total += int(has_eco)
		ecos += int(eco)
		var open := Game.stage_unlocked(w, i)
		var parts: PackedStringArray = (st["title"] as String).split(" · ", true, 1)
		var t := _tile(Vector2(tile_w, 196), func() -> void: Game.play_stage(path), grid)
		var b: Button = t[0]
		b.disabled = not open
		var v: VBoxContainer = t[1]
		_tile_label(v, parts[0], 40, (GOLD if not info["done"] else UITheme.CYAN) if open else LOCKED)
		_tile_label(v, parts[1] if parts.size() > 1 else "", 19, UITheme.TEXT if open else LOCKED, true)
		if not open:
			_icon("lock", v, LOCKED, 30)
			continue
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		_gear_dots(row, int(info["gears"]), int(info["gears_total"]))
		if has_eco:
			var el := _tile_label(row, "Eco" if eco else "Eco ?", 16, UITheme.CYAN if eco else LOCKED)
			el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_tile_label(v, _fmt(info["best"]) if info["done"] else "nuevo", 16, DIM if info["done"] else UITheme.ORANGE)
		if not info["done"] and first == null:
			first = b   # el siguiente por jugar
	var foot := _row(30)
	_label("Engranajes %d/%d    ·    Ecos perdidos %d/%d" % [got, total, ecos, ecos_total], 22, DIM, foot)
	var back := _button("← Mundos", _campaign_page, Vector2(240, 56), foot)
	if first == null:
		first = grid.get_child(0) as Button
	if first and not first.disabled:
		first.grab_focus.call_deferred()
	else:
		back.grab_focus.call_deferred()


func _prototypes_page() -> void:
	_clear()
	Game.menu_page = "prototipos"
	_box.add_child(UITheme.title("Prototipos", 44))
	var grid := _grid(2, 12)
	var first: Button
	for lv in Game.LEVELS:
		var path: String = lv["path"]
		var b := _button(lv["title"], func() -> void: Game.play_prototype(path), Vector2(480, 68), grid)
		if first == null:
			first = b
	_button("← Volver", _main_page, Vector2(320, 60))
	first.grab_focus.call_deferred()


func _sound_page() -> void:
	_clear()
	Game.menu_page = "sonido"
	_box.add_child(UITheme.title("Sonido", 44))
	var first := _volume_row("Música", Sfx.music_volume,
		func(v: float) -> void: Sfx.set_volumes(v, Sfx.sfx_volume))
	var fx := _volume_row("Efectos", Sfx.sfx_volume,
		func(v: float) -> void: Sfx.set_volumes(Sfx.music_volume, v))
	fx.drag_ended.connect(func(_changed: bool) -> void: Sfx.play("gear"))   # para oír cómo queda
	_button("← Volver", _main_page, Vector2(320, 60))
	first.grab_focus.call_deferred()


## Fila con nombre, deslizador (0-100 %) y porcentaje. `changed` recibe 0..1.
func _volume_row(text: String, value: float, changed: Callable) -> HSlider:
	var r := _row(20)
	var l := _label(text, 30, UITheme.TEXT, r)
	l.custom_minimum_size.x = 170
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = roundf(value * 20.0) * 5.0
	s.custom_minimum_size = Vector2(480, 64)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_icon_override("grabber", _knob(UITheme.CYAN))
	s.add_theme_icon_override("grabber_highlight", _knob(UITheme.ORANGE))
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.08, 0.12, 0.2)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	s.add_theme_stylebox_override("slider", track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color(UITheme.CYAN, 0.7)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	r.add_child(s)
	var pct := _label("%d %%" % int(s.value), 26, DIM, r)
	pct.custom_minimum_size.x = 100
	s.value_changed.connect(func(v: float) -> void:
		pct.text = "%d %%" % int(v)
		changed.call(v / 100.0))
	return s


## Pomo redondo del deslizador (grande, para el dedo).
func _knob(c: Color) -> ImageTexture:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length()
			var a := clampf(n * 0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(c.lightened(0.2) if d < n * 0.3 else c, a))
	return ImageTexture.create_from_image(img)


func _fmt(t: float) -> String:
	if t <= 0.0:
		return "--:--"
	return "%02d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]
