class_name Presses
extends Node3D
## Prensas de la fábrica (Mundo 3). Cada `0 7 8 9` del mapa es una prensa de una casilla que
## cuelga de su viga (lo que haya encima). Todas siguen el mismo compás:
##   tiembla (aviso) -> baja de golpe hasta el suelo -> espera -> sube despacio -> arriba.
##  - `@compas <s>`: duración del ciclo (2,4 por defecto).
##  - `@prensa_paso <s>`: desfase por columna (x * paso): una fila de prensas hace una ola.
##  - `0` no tiene botón. `7 8 9` son del canal q w e: mientras su canal está activo (un botón
##    pisado, también por un eco) suben y se quedan arriba; al soltarlo esperan al siguiente
##    ciclo para volver a bajar.
## Aplasta a Lía si la pilla debajo al bajar, o contra la viga si la sube encima.

const WARN := 0.45          # s temblando antes de caer
const DROP_SPEED := 16.0
const HOLD := 0.5           # s abajo
const RISE_SPEED := 5.0
const CHARS := "789"        # canal q w e ("0": sin botón)
const COL_METAL := Color(0.36, 0.36, 0.4)
const COL_FREE := Color(0.95, 0.75, 0.2)   # franja de las prensas sin botón

var level: LevelBuilder
var period := 2.4
var step := 0.0
var clock := 0.0
var _presses: Array = []    # {body, visual, stripe, x, top, land, ch, locked, last}


func _init(builder: LevelBuilder) -> void:
	level = builder
	name = "Presses"


func add(center: Vector3, ch: int) -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = true
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.96, 1.0, 1.0)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	var visual := Node3D.new()
	body.add_child(visual)
	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.94, 0.96, LevelBuilder.DEPTH * 0.8)
	head.mesh = hm
	var m := StandardMaterial3D.new()
	m.albedo_color = COL_METAL
	m.metallic = 0.7
	m.roughness = 0.4
	head.material_override = m
	visual.add_child(head)
	# Franja del color del canal (o amarilla si no tiene botón)
	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.96, 0.14, LevelBuilder.DEPTH * 0.82)
	stripe.mesh = sm
	stripe.position.y = -0.3
	var smat := StandardMaterial3D.new()
	smat.albedo_color = COL_FREE if ch < 0 else LevelBuilder.CHANNEL_COLORS[ch]
	smat.emission_enabled = true
	smat.emission = smat.albedo_color * 0.3
	stripe.material_override = smat
	visual.add_child(stripe)
	# Vástago de la viga a la cabeza (se estira al bajar)
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.14
	cm.height = 1.0
	shaft.mesh = cm
	shaft.material_override = m
	shaft.visible = false
	visual.add_child(shaft)
	_presses.append({"body": body, "visual": visual, "stripe": smat, "shaft": shaft, "x": center.x,
		"top": center.y, "land": INF, "ch": ch, "locked": false, "last": 0.0})


func count() -> int:
	return _presses.size()


func positions() -> Array:
	var out := []
	for p in _presses:
		out.append((p["body"] as Node3D).position)
	return out


## Centro de la prensa en la posición más baja (apoyada en el suelo).
func _landing(p: Dictionary) -> float:
	var body: AnimatableBody3D = p["body"]
	var best := -1000.0
	var space := get_world_3d().direct_space_state
	for dx in [-0.3, 0.0, 0.3]:
		var from := Vector3(p["x"] + dx, p["top"] - 0.55, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -60, 0),
			TimeManager.bit(TimeManager.LAYER_SHARED), [body.get_rid()])
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			best = maxf(best, hit["position"].y)
	return best + 0.5


## Altura que marca el compás en el instante `local` del ciclo.
func _cycle_y(p: Dictionary, local: float) -> float:
	var top: float = p["top"]
	var land: float = p["land"]
	var d := top - land
	if local < WARN:
		return top
	local -= WARN
	if local < d / DROP_SPEED:
		return top - DROP_SPEED * local
	local -= d / DROP_SPEED
	if local < HOLD:
		return land
	local -= HOLD
	return minf(top, land + RISE_SPEED * local)


func _physics_process(delta: float) -> void:
	clock += delta
	var pl := level.player as Player
	var alive := pl != null and not pl.is_dead()
	var feet := pl.global_position if pl else Vector3.INF
	for p in _presses:
		if p["land"] == INF:
			p["land"] = _landing(p)
		var body: AnimatableBody3D = p["body"]
		var local := fposmod(clock - float(p["x"]) * step, period)
		var ch: int = p["ch"]
		if ch >= 0 and level._plate_on(ch):
			p["locked"] = true
		elif p["locked"] and local < float(p["last"]):
			p["locked"] = false   # empieza un ciclo nuevo: vuelve al compás
		p["last"] = local
		var y := body.position.y
		var target: float
		if p["locked"]:
			target = minf(p["top"], y + RISE_SPEED * delta)
		else:
			target = _cycle_y(p, local)
		# Aviso: tiembla y la franja se enciende
		var warn: bool = not p["locked"] and local < WARN
		(p["visual"] as Node3D).position.x = sin(local * 70.0) * 0.05 if warn else 0.0
		var smat: StandardMaterial3D = p["stripe"]
		smat.emission = smat.albedo_color * (1.2 if warn else 0.3)
		if alive and absf(feet.x - float(p["x"])) < 0.5 + Player.RADIUS - 0.1:
			var bottom := target - 0.5
			if target < y and feet.y < bottom and feet.y + Player.HEIGHT > bottom:
				pl.die()   # aplastada al bajar
				alive = false
			elif target > y and pl.is_on_floor() and absf(feet.y - (y + 0.5)) < 0.15 and target + 0.5 + Player.HEIGHT > float(p["top"]) + 0.5:
				pl.die()   # subida encima, contra la viga
				alive = false
		if target < y and target <= float(p["land"]) + 0.001 and y > float(p["land"]) + 0.001:
			Sfx.play_at("press", body.position, 12.0)   # golpe al llegar abajo
		body.position.y = target
		var shaft: MeshInstance3D = p["shaft"]
		var length: float = float(p["top"]) - target
		shaft.visible = length > 0.02
		if shaft.visible:
			shaft.scale.y = length
			shaft.position = Vector3(0, 0.5 + length * 0.5, -0.2)
