class_name LevelBuilder
extends Node3D
## Construye un stage a partir de un mapa de texto (ver levels/*.txt).
## Gestiona qué bloques se ven sólidos o "fantasma" según la época.

signal gear_collected(index: int)
signal checkpoint_reached(pos: Vector3)
signal goal_reached
signal goal_left
signal plate_mask_changed(mask: int)   # canales que pisa la Lía local (o su eco)
signal cave_entered
signal seed_planted(index: int)              # la Lía local plantó una semilla (en el Pasado)
signal seed_uprooted(index: int)             # la Lía local arrancó un brote (en el Pasado, solo)
signal crate_moved(index: int, pos: Vector3) # la Lía local (Pasado) movió una caja
signal lever_changed(ch: int, on: bool)      # la Lía local movió una palanca
signal eco_rescued                           # la Lía local tocó al Eco perdido

const PLATE_CHARS := "qwe"   # botón de presión compartido (canal), lo pisa cualquiera
const PAST_PLATE_CHARS := "123"     # botón del PASADO: solo existe y se pisa en el Pasado
const PRESENT_PLATE_CHARS := "456"  # botón del PRESENTE: solo existe y se pisa en el Presente
const ERA_PLATE_BASE := {
	TimeManager.Era.PAST: Color(0.93, 0.66, 0.30),
	TimeManager.Era.PRESENT: Color(0.38, 0.52, 0.72),
}
const DOOR_CHARS := "QWE"    # puerta que abre su botón (q -> Q ...)
const CHANNEL_COLORS := [Color(0.95, 0.45, 0.35), Color(0.5, 0.85, 0.45), Color(0.75, 0.5, 0.95)]
const DOOR_CLOSE_DELAY := 0.25

const DEPTH := 2.0
const MERGEABLE := "#pngt^xzauiyf!VBm><)(AU}{"
const LEVER_CHARS := "jkl"     # palanca del canal q w e (se queda puesta)
const ELEVATOR_CHARS := "uiy"  # ascensor del canal q w e
const ELEVATOR_SPEED := 3.0
const ELEVATOR_DELAY := 1.0   # segundos que tiembla antes de arrancar

# Causalidad: lo que se hace en el Pasado deja huella en el Presente.
const CRATE_PUSH_SPEED := 3.2
const CRATE_GRAVITY := 30.0
const CRATE_SEND_RATE := 15.0
const CRATE_NEW := Color(0.82, 0.56, 0.28)   # caja recién hecha (Pasado)
const CRATE_OLD := Color(0.38, 0.44, 0.27)   # la misma caja, vieja y con musgo (Presente)

const COLORS := {
	"#": Color(0.36, 0.31, 0.30),   # piedra compartida (oscura para contrastar)
	"p": Color(0.93, 0.66, 0.30),   # pasado: ámbar cálido
	"n": Color(0.38, 0.52, 0.72),   # presente: azul frío
	"g": Color(0.30, 0.66, 0.38),   # hojas del presente
	"t": Color(0.45, 0.30, 0.20),   # tronco
	"^": Color(0.85, 0.85, 0.9),    # pinchos
	"x": Color(0.62, 0.18, 0.30),   # zarzas del pasado
	"z": Color(0.30, 0.85, 0.95),   # peligro del presente
	"h": Color(0.80, 0.58, 0.25),   # bloque escondido (ya descubierto)
	"V": Color(0.42, 0.36, 0.38),   # bloque que cae
}

var spawn := Vector3.ZERO
var gears_total := 0
var min_x := 0.0
var max_x := 0.0
var min_y := 0.0
var max_y := 0.0

# era -> Array[Dictionary{mesh, solid, ghost}]
var _era_visuals := {TimeManager.Era.PAST: [], TimeManager.Era.PRESENT: []}
# Arte: bloques por celda agrupados en MultiMesh. clave -> {mesh, mat, era, ch, xforms}
var _tiles := {}
var _lines: PackedStringArray
const TOP_MODEL := {"#": "block-grass", "p": "block-grass", "n": "block-snow"}
const ERA_TINT := {"p": Color(1.0, 0.80, 0.50), "n": Color(0.72, 0.86, 1.0)}
const SPIKE_TINT := {"^": Color.WHITE, "x": Color(0.85, 0.35, 0.45), "z": Color(0.45, 0.95, 1.0)}
var _spin: Array[Node3D] = []
var player: Node3D            # lo asigna el stage (para no cerrar puertas encima)
var partner: RemotePlayer           # Lía del otro teléfono en el cooperativo (RemotePlayer)
var remote_plate_mask := 0    # canales que pisa la compañera (cooperativo)
var _gears: Array = []        # índice -> {holder, area}
var _local_mask := 0
var _plate_count := [0, 0, 0]
var _plate_mats := [[], [], []]
var _plates: Array = []       # {ch, era (-1 = compartido), bodies: Array}
var _era_only := {TimeManager.Era.PAST: [], TimeManager.Era.PRESENT: []}   # nodos visibles solo en su época
var _doors := [[], [], []]    # canal -> Array[Dictionary{body, shape, mesh, open}]
var _door_timer := [0.0, 0.0, 0.0]
## Quién mueve las cajas en este teléfono: la Lía del Pasado (o el jugador en solitario).
## En el teléfono del Presente solo se recolocan con lo que manda la compañera.
var crate_authority := true
## Marcadores del mapa para otros sistemas (p. ej. el jefe): carácter -> Array[Vector3] (centro de celda).
const MARKER_CHARS := "KFH"
var markers := {}
var _seeds: Array = []        # {feet, planted, sprout, cells: Array[{body, shape}], trunk}
## En solitario (y fuera del jefe), un brote plantado se puede arrancar en el Pasado pulsando
## abajo otra vez: deshace el árbol del Presente. Lo activa el stage.
var allow_uproot := false
const UPROOT_DELAY := 0.4     # tras plantar, para que mantener abajo no lo arranque al momento
var _tree_runs: Array = []    # copas leídas del mapa, se reparten entre semillas al acabar
var _crates: Array = []       # {body, mesh, origin, vy, target, mats, sent, send_t}
var _crate_cast_h: BoxShape3D
var lever_on := [false, false, false]
var elevator_rise := [4.0, 4.0, 4.0]   # celdas que sube cada canal (@ascensor_q ...)
## Época de las palancas de cada canal (@palanca_q pasado|presente): -1 = existen en las dos.
var lever_era := [-1, -1, -1]
var _levers: Array = []       # {ch, pivot, hint, inside}
var _elevators: Array = []    # {body, ch, base, rise, half}
var _crate_cast_v: BoxShape3D
## Eco perdido (R): un habitante atrapado entre dos tiempos. Uno por stage, como mucho.
var eco_pos := Vector3.INF
## Trampas (mundo bonus) y meta: con una meta que huye (X), la meta G no aparece hasta que llega.
var traps: Traps
## Barriles y medusas del Mundo 2 (dependen del nivel del agua).
var tide: Tide
## Prensas del Mundo 3 (`0 7 8 9`) y cintas transportadoras (`} {`).
var presses: Presses
var belts: Belts
var goal_pos := Vector3.INF
var _goal_nodes: Dictionary = {}   # {holder, area, mat}
var _fake_goal_pos := Vector3.INF
var _eco: Dictionary = {}     # {holder, area, mats, t}
var _figures: Array[Node3D] = []   # Ecos del Taller (flotan)
var _fig_t := 0.0


