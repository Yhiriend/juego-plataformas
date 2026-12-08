class_name ChaseWall
extends Node3D
## Persecución (directiva `@persecucion <velocidad>`): un muro de carcoma avanza hacia la
## derecha. Si alcanza a Lía, vuelve al último checkpoint y el muro retrocede con ella.
## Con `@persecucion <velocidad> arriba` es una escalada: la carcoma sube desde abajo como un suelo.
## Con `@persecucion <velocidad> ola` es el tsunami del Mundo 2: el mismo muro, con aspecto de ola.
## Con `@persecucion <velocidad> cadena` es la cadena de montaje del Mundo 3: metal y engranajes.

const START_DELAY := 1.2   # segundos antes de empezar a avanzar
const BEHIND := 9.0        # distancia a la que reaparece detrás de Lía
const BELOW := 7.0         # en vertical: distancia a la que reaparece por debajo
const COLOR := Color(0.32, 0.16, 0.28)
const EDGE := Color(0.85, 0.35, 0.55)
const WAVE := Color(0.16, 0.45, 0.75, 0.8)
const FOAM := Color(0.92, 0.97, 1.0)

var speed := 4.0
var front := 0.0           # x del frente del muro (y si es vertical)
var vertical := false
var wave := false          # aspecto de ola (antes de setup)
var chain := false         # aspecto de cadena de montaje (antes de setup)
var stage: Node3D
var _wait := START_DELAY
var _body: MeshInstance3D
var _edge_mat: StandardMaterial3D
var _chunks: Array[Node3D] = []
var _gears: Array[Node3D] = []


## Vertical: la carcoma sube desde debajo de `start_y` ocupando el ancho `width` del stage.
func setup_vertical(st: Node3D, spd: float, start_y: float, width: float) -> void:
	stage = st
	speed = spd
	vertical = true
	front = start_y - BELOW
	var m := StandardMaterial3D.new()
	m.albedo_color = COLOR
	m.roughness = 1.0
	_body = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width + 8.0, 30.0, 4.0)
	_body.mesh = bm
	_body.position = Vector3(width * 0.5, -15.0, 0)
	_body.material_override = m
	add_child(_body)
	var edge := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(width + 8.0, 0.25, 4.2)
	edge.mesh = em
	edge.position = Vector3(width * 0.5, 0, 0)
	_edge_mat = StandardMaterial3D.new()
	_edge_mat.albedo_color = EDGE
	_edge_mat.emission_enabled = true
	_edge_mat.emission = EDGE * 0.8
	edge.material_override = _edge_mat
	add_child(edge)
	for i in 12:
		var c := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3.ONE * randf_range(0.25, 0.55)
		c.mesh = cb
		c.material_override = m
		c.position = Vector3(randf_range(0.0, width), randf_range(-0.6, 0.4), randf_range(-1.0, 1.0))
		add_child(c)
		_chunks.append(c)
	position.y = front


func setup(st: Node3D, spd: float, start_x: float, height: float) -> void:
	stage = st
	speed = spd
	front = start_x - BEHIND
	_body = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(30.0, height + 8.0, 4.0)
	_body.mesh = bm
	_body.position = Vector3(-15.0, height * 0.5, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = WAVE if wave else (Color(0.3, 0.3, 0.34) if chain else COLOR)
	m.roughness = 0.2 if wave else (0.4 if chain else 1.0)
	m.metallic = 0.7 if chain else 0.0
	if wave:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_body.material_override = m
	add_child(_body)
	var edge := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.25, height + 8.0, 4.2)
	edge.mesh = em
	edge.position = Vector3(0, height * 0.5, 0)
	_edge_mat = StandardMaterial3D.new()
	var ec := FOAM if wave else (Color(1.0, 0.55, 0.15) if chain else EDGE)
	_edge_mat.albedo_color = ec
	_edge_mat.emission_enabled = true
	_edge_mat.emission = ec * (0.4 if wave else 0.8)
	edge.material_override = _edge_mat
	add_child(edge)
	# Trozos de madera carcomida (o espuma) que giran en el frente
	var cm := m
	if wave:
		cm = StandardMaterial3D.new()
		cm.albedo_color = FOAM
	if chain:
		# Engranajes que giran en el frente
		var y := 0.6
		while y < height + 1.0:
			var gear := Node3D.new()
			gear.add_child(Art.gear(randf_range(0.5, 0.8), 0.3))
			gear.position = Vector3(randf_range(-0.3, 0.1), y, randf_range(-0.6, 0.6))
			add_child(gear)
			_gears.append(gear)
			y += randf_range(0.9, 1.4)
	for i in (16 if wave else (0 if chain else 9)):
		var c := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3.ONE * randf_range(0.25, 0.55)
		c.mesh = cb
		c.material_override = cm
		c.position = Vector3(randf_range(-0.6, 0.4), randf_range(0.0, height), randf_range(-1.0, 1.0))
		add_child(c)
		_chunks.append(c)
	position.x = front


func _physics_process(delta: float) -> void:
	var p: Player = stage.player
	for c in _chunks:
		c.rotate_z(delta * 3.0)
		c.rotate_x(delta * 2.0)
	for i in _gears.size():
		_gears[i].rotate_z(delta * (4.0 if i % 2 else -4.0))
	_edge_mat.emission_energy_multiplier = 0.8 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	if stage.finished or p.is_dead() or p.rewinding:
		return
	if _wait > 0.0:
		_wait -= delta
		return
	front += speed * delta
	if vertical:
		position.y = front
		if p.global_position.y + 0.1 < front:
			stage.chase_caught()
		return
	position.x = front
	if p.global_position.x - Player.RADIUS < front:
		stage.chase_caught()


## Tras reaparecer en `pos`, el muro queda por detrás (o por debajo) de Lía.
func pull_back(pos: Vector3, pause := 0.0) -> void:
	if vertical:
		front = minf(front, pos.y - BELOW * 0.6)
		position.y = front
	else:
		front = minf(front, pos.x - BEHIND * 0.6)
		position.x = front
	_wait = maxf(_wait, pause)


## Cadena de montaje: al pasar una bandera, el muro retrocede hasta quedar a BEHIND (si estaba más cerca).
func back_off(pos: Vector3) -> void:
	front = minf(front, pos.x - BEHIND)
	position.x = front


func reset_to(pos: Vector3) -> void:
	if vertical:
		front = pos.y - BELOW
		position.y = front
	else:
		front = pos.x - BEHIND
		position.x = front
	_wait = START_DELAY
