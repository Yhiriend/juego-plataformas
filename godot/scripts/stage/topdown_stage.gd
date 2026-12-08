extends Node3D
## Stage de sombra (vista cenital) con la Linterna del Tiempo.
##
## Regla: dentro del HALO de la Luz del Tiempo es el PASADO; fuera sigue el PRESENTE.
## Mapa (cada carácter = 1 celda; columna = X, fila = Z):
##   #  muro            p  muro del Pasado (sólido solo si lo iluminas)
##   n  muro del Presente (desaparece al iluminarlo)
##   _  vacío           =  puente del Pasado sobre el vacío (solo existe iluminado)
##   %  suelo falso: en el Presente se hundió (parece suelo y se cae); en el Pasado está entero
##   L  farol (recarga la linterna, checkpoint, ahuyenta sombras)
##   l  farol apagado: solo lo enciende la guía (cooperativo), desde el Pasado
##   E  sombra          S  inicio   G  meta   o  engranaje
##   R  Eco perdido (habitante translúcido; se guarda en cuanto se toca)
##   ~  agua del Presente (Mundo 2): el halo la seca; sin luz se gasta el aire (ver TopDownPlayer)
##
## Con `@ecos` (Mundo 3, la fábrica): no hay halo; está todo iluminado y el botón graba un eco.
##   q w e  botón de presión (lo pisan Lía y su eco)   Q W E  reja: abierta mientras se pisa su botón
##   (con `@ecos`, `E` es la reja del canal e, no una sombra)
##
## Cooperativo (2 teléfonos): la Lía del PRESENTE lleva el farol y juega como en solo. La del
## PASADO es la GUÍA: ve la cueva iluminada (su época), las sombras tenues, la luz del farol
## de su compañera (no a ella) y el suelo falso agrietado. Guía con señales y enciende los
## faroles apagados. Las sombras las simula el teléfono del farol.

const HUD := preload("res://scripts/ui/hud.gd")
const TouchControls := preload("res://scripts/ui/touch_controls.gd")

const WALL_H := 1.6
const LAMP_RADIUS := 2.6
const COL_WALL := Color(0.22, 0.22, 0.27)
const COL_FLOOR := Color(0.16, 0.15, 0.17)
const COL_PAST := Color(0.93, 0.66, 0.30)
const COL_PRESENT := Color(0.38, 0.52, 0.72)
const COL_WATER := Color(0.15, 0.42, 0.75, 0.55)
const SHADOW_RATE := 1.0 / 15.0
const PING_MARKER_TIME := 2.5

var level_path := ""
var directives := {}
var grid: PackedStringArray
var player: TopDownPlayer
var camera: Camera3D
var hud: HUD
var shadows: Array[Shadow] = []
var lamps: Array[Vector3] = []     # faroles encendidos

var spawn := Vector3.ZERO
var checkpoint := Vector3.ZERO
var gears := 0
var gears_total := 0
var deaths := 0
var lives := 3   # al morir con vidas, al farol; sin vidas, el stage empieza de nuevo
var elapsed := 0.0
var finished := false

# Cooperativo
var coop := false
var guide := false                 # este teléfono es la guía (Lía del Pasado)
var _partner_pos := Vector3.INF    # última posición conocida de la compañera
var _partner_halo := 0.0
var _partner_light: Node3D         # guía: la luz del farol de la compañera
var _partner_disc: MeshInstance3D
var _partner_glow: OmniLight3D
var _ping_pos := Vector3.ZERO
var _ping_t := 0.0
var _shadow_t := 0.0

var _era_cells: Array[Dictionary] = []
var _water_cells: Array[Dictionary] = []   # {center, mesh}
var _spin: Array[Node3D] = []
var _mats := {}
var _gear_nodes: Array = []        # índice -> {holder, area} (null si recogido)
var _dark_lamps: Array = []        # índice -> {c, light, mat, lit}
var _eco := {}                     # Eco perdido: {holder, area, mat, light}

# Ecos (Mundo 3)
var echoes := false
var echo: TopDownEcho
var _plates: Array = []            # {c, ch, mat, down}
var _gates: Array = [[], [], []]   # por canal: {c, shape, bars, open}
var _gate_timer := [0.0, 0.0, 0.0]


func _ready() -> void:
	level_path = Game.level_path if Game.level_path != "" else "res://levels/w0_sombra.txt"
	directives = Game.read_directives(level_path)
	grid = Game.read_map(level_path)
	echoes = directives.has("ecos")
	coop = Net.is_coop()
	guide = coop and Net.my_era() == TimeManager.Era.PAST
	TimeManager.set_era(Net.my_era() if coop else TimeManager.Era.PRESENT)
	_build_environment()
	_build_level()

	player = TopDownPlayer.new()
	player.guide = guide
	player.echoes = echoes
	add_child(player)
	if echoes:
		player.echo_recorded.connect(_on_echo_recorded)
	player.global_position = spawn
	player.died.connect(_on_player_died)
	Sfx.listener = player
	player.flashed.connect(_on_flash)
	checkpoint = spawn
	for s in shadows:
		s.target = player

	camera = Camera3D.new()
	camera.fov = 45.0
	add_child(camera)
	camera.current = true
	_update_camera(1.0)

	hud = HUD.new()
	add_child(hud)
	hud.gears_total = gears_total
	hud.set_title(directives.get("titulo", ""))
	var tl := CanvasLayer.new()
	tl.layer = 5
	add_child(tl)
	var touch := TouchControls.new()
	tl.add_child(touch)
	touch.set_topdown(true)
	if coop:
		_setup_coop()
	hud.fade_in(0.8)