func build(path: String) -> void:
	var lines := Game.read_map(path)
	var dirs := Game.read_directives(path)
	for i in 3:
		elevator_rise[i] = float(dirs.get("ascensor_" + "qwe"[i], "4"))
		match str(dirs.get("palanca_" + "qwe"[i], "")):
			"pasado":
				lever_era[i] = TimeManager.Era.PAST
			"presente":
				lever_era[i] = TimeManager.Era.PRESENT
	traps = Traps.new(self)
	add_child(traps)
	tide = Tide.new(self)
	add_child(tide)
	presses = Presses.new(self)
	presses.period = float(dirs.get("compas", "2.4"))
	presses.step = float(dirs.get("prensa_paso", "0"))
	add_child(presses)
	belts = Belts.new(self)
	add_child(belts)
	_lines = lines
	var h := lines.size()
	max_y = h
	for r in h:
		var line: String = lines[r]
		var y := float(h - 1 - r)
		max_x = maxf(max_x, line.length())
		var c := 0
		while c < line.length():
			var ch := line[c]
			if ch != " " and MERGEABLE.contains(ch):
				var start := c
				while c < line.length() and line[c] == ch:
					c += 1
				_make_run(ch, start, c - start, y)
				continue
			_make_single(ch, c, y)
			c += 1
	_attach_trees()
	_flush_tiles()
	if _fake_goal_pos != Vector3.INF:
		traps.add_fake_goal(_fake_goal_pos, _goal_visual(_fake_goal_pos))
		hide_goal()
	TimeManager.era_changed.connect(_apply_era)
	_apply_era(TimeManager.era, false)


func _process(delta: float) -> void:
	for n in _spin:
		if is_instance_valid(n):
			n.rotate_z(delta * 2.0)
	_update_doors(delta)
	_update_eco(delta)
	if not _figures.is_empty():
		_fig_t += delta
		for i in _figures.size():
			_figures[i].position.y = markers["H"][i].y + sin(_fig_t * 2.0 + i * 0.7) * 0.08


# --- Construcción -------------------------------------------------------

func _make_run(ch: String, col: int, length: int, y: float) -> void:
	var center := Vector3(col + length * 0.5 - 0.5, y, 0)
	match ch:
		"#":
			_solid(center, length, TimeManager.LAYER_SHARED, ch, -1)
		"p":
			_solid(center, length, TimeManager.LAYER_PAST, ch, TimeManager.Era.PAST)
		"n", "g":
			_solid(center, length, TimeManager.LAYER_PRESENT, ch, TimeManager.Era.PRESENT)
		"t":
			var m := _box_mesh(Vector3(length * 0.8, 1.0, 0.8), center)
			_register(m, ch, TimeManager.Era.PRESENT)
		"a":
			_tree_runs.append({"center": center, "length": length})
		"^":
			_hazard(center, col, length, y, TimeManager.LAYER_HAZARD_SHARED, ch, -1)
		"x":
			_hazard(center, col, length, y, TimeManager.LAYER_HAZARD_PAST, ch, TimeManager.Era.PAST)
		"z":
			_hazard(center, col, length, y, TimeManager.LAYER_HAZARD_PRESENT, ch, TimeManager.Era.PRESENT)
		"u", "i", "y":
			_elevator(center, length, ELEVATOR_CHARS.find(ch))
		"f":
			traps.add_fake(center, length)
		"!":
			traps.add_spikes(center, col, length, y)
		"V":
			traps.add_drop(center, length)
		"B":
			tide.add_raft(center, length)
		"m":
			tide.add_medusa(center)
		">", "<":
			tide.add_current(center, length, Vector2(1 if ch == ">" else -1, 0), TimeManager.Era.PRESENT)
		")", "(":
			tide.add_current(center, length, Vector2(1 if ch == ")" else -1, 0), TimeManager.Era.PAST)
		"A":
			tide.add_current(center, length, Vector2(0, 1), TimeManager.Era.PRESENT)
		"U":
			tide.add_current(center, length, Vector2(0, 1), TimeManager.Era.PAST)
		"}", "{":
			belts.add(center, length, 1.0 if ch == "}" else -1.0)


func _make_single(ch: String, col: int, y: float) -> void:
	var feet := Vector3(col, y - 0.5, 0)
	match ch:
		"S":
			spawn = feet
		"C":
			_checkpoint(feet)
		"G":
			_goal(Vector3(col, y, 0))
		"o":
			_gear(Vector3(col, y, 0))
		"M":
			_cave(feet)
		"s":
			_seed(feet)
		"b":
			_crate(Vector3(col, y, 0))
		"R":
			_eco_npc(Vector3(col, y, 0))
		"v":
			traps.add_crumble(Vector3(col, y, 0))
		"h":
			traps.add_hidden(Vector3(col, y, 0))
		"X":
			_fake_goal_pos = Vector3(col, y, 0)
		"0":
			presses.add(Vector3(col, y, 0), -1)
		"7", "8", "9":
			presses.add(Vector3(col, y, 0), Presses.CHARS.find(ch))
		_:
			if ch != " " and PLATE_CHARS.contains(ch):
				_plate(feet, PLATE_CHARS.find(ch), -1)
			elif ch != " " and PAST_PLATE_CHARS.contains(ch):
				_plate(feet, PAST_PLATE_CHARS.find(ch), TimeManager.Era.PAST)
			elif ch != " " and PRESENT_PLATE_CHARS.contains(ch):
				_plate(feet, PRESENT_PLATE_CHARS.find(ch), TimeManager.Era.PRESENT)
			elif ch != " " and DOOR_CHARS.contains(ch):
				_door(Vector3(col, y, 0), DOOR_CHARS.find(ch))
			elif ch != " " and LEVER_CHARS.contains(ch):
				_lever(feet, LEVER_CHARS.find(ch))
			elif ch != " " and MARKER_CHARS.contains(ch):
				if not markers.has(ch):
					markers[ch] = []
				markers[ch].append(Vector3(col, y, 0))


func _solid(center: Vector3, length: int, layer: int, ch: String, era: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = TimeManager.bit(layer)
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 1.0, 1.0)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	_tile_run(center, length, ch, era)


func _hazard(center: Vector3, col: int, length: int, y: float, layer: int, ch: String, era: int) -> void:
	var area := Area3D.new()
	area.collision_layer = TimeManager.bit(layer)
	area.collision_mask = 0
	area.monitoring = false
	area.position = Vector3(center.x, y - 0.25, 0)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length - 0.2, 0.5, 1.0)
	cs.shape = shape
	area.add_child(cs)
	add_child(area)
	# Un pincho (prisma) por celda
	for i in length:
		var mi := spike_visual(Vector3(col + i, y - 0.15, 0), ch)
		if era != -1:
			_register(mi, ch, era, Art.tinted("trap-spikes", SPIKE_TINT[ch]))


