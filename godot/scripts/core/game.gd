extends Node
## Configuración global: mapa de entradas (teclado + mando) y navegación entre stages.
## Los controles táctiles presionan estas mismas acciones (ver touch_controls.gd).

const MENU_SCENE := "res://scenes/menu.tscn"
const SIDE_SCENE := "res://scenes/stages/side_stage.tscn"
const TOPDOWN_SCENE := "res://scenes/stages/topdown_stage.tscn"
const LOBBY_SCENE := "res://scenes/lobby.tscn"
const COOP_LEVELS := [
	{"title": "A · Abran paso a la otra", "path": "res://levels/w0_coop.txt"},
	{"title": "B · Ecos para dos", "path": "res://levels/w0_coop_ecos.txt"},
	{"title": "C · Sombra: guíala en la oscuridad", "path": "res://levels/w0_coop_sombra.txt"},
	{"title": "D · Causalidad: lo que siembras", "path": "res://levels/w0_coop_causa.txt"},
]

const LEVELS := [
	{"title": "1 · Luz — Dos Épocas", "path": "res://levels/w0_prototipo.txt"},
	{"title": "2 · Ecos — Grábate y coopera contigo", "path": "res://levels/w0_ecos.txt"},
	{"title": "3 · Sombra — La Linterna del Tiempo", "path": "res://levels/w0_sombra_entrada.txt"},
]

var level_path := ""


func _ready() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT])
	_add_action("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN])
	_add_action("jump", [KEY_SPACE, KEY_W, KEY_UP], [JOY_BUTTON_A])
	_add_action("time", [KEY_SHIFT, KEY_E], [JOY_BUTTON_X, JOY_BUTTON_B])
	_add_action("rewind", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER])
	_add_action("restart", [KEY_R], [JOY_BUTTON_START])
	_add_action("menu", [KEY_ESCAPE], [JOY_BUTTON_BACK])
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)


func goto_level(path: String) -> void:
	level_path = path
	var mode: String = read_directives(path).get("modo", "lateral")
	get_tree().change_scene_to_file.call_deferred(TOPDOWN_SCENE if mode == "topdown" else SIDE_SCENE)


func goto_menu() -> void:
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)


func goto_lobby() -> void:
	get_tree().change_scene_to_file.call_deferred(LOBBY_SCENE)


## Lee las directivas "@clave valor" de un archivo de nivel.
static func read_directives(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("@"):
			var parts := l.substr(1).strip_edges().split(" ", false, 1)
			out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out


## Lee las filas del mapa (ignora comentarios ';' y directivas '@').
static func read_map(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("No se pudo abrir el nivel: %s" % path)
		return out
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with(";") or l.begins_with("@"):
			continue
		out.append(l)
	while out.size() > 0 and out[out.size() - 1].strip_edges() == "":
		out.remove_at(out.size() - 1)
	return out


func _add_action(action: StringName, keys: Array, buttons: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)


func _add_axis(action: StringName, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)