func _exit_tree() -> void:
	if Net.stage == self:
		Net.stage = null


# --- Construcción -------------------------------------------------------------

func _cell(col: int, row: int) -> String:
	if row < 0 or row >= grid.size() or col < 0 or col >= grid[row].length():
		return "#"
	return grid[row][col]


func _build_level() -> void:
	for row in grid.size():
		var line: String = grid[row]
		var col := 0
		while col < line.length():
			var ch := line[col]
			# Suelo (todo menos vacío y puente), en tramos
			if ch != "_" and ch != "=":
				var start := col
				while col < line.length() and line[col] != "_" and line[col] != "=":
					col += 1
				_box(Vector3((start + col - 1) * 0.5, -0.1, row), Vector3(col - start, 0.2, 1.0), _mat("floor", COL_FLOOR))
				continue
			col += 1
		col = 0
		while col < line.length():
			var ch := line[col]
			if ch == "#":
				var start := col
				while col < line.length() and line[col] == "#":
					col += 1
				_wall(Vector3((start + col - 1) * 0.5, WALL_H * 0.5, row), Vector3(col - start, WALL_H, 1.0))
				continue
			var c := Vector3(col, 0, row)
			match ch:
				"p", "n":
					_era_wall(c, ch, col, row)
				"=":
					_bridge(c, col, row)
				"%":
					if guide:
						_cracked_floor(c)
				"L":
					_lamp(c)
				"l":
					_dark_lamp(c)
				"E" when echoes:
					_gate(c, ch, col, row)   # en la fábrica no hay sombras: E es una reja
				"E":
					var s := Shadow.new()
					s.stage = self
					s.puppet = guide
					add_child(s)
					s.global_position = c
					s.home = c
					shadows.append(s)
				"S":
					spawn = c
				"G":
					_goal(c)
				"o":
					_gear(c)
				"R":
					_lost_eco(c)
				"~":
					if not guide:   # en el Pasado (la guía) las bodegas están secas
						_water(c)
				"q", "w", "e":
					_plate(c, ch)
				"Q", "W", "E":
					_gate(c, ch, col, row)
			col += 1
	if guide:
		_apply_past_view()


func _mat(key: String, c: Color) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		_mats[key] = m
	return _mats[key]