func _checkpoint(feet: Vector3) -> void:
	var area := _trigger(feet + Vector3(0, 1, 0), Vector3(1.0, 2.0, 1.0))
	var flag := Art.model("flag", Vector3.ONE * 2.3, Art.tinted("flag", Color(0.55, 0.55, 0.6)))
	flag.position = feet + Vector3(0, 0, -0.3)
	add_child(flag)
	var activated := [false]
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and not activated[0]:
			activated[0] = true
			flag.material_override = Art.tinted("flag", Color(1.0, 0.9, 0.6), Color(1.0, 0.6, 0.15) * 0.35)
			var t := flag.create_tween()
			t.tween_property(flag, "scale", Vector3.ONE * 2.7, 0.1)
			t.tween_property(flag, "scale", Vector3.ONE * 2.3, 0.2)
			Sfx.play("checkpoint", 0.0, 0.0)
			checkpoint_reached.emit(feet))


func _goal(pos: Vector3) -> void:
	goal_pos = pos
	var area := _trigger(pos, Vector3(1.6, 2.0, 1.0))
	var holder := _goal_visual(pos)
	_goal_nodes = {"holder": holder, "area": area}
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and holder.visible:
			goal_reached.emit())
	area.body_exited.connect(func(b: Node3D) -> void:
		if b is Player:
			goal_left.emit())


func _goal_visual(pos: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.add_child(Art.gear(0.75, 0.9))
	add_child(holder)
	_spin.append(holder)
	return holder


## Meta escondida hasta que llega la meta que huye (X). En el Pasado se ve su contorno.
func hide_goal() -> void:
	if _goal_nodes.is_empty():
		return
	(_goal_nodes["holder"] as Node3D).visible = false
	var hint := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 0.9
	cyl.height = 0.05
	hint.mesh = cyl
	hint.rotation.x = deg_to_rad(90)
	hint.position = goal_pos
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.3, 0.25)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hint.material_override = m
	hint.visible = false
	add_child(hint)
	_goal_nodes["hint"] = hint


func reveal_goal() -> void:
	if _goal_nodes.is_empty():
		return
	var holder: Node3D = _goal_nodes["holder"]
	holder.visible = true
	if _goal_nodes.has("hint"):
		(_goal_nodes["hint"] as Node3D).queue_free()
		_goal_nodes.erase("hint")
	# Si Lía ya estaba dentro del área, cuenta como llegar
	var area: Area3D = _goal_nodes["area"]
	for b in area.get_overlapping_bodies():
		if b is Player:
			goal_reached.emit()


func goal_visible() -> bool:
	return not _goal_nodes.is_empty() and (_goal_nodes["holder"] as Node3D).visible


func set_goal_hint(on: bool) -> void:
	if _goal_nodes.has("hint"):
		(_goal_nodes["hint"] as Node3D).visible = on


func reset_traps() -> void:
	traps.reset()
	tide.reset()


func _gear(pos: Vector3) -> void:
	var index := gears_total
	gears_total += 1
	var area := _trigger(pos, Vector3(0.8, 0.8, 1.0))
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	holder.add_child(Art.gear(0.3, 0.5))
	_spin.append(holder)
	_gears.append({"holder": holder, "area": area})
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and remove_gear(index):
			gear_collected.emit(index))


## Índices de los engranajes ya recogidos (para continuar tras una reconexión).
func collected_gears() -> Array:
	var out := []
	for i in _gears.size():
		if _gears[i] == null:
			out.append(i)
	return out


## Quita un engranaje (recogido aquí o por la compañera). false si ya no estaba.
func remove_gear(index: int) -> bool:
	if index < 0 or index >= _gears.size() or _gears[index] == null:
		return false
	var g: Dictionary = _gears[index]
	_gears[index] = null
	var holder: Node3D = g["holder"]
	Sfx.play("gear")
	var t := holder.create_tween()
	t.tween_property(holder, "scale", Vector3.ONE * 1.8, 0.12)
	t.tween_property(holder, "scale", Vector3.ONE * 0.001, 0.12)
	t.tween_callback(holder.queue_free)
	(g["area"] as Area3D).queue_free()
	return true


# --- Eco perdido ----------------------------------------------------------

func _eco_npc(pos: Vector3) -> void:
	eco_pos = pos
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var mats: Array = []
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.95, 1.0, 0.6)
	mats.append(m)
	holder.add_child(_eco_model(m))
	var area := _trigger(pos, Vector3(0.9, 1.0, 1.0))
	_eco = {"holder": holder, "area": area, "mats": mats, "t": 0.0}
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and rescue_eco():
			eco_rescued.emit())


## Quita al Eco con un destello hacia arriba. false si no había o ya se rescató.
func rescue_eco() -> bool:
	if _eco.is_empty() or _eco["area"] == null:
		return false
	(_eco["area"] as Area3D).queue_free()
	_eco["area"] = null
	var holder: Node3D = _eco["holder"]
	Sfx.play("eco", 0.0, 0.0)
	var t := holder.create_tween().set_parallel()
	t.tween_property(holder, "position:y", holder.position.y + 2.5, 0.8).set_ease(Tween.EASE_IN)
	t.tween_property(holder, "scale", Vector3(0.3, 2.0, 0.3), 0.8)
	t.chain().tween_callback(holder.queue_free)
	_eco = {}
	return true


## Personaje translúcido del Eco perdido (origen en el centro de su celda).
func _eco_model(mat: Material) -> Node3D:
	var model := Art.character("character-oobi")
	model.scale = Vector3.ONE * 1.15
	model.position.y = -0.5
	model.rotation.y = deg_to_rad(20)
	Art.set_override(model, mat)
	var ap := Art.anim_player(model)
	if ap:
		ap.play("idle")
	return model


## Eco en el Taller: rescatado (se ve y flota) o sitio vacío (contorno tenue con "?").
func eco_figure(pos: Vector3, rescued: bool) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.95, 1.0, 0.85 if rescued else 0.1)
	var model := _eco_model(m)
	holder.add_child(model)
	if rescued:
		var ap := Art.anim_player(model)
		if ap:
			ap.play("emote-yes" if randf() < 0.3 else "idle")
	if rescued:
		_figures.append(holder)
	else:
		var q := Label3D.new()
		q.text = "?"
		q.font_size = 64
		q.pixel_size = 0.006
		q.modulate = Color(0.75, 0.95, 1.0, 0.4)
		q.position = Vector3(0, 0.2, 0.3)
		holder.add_child(q)
	return holder


## El Eco ya se rescató en otra partida: queda solo un contorno tenue, sin tocarse.
func mark_eco_rescued() -> void:
	if _eco.is_empty():
		return
	(_eco["area"] as Area3D).queue_free()
	_eco["area"] = null
	for m in _eco["mats"]:
		(m as StandardMaterial3D).albedo_color = Color(0.75, 0.95, 1.0, 0.12)
	_eco["mats"] = []


