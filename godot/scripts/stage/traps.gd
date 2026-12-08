class_name Traps
extends Node3D
## Trampas del mundo bonus (Ruinas del Bromista). Las crea LevelBuilder al leer el mapa.
## En el Presente se ven inocentes; en el Pasado se ven tal como son (el Pasado delata las trampas).
##   v  suelo que se desmorona     f  suelo falso (sin colisión)     h  bloque escondido
##   !  pinchos que saltan         V  bloque que cae                 X  meta que huye (hasta G)

const CRUMBLE_DELAY := 0.35    # tiembla antes de caer
const CRUMBLE_BACK := 3.0      # vuelve a los N s
const SPIKE_DELAY := 0.08
const SPIKE_UP := 1.2
const SPIKE_REARM := 1.0
const SPIKE_RANGE := 1.2       # distancia (desde el borde) que los dispara
const DROP_SHAKE := 0.25
const DROP_GRAVITY := 40.0
const DROP_RANGE := 12.0       # altura máxima a la que el bloque "ve" a Lía
const FAKE_GOAL_RANGE := 3.0

## Rojo magenta: destaca sobre el Pasado, que es todo cálido (naranja).
const REVEAL := Color(0.9, 0.0, 0.3, 0.72)

var level: LevelBuilder
var _crumbles: Array = []   # {body, shape, visual, center, state, t}
var _hidden: Array = []     # {body, shape, visual, ghost, center, revealed}
var _spikes: Array = []     # {area, meshes, ghosts, center, half, y, state, t}
var _drops: Array = []      # {body, visual, ghost, center, half, state, t, vy, land}
var _fakes: Array = []      # {visual, ghost}
var _fake_goal: Dictionary = {}
var _prev_head := -INF
var _reveal_mat: StandardMaterial3D
var _pulse := 0.0


func _init(builder: LevelBuilder) -> void:
	level = builder
	_reveal_mat = StandardMaterial3D.new()
	_reveal_mat.albedo_color = REVEAL
	_reveal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reveal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reveal_mat.disable_fog = true
	_reveal_mat.emission_enabled = true
	_reveal_mat.emission = Color(0.9, 0.0, 0.3)


func _ready() -> void:
	TimeManager.era_changed.connect(func(e: int) -> void: _apply_era(e))
	_apply_era(TimeManager.era)


func has_any() -> bool:
	return not (_crumbles.is_empty() and _hidden.is_empty() and _spikes.is_empty() \
		and _drops.is_empty() and _fakes.is_empty() and _fake_goal.is_empty())


# --- Construcción -------------------------------------------------------

func _body(center: Vector3, size: Vector3, animatable := false) -> PhysicsBody3D:
	var body: PhysicsBody3D = AnimatableBody3D.new() if animatable else StaticBody3D.new()
	if animatable:
		(body as AnimatableBody3D).sync_to_physics = false
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