func _box(pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = m
	add_child(mi)
	return mi


func _wall(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	_box(pos, size, _mat("wall", COL_WALL))


func _era_wall(c: Vector3, ch: String, col: int, row: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.position = c + Vector3(0, WALL_H * 0.5, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1, WALL_H, 1)
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	var solid := StandardMaterial3D.new()
	solid.albedo_color = COL_PAST if ch == "p" else COL_PRESENT
	var ghost := StandardMaterial3D.new()
	ghost.albedo_color = Color((COL_PAST if ch == "p" else COL_PRESENT).lightened(0.3), 0.15)
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := _box(c + Vector3(0, WALL_H * 0.5, 0), Vector3(0.96, WALL_H, 0.96), solid)
	var active := ch == "n"   # sin luz: existe el Presente
	cs.disabled = not active
	mi.visible = active
	_era_cells.append({"type": ch, "center": c, "shape": cs, "mesh": mi, "solid": solid, "ghost": ghost, "active": active, "col": col, "row": row})


func _bridge(c: Vector3, col: int, row: int) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = COL_PAST.darkened(0.2)
	m.emission_enabled = true
	m.emission = COL_PAST * 0.25
	var mi := _box(c + Vector3(0, -0.1, 0), Vector3(0.98, 0.2, 0.98), m)
	mi.visible = false
	_era_cells.append({"type": "=", "center": c, "mesh": mi, "active": false, "col": col, "row": row})


func _water(c: Vector3) -> void:
	var mi := _box(c + Vector3(0, 0.3, 0), Vector3(1.0, 0.04, 1.0), _water_mat())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_cells.append({"center": c, "mesh": mi})


func _water_mat() -> StandardMaterial3D:
	if not _mats.has("water"):
		var m := StandardMaterial3D.new()
		m.albedo_color = COL_WATER
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(0.1, 0.3, 0.6) * 0.6
		m.roughness = 0.2
		_mats["water"] = m
	return _mats["water"]


## Guía: el suelo que en el Presente se hundió se ve agrietado.
func _cracked_floor(c: Vector3) -> void:
	var m := _mat("crack", Color(0.75, 0.2, 0.15))
	for i in 2:
		var mi := _box(c + Vector3(0, 0.01, 0), Vector3(0.9, 0.02, 0.1), m)
		mi.rotation.y = deg_to_rad(45 + 90 * i)


## Guía: en el Pasado los muros del Pasado existen, los del Presente aún no, y los puentes
## están en pie. No cambia con la luz.
func _apply_past_view() -> void:
	for e in _era_cells:
		var mi: MeshInstance3D = e["mesh"]
		match e["type"]:
			"=":
				e["active"] = true
				mi.visible = true
			"p":
				e["active"] = true
				(e["shape"] as CollisionShape3D).disabled = false
				mi.visible = true
			"n":
				e["active"] = false
				(e["shape"] as CollisionShape3D).disabled = true
				mi.visible = true
				mi.material_override = e["ghost"]


func _lamp(c: Vector3) -> void:
	lamps.append(c)
	_box(c + Vector3(0, 0.8, 0), Vector3(0.15, 1.6, 0.15), _mat("wall", COL_WALL))
	var head := StandardMaterial3D.new()
	head.albedo_color = Color(1.0, 0.8, 0.45)
	head.emission_enabled = true
	head.emission = Color(1.0, 0.7, 0.3) * 1.5
	_box(c + Vector3(0, 1.75, 0), Vector3(0.35, 0.35, 0.35), head)
	var light := OmniLight3D.new()
	light.position = c + Vector3(0, 2.0, 0)
	light.omni_range = LAMP_RADIUS + 1.2
	light.light_energy = 1.6
	light.light_color = Color(1.0, 0.75, 0.45)
	add_child(light)


## Farol apagado: no alumbra hasta que la guía lo enciende (en solo se queda apagado).
func _dark_lamp(c: Vector3) -> void:
	_box(c + Vector3(0, 0.8, 0), Vector3(0.15, 1.6, 0.15), _mat("wall", COL_WALL))
	var head := StandardMaterial3D.new()
	head.albedo_color = Color(0.25, 0.22, 0.2)
	_box(c + Vector3(0, 1.75, 0), Vector3(0.35, 0.35, 0.35), head)
	var light := OmniLight3D.new()
	light.position = c + Vector3(0, 2.0, 0)
	light.omni_range = LAMP_RADIUS + 1.2
	light.light_energy = 1.6
	light.light_color = Color(1.0, 0.75, 0.45)
	light.visible = false
	add_child(light)
	_dark_lamps.append({"c": c, "light": light, "mat": head, "lit": false})


func _light_lamp(index: int, announce: bool) -> void:
	if index < 0 or index >= _dark_lamps.size() or _dark_lamps[index]["lit"]:
		return
	var d: Dictionary = _dark_lamps[index]
	d["lit"] = true
	lamps.append(d["c"])
	(d["light"] as OmniLight3D).visible = true
	var m: StandardMaterial3D = d["mat"]
	m.albedo_color = Color(1.0, 0.8, 0.45)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.3) * 1.5
	_ring_fx(d["c"], Color(1.0, 0.8, 0.45))
	Sfx.play_at("lamp", d["c"])
	if announce:
		Net.send_lamp(index)
		Input.vibrate_handheld(30)


func lit_lamps() -> Array:
	var out := []
	for i in _dark_lamps.size():
		if _dark_lamps[i]["lit"]:
			out.append(i)
	return out


func _goal(c: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = c + Vector3(0, 1.0, 0)
	add_child(holder)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.7
	cyl.bottom_radius = 0.7
	cyl.height = 0.2
	mi.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.3)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.1) * 1.2
	mi.material_override = m
	mi.rotation.x = deg_to_rad(60)
	holder.add_child(mi)
	_spin.append(holder)
	var light := OmniLight3D.new()
	light.position = c + Vector3(0, 1.5, 0)
	light.omni_range = 3.0
	light.light_color = Color(1.0, 0.8, 0.4)
	add_child(light)
	var area := _trigger(c, 0.8)
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is TopDownPlayer:
			_on_goal())
	area.body_exited.connect(func(b: Node3D) -> void:
		if b is TopDownPlayer:
			_on_goal_left())


func _gear(c: Vector3) -> void:
	var index := gears_total
	gears_total += 1
	var holder := Node3D.new()
	holder.position = c + Vector3(0, 0.8, 0)
	add_child(holder)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.28
	cyl.height = 0.1
	cyl.radial_segments = 8
	mi.mesh = cyl
	mi.rotation.x = deg_to_rad(60)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.85, 0.35)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.2) * 0.8
	mi.material_override = m
	holder.add_child(mi)
	_spin.append(holder)
	var area := _trigger(c, 0.5)
	_gear_nodes.append({"holder": holder, "area": area})
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is TopDownPlayer and _remove_gear(index):
			gears += 1
			if coop:
				Net.send_gear(index))