func _update_eco(delta: float) -> void:
	if _eco.is_empty():
		return
	_eco["t"] += delta
	var t: float = _eco["t"]
	var holder: Node3D = _eco["holder"]
	holder.position.y = eco_pos.y + sin(t * 2.0) * 0.08
	# Parpadea entre dos tiempos
	var a := 0.35 + 0.3 * absf(sin(t * 3.1)) * (0.6 + 0.4 * sin(t * 17.0))
	for m in _eco["mats"]:
		(m as StandardMaterial3D).albedo_color.a = a


func _cave(feet: Vector3) -> void:
	var area := _trigger(feet + Vector3(0, 1, 0), Vector3(0.8, 2.0, 1.0))
	var dark := _box_mesh(Vector3(1.6, 2.4, 0.2), feet + Vector3(0, 1.2, -0.6))
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.02, 0.02, 0.04)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.material_override = dm
	for sx in [-1.0, 1.0]:
		var post := _box_mesh(Vector3(0.4, 2.8, 1.2), feet + Vector3(sx * 1.0, 1.4, -0.3))
		post.material_override = _mat(COLORS["#"])
	var top := _box_mesh(Vector3(2.4, 0.5, 1.2), feet + Vector3(0, 2.85, -0.3))
	top.material_override = _mat(COLORS["#"])
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player:
			cave_entered.emit())


# --- Botones de presión y puertas --------------------------------------------

## Botón de presión del canal `ch`. `era` = -1 (compartido) o la época en la que existe:
## en la otra época no se ve y no lo pisa nadie (ni la Lía ni los ecos de esa época).
func _plate(feet: Vector3, ch: int, era: int) -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	# (capa compartida: para que lo pisen las cajas; el suelo y las puertas se descartan)
	area.collision_mask = TimeManager.bit(TimeManager.LAYER_PLAYER) | TimeManager.bit(TimeManager.LAYER_ECHO) 		| TimeManager.bit(TimeManager.LAYER_SHARED)
	area.position = feet + Vector3(0, 0.15, 0)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 0.4, 1.0)
	cs.shape = shape
	area.add_child(cs)
	add_child(area)
	var mi := _box_mesh(Vector3(0.9, 0.12, 1.2), feet + Vector3(0, 0.06, 0))
	var m := _mat(CHANNEL_COLORS[ch].darkened(0.4))
	mi.material_override = m
	_plate_mats[ch].append(m)
	# Base
	var base := _box_mesh(Vector3(1.1, 0.05, 1.4), feet + Vector3(0, 0.02, 0))
	base.material_override = _mat(Color(0.2, 0.2, 0.22) if era == -1 else ERA_PLATE_BASE[era])
	if era != -1:
		_era_only[era].append(mi)
		_era_only[era].append(base)
	var plate := {"ch": ch, "era": era, "bodies": [], "pos": feet}
	_plates.append(plate)
	area.body_entered.connect(func(b: Node3D) -> void:
		plate["bodies"].append(b)
		_recount_plates())
	area.body_exited.connect(func(b: Node3D) -> void:
		plate["bodies"].erase(b)
		_recount_plates())


## ¿Este cuerpo pisa un botón de la época `era`? La Lía local pisa los de su época actual;
## un eco, los de la época en que se grabó.
func _presses(b: Node3D, era: int) -> bool:
	if not is_instance_valid(b):
		return false
	if b.has_meta("crate") or b.has_meta("peso"):
		return true   # la caja existe en las dos épocas: pisa cualquier botón
	if b is Player:
		return era == -1 or TimeManager.era == era
	if b is Echo:
		return era == -1 or (b as Echo).era == -1 or (b as Echo).era == era
	return false  # suelo, puertas…


func _recount_plates() -> void:
	var counts := [0, 0, 0]
	for p in _plates:
		for b in p["bodies"]:
			if _presses(b, p["era"]):
				counts[p["ch"]] += 1
				break
	var mask := 0
	for i in 3:
		if counts[i] > 0:
			mask |= 1 << i
	var changed: int = mask ^ _local_mask
	_plate_count = counts
	if changed:
		_local_mask = mask
		plate_mask_changed.emit(mask)
		for i in 3:
			if changed & (1 << i):
				_refresh_plate(i)


## La compañera pisa (o deja de pisar) botones en su teléfono.
func set_remote_plates(mask: int) -> void:
	var changed := mask ^ remote_plate_mask
	remote_plate_mask = mask
	for ch in 3:
		if changed & (1 << ch):
			_refresh_plate(ch)


func _plate_on(ch: int) -> bool:
	return _plate_count[ch] > 0 or remote_plate_mask & (1 << ch) != 0 or lever_on[ch]


func _refresh_plate(ch: int) -> void:
	var on := _plate_on(ch)
	if on and not _plate_mats[ch].is_empty():
		Sfx.play("plate")
	for m in _plate_mats[ch]:
		var sm: StandardMaterial3D = m
		sm.albedo_color = CHANNEL_COLORS[ch] if on else CHANNEL_COLORS[ch].darkened(0.4)
		sm.emission_enabled = on
		sm.emission = CHANNEL_COLORS[ch] * 0.6
	if on:
		_door_timer[ch] = DOOR_CLOSE_DELAY
		for d in _doors[ch]:
			_set_door(d, true)


func _door(center: Vector3, ch: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 1.0, 1.0)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 1.0, DEPTH * 0.9)
	mi.mesh = bm
	var m := _mat(CHANNEL_COLORS[ch].lerp(Color(0.75, 0.6, 0.3), 0.5))
	m.metallic = 0.5
	mi.material_override = m
	body.add_child(mi)
	_doors[ch].append({"body": body, "shape": cs, "mesh": mi, "open": false, "center": center})


func _set_door(d: Dictionary, open: bool) -> void:
	if d["open"] == open:
		return
	d["open"] = open
	Sfx.play_at("door", d["center"])
	var cs: CollisionShape3D = d["shape"]
	cs.set_deferred("disabled", open)
	var mi: MeshInstance3D = d["mesh"]
	var t := mi.create_tween().set_parallel(true)
	t.tween_property(mi, "scale", Vector3(1, 0.08 if open else 1.0, 1), 0.15)
	t.tween_property(mi, "position:y", 0.46 if open else 0.0, 0.15)


func _update_doors(delta: float) -> void:
	for ch in 3:
		if _plate_on(ch) or _doors[ch].is_empty():
			continue
		if _door_timer[ch] > 0.0:
			_door_timer[ch] -= delta
			continue
		for d in _doors[ch]:
			if d["open"] and not _player_inside(d["center"]):
				_set_door(d, false)


func _player_inside(center: Vector3) -> bool:
	if player != null and _feet_inside(player.global_position, center):
		return true
	return partner != null and partner.has_state and _feet_inside(partner.feet(), center)


func _feet_inside(p: Vector3, center: Vector3) -> bool:
	return absf(p.x - center.x) < 0.5 + Player.RADIUS and p.y < center.y + 0.5 and p.y + Player.HEIGHT > center.y - 0.5


