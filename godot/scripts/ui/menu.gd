extends Control
## Menú: campaña (Mundo 1), cooperativo y prototipos de las fases 0-2.

const GOLD := Color(1.0, 0.82, 0.45)
const DIM := Color(0.7, 0.75, 0.85)

var _box: VBoxContainer


func _ready() -> void:
	if Net.is_coop():
		Net.leave()
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.14, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	center.add_child(_box)
	match Game.menu_page:
		"mundo":
			_world_page(Game.menu_world)
		"prototipos":
			_prototypes_page()
		_:
			_main_page()


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _label(text: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	_box.add_child(l)
	return l


func _button(text: String, action: Callable, c := Color.WHITE, h := 80) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(680, h)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", c)
	b.pressed.connect(action)
	_box.add_child(b)
	return b


func _main_page() -> void:
	_clear()
	Game.menu_page = ""
	_label("La Aprendiz del Relojero", 52, GOLD)
	_label("Fase 3 · niveles con cubos", 24, DIM)
	var first := _button(Game.WORLDS[0]["title"], _world_page.bind(0), GOLD, 96)
	for w in range(1, Game.WORLDS.size()):
		var world: Dictionary = Game.WORLDS[w]
		if Game.world_unlocked(w):
			_button(world["title"], _world_page.bind(w), GOLD, 80)
		else:
			var b := _button("🔒  %s  (completa %s)" % [world["title"], world.get("requires_title", "")],
				func() -> void: pass, Color(0.5, 0.52, 0.58), 70)
			b.disabled = true
	var ec: Array = Game.ecos_count()
	_button("Taller del Relojero · Ecos %d/%d" % [ec[0], ec[1]], Game.play_taller, Color(0.75, 0.95, 1.0))
	_button("Cooperativo — 2 teléfonos", Game.goto_lobby)
	_button("Prototipos (fases 0-2)", _prototypes_page, DIM)
	first.grab_focus.call_deferred()


func _world_page(w: int) -> void:
	_clear()
	Game.menu_page = "mundo"
	var world: Dictionary = Game.WORLDS[w]
	_label(world["title"], 44, GOLD)
	var stages: Array = world["stages"]
	var got := 0
	var total := 0
	var ecos := 0
	var ecos_total := 0
	var first: Button
	for i in stages.size():
		var st: Dictionary = stages[i]
		var info := Game.stage_info(st["path"])
		got += int(info["gears"])
		total += int(info["gears_total"])
		var has_eco := Game.stage_has_eco(st["path"])
		var eco := has_eco and Game.eco_rescued(st["path"])
		ecos_total += int(has_eco)
		ecos += int(eco)
		var open := Game.stage_unlocked(w, i)
		var text: String = st["title"]
		if not open:
			text = "🔒  " + text
		elif info["done"]:
			text += "    ⚙ %d/%d · %s" % [info["gears"], info["gears_total"], _fmt(info["best"])]
		if open and has_eco:
			text += " · Eco" if eco else " · Eco ?"
		var path: String = st["path"]
		var b := _button(text, func() -> void: Game.play_stage(path), Color.WHITE if open else Color(0.5, 0.52, 0.58), 70)
		b.disabled = not open
		if open and not info["done"] and first == null:
			first = b   # el siguiente por jugar
	if first == null and _box.get_child_count() > 1:
		first = _box.get_child(1) as Button
	_label("Engranajes: %d/%d    Ecos perdidos: %d/%d" % [got, total, ecos, ecos_total], 24, DIM)
	_button("← Volver", _main_page, DIM, 64)
	if first:
		first.grab_focus.call_deferred()


func _prototypes_page() -> void:
	_clear()
	Game.menu_page = "prototipos"
	_label("Prototipos", 44, GOLD)
	var first: Button
	for lv in Game.LEVELS:
		var path: String = lv["path"]
		var b := _button(lv["title"], func() -> void: Game.play_prototype(path))
		if first == null:
			first = b
	_button("← Volver", _main_page, DIM, 64)
	first.grab_focus.call_deferred()


func _fmt(t: float) -> String:
	if t <= 0.0:
		return "--:--"
	return "%02d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]
