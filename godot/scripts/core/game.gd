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
	{"title": "E · La torre: súbela tú a ella", "path": "res://levels/w0_coop_torre.txt"},
	{"title": "F · Dos mareas: tú nadas, yo camino", "path": "res://levels/w0_coop_mareas.txt"},
	{"title": "G · Prensas a cuatro manos", "path": "res://levels/w0_coop_prensas.txt"},
]

## Mundos de la campaña (Fase 3: primero niveles con cubos, el arte después).
const WORLDS := [
	{"title": "Mundo 1 · Bosque del Brote", "stages": [
		{"title": "1 · El brote", "path": "res://levels/w1_1_brote.txt"},
		{"title": "2 · Zarzas y raíces", "path": "res://levels/w1_2_zarzas.txt"},
		{"title": "3 · El roble hueco (escalada)", "path": "res://levels/w1_3_roble.txt"},
		{"title": "4 · Madriguera de raíces", "path": "res://levels/w1_3_madriguera_entrada.txt"},
		{"title": "5 · Lo que siembras", "path": "res://levels/w1_4_semillas.txt"},
		{"title": "6 · El aserradero", "path": "res://levels/w1_5_aserradero.txt"},
		{"title": "7 · El montacargas (escalada)", "path": "res://levels/w1_6_montacargas.txt"},
		{"title": "8 · ¡Huye de la carcoma!", "path": "res://levels/w1_6_persecucion.txt"},
		{"title": "Jefe · El Árbol Ancestral", "path": "res://levels/w1_jefe.txt"},
	]},
	# Mundo bonus de trampas: se abre al completar "Zarzas y raíces" (ya sabe cambiar de época).
	{"title": "Bonus · Ruinas del Bromista", "requires": "res://levels/w1_2_zarzas.txt",
		"requires_title": "Zarzas y raíces", "stages": [
		{"title": "1 · Suelo de confianza", "path": "res://levels/b1_suelo.txt"},
		{"title": "2 · Lo que no se ve", "path": "res://levels/b2_escondido.txt"},
		{"title": "3 · Pinchos impacientes", "path": "res://levels/b3_pinchos.txt"},
		{"title": "4 · Cuidado arriba", "path": "res://levels/b4_arriba.txt"},
		{"title": "5 · La broma final", "path": "res://levels/b5_broma.txt"},
	]},
	# Mundo de retos: pone a prueba lo aprendido en el Bosque (docs/03-plan-niveles.md, §5).
	# Se abre al vencer al jefe.
	{"title": "Torre del Reloj · Pruebas del Bosque", "requires": "res://levels/w1_jefe.txt",
		"requires_title": "El Árbol Ancestral", "stages": [
		{"title": "T1 · El péndulo de espinas", "path": "res://levels/t1_pendulo.txt"},
		{"title": "T2 · Laberinto: las rejas", "path": "res://levels/t2_lab_rejas.txt"},
		{"title": "T3 · La raíz equivocada", "path": "res://levels/t3_raiz.txt"},
		{"title": "T4 · El montacargas sin red", "path": "res://levels/t4_montacargas.txt"},
		{"title": "T5 · Laberinto: puentes en la oscuridad", "path": "res://levels/t5_lab_puentes.txt"},
		{"title": "T6 · Pesos y contrapesos", "path": "res://levels/t6_pesos.txt"},
		{"title": "T7 · La carcoma sube", "path": "res://levels/t7_carcoma.txt"},
		{"title": "T8 · Laberinto: el corazón de la torre", "path": "res://levels/t8_lab_corazon.txt"},
		{"title": "T9 · El último engranaje", "path": "res://levels/t9_ultimo.txt"},
		{"title": "G1 · Guardián: el Autómata del Péndulo", "path": "res://levels/g1_automata.txt"},
	]},
	# Mundo 2: el nivel del agua según la época (docs/03-plan-niveles.md, §3b). Se abre al vencer al jefe 1.
	{"title": "Mundo 2 · Puerto de las Mareas", "requires": "res://levels/w1_jefe.txt",
		"requires_title": "El Árbol Ancestral", "stages": [
		{"title": "1 · La marea", "path": "res://levels/w2_1_marea.txt"},
		{"title": "2 · Barriles a flote", "path": "res://levels/w2_2_barriles.txt"},
		{"title": "3 · El faro", "path": "res://levels/w2_3_faro.txt"},
		{"title": "4 · Las bodegas", "path": "res://levels/w2_4_bodegas.txt"},
		{"title": "5 · Las esclusas", "path": "res://levels/w2_5_esclusas.txt"},
		{"title": "6 · Corrientes", "path": "res://levels/w2_6_corrientes.txt"},
		{"title": "7 · ¡El tsunami!", "path": "res://levels/w2_7_tsunami.txt"},
		{"title": "Jefe · El Leviatán", "path": "res://levels/w2_jefe.txt"},
	]},
	# Mundo 3: los ecos (docs/03-plan-niveles.md, §3c). Se abre al vencer al jefe 2.
	{"title": "Mundo 3 · Fábrica de Relojes", "requires": "res://levels/w2_jefe.txt",
		"requires_title": "El Leviatán", "stages": [
		{"title": "1 · El primer eco", "path": "res://levels/w3_1_eco.txt"},
		{"title": "2 · Subirse al eco", "path": "res://levels/w3_2_subirse.txt"},
		{"title": "3 · El eco del Pasado", "path": "res://levels/w3_3_pasado.txt"},
		{"title": "4 · La torre de engranajes", "path": "res://levels/w3_4_torre.txt"},
		{"title": "5 · La sala de máquinas", "path": "res://levels/w3_5_maquinas.txt"},
		{"title": "6 · Las prensas", "path": "res://levels/w3_6_prensas.txt"},
		{"title": "7 · ¡La cadena de montaje!", "path": "res://levels/w3_7_cadena.txt"},
		{"title": "Jefe · El Maestro Relojero", "path": "res://levels/w3_jefe.txt"},
	]},
]
const SAVE_PATH := "user://progreso.cfg"
const TALLER_LEVEL := "res://levels/taller.txt"