func _trigger(pos: Vector3, size: Vector3) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = TimeManager.bit(TimeManager.LAYER_PLAYER)
	area.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	area.add_child(cs)
	add_child(area)
	return area


# --- Causalidad: semillas y cajas --------------------------------------------

## Montículo de tierra. La Lía del Pasado se pone encima y pulsa abajo para plantar la semilla:
## en el Presente crecen el tronco y las copas `a` más cercanas (plataformas solo del Presente).
func _seed(feet: Vector3) -> void:
	var index := _seeds.size()
	var mound := _box_mesh(Vector3(0.9, 0.22, 1.2), feet + Vector3(0, 0.11, 0))
	mound.material_override = _mat(Color(0.42, 0.28, 0.17))
	var sprout := Node3D.new()
	sprout.position = feet + Vector3(0, 0.22, 0)
	add_child(sprout)
	var stem := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.06
	cm.height = 0.5
	stem.mesh = cm
	stem.position.y = 0.25
	stem.material_override = _mat(Color(0.35, 0.7, 0.3))
	sprout.add_child(stem)
	for sx in [-1.0, 1.0]:
		var leaf := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.12
		lm.height = 0.12
		leaf.mesh = lm
		leaf.position = Vector3(sx * 0.12, 0.45, 0)
		leaf.material_override = _mat(Color(0.4, 0.8, 0.35))
		sprout.add_child(leaf)
	sprout.visible = false
	var hint := Label3D.new()
	hint.text = "▼ plantar"
	hint.font_size = 48
	hint.pixel_size = 0.006
	hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hint.no_depth_test = true
	hint.modulate = Color(0.5, 0.95, 0.45)
	hint.outline_size = 10
	hint.position = feet + Vector3(0, 2.1, 0.5)
	hint.visible = false
	add_child(hint)
	var sd := {"feet": feet, "planted": false, "sprout": sprout, "cells": [], "trunk": null,
		"hint": hint, "inside": false, "planted_at": 0}
	_seeds.append(sd)
	var area := _trigger(feet + Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 1.0))
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player:
			sd["inside"] = true)
	area.body_exited.connect(func(b: Node3D) -> void:
		if b is Player:
			sd["inside"] = false)


## Semillas: con la Lía del Pasado encima, pulsar abajo la planta (y, si se permite,
## pulsar abajo otra vez arranca el brote).
func _update_seeds() -> void:
	var can := player is Player and TimeManager.era == TimeManager.Era.PAST 		and not (player as Player).is_dead() and (player as Player).input_enabled
	var now := Time.get_ticks_msec()
	for i in _seeds.size():
		var sd: Dictionary = _seeds[i]
		var here: bool = can and sd["inside"] and not sd["planted"]
		var pull: bool = can and allow_uproot and sd["inside"] and sd["planted"] \
			and now - int(sd["planted_at"]) > UPROOT_DELAY * 1000.0
		var hint := sd["hint"] as Label3D
		hint.visible = here or pull
		hint.text = "▼ arrancar" if pull else "▼ plantar"
		hint.modulate = Color(1.0, 0.75, 0.45) if pull else Color(0.5, 0.95, 0.45)
		var down := Input.is_action_pressed("move_down")
		if not down:
			sd["wait_release"] = false
		if here and down and not sd.get("wait_release", false) and plant(i, true):
			seed_planted.emit(i)
		elif pull and Input.is_action_just_pressed("move_down") and uproot(i):
			sd["wait_release"] = true   # que mantener abajo no la vuelva a plantar
			seed_uprooted.emit(i)


## Reparte las copas `a` entre las semillas (la más cercana en x) y crea su tronco.
func _attach_trees() -> void:
	if _seeds.is_empty():
		return
	for t in _tree_runs:
		var center: Vector3 = t["center"]
		var best := 0
		for i in _seeds.size():
			if absf(_seeds[i]["feet"].x - center.x) < absf(_seeds[best]["feet"].x - center.x):
				best = i
		var body := StaticBody3D.new()
		body.collision_layer = TimeManager.bit(TimeManager.LAYER_PRESENT)
		body.collision_mask = 0
		body.position = center
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(t["length"], 1.0, 1.0)
		cs.shape = shape
		cs.disabled = true
		body.add_child(cs)
		add_child(body)
		var m := _box_mesh(Vector3(t["length"], 0.9, DEPTH * 0.8), Vector3.ZERO)
		m.reparent(body, false)
		_register(m, "g", TimeManager.Era.PRESENT)
		body.visible = false
		_seeds[best]["cells"].append({"body": body, "shape": cs})
	for sd in _seeds:
		if sd["cells"].is_empty():
			continue
		var top: float = sd["feet"].y
		for c in sd["cells"]:
			top = maxf(top, (c["body"] as Node3D).position.y)
		var feet: Vector3 = sd["feet"]
		var trunk := _box_mesh(Vector3(0.5, top - feet.y, 0.5), Vector3(feet.x, (feet.y + top) * 0.5, -0.3))
		_register(trunk, "t", TimeManager.Era.PRESENT)
		trunk.visible = false
		sd["trunk"] = trunk


## Planta la semilla `index` (aquí o porque lo hizo la compañera). false si ya estaba.
func plant(index: int, animate: bool) -> bool:
	if index < 0 or index >= _seeds.size() or _seeds[index]["planted"]:
		return false
	var sd: Dictionary = _seeds[index]
	sd["planted"] = true
	sd["planted_at"] = Time.get_ticks_msec()
	(sd["hint"] as Label3D).visible = false
	(sd["sprout"] as Node3D).visible = TimeManager.era == TimeManager.Era.PAST
	var grow: Array[Node3D] = []
	if sd["trunk"] != null:
		grow.append(sd["trunk"])
	for c in sd["cells"]:
		(c["shape"] as CollisionShape3D).set_deferred("disabled", false)
		grow.append(c["body"])
	for i in grow.size():
		var n := grow[i]
		n.visible = true
		if animate:
			var full := n.scale
			n.scale = Vector3(0.05, 0.05, 0.05)
			var t := n.create_tween()
			t.tween_interval(0.12 * i)
			t.tween_property(n, "scale", full, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true


## Arranca el brote `index`: en el Presente desaparecen su tronco y sus copas.
func uproot(index: int) -> bool:
	if index < 0 or index >= _seeds.size() or not _seeds[index]["planted"]:
		return false
	var sd: Dictionary = _seeds[index]
	sd["planted"] = false
	(sd["sprout"] as Node3D).visible = false
	if sd["trunk"] != null:
		(sd["trunk"] as Node3D).visible = false
	for c in sd["cells"]:
		(c["shape"] as CollisionShape3D).set_deferred("disabled", true)
		(c["body"] as Node3D).visible = false
	return true


func planted_seeds() -> Array:
	var out := []
	for i in _seeds.size():
		if _seeds[i]["planted"]:
			out.append(i)
	return out


func seed_position(index: int) -> Vector3:
	return _seeds[index]["feet"] if index >= 0 and index < _seeds.size() else Vector3.ZERO


## Caja de madera: existe en las dos épocas (capa compartida). Solo se empuja en el Pasado;
## en el Presente está donde la dejaron, vieja y con musgo, y no se mueve.
func _crate(center: Vector3) -> void:
	if _crate_cast_h == null:
		_crate_cast_h = BoxShape3D.new()
		_crate_cast_h.size = Vector3(0.94, 0.8, 0.8)
		_crate_cast_v = BoxShape3D.new()
		_crate_cast_v.size = Vector3(0.86, 0.94, 0.8)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.collision_mask = 0
	body.position = center
	body.set_meta("crate", true)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.96, 0.96, 1.0)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	var mi := Art.model("crate", Vector3(1.92, 1.92, 2.6))
	mi.position.y = -0.48
	body.add_child(mi)
	# Recién hecha en el Pasado; vieja y con musgo en el Presente
	_crates.append({"body": body, "mesh": mi, "origin": center, "vy": 0.0, "target": center,
		"mats": [Art.tinted("crate"), Art.tinted("crate", Color(0.62, 0.75, 0.52))], "sent": center, "send_t": 0.0})


