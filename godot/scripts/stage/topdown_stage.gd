extends Node3D
## Stage de sombra (vista cenital) con la Linterna del Tiempo.
##
## Regla: dentro del HALO de la Luz del Tiempo es el PASADO; fuera sigue el PRESENTE.
## Mapa (cada carácter = 1 celda; columna = X, fila = Z):
##   #  muro            p  muro del Pasado (sólido solo si lo iluminas)
##   n  muro del Presente (desaparece al iluminarlo)
##   _  vacío           =  puente del Pasado sobre el vacío (solo existe iluminado)
##   L  farol (recarga la linterna, checkpoint, ahuyenta sombras)
##   E  sombra          S  inicio   G  meta   o  engranaje

const HUD := preload("res://scripts/ui/hud.gd")
const TouchControls := preload("res://scripts/ui/touch_controls.gd")

const WALL_H := 1.6
const LAMP_RADIUS := 2.6
const COL_WALL := Color(0.22, 0.22, 0.27)
const COL_FLOOR := Color(0.16, 0.15, 0.17)
const COL_PAST := Color(0.93, 0.66, 0.30)
const COL_PRESENT := Color(0.38, 0.52, 0.72)

var level_path := ""
var directives := {}
var grid: PackedStringArray
var player: TopDownPlayer
var camera: Camera3D
var hud: HUD
var shadows: Array[Shadow] = []
var lamps: Array[Vector3] = []

var spawn := Vector3.ZERO
var checkpoint := Vector3.ZERO
var gears := 0
var gears_total := 0
var deaths := 0
var elapsed := 0.0
var finished := false

var _era_cells: Array[Dictionary] = []
var _spin: Array[Node3D] = []
var _mats := {}


func _ready() -> void:
	level_path = Game.level_path if Game.level_path != "" else "res://levels/w0_sombra.txt"
	directives = Game.read_directives(level_path)
	grid = Game.read_map(level_path)
	TimeManager.set_era(TimeManager.Era.PRESENT)
	_build_environment()
	_build_level()

	player = TopDownPlayer.new()
	add_child(player)
	player.global_position = spawn
	player.died.connect(_on_player_died)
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
	hud.fade_in(0.8)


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
				"L":
					_lamp(c)
				"E":
					var s := Shadow.new()
					s.stage = self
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
			col += 1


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


func _gear(c: Vector3) -> void:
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
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is TopDownPlayer:
			gears += 1
			holder.queue_free()
			area.queue_free())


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
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-60, 20, 0)
	moon.light_color = Color(0.5, 0.6, 1.0)
	moon.light_energy = 0.12
	add_child(moon)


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


# --- Bucle ----------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	_update_era_cells()
	if player.is_dead() or finished:
		return
	# Vacío: caer si no hay suelo (o el puente no está iluminado)
	var col := roundi(player.global_position.x)
	var row := roundi(player.global_position.z)
	var ch := _cell(col, row)
	if ch == "_" or (ch == "=" and not _bridge_active_at(col, row)):
		player.die()
		return
	# Faroles: recargan y sirven de checkpoint
	for l in lamps:
		if Vector2(player.global_position.x - l.x, player.global_position.z - l.z).length() < 1.4:
			player.recharge()
			checkpoint = Vector3(l.x, 0, l.z + 1.0)


func _process(delta: float) -> void:
	for n in _spin:
		if is_instance_valid(n):
			n.rotate_y(delta * 2.0)
	if not finished:
		elapsed += delta
	hud.update_stats("", gears, deaths, elapsed)
	hud.set_energy(player.energy / TopDownPlayer.ENERGY_MAX, player.holding)

	if Input.is_action_just_pressed("menu"):
		Game.goto_menu()
		return
	if Input.is_action_just_pressed("restart") or (finished and Input.is_action_just_pressed("time")):
		get_tree().reload_current_scene()
		return
	_update_camera(1.0 - exp(-5.0 * delta))


func _update_camera(w: float) -> void:
	var p := player.global_position
	var target := p + Vector3(0, 13.0, 6.5)
	camera.global_position = camera.global_position.lerp(target, w)
	camera.look_at(camera.global_position - Vector3(0, 13.0, 6.5))


func _on_flash(radius: float) -> void:
	for s in shadows:
		var v := s.global_position - player.global_position
		if Vector2(v.x, v.z).length() <= radius and _line_of_sight(player.global_position, s.global_position):
			s.stun(2.5)


func _on_player_died() -> void:
	deaths += 1
	await get_tree().create_timer(0.45).timeout
	hud.fade_in(0.3)
	player.respawn(checkpoint)
	for s in shadows:
		s.reset()


func _on_goal() -> void:
	if finished:
		return
	finished = true
	player.input_enabled = false
	hud.show_results(elapsed, deaths, gears, "Luz para repetir")