## Eco perdido: brilla un poco para verse a oscuras. Si ya se rescató, queda un contorno tenue.
func _lost_eco(c: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = c
	add_child(holder)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.95, 1.0, 0.6)
	var model := Art.character("character-oobi")
	model.scale = Vector3.ONE * 1.15
	model.rotation.y = deg_to_rad(200)
	Art.set_override(model, m)
	var ap := Art.anim_player(model)
	if ap:
		ap.play("idle")
	holder.add_child(model)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.2, 0)
	light.omni_range = 1.8
	light.light_energy = 0.6
	light.light_color = Color(0.6, 0.9, 1.0)
	holder.add_child(light)
	_eco = {"holder": holder, "area": null, "mat": m, "light": light}
	if Game.stage_key != "" and Game.eco_rescued(Game.stage_key):
		m.albedo_color.a = 0.12
		light.visible = false
		return
	var area := _trigger(c, 0.6)
	_eco["area"] = area
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is TopDownPlayer and _eco["area"] != null:
			_rescue_eco())


func _rescue_eco() -> void:
	(_eco["area"] as Area3D).queue_free()
	_eco["area"] = null
	Game.record_eco()
	Sfx.play("eco", 0.0, 0.0)
	var holder: Node3D = _eco["holder"]
	_ring_fx(holder.position, Color(0.75, 0.95, 1.0))
	hud.set_status("¡Eco perdido rescatado!", Color(0.75, 0.95, 1.0))
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if is_instance_valid(hud) and not hud.dialog_open():
			hud.set_status("", Color.WHITE))
	Input.vibrate_handheld(60)
	var t := holder.create_tween().set_parallel()
	t.tween_property(holder, "position:y", holder.position.y + 2.5, 0.8).set_ease(Tween.EASE_IN)
	t.tween_property(holder, "scale", Vector3(0.3, 2.0, 0.3), 0.8)
	t.chain().tween_callback(holder.queue_free)


func _remove_gear(index: int) -> bool:
	if index < 0 or index >= _gear_nodes.size() or _gear_nodes[index] == null:
		return false
	var g: Dictionary = _gear_nodes[index]
	_gear_nodes[index] = null
	Sfx.play("gear")
	(g["holder"] as Node3D).queue_free()
	(g["area"] as Area3D).queue_free()
	return true


func _trigger(c: Vector3, r: float) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = TimeManager.bit(TimeManager.LAYER_PLAYER)
	area.position = c + Vector3(0, 0.75, 0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = 1.5
	cs.shape = sh
	area.add_child(cs)
	add_child(area)
	return area


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.01)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.3, 0.5)
	env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-60, 20, 0)
	moon.light_color = Color(0.5, 0.6, 1.0)
	moon.light_energy = 0.12
	if echoes:
		# La fábrica: iluminada (el botón graba ecos, no hay halo)
		env.background_color = Color(0.06, 0.05, 0.05)
		env.ambient_light_color = Color(0.95, 0.85, 0.7)
		env.ambient_light_energy = 0.7
		moon.light_color = Color(1.0, 0.9, 0.75)
		moon.light_energy = 0.8
	elif guide:
		# El Pasado: la cueva estaba habitada e iluminada
		env.background_color = Color(0.12, 0.08, 0.05)
		env.ambient_light_color = Color(1.0, 0.82, 0.6)
		env.ambient_light_energy = 0.75
		moon.light_color = Color(1.0, 0.85, 0.6)
		moon.light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	add_child(moon)


# --- Ecos: botones y rejas (Mundo 3) -------------------------------------------

const PLATE_CHARS := "qwe"
const GATE_CHARS := "QWE"


func _plate(c: Vector3, ch: String) -> void:
	var i := PLATE_CHARS.find(ch)
	_box(c + Vector3(0, 0.02, 0), Vector3(0.95, 0.04, 0.95), _mat("plate_base", Color(0.2, 0.2, 0.22)))
	var m := StandardMaterial3D.new()
	m.albedo_color = LevelBuilder.CHANNEL_COLORS[i].darkened(0.4)
	var mi := _box(c + Vector3(0, 0.07, 0), Vector3(0.75, 0.1, 0.75), m)
	_plates.append({"c": c, "ch": i, "mat": m, "mesh": mi, "down": false})


## Reja: barrotes que cruzan el pasillo. Abierta, se hunden en el suelo.
func _gate(c: Vector3, ch: String, col: int, row: int) -> void:
	var i := GATE_CHARS.find(ch)
	var body := StaticBody3D.new()
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.position = c + Vector3(0, WALL_H * 0.5, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1, WALL_H, 1)
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	# Los barrotes van de muro a muro: a lo largo de X si hay muro a izquierda/derecha
	var along_x := "#QWE".contains(_cell(col - 1, row)) or "#QWE".contains(_cell(col + 1, row))
	var bars := Node3D.new()
	bars.position = c
	add_child(bars)
	var m := _mat("gate%d" % i, LevelBuilder.CHANNEL_COLORS[i].lerp(Color(0.75, 0.6, 0.3), 0.5))
	m.metallic = 0.6
	for k in 4:
		var off := -0.375 + k * 0.25
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.1, WALL_H, 0.1)
		post.mesh = pm
		post.position = Vector3(off if along_x else 0.0, WALL_H * 0.5, 0.0 if along_x else off)
		post.material_override = m
		bars.add_child(post)
	var top := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(1.0, 0.12, 0.16) if along_x else Vector3(0.16, 0.12, 1.0)
	top.mesh = tb
	top.position.y = WALL_H - 0.06
	top.material_override = m
	bars.add_child(top)
	_gates[i].append({"c": c, "shape": cs, "bars": bars, "open": false})