func _physics_process(delta: float) -> void:
	if not _seeds.is_empty():
		_update_seeds()
	if not _levers.is_empty():
		_update_levers()
	if not _elevators.is_empty():
		_update_elevators(delta)
	for i in _crates.size():
		var c: Dictionary = _crates[i]
		var body: AnimatableBody3D = c["body"]
		if crate_authority:
			_simulate_crate(i, c, body, delta)
		else:
			body.position = body.position.lerp(c["target"], 1.0 - exp(-15.0 * delta))


func _simulate_crate(i: int, c: Dictionary, body: AnimatableBody3D, delta: float) -> void:
	var pos := body.position
	var push := 0.0 if c.get("locked", false) else _push_dir(pos)
	# Sondas finas delante y debajo: cast_motion no detecta lo que ya está tocando
	# (una caja apoyada justo sobre otra la atravesaba poco a poco).
	if push != 0.0 and not _crate_probe(body, pos + Vector3(push * 0.5, 0, 0), Vector3(0.12, 0.8, 0.8)):
		var dx := push * CRATE_PUSH_SPEED * delta
		pos.x += dx * _crate_cast(body, _crate_cast_h, pos, Vector3(dx, 0, 0))
	if _crate_probe(body, pos + Vector3(0, -0.5, 0), Vector3(0.86, 0.12, 0.8)):
		c["vy"] = 0.0   # apoyada
	else:
		c["vy"] = maxf(c["vy"] - CRATE_GRAVITY * delta, -20.0)
		var dy: float = c["vy"] * delta
		var f := _crate_cast(body, _crate_cast_v, pos, Vector3(0, dy, 0))
		if f < 1.0:
			c["vy"] = 0.0
		pos.y += dy * f
	if pos.y < min_y - 3.0 or _crate_in_hazard(body, pos):
		pos = c["origin"]   # cayó al foso: vuelve a su sitio
		c["vy"] = 0.0
		c["send_t"] = 0.0
	body.position = pos
	c["send_t"] -= delta
	if c["send_t"] <= 0.0 and pos.distance_to(c["sent"]) > 0.005:
		c["sent"] = pos
		c["send_t"] = 1.0 / CRATE_SEND_RATE
		crate_moved.emit(i, pos)


## Dirección en la que la Lía local empuja la caja (0 = no la empuja).
## Solo en el Pasado: en el Presente la caja lleva años ahí y no se mueve.
func _push_dir(pos: Vector3) -> float:
	if not (player is Player) or TimeManager.era != TimeManager.Era.PAST:
		return 0.0
	var p: Player = player
	if p.is_dead() or not p.input_enabled or p.rewinding:
		return 0.0
	var dir := Input.get_axis("move_left", "move_right")
	if absf(dir) < 0.3:
		return 0.0
	var feet := p.global_position
	var dx := pos.x - feet.x
	if signf(dx) != signf(dir) or absf(dx) > 0.5 + Player.RADIUS + 0.08:
		return 0.0
	if feet.y > pos.y + 0.3 or feet.y + Player.HEIGHT < pos.y - 0.4:
		return 0.0   # encima o debajo: no empuja
	return signf(dir)


func _crate_cast(body: AnimatableBody3D, shape: Shape3D, pos: Vector3, motion: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), pos)
	q.motion = motion
	q.collision_mask = TimeManager.bit(TimeManager.LAYER_SHARED) | TimeManager.bit(TimeManager.LAYER_PAST)
	q.exclude = [body.get_rid()]
	return get_world_3d().direct_space_state.cast_motion(q)[0]