## Caja roja transparente que solo se ve en el Pasado.
func _ghost(size: Vector3, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _reveal_mat
	(parent if parent else self).add_child(mi)
	return mi


func add_crumble(center: Vector3) -> void:
	var body := _body(center, Vector3.ONE)
	var visual := level.block_visual(Vector3.ZERO, 1, "#")
	visual.reparent(body, false)
	var ghost := _ghost(Vector3(1.04, 1.04, LevelBuilder.DEPTH + 0.04), Vector3.ZERO, body)
	# Grietas: franjas oscuras en zigzag
	for i in 3:
		var crack := _ghost(Vector3(0.08, 0.7, LevelBuilder.DEPTH + 0.08), Vector3(-0.3 + i * 0.3, 0, 0), ghost)
		crack.rotation.z = deg_to_rad(25 if i % 2 == 0 else -25)
	_crumbles.append({"body": body, "shape": body.get_child(0), "visual": visual, "ghost": ghost,
		"center": center, "state": "idle", "t": 0.0})


func add_fake(center: Vector3, length: int) -> void:
	var visual := level.block_visual(center, length, "#")
	var ghost := _ghost(Vector3(length, 1.0, LevelBuilder.DEPTH), center)
	_fakes.append({"visual": visual, "ghost": ghost})


func add_hidden(center: Vector3) -> void:
	var body := _body(center, Vector3.ONE)
	var shape: CollisionShape3D = body.get_child(0)
	shape.disabled = true
	var visual := level.block_visual(Vector3.ZERO, 1, "h")
	visual.reparent(body, false)
	visual.visible = false
	var ghost := _ghost(Vector3(0.96, 0.96, LevelBuilder.DEPTH * 0.9), center)
	_hidden.append({"body": body, "shape": shape, "visual": visual, "ghost": ghost,
		"center": center, "revealed": false})


func add_spikes(center: Vector3, col: int, length: int, y: float) -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.position = Vector3(center.x, y - 0.25, 0)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length - 0.2, 0.5, 1.0)
	cs.shape = shape
	area.add_child(cs)
	add_child(area)
	var meshes: Array = []
	var ghosts: Array = []
	for i in length:
		var pos := Vector3(col + i, y - 0.15, 0)
		var mi := level.spike_visual(pos, "^")
		mi.visible = false
		meshes.append(mi)
		var gm := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.8, 0.7, LevelBuilder.DEPTH * 0.8)
		gm.mesh = pm
		gm.position = pos
		gm.material_override = _reveal_mat
		add_child(gm)
		ghosts.append(gm)
	_spikes.append({"area": area, "meshes": meshes, "ghosts": ghosts, "center": center,
		"half": length * 0.5, "y": y - 0.5, "state": "armed", "t": 0.0})


func add_drop(center: Vector3, length: int) -> void:
	var body := _body(center, Vector3(length, 1.0, 1.0), true)
	body.set_meta("peso", true)   # pisa botones como una caja
	var visual := level.block_visual(Vector3.ZERO, length, "V")
	visual.reparent(body, false)
	_drops.append({"body": body, "visual": visual, "ghost": null, "center": center,
		"half": length * 0.5, "state": "hang", "t": 0.0, "vy": 0.0, "land": INF})


func add_fake_goal(pos: Vector3, holder: Node3D) -> void:
	var ghost := _ghost(Vector3(1.9, 1.9, 0.1), Vector3.ZERO, holder)
	ghost.material_override = _reveal_mat.duplicate()
	(ghost.material_override as StandardMaterial3D).albedo_color = Color(0.5, 0.5, 0.5, 0.6)
	_fake_goal = {"holder": holder, "pos": pos, "ghost": ghost, "state": "wait"}


# --- Funcionamiento -----------------------------------------------------

func _physics_process(delta: float) -> void:
	var p := level.player as Player
	var alive := p != null and not p.is_dead()
	var feet := p.global_position if p else Vector3.INF
	_update_crumbles(delta, p, alive, feet)
	_update_hidden(p, alive, feet)
	_update_spikes(delta, alive, feet)
	_update_drops(delta, p, alive, feet)
	_update_fake_goal(alive, feet)
	_prev_head = feet.y + Player.HEIGHT if alive else -INF
	# Pulso lento del rojo de las trampas descubiertas en el Pasado
	_pulse += delta
	_reveal_mat.albedo_color.a = 0.55 + 0.25 * (0.5 + 0.5 * sin(_pulse * 4.0))