## Prototipos de las fases 0-2 (menú → Prototipos).
const LEVELS := [
	{"title": "1 · Luz — Dos Épocas", "path": "res://levels/w0_prototipo.txt"},
	{"title": "2 · Ecos — Grábate y coopera contigo", "path": "res://levels/w0_ecos.txt"},
	{"title": "3 · Sombra — La Linterna del Tiempo", "path": "res://levels/w0_sombra_entrada.txt"},
	# Avance para probar los laberintos de la Torre sin haber vencido al jefe (no guarda progreso)
	{"title": "Torre · El péndulo de espinas", "path": "res://levels/t1_pendulo.txt"},
	{"title": "Torre · Laberinto: las rejas", "path": "res://levels/t2_lab_rejas.txt"},
	{"title": "Torre · La raíz equivocada", "path": "res://levels/t3_raiz.txt"},
	{"title": "Torre · El montacargas sin red", "path": "res://levels/t4_montacargas.txt"},
	{"title": "Torre · Laberinto: puentes", "path": "res://levels/t5_lab_puentes.txt"},
	{"title": "Torre · Pesos y contrapesos", "path": "res://levels/t6_pesos.txt"},
	{"title": "Torre · La carcoma sube", "path": "res://levels/t7_carcoma.txt"},
	{"title": "Torre · Laberinto: el corazón", "path": "res://levels/t8_lab_corazon.txt"},
	{"title": "Torre · El último engranaje", "path": "res://levels/t9_ultimo.txt"},
	{"title": "Torre · Guardián: el Autómata", "path": "res://levels/g1_automata.txt"},
	{"title": "Mundo 2 · La marea", "path": "res://levels/w2_1_marea.txt"},
	{"title": "Mundo 2 · Barriles a flote", "path": "res://levels/w2_2_barriles.txt"},
	{"title": "Mundo 2 · El faro", "path": "res://levels/w2_3_faro.txt"},
	{"title": "Mundo 2 · Las bodegas", "path": "res://levels/w2_4_bodegas.txt"},
	{"title": "Mundo 2 · Las esclusas", "path": "res://levels/w2_5_esclusas.txt"},
	{"title": "Mundo 2 · Corrientes", "path": "res://levels/w2_6_corrientes.txt"},
	{"title": "Mundo 2 · ¡El tsunami!", "path": "res://levels/w2_7_tsunami.txt"},
	{"title": "Mundo 2 · Jefe: el Leviatán", "path": "res://levels/w2_jefe.txt"},
	{"title": "Mundo 3 · El primer eco", "path": "res://levels/w3_1_eco.txt"},
	{"title": "Mundo 3 · Subirse al eco", "path": "res://levels/w3_2_subirse.txt"},
	{"title": "Mundo 3 · El eco del Pasado", "path": "res://levels/w3_3_pasado.txt"},
	{"title": "Mundo 3 · La torre de engranajes", "path": "res://levels/w3_4_torre.txt"},
	{"title": "Mundo 3 · La sala de máquinas", "path": "res://levels/w3_5_maquinas.txt"},
	{"title": "Mundo 3 · Las prensas", "path": "res://levels/w3_6_prensas.txt"},
	{"title": "Mundo 3 · ¡La cadena de montaje!", "path": "res://levels/w3_7_cadena.txt"},
	{"title": "Mundo 3 · Jefe: el Maestro Relojero", "path": "res://levels/w3_jefe.txt"},
]