## ¿Lía o su eco pisan el botón? (el centro dentro de la casilla)
func _on_plate(p: Dictionary) -> bool:
	var c: Vector3 = p["c"]
	for n in [player, echo]:
		if n == null or not is_instance_valid(n) or (n == player and player.is_dead()):
			continue
		var q := (n as Node3D).global_position
		if absf(q.x - c.x) < 0.55 and absf(q.z - c.z) < 0.55:
			return true
	return false


func _update_plates(delta: float) -> void:
	var held := [false, false, false]
	for p in _plates:
		var down := _on_plate(p)
		if down != p["down"]:
			p["down"] = down
			if down:
				Sfx.play_at("plate", p["c"])
			(p["mat"] as StandardMaterial3D).albedo_color = LevelBuilder.CHANNEL_COLORS[p["ch"]].lightened(0.2) if down \
				else LevelBuilder.CHANNEL_COLORS[p["ch"]].darkened(0.4)
			(p["mesh"] as Node3D).position.y = 0.03 if down else 0.07
		if down:
			held[p["ch"]] = true
	for i in 3:
		if held[i]:
			_gate_timer[i] = LevelBuilder.DOOR_CLOSE_DELAY
		else:
			_gate_timer[i] = maxf(0.0, _gate_timer[i] - delta)
		var want: bool = held[i] or _gate_timer[i] > 0.0
		for g in _gates[i]:
			if want == g["open"]:
				continue
			if not want and _player_overlaps_cell(g["c"]):
				continue   # no cerrar la reja encima de Lía
			_set_gate(g, want)


func _set_gate(g: Dictionary, open: bool) -> void:
	g["open"] = open
	Sfx.play_at("door", g["c"])
	(g["shape"] as CollisionShape3D).set_deferred("disabled", open)
	var bars: Node3D = g["bars"]
	var t := bars.create_tween()
	t.tween_property(bars, "position:y", -WALL_H + 0.1 if open else 0.0, 0.15)


func gate_open(ch: String) -> bool:
	var gs: Array = _gates[GATE_CHARS.find(ch)]
	return not gs.is_empty() and gs[0]["open"]


func _on_echo_recorded(frames: Array) -> void:
	if is_instance_valid(echo):
		echo.queue_free()
	echo = TopDownEcho.new()
	echo.setup(frames)
	add_child(echo)


# --- Luz -----------------------------------------------------------------------

## ¿El punto está dentro del halo del tiempo (radio + línea de visión)?
func is_lit(p: Vector3) -> bool:
	if player == null or not player.in_halo(p):
		return false
	return _line_of_sight(player.global_position, p)


func near_lamp(p: Vector3) -> bool:
	for l in lamps:
		if Vector2(p.x - l.x, p.z - l.z).length() < LAMP_RADIUS:
			return true
	return false


func _line_of_sight(a: Vector3, b: Vector3) -> bool:
	var target := Vector2i(roundi(b.x), roundi(b.z))
	var d := Vector2(b.x - a.x, b.z - a.z)
	var steps := int(d.length() / 0.25)
	for i in range(1, steps):
		var t := float(i) / steps
		var cell := Vector2i(roundi(a.x + d.x * t), roundi(a.z + d.y * t))
		if cell == target:
			break
		if _cell(cell.x, cell.y) == "#":
			return false
	return true


func _player_overlaps_cell(c: Vector3) -> bool:
	var p := player.global_position
	var r := TopDownPlayer.RADIUS + 0.02
	return absf(p.x - c.x) < 0.5 + r and absf(p.z - c.z) < 0.5 + r


func _update_era_cells() -> void:
	if guide:
		return   # el Pasado no cambia con la luz
	for e in _era_cells:
		var lit := is_lit(e["center"])
		var mi: MeshInstance3D = e["mesh"]
		match e["type"]:
			"=":
				e["active"] = lit
				mi.visible = lit
			"p", "n":
				var want: bool = lit if e["type"] == "p" else not lit
				if want == e["active"]:
					pass
				elif want and _player_overlaps_cell(e["center"]):
					pass   # no materializar un muro encima de Lía
				else:
					e["active"] = want
					var cs: CollisionShape3D = e["shape"]
					cs.set_deferred("disabled", not want)
					if e["type"] == "p":
						mi.visible = want
						mi.material_override = e["solid"]
					else:
						mi.visible = true
						mi.material_override = e["solid"] if want else e["ghost"]