## ¿Hay algo sólido (compartido o del Pasado) en esta caja fina? Excluye la propia caja.
func _crate_probe(body: AnimatableBody3D, center: Vector3, size: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	q.shape = sh
	q.transform = Transform3D(Basis(), center)
	q.collision_mask = TimeManager.bit(TimeManager.LAYER_SHARED) | TimeManager.bit(TimeManager.LAYER_PAST)
	q.exclude = [body.get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _crate_in_hazard(body: AnimatableBody3D, pos: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _crate_cast_v
	q.transform = Transform3D(Basis(), pos)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.collision_mask = TimeManager.bit(TimeManager.LAYER_HAZARD_SHARED) | TimeManager.bit(TimeManager.LAYER_HAZARD_PAST)
	q.exclude = [body.get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Posición de una caja que movió la compañera (o del estado de reconexión).
func set_crate(index: int, pos: Vector3, snap: bool) -> void:
	if index < 0 or index >= _crates.size():
		return
	var c: Dictionary = _crates[index]
	c["target"] = pos
	if snap:
		(c["body"] as Node3D).position = pos


## Índice de la caja que pisa algún botón del canal `ch` (-1 si ninguna).
func crate_on_plate(ch: int) -> int:
	for p in _plates:
		if p["ch"] != ch:
			continue
		for b in p["bodies"]:
			if is_instance_valid(b) and b.has_meta("crate"):
				for i in _crates.size():
					if _crates[i]["body"] == b:
						return i
	return -1


## Posiciones (pies) de los botones del canal `ch`.
func plate_positions(ch: int) -> Array:
	var out := []
	for p in _plates:
		if p["ch"] == ch:
			out.append(p["pos"])
	return out


## Fija una caja: ya no se empuja (p. ej. un freno del Guardián puesto).
func lock_crate(index: int) -> void:
	if index >= 0 and index < _crates.size():
		_crates[index]["locked"] = true


func crate_positions() -> Array:
	var out := []
	for c in _crates:
		out.append((c["body"] as Node3D).position)
	return out


# --- Palancas y ascensores ----------------------------------------------------

## Palanca del canal `ch`: con Lía al lado, pulsar abajo la cambia y se queda así.
## Activa su canal igual que un botón pisado (puertas Q W E y ascensores u i y).
func _lever(feet: Vector3, ch: int) -> void:
	var base := _box_mesh(Vector3(0.8, 0.2, 0.9), feet + Vector3(0, 0.1, 0))
	base.material_override = _mat(Color(0.3, 0.27, 0.25))
	var pivot := Node3D.new()
	pivot.position = feet + Vector3(0, 0.2, 0)
	add_child(pivot)
	var stick := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.05
	sm.bottom_radius = 0.06
	sm.height = 0.8
	stick.mesh = sm
	stick.position.y = 0.4
	stick.material_override = _mat(Color(0.45, 0.4, 0.35))
	pivot.add_child(stick)
	var knob := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.14
	km.height = 0.28
	knob.mesh = km
	knob.position.y = 0.82
	var kmat := _mat(CHANNEL_COLORS[ch])
	kmat.emission_enabled = true
	kmat.emission = CHANNEL_COLORS[ch] * 0.5
	knob.material_override = kmat
	pivot.add_child(knob)
	pivot.rotation.z = deg_to_rad(35)
	# Palanca de una sola época: en la otra se ve como un fantasma y no se puede mover
	var era: int = lever_era[ch]
	if era != -1:
		var era_ch := "p" if era == TimeManager.Era.PAST else "n"
		for mi in [base, stick, knob]:
			_register(mi, era_ch, era, mi.material_override, false)
	var hint := Label3D.new()
	hint.text = "▼ palanca"
	hint.font_size = 48
	hint.pixel_size = 0.006
	hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hint.no_depth_test = true
	hint.modulate = CHANNEL_COLORS[ch].lightened(0.3)
	hint.outline_size = 10
	hint.position = feet + Vector3(0, 2.1, 0.5)
	hint.visible = false
	add_child(hint)
	var lv := {"ch": ch, "pivot": pivot, "hint": hint, "inside": false, "era": era}
	_levers.append(lv)
	var area := _trigger(feet + Vector3(0, 0.6, 0), Vector3(1.3, 1.2, 1.0))
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player:
			lv["inside"] = true)
	area.body_exited.connect(func(b: Node3D) -> void:
		if b is Player:
			lv["inside"] = false)


func _update_levers() -> void:
	var can := player is Player and not (player as Player).is_dead() and (player as Player).input_enabled
	for lv in _levers:
		var here: bool = can and lv["inside"]
		var era: int = lv["era"]
		var usable := era == -1 or TimeManager.era == era
		var hint: Label3D = lv["hint"]
		hint.visible = here
		if here:
			hint.text = "▼ palanca" if usable else "⌛ solo en el " + ("Pasado" if era == TimeManager.Era.PAST else "Presente")
			hint.modulate = CHANNEL_COLORS[lv["ch"]].lightened(0.3) if usable else Color(0.8, 0.8, 0.85, 0.8)
		if here and usable and Input.is_action_just_pressed("move_down"):
			set_lever(lv["ch"], not lever_on[lv["ch"]], true)
			lever_changed.emit(lv["ch"], lever_on[lv["ch"]])


## Pone todas las palancas del canal `ch` (aquí o porque lo hizo la compañera).
func set_lever(ch: int, on: bool, animate: bool) -> void:
	lever_on[ch] = on
	for lv in _levers:
		if lv["ch"] != ch:
			continue
		var pivot: Node3D = lv["pivot"]
		var target := deg_to_rad(-35 if on else 35)
		if animate:
			pivot.create_tween().tween_property(pivot, "rotation:z", target, 0.15)
			Sfx.play_at("lever", pivot.global_position)
		else:
			pivot.rotation.z = target
	_refresh_plate(ch)


## Ascensor del canal `ch`: plataforma compartida que sube `@ascensor_<q|w|e> <celdas>`
## (negativo = baja) mientras su canal está activo, y vuelve cuando no.
func _elevator(center: Vector3, length: int, ch: int) -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = true
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 1.0, 1.0)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 0.9, DEPTH * 0.9)
	mi.mesh = bm
	var m := _mat(CHANNEL_COLORS[ch].lerp(Color(0.55, 0.55, 0.6), 0.55))
	m.metallic = 0.6
	mi.material_override = m
	body.add_child(mi)
	# Franja del color del canal
	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(length * 0.9, 0.12, DEPTH * 0.92)
	stripe.mesh = sm
	stripe.position.y = 0.2
	var smat := _mat(CHANNEL_COLORS[ch])
	smat.emission_enabled = true
	smat.emission = CHANNEL_COLORS[ch] * 0.4
	stripe.material_override = smat
	body.add_child(stripe)
	var rise: float = elevator_rise[ch]
	# Guía vertical (riel) que muestra el recorrido
	var lo := minf(center.y, center.y + rise)
	var rail := _box_mesh(Vector3(0.12, absf(rise) + 1.0, 0.12), Vector3(center.x, lo + absf(rise) * 0.5, -DEPTH * 0.5))
	rail.material_override = _mat(Color(0.35, 0.33, 0.33))
	_elevators.append({"body": body, "ch": ch, "base": center.y, "rise": rise, "half": length * 0.5, "x": center.x, "on": false, "wait": 0.0})


func _update_elevators(delta: float) -> void:
	for e in _elevators:
		var body: AnimatableBody3D = e["body"]
		if e.get("snap", false):
			e["snap"] = false
			body.position = Vector3(e["x"], e["base"], body.position.z)
			continue
		var on := _plate_on(e["ch"])
		if on != e["on"]:
			e["on"] = on
			e["wait"] = ELEVATOR_DELAY   # tiembla un momento antes de moverse: da tiempo a subirse
		var y := body.position.y
		if e["wait"] > 0.0:
			e["wait"] -= delta
			body.position.x = e["x"] + sin(e["wait"] * 60.0) * 0.03
			if e["wait"] <= 0.0:
				body.position.x = e["x"]
			continue
		var target: float = e["base"] + (e["rise"] if on else 0.0)
		var dy := clampf(target - y, -ELEVATOR_SPEED * delta, ELEVATOR_SPEED * delta)
		if dy < 0.0 and _player_under(body.position, e["half"]):
			dy = 0.0   # no aplastar a Lía
		if absf(dy) < 0.0001:
			continue
		# Lleva consigo las cajas apoyadas encima
		if crate_authority:
			var top := y + 0.5
			for c in _crates:
				var cb: AnimatableBody3D = c["body"]
				if absf(cb.position.y - 0.48 - top) < 0.12 and absf(cb.position.x - body.position.x) < e["half"] + 0.3:
					cb.position.y += dy
		body.position.y = y + dy


func _player_under(pos: Vector3, half: float) -> bool:
	if not (player is Player):
		return false
	var p := player.global_position
	return absf(p.x - pos.x) < half + Player.RADIUS and p.y + Player.HEIGHT > pos.y - 0.6 and p.y < pos.y


## Solo (@palancas_reinician): al volver al checkpoint, palancas abajo y ascensores en su sitio.
func reset_levers() -> void:
	for ch in 3:
		if lever_on[ch]:
			set_lever(ch, false, false)
	for e in _elevators:
		e["on"] = false
		e["wait"] = 0.0
		e["snap"] = true   # se coloca en el siguiente paso de física (sync_to_physics)


func lever_states() -> Array:
	return lever_on.duplicate()


# --- Visuales por época ---------------------------------------------------

## Aspecto de un tramo de bloque compartido (`#`), escondido (`h`) o que cae (`V`), con
## piezas propias (se mueve con su cuerpo, a diferencia de los bloques fijos del MultiMesh).
func block_visual(center: Vector3, length: int, kind: String) -> Node3D:
	var holder := Node3D.new()
	holder.position = center
	add_child(holder)
	for i in length:
		var x := i - (length - 1) * 0.5
		var mi: MeshInstance3D
		match kind:
			"h":
				mi = Art.model("brick", Vector3(2.0, 2.0, DEPTH * 2.0), Art.tinted("brick", Color(1.0, 0.85, 0.5)))
			_:
				mi = Art.model("block-grass", Vector3(1.0, 1.0, DEPTH / 1.082), Art.tinted("block-grass"))
		mi.position += Vector3(x, -0.5, 0)
		holder.add_child(mi)
	return holder


## Un pincho en `pos` (centro de la celda bajado 0.15, como el antiguo prisma).
func spike_visual(pos: Vector3, ch: String) -> MeshInstance3D:
	var mi := Art.model("trap-spikes", Vector3(1.45, 2.4, 2.4), Art.tinted("trap-spikes", SPIKE_TINT.get(ch, Color.WHITE)))
	mi.position = Vector3(pos.x, pos.y - 0.35, 0)
	mi.set_meta("base_y", mi.position.y)
	add_child(mi)
	return mi


func _box_mesh(size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
	return mi


func _register(mi: GeometryInstance3D, ch: String, era: int, solid: Material = null, animate := true) -> void:
	_era_visuals[era].append({"mesh": mi, "solid": solid if solid else _mat(COLORS[ch]),
		"ghost": _ghost_mat(ch), "scale": mi.scale, "anim": animate})


func _ghost_mat(ch: String) -> StandardMaterial3D:
	var c: Color = COLORS[ch]
	var ghost := StandardMaterial3D.new()
	ghost.albedo_color = Color(c.lightened(0.3), 0.16)
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.no_depth_test = false
	return ghost


# --- Arte: bloques por celda ----------------------------------------------

## ¿Hay un bloque del mismo tipo justo encima de la celda?
func _solid_above(col: int, row: int, ch: String) -> bool:
	if row <= 0 or col >= _lines[row - 1].length():
		return false
	return _lines[row - 1][col] == ch


func _empty_at(col: int, row: int) -> bool:
	if row < 0:
		return true
	if row >= _lines.size() or col >= _lines[row].length():
		return false
	return _lines[row][col] == " "


func _tile(key: String, mesh: Mesh, mat: Material, xf: Transform3D, era := -1, ch := "#") -> void:
	if not _tiles.has(key):
		_tiles[key] = {"mesh": mesh, "mat": mat, "era": era, "ch": ch, "xforms": []}
	_tiles[key]["xforms"].append(xf)


func _tile_run(center: Vector3, length: int, ch: String, era: int) -> void:
	var row := int(max_y - 1 - center.y)
	var col0 := int(center.x - (length - 1) * 0.5)
	var era_key := "" if era == -1 else ("|%d" % era)
	for i in length:
		var col := col0 + i
		var cell := Vector3(col, center.y, 0)
		if ch == "g":
			_tile("g" + era_key, Art.mesh("block-grass-low"), Art.flat(Art.LEAVES),
				Transform3D(Basis.from_scale(Vector3(1.0, 1.8, DEPTH * 0.8 / 1.082)), cell + Vector3(0, -0.45, 0)), era, ch)
			continue
		var tint: Color = ERA_TINT.get(ch, Color.WHITE)
		if not _solid_above(col, row, ch):
			var model: String = TOP_MODEL.get(ch, "block-grass")
			_tile(model + ch + era_key, Art.mesh(model), Art.tinted(model, tint),
				Transform3D(Basis.from_scale(Vector3(1.0, 1.0, DEPTH / 1.082)), cell + Vector3(0, -0.5, 0)), era, ch)
			if era == -1:
				_decor(col, row, cell)
		else:
			_tile("dirt" + ch + era_key, _dirt_mesh(), Art.flat(Art.DIRT * tint),
				Transform3D(Basis(), cell), era, ch)


var _dirt: BoxMesh
func _dirt_mesh() -> BoxMesh:
	if _dirt == null:
		_dirt = BoxMesh.new()
		_dirt.size = Vector3(1.0, 1.0, DEPTH)
	return _dirt


## Hierba, flores, piedras y algún árbol sobre los bloques compartidos (detrás de Lía).
func _decor(col: int, row: int, cell: Vector3) -> void:
	if not (_empty_at(col, row - 1) and _empty_at(col, row - 2)):
		return
	var hsh := absi((col * 73856093) ^ (row * 19349663)) % 100
	var top := cell + Vector3(0, 0.5, -0.55)
	var rot := Basis(Vector3.UP, float(hsh) * 0.37)
	var pick := ""
	var sc := 1.4
	if hsh < 22:
		pick = "grass"
	elif hsh < 30:
		pick = "flowers"
	elif hsh < 34:
		pick = "rocks"
		sc = 1.1
	elif hsh < 40:
		pick = "plant"
	elif hsh < 44 and _empty_at(col, row - 3):
		pick = "tree" if hsh % 2 == 0 else "tree-pine"
		sc = 1.15
		top.z = -0.7
	if pick != "":
		_tile("decor_" + pick, Art.mesh(pick), Art.tinted(pick), Transform3D(rot.scaled(Vector3.ONE * sc), top))


## Crea un MultiMesh por grupo de celdas iguales. Los de una época cambian de material con ella.
func _flush_tiles() -> void:
	for key in _tiles:
		var t: Dictionary = _tiles[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = t["mesh"]
		var xfs: Array = t["xforms"]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = t["mat"]
		add_child(mmi)
		if t["era"] != -1:
			_register(mmi, t["ch"], t["era"], t["mat"], false)
	_tiles.clear()


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _apply_era(era: int, animate := true) -> void:
	for sd in _seeds:
		(sd["sprout"] as Node3D).visible = sd["planted"] and era == TimeManager.Era.PAST
	for c in _crates:
		(c["mesh"] as MeshInstance3D).material_override = c["mats"][0 if era == TimeManager.Era.PAST else 1]
	for e in _era_only:
		for n in _era_only[e]:
			(n as Node3D).visible = e == era
	if not _plates.is_empty():
		_recount_plates()   # en solo: al cambiar de época cambia qué botones pisas
	for e in _era_visuals:
		var active: bool = e == era
		for v in _era_visuals[e]:
			var mi: GeometryInstance3D = v["mesh"]
			mi.material_override = v["solid"] if active else v["ghost"]
			if animate and active and v["anim"]:
				var full: Vector3 = v["scale"]
				mi.scale = full * Vector3(1.0, 0.6, 1.0)
				mi.create_tween().tween_property(mi, "scale", full, 0.18) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