func _update_crumbles(delta: float, p: Player, alive: bool, feet: Vector3) -> void:
	for c in _crumbles:
		var center: Vector3 = c["center"]
		var body: Node3D = c["body"]
		match c["state"]:
			"idle":
				if alive and p.is_on_floor() and absf(feet.y - (center.y + 0.5)) < 0.12 \
						and absf(feet.x - center.x) < 0.5 + Player.RADIUS - 0.05:
					c["state"] = "shake"
					c["t"] = CRUMBLE_DELAY
			"shake":
				c["t"] -= delta
				(c["visual"] as Node3D).position.x = sin(c["t"] * 80.0) * 0.05
				if c["t"] <= 0.0:
					c["state"] = "gone"
					c["t"] = CRUMBLE_BACK
					(c["shape"] as CollisionShape3D).set_deferred("disabled", true)
					var v: Node3D = c["visual"]
					v.position.x = 0.0
					var tw := v.create_tween().set_parallel()
					tw.tween_property(v, "position:y", -3.0, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
					tw.tween_property(v, "scale", Vector3.ONE * 0.4, 0.5)
			"gone":
				c["t"] -= delta
				if c["t"] <= 0.0 and not (alive and _player_in_cell(feet, center)):
					_restore_crumble(c)
		body.position = center


func _restore_crumble(c: Dictionary) -> void:
	c["state"] = "idle"
	(c["shape"] as CollisionShape3D).set_deferred("disabled", false)
	var v: Node3D = c["visual"]
	v.position = Vector3.ZERO
	v.scale = Vector3.ONE * 0.01
	v.create_tween().tween_property(v, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _player_in_cell(feet: Vector3, center: Vector3) -> bool:
	return absf(feet.x - center.x) < 0.5 + Player.RADIUS and feet.y < center.y + 0.5 and feet.y + Player.HEIGHT > center.y - 0.5


func _update_hidden(p: Player, alive: bool, feet: Vector3) -> void:
	if not alive or p.velocity.y <= 0.0:
		return
	var head := feet.y + Player.HEIGHT
	for h in _hidden:
		if h["revealed"]:
			continue
		var center: Vector3 = h["center"]
		var bottom := center.y - 0.5
		if head >= bottom and _prev_head < bottom + 0.02 and absf(feet.x - center.x) < 0.5 + Player.RADIUS * 0.6:
			reveal_hidden(h)
			p.velocity.y = 0.0
			p.global_position.y = bottom - Player.HEIGHT - 0.02
			Input.vibrate_handheld(30)
			Sfx.play("hit", -6.0)
			break


func reveal_hidden(h: Dictionary) -> void:
	h["revealed"] = true
	(h["shape"] as CollisionShape3D).set_deferred("disabled", false)
	(h["ghost"] as Node3D).visible = false
	var v: Node3D = h["visual"]
	v.visible = true
	v.position.y = 0.25
	v.create_tween().tween_property(v, "position:y", 0.0, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_spikes(delta: float, alive: bool, feet: Vector3) -> void:
	for s in _spikes:
		var center: Vector3 = s["center"]
		match s["state"]:
			"armed":
				if alive and absf(feet.x - center.x) < s["half"] + SPIKE_RANGE \
						and feet.y > s["y"] - 0.6 and feet.y < s["y"] + 1.6:
					s["state"] = "delay"
					s["t"] = SPIKE_DELAY
			"delay":
				s["t"] -= delta
				if s["t"] <= 0.0:
					_set_spikes(s, true)
					s["state"] = "up"
					s["t"] = SPIKE_UP
			"up":
				s["t"] -= delta
				if s["t"] <= 0.0:
					_set_spikes(s, false)
					s["state"] = "rearm"
					s["t"] = SPIKE_REARM
			"rearm":
				s["t"] -= delta
				if s["t"] <= 0.0:
					s["state"] = "armed"


func _set_spikes(s: Dictionary, up: bool) -> void:
	(s["area"] as Area3D).collision_layer = TimeManager.bit(TimeManager.LAYER_HAZARD_SHARED) if up else 0
	for mi in s["meshes"]:
		var m: Node3D = mi
		m.visible = up
		if up:
			var base_y: float = m.get_meta("base_y", s["y"])
			m.position.y = base_y - 0.6
			m.create_tween().tween_property(m, "position:y", base_y, 0.06)
	for g in s["ghosts"]:
		(g as Node3D).visible = TimeManager.era == TimeManager.Era.PAST and not up


func _update_drops(delta: float, p: Player, alive: bool, feet: Vector3) -> void:
	for d in _drops:
		var body: AnimatableBody3D = d["body"]
		var bottom := body.position.y - 0.5
		var half: float = d["half"]
		var under: bool = alive and absf(feet.x - body.position.x) < half + Player.RADIUS \
			and feet.y < bottom and feet.y > bottom - DROP_RANGE
		if d["land"] == INF:
			d["land"] = _find_landing(body, half)
			if d["ghost"] == null and d["land"] < bottom:
				var h: float = bottom - d["land"]
				d["ghost"] = _ghost(Vector3(half * 2.0 - 0.1, h, 0.3), Vector3(body.position.x, d["land"] + h * 0.5, 0.0))
				_apply_era(TimeManager.era)
		match d["state"]:
			"hang":
				if under:
					d["state"] = "shake"
					d["t"] = DROP_SHAKE
			"shake":
				d["t"] -= delta
				(d["visual"] as Node3D).position.x = sin(d["t"] * 90.0) * 0.06
				if d["t"] <= 0.0:
					(d["visual"] as Node3D).position.x = 0.0
					d["state"] = "fall"
			"fall":
				d["vy"] = maxf(d["vy"] - DROP_GRAVITY * delta, -24.0)
				var ny: float = body.position.y + d["vy"] * delta
				if ny - 0.5 <= d["land"]:
					ny = d["land"] + 0.5
					d["state"] = "landed"
					if d["ghost"]:
						(d["ghost"] as Node3D).queue_free()
						d["ghost"] = null
					Input.vibrate_handheld(40)
					Sfx.play_at("press", body.position, 12.0)
				body.position.y = ny
				# Aplasta a Lía si está debajo
				if alive and absf(feet.x - body.position.x) < half + Player.RADIUS - 0.1 \
						and feet.y + Player.HEIGHT > ny - 0.5 and feet.y < ny - 0.5:
					p.die()


## Altura del suelo bajo el bloque (rayos en sus dos bordes y el centro).
func _find_landing(body: AnimatableBody3D, half: float) -> float:
	var best := -1000.0
	var space := get_world_3d().direct_space_state
	for dx in [-half + 0.2, 0.0, half - 0.2]:
		var from := body.position + Vector3(dx, -0.55, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -60, 0),
			TimeManager.bit(TimeManager.LAYER_SHARED), [body.get_rid()])
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			best = maxf(best, hit["position"].y)
	return best


func _update_fake_goal(alive: bool, feet: Vector3) -> void:
	if _fake_goal.is_empty() or _fake_goal["state"] != "wait" or not alive:
		return
	var pos: Vector3 = _fake_goal["pos"]
	if feet.distance_to(pos - Vector3(0, 0.5, 0)) > FAKE_GOAL_RANGE:
		return
	_fake_goal["state"] = "flying"
	var holder: Node3D = _fake_goal["holder"]
	var dest := level.goal_pos
	var mid := (pos + dest) * 0.5 + Vector3(0, 4.0, 0)
	var tw := holder.create_tween()
	tw.tween_property(holder, "position", mid, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(holder, "position", dest, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		holder.queue_free()
		_fake_goal["state"] = "gone"
		level.reveal_goal())


func fake_goal_state() -> String:
	return _fake_goal.get("state", "")


## Tras morir: los suelos vuelven y los pinchos se esconden. Los bloques escondidos
## descubiertos y los bloques caídos se quedan (son progreso).
func reset() -> void:
	for c in _crumbles:
		if c["state"] != "idle":
			(c["visual"] as Node3D).position = Vector3.ZERO
			_restore_crumble(c)
	for s in _spikes:
		_set_spikes(s, false)
		s["state"] = "armed"


# --- El Pasado delata las trampas ----------------------------------------

func _apply_era(era: int) -> void:
	var past := era == TimeManager.Era.PAST
	for c in _crumbles:
		(c["ghost"] as Node3D).visible = past
	for f in _fakes:
		(f["visual"] as Node3D).visible = not past
		(f["ghost"] as Node3D).visible = past
	for h in _hidden:
		(h["ghost"] as Node3D).visible = past and not h["revealed"]
	for s in _spikes:
		var down: bool = s["state"] != "up"
		for g in s["ghosts"]:
			(g as Node3D).visible = past and down
	for d in _drops:
		if d["ghost"]:
			(d["ghost"] as Node3D).visible = past
	if not _fake_goal.is_empty() and is_instance_valid(_fake_goal["holder"]):
		(_fake_goal["ghost"] as Node3D).visible = past
		level.set_goal_hint(past)