func _bridge_active_at(col: int, row: int) -> bool:
	for e in _era_cells:
		if e["type"] == "=" and e["col"] == col and e["row"] == row:
			return e["active"]
	return false


## El halo seca el agua: se esconde la de las casillas iluminadas.
func _update_water() -> void:
	var p := player.global_position
	var reach := player.halo + 0.8
	for w in _water_cells:
		var c: Vector3 = w["center"]
		var dry := Vector2(c.x - p.x, c.z - p.z).length() <= reach and is_lit(c)
		(w["mesh"] as MeshInstance3D).visible = not dry


## ¿Lía está en el agua sin luz? (se gasta el aire)
func is_submerged() -> bool:
	if _water_cells.is_empty() or player.is_dead():
		return false
	var c := Vector3(roundi(player.global_position.x), 0, roundi(player.global_position.z))
	return _cell(int(c.x), int(c.z)) == "~" and not is_lit(c)


# --- Bucle ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null:
		return
	_update_era_cells()
	if echoes:
		_update_plates(delta)
	if not _water_cells.is_empty():
		_update_water()
		player.submerged = is_submerged()
	if coop:
		_coop_tick(delta)
	if player.is_dead() or finished:
		return
	# Vacío: caer si no hay suelo (o el puente no está iluminado, o el suelo se hundió)
	var col := roundi(player.global_position.x)
	var row := roundi(player.global_position.z)
	var ch := _cell(col, row)
	if ch == "_" or (ch == "=" and not _bridge_active_at(col, row)) or (ch == "%" and not guide):
		player.die()
		return
	# Guía: enciende los faroles apagados al acercarse
	if guide:
		for i in _dark_lamps.size():
			var c: Vector3 = _dark_lamps[i]["c"]
			if not _dark_lamps[i]["lit"] and Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length() < 1.4:
				_light_lamp(i, true)
	# Faroles: recargan y sirven de checkpoint
	for l in lamps:
		if Vector2(player.global_position.x - l.x, player.global_position.z - l.z).length() < 1.4:
			player.recharge()
			checkpoint = _safe_spot(l)


func _process(delta: float) -> void:
	for n in _spin:
		if is_instance_valid(n):
			n.rotate_y(delta * 2.0)
	if not finished and not hud.dialog_open():
		elapsed += delta
	hud.update_stats("", gears, deaths, elapsed, -1 if coop else lives)
	if echoes:
		hud.set_recording(player.recording, player.recording_progress())
	elif not guide:
		hud.set_energy(player.energy / TopDownPlayer.ENERGY_MAX, player.holding)

	if Input.is_action_just_pressed("menu"):
		if coop and Net.lost:
			Net.abandon()
		elif coop:
			Net.leave()
		Game.goto_menu()
		return
	if Input.is_action_just_pressed("restart"):
		_restart()
		return
	if finished and Input.is_action_just_pressed("time"):
		if coop:
			Net.request_continue()
		elif Game.stage_key != "":
			Game.continue_campaign()
		else:
			_restart()
		return
	if coop:
		_update_partner_marker(delta)
		_update_partner_light(delta)
	_update_camera(1.0 - exp(-5.0 * delta))


func _restart() -> void:
	if coop:
		Net.request_restart()
	else:
		get_tree().reload_current_scene()


## Celda segura junto a un farol para reaparecer (no muro, vacío ni suelo falso).
func _safe_spot(l: Vector3) -> Vector3:
	var col := roundi(l.x)
	var row := roundi(l.z)
	for o in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 0),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var ch := _cell(col + o.x, row + o.y)
		if not "#pn_=%~QWE".contains(ch):
			return Vector3(col + o.x, 0, row + o.y)
	return Vector3(l.x, 0, l.z)


func _update_camera(w: float) -> void:
	var p := player.global_position
	var target := p + Vector3(0, 13.0, 6.5)
	camera.global_position = camera.global_position.lerp(target, w)
	camera.look_at(camera.global_position - Vector3(0, 13.0, 6.5))


func _on_flash(radius: float) -> void:
	Sfx.play("flash")
	for s in shadows:
		var v := s.global_position - player.global_position
		if Vector2(v.x, v.z).length() <= radius and _line_of_sight(player.global_position, s.global_position):
			s.stun(2.5)


func _on_player_died() -> void:
	deaths += 1
	if not coop and lives <= 0:
		hud.set_status("Sin vidas: el stage empieza de nuevo", Color(1.0, 0.55, 0.45))
		await get_tree().create_timer(1.3).timeout
		get_tree().reload_current_scene()
		return
	if not coop:
		lives -= 1
	await get_tree().create_timer(0.45).timeout
	hud.fade_in(0.3)
	player.respawn(checkpoint)
	if not guide:
		for s in shadows:
			s.reset()


func _on_goal() -> void:
	if finished:
		return
	if coop:
		Net.send_goal(true)
		hud.set_status("Esperando a tu compañera en la meta…", Color(1.0, 0.85, 0.5))
		return
	finished = true
	player.input_enabled = false
	Sfx.play("goal", 0.0, 0.0)
	Game.record_stage(gears, gears_total, elapsed)
	hud.show_results(elapsed, deaths, gears, "Luz para continuar" if Game.stage_key != "" else "Luz para repetir")