var level_path := ""
## Stage de la campaña que se está jugando (su primer archivo). "" = prototipo o coop.
## En los stages de varias partes (entrada lateral + cueva) sigue siendo el de la entrada.
var stage_key := ""
## Página del menú al volver: "" (principal), "campana", "mundo" o "prototipos".
var menu_page := ""
## Mundo abierto en el menú al volver de un stage.
var menu_world := 0
var _save := ConfigFile.new()


func _ready() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT])
	_add_action("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN])
	_add_action("jump", [KEY_SPACE, KEY_W, KEY_UP], [JOY_BUTTON_A])
	_add_action("time", [KEY_SHIFT, KEY_E], [JOY_BUTTON_X, JOY_BUTTON_B])
	_add_action("restart", [KEY_R], [JOY_BUTTON_START])
	_add_action("menu", [KEY_ESCAPE], [JOY_BUTTON_BACK])
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_save.load(SAVE_PATH)


func goto_level(path: String) -> void:
	level_path = path
	var dirs := read_directives(path)
	var mode: String = dirs.get("modo", "lateral")
	Sfx.music(Sfx.music_for_level(path, dirs))
	get_tree().change_scene_to_file.call_deferred(TOPDOWN_SCENE if mode == "topdown" else SIDE_SCENE)


## Juega un stage de la campaña.
func play_stage(path: String) -> void:
	stage_key = path
	menu_page = "mundo"
	for w in WORLDS.size():
		for st in WORLDS[w]["stages"]:
			if st["path"] == path:
				menu_world = w
	goto_level(path)


## Juega un prototipo (no guarda progreso).
func play_prototype(path: String) -> void:
	stage_key = ""
	menu_page = "prototipos"
	goto_level(path)


## Al completar un stage de la campaña: guarda completado, engranajes y mejor tiempo.
func record_stage(gears: int, gears_total: int, time: float) -> void:
	if stage_key == "":
		return
	_save.set_value(stage_key, "done", true)
	_save.set_value(stage_key, "gears", maxi(gears, int(_save.get_value(stage_key, "gears", 0))))
	_save.set_value(stage_key, "gears_total", gears_total)
	var best: float = _save.get_value(stage_key, "best", 0.0)
	if best <= 0.0 or time < best:
		_save.set_value(stage_key, "best", time)
	_save.save(SAVE_PATH)


## Rescatar un Eco perdido se guarda en el momento (no hace falta terminar el stage).
func record_eco() -> void:
	if stage_key == "":
		return
	_save.set_value(stage_key, "eco", true)
	_save.save(SAVE_PATH)


func eco_rescued(path: String) -> bool:
	return _save.get_value(path, "eco", false)


## Si el mapa del stage esconde un Eco perdido (R).
static func stage_has_eco(path: String) -> bool:
	for line in read_map(path):
		if line.contains("R"):
			return true
	return false


## Ecos perdidos de toda la campaña: [rescatados, total].
func ecos_count() -> Array:
	var got := 0
	var total := 0
	for w in WORLDS:
		for st in w["stages"]:
			if stage_has_eco(st["path"]):
				total += 1
				got += int(eco_rescued(st["path"]))
	return [got, total]


## El hub: donde esperan los Ecos rescatados.
func play_taller() -> void:
	stage_key = ""
	menu_page = ""
	goto_level(TALLER_LEVEL)


func stage_info(path: String) -> Dictionary:
	return {
		"done": _save.get_value(path, "done", false),
		"gears": _save.get_value(path, "gears", 0),
		"gears_total": _save.get_value(path, "gears_total", 3),
		"best": _save.get_value(path, "best", 0.0),
	}


## Un stage está disponible si es el primero de su mundo, si el anterior está completado
## o si ya se completó (al añadir stages nuevos no se cierran los ya jugados).
func world_unlocked(world: int) -> bool:
	var req: String = WORLDS[world].get("requires", "")
	return req == "" or stage_info(req)["done"]


func stage_unlocked(world: int, index: int) -> bool:
	if not world_unlocked(world):
		return false
	if index == 0 or stage_info(WORLDS[world]["stages"][index]["path"])["done"]:
		return true
	return stage_info(WORLDS[world]["stages"][index - 1]["path"])["done"]


## Siguiente stage de la campaña tras `stage_key` ("" si era el último o no es campaña).
func next_stage() -> String:
	for w in WORLDS:
		var stages: Array = w["stages"]
		for i in stages.size():
			if stages[i]["path"] == stage_key:
				return stages[i + 1]["path"] if i + 1 < stages.size() else ""
	return ""


## Tras ver los resultados: siguiente stage, o el menú del mundo si era el último.
func continue_campaign() -> void:
	var n := next_stage()
	if n != "":
		play_stage(n)
	else:
		goto_menu()


func goto_menu() -> void:
	Sfx.music("menu")
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)


func goto_lobby() -> void:
	Sfx.music("menu")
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
