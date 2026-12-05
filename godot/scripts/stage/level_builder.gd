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
const MERGEABLE := "#pngt^xz"

const COLORS := {
	"#": Color(0.36, 0.31, 0.30),   # piedra compartida (oscura para contrastar)
	"p": Color(0.93, 0.66, 0.30),   # pasado: ámbar cálido
	"n": Color(0.38, 0.52, 0.72),   # presente: azul frío
	"g": Color(0.30, 0.66, 0.38),   # hojas del presente
	"t": Color(0.45, 0.30, 0.20),   # tronco
	"^": Color(0.85, 0.85, 0.9),    # pinchos
	"x": Color(0.62, 0.18, 0.30),   # zarzas del pasado
	"z": Color(0.30, 0.85, 0.95),   # peligro del presente
}

var spawn := Vector3.ZERO
var gears_total := 0
var min_x := 0.0
var max_x := 0.0
var min_y := 0.0
var max_y := 0.0

# era -> Array[Dictionary{mesh, solid, ghost}]
var _era_visuals := {TimeManager.Era.PAST: [], TimeManager.Era.PRESENT: []}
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


func build(path: String) -> void:
	var lines := Game.read_map(path)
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
	TimeManager.era_changed.connect(_apply_era)
	_apply_era(TimeManager.era, false)


func _process(delta: float) -> void:
	for n in _spin:
		if is_instance_valid(n):
			n.rotate_z(delta * 2.0)
	_update_doors(delta)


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
		"^":
			_hazard(center, col, length, y, TimeManager.LAYER_HAZARD_SHARED, ch, -1)
		"x":
			_hazard(center, col, length, y, TimeManager.LAYER_HAZARD_PAST, ch, TimeManager.Era.PAST)
		"z":
			_hazard(center, col, length, y, TimeManager.LAYER_HAZARD_PRESENT, ch, TimeManager.Era.PRESENT)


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
		_:
			if ch != " " and PLATE_CHARS.contains(ch):
				_plate(feet, PLATE_CHARS.find(ch), -1)
			elif ch != " " and PAST_PLATE_CHARS.contains(ch):
				_plate(feet, PAST_PLATE_CHARS.find(ch), TimeManager.Era.PAST)
			elif ch != " " and PRESENT_PLATE_CHARS.contains(ch):
				_plate(feet, PRESENT_PLATE_CHARS.find(ch), TimeManager.Era.PRESENT)
			elif ch != " " and DOOR_CHARS.contains(ch):
				_door(Vector3(col, y, 0), DOOR_CHARS.find(ch))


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
	var m := _box_mesh(Vector3(length, 1.0, DEPTH), Vector3.ZERO)
	m.reparent(body, false)
	if era == -1:
		m.material_override = _mat(COLORS[ch])
	else:
		_register(m, ch, era)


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
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.8, 0.7, DEPTH * 0.8)
		mi.mesh = pm
		mi.position = Vector3(col + i, y - 0.15, 0)
		add_child(mi)
		if era == -1:
			mi.material_override = _mat(COLORS[ch])
		else:
			_register(mi, ch, era)


func _checkpoint(feet: Vector3) -> void:
	var area := _trigger(feet + Vector3(0, 1, 0), Vector3(1.0, 2.0, 1.0))
	var pole := _box_mesh(Vector3(0.1, 2.0, 0.1), feet + Vector3(0, 1, 0))
	pole.material_override = _mat(Color(0.3, 0.3, 0.35))
	var flag := _box_mesh(Vector3(0.6, 0.4, 0.05), feet + Vector3(0.3, 1.75, 0))
	var flag_mat := _mat(Color(0.5, 0.5, 0.55))
	flag.material_override = flag_mat
	var activated := [false]
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and not activated[0]:
			activated[0] = true
			flag_mat.albedo_color = Color(1.0, 0.78, 0.25)
			flag_mat.emission_enabled = true
			flag_mat.emission = Color(1.0, 0.7, 0.2) * 0.6
			checkpoint_reached.emit(feet))


func _goal(pos: Vector3) -> void:
	var area := _trigger(pos, Vector3(1.6, 2.0, 1.0))
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 0.9
	cyl.height = 0.25
	mi.mesh = cyl
	mi.rotation.x = deg_to_rad(90)
	var holder := Node3D.new()
	holder.position = pos
	holder.add_child(mi)
	add_child(holder)
	var m := _mat(Color(1.0, 0.8, 0.3))
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.1) * 0.8
	m.metallic = 0.6
	mi.material_override = m
	_spin.append(holder)
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player:
			goal_reached.emit())
	area.body_exited.connect(func(b: Node3D) -> void:
		if b is Player:
			goal_left.emit())


func _gear(pos: Vector3) -> void:
	var index := gears_total
	gears_total += 1
	var area := _trigger(pos, Vector3(0.8, 0.8, 1.0))
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.3
	cyl.bottom_radius = 0.3
	cyl.height = 0.12
	cyl.radial_segments = 8
	mi.mesh = cyl
	mi.rotation.x = deg_to_rad(90)
	var m := _mat(Color(1.0, 0.85, 0.35))
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.2) * 0.5
	m.metallic = 0.7
	mi.material_override = m
	holder.add_child(mi)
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
	var t := holder.create_tween()
	t.tween_property(holder, "scale", Vector3.ONE * 1.8, 0.12)
	t.tween_property(holder, "scale", Vector3.ZERO, 0.12)
	t.tween_callback(holder.queue_free)
	(g["area"] as Area3D).queue_free()
	return true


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
	area.collision_mask = TimeManager.bit(TimeManager.LAYER_PLAYER) | TimeManager.bit(TimeManager.LAYER_ECHO)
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
	var plate := {"ch": ch, "era": era, "bodies": []}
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
	if era == -1:
		return true
	if b is Player:
		return TimeManager.era == era
	if b is Echo:
		return (b as Echo).era == -1 or (b as Echo).era == era
	return false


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
	return _plate_count[ch] > 0 or remote_plate_mask & (1 << ch) != 0


func _refresh_plate(ch: int) -> void:
	var on := _plate_on(ch)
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


# --- Visuales por época ---------------------------------------------------

func _box_mesh(size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
	return mi


func _register(mi: MeshInstance3D, ch: String, era: int) -> void:
	var c: Color = COLORS[ch]
	var ghost := StandardMaterial3D.new()
	ghost.albedo_color = Color(c.lightened(0.3), 0.16)
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.no_depth_test = false
	_era_visuals[era].append({"mesh": mi, "solid": _mat(c), "ghost": ghost})


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _apply_era(era: int, animate := true) -> void:
	for e in _era_only:
		for n in _era_only[e]:
			(n as Node3D).visible = e == era
	if not _plates.is_empty():
		_recount_plates()   # en solo: al cambiar de época cambia qué botones pisas
	for e in _era_visuals:
		var active: bool = e == era
		for v in _era_visuals[e]:
			var mi: MeshInstance3D = v["mesh"]
			mi.material_override = v["solid"] if active else v["ghost"]
			if animate and active:
				mi.scale = Vector3(1.0, 0.6, 1.0)
				mi.create_tween().tween_property(mi, "scale", Vector3.ONE, 0.18) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