func _on_goal_left() -> void:
	if coop and not finished:
		Net.send_goal(false)
		hud.set_status("", Color.WHITE)


# --- Cooperativo -----------------------------------------------------------------

func _setup_coop() -> void:
	Net.stage = self
	player.pinged.connect(_on_ping)
	Net.partner_lost.connect(_on_partner_lost)
	Net.partner_back.connect(_on_partner_back)
	Net.connection_lost.connect(_on_connection_lost)
	Net.room_closed.connect(_on_room_closed)
	Net.rejoin_failed.connect(_on_rejoin_failed)
	if guide:
		hud.set_role("Eres la GUÍA (Pasado) · avisa del suelo agrietado y enciende faroles · botón = señal", RemotePlayer.ERA_COLOR[TimeManager.Era.PAST])
		_build_partner_light()
	else:
		hud.set_role("Llevas el FAROL (Presente) · sigue las señales de tu guía", RemotePlayer.ERA_COLOR[TimeManager.Era.PRESENT])
	if not Net.resume.is_empty():
		_apply_resume(Net.resume, true)
		Net.resume = {}
	if Net.is_host() and not Net.partner_ready:
		_on_partner_lost(false)


## Guía: lo único que ve de su compañera es la luz de su farol (y del halo).
func _build_partner_light() -> void:
	_partner_light = Node3D.new()
	_partner_light.visible = false
	add_child(_partner_light)
	_partner_glow = OmniLight3D.new()
	_partner_glow.position.y = 1.4
	_partner_glow.light_color = TopDownPlayer.HALO_COLOR
	_partner_glow.light_energy = 2.0
	_partner_glow.omni_range = TopDownPlayer.EMBER_RANGE
	_partner_light.add_child(_partner_glow)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	orb.mesh = sm
	var om := StandardMaterial3D.new()
	om.albedo_color = TopDownPlayer.HALO_COLOR
	om.emission_enabled = true
	om.emission = TopDownPlayer.HALO_COLOR * 2.0
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb.material_override = om
	orb.position.y = 1.0
	_partner_light.add_child(orb)
	_partner_disc = MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.0
	dm.bottom_radius = 1.0
	dm.height = 0.02
	dm.radial_segments = 48
	_partner_disc.mesh = dm
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(TopDownPlayer.HALO_COLOR, 0.22)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_partner_disc.material_override = dmat
	_partner_disc.position.y = 0.03
	_partner_light.add_child(_partner_disc)


func _update_partner_light(delta: float) -> void:
	if _partner_light == null or _partner_pos == Vector3.INF:
		return
	var p := _partner_light.global_position
	_partner_light.global_position = _partner_pos if p.distance_to(_partner_pos) > 3.0 else p.lerp(_partner_pos, 1.0 - exp(-18.0 * delta))
	var on := _partner_halo > 0.05
	_partner_disc.visible = on
	if on:
		_partner_disc.scale = Vector3(_partner_halo, 1, _partner_halo)
	_partner_glow.omni_range = maxf(TopDownPlayer.EMBER_RANGE, _partner_halo * 1.5)


func _coop_tick(delta: float) -> void:
	Net.send_state(delta, player.global_position, 0.0, RemotePlayer.FLAG_DEAD if player.is_dead() else 0, player.halo)
	if not guide and Net.partner_ready:
		_shadow_t -= delta
		if _shadow_t <= 0.0:
			_shadow_t = SHADOW_RATE
			var pos := PackedVector3Array()
			var stunned := 0
			for i in shadows.size():
				pos.append(shadows[i].global_position)
				if shadows[i]._stun > 0.0:
					stunned |= 1 << i
			Net.send_shadows(pos, stunned)


func on_partner_state(pos: Vector3, _f: float, flags: int, extra := 0.0) -> void:
	_partner_pos = pos
	_partner_halo = extra
	if _partner_light:
		_partner_light.visible = flags & RemotePlayer.FLAG_DEAD == 0


func on_partner_shadows(positions: PackedVector3Array, stunned: int) -> void:
	if not guide:
		return
	for i in mini(positions.size(), shadows.size()):
		shadows[i].puppet_state(positions[i], stunned & (1 << i) != 0)


func on_partner_lamp(index: int) -> void:
	_light_lamp(index, false)


func on_partner_gear(index: int) -> void:
	if _remove_gear(index):
		gears += 1


func _on_ping() -> void:
	_ring_fx(player.global_position, RemotePlayer.ERA_COLOR[TimeManager.era])
	Net.send_ping(player.global_position)


## Señal de la compañera: anillo + destello de luz (se ve en plena oscuridad).
func on_partner_ping(pos: Vector3) -> void:
	var c: Color = RemotePlayer.ERA_COLOR[Net.partner_era()]
	_ring_fx(pos, c)
	var l := OmniLight3D.new()
	l.light_color = c.lerp(Color.WHITE, 0.3)
	l.omni_range = 3.5
	l.light_energy = 3.0
	add_child(l)
	l.global_position = pos + Vector3(0, 1.5, 0)
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, 1.6)
	t.tween_callback(l.queue_free)
	_ping_pos = pos
	_ping_t = PING_MARKER_TIME
	Input.vibrate_handheld(40)


func _ring_fx(pos: Vector3, c: Color) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	add_child(ring)
	ring.global_position = pos + Vector3(0, 0.1, 0)
	ring.scale = Vector3.ONE * 0.3
	var t := ring.create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector3.ONE * 2.2, 0.7).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "albedo_color:a", 0.0, 0.7)
	t.chain().tween_callback(ring.queue_free)


## Flecha en el borde solo unos segundos tras una señal fuera de cámara.
func _update_partner_marker(delta: float) -> void:
	_ping_t -= delta
	if _ping_t <= 0.0:
		hud.set_partner_marker(false, Vector2.ZERO, Color.WHITE)
		return
	var p := _ping_pos
	if -camera.global_transform.basis.z.dot(p - camera.global_position) < 0.5:
		hud.set_partner_marker(false, Vector2.ZERO, Color.WHITE)
		return
	var vp := get_viewport().get_visible_rect().size
	var sp := camera.unproject_position(p)
	var on_screen := sp.x > 0 and sp.x < vp.x and sp.y > 0 and sp.y < vp.y
	var edge := Vector2(clampf(sp.x, 64.0, vp.x - 64.0), clampf(sp.y, 150.0, vp.y * 0.62))
	hud.set_partner_marker(not on_screen, edge, RemotePlayer.ERA_COLOR[Net.partner_era()], sp - vp * 0.5)


func on_coop_finished() -> void:
	if finished:
		return
	finished = true
	player.input_enabled = false
	hud.set_status("", Color.WHITE)
	Sfx.play("goal", 0.0, 0.0)
	hud.show_results(elapsed, deaths, gears, "Botón de luz para continuar" if next_coop_level() != "" else "Botón de luz para repetir")


func next_coop_level() -> String:
	return directives.get("coop_siguiente", "")


# --- Desconexiones (mismo flujo que el stage lateral) ----------------------------------

func resume_data() -> Dictionary:
	var collected := []
	for i in _gear_nodes.size():
		if _gear_nodes[i] == null:
			collected.append(i)
	return {
		"pos": _partner_pos if _partner_pos != Vector3.INF else spawn,
		"gears": collected,
		"count": gears,
		"elapsed": elapsed,
		"lamps": lit_lamps(),
	}


func _apply_resume(data: Dictionary, move: bool) -> void:
	for i in data.get("gears", []):
		_remove_gear(int(i))
	gears = int(data.get("count", gears))
	elapsed = maxf(elapsed, float(data.get("elapsed", 0.0)))
	for i in data.get("lamps", []):
		_light_lamp(int(i), false)
	if move:
		var pos: Vector3 = data.get("pos", spawn)
		player.respawn(pos)
		camera.global_position = pos + Vector3(0, 13.0, 6.5)


func _wait_partner_ui() -> void:
	if _partner_light:
		_partner_light.visible = false
	player.input_enabled = false


func _resume_ui() -> void:
	hud.hide_dialog()
	if not finished:
		player.input_enabled = true


func _on_partner_lost(on_purpose: bool) -> void:
	_wait_partner_ui()
	var what := "salió de la partida" if on_purpose else "se desconectó"
	hud.show_dialog("%s %s.\nEsperando a que vuelva a conectarse…\n\nCódigo de sala: %s" % [Net.partner_name(), what, Net.code],
		[["Salir al menú", _leave_to_menu]])


func _on_partner_back() -> void:
	_resume_ui()
	for i in lit_lamps():
		Net.send_lamp(i)


func _on_connection_lost() -> void:
	_wait_partner_ui()
	hud.show_dialog("Se perdió la conexión con la sala.",
		[["Volver a la partida", _rejoin], ["Salir al menú", _abandon_to_menu]])


func _rejoin() -> void:
	hud.show_dialog("Volviendo a la sala %s…" % Net.code, [["Salir al menú", _abandon_to_menu]])
	Net.rejoin()


func on_rejoined(data: Dictionary) -> void:
	_apply_resume(data, false)
	_resume_ui()
	for i in lit_lamps():
		Net.send_lamp(i)   # pudo encender alguno sin conexión


func _on_rejoin_failed(msg: String) -> void:
	hud.show_dialog(msg, [["Reintentar", _rejoin], ["Salir al menú", _abandon_to_menu]])


func _on_room_closed() -> void:
	_wait_partner_ui()
	coop = false
	hud.show_dialog("La Lía del Presente cerró la sala.", [["Menú", Game.goto_menu]])


func _leave_to_menu() -> void:
	Net.leave()
	Game.goto_menu()


func _abandon_to_menu() -> void:
	Net.abandon()
	Game.goto_menu()
