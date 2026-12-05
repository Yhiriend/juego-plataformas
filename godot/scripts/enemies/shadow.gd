class_name Shadow
extends CharacterBody3D
## Sombra: te persigue en la oscuridad y huye de la luz (linterna o faroles).
## Tocarla es morir.

const CHASE_SPEED := 1.9
const FLEE_SPEED := 2.6
const SIGHT := 9.0

var stage: Node   # topdown_stage: provee is_lit(pos) y near_lamp(pos)
var target: TopDownPlayer
var home := Vector3.ZERO

var _visual: Node3D
var _body_mat: StandardMaterial3D
var _t := 0.0
var _stun := 0.0
## Cooperativo, teléfono de la guía: la sombra solo repite la posición que le llega del
## teléfono que la simula, se ve tenue y no hace daño.
var puppet := false
var _puppet_pos := Vector3.ZERO
var _eye_mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = TimeManager.bit(TimeManager.LAYER_SHARED)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.4
	cs.shape = sh
	cs.position.y = 0.7
	add_child(cs)

	_visual = Node3D.new()
	_visual.position.y = 0.7
	add_child(_visual)
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	body.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.02, 0.0, 0.04, 0.9)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body.material_override = bm
	_body_mat = bm
	_visual.add_child(body)
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(1.0, 0.15, 0.1)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.1, 0.05) * 2.0
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sx in [-0.16, 0.16]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.07
		es.height = 0.14
		eye.mesh = es
		eye.position = Vector3(sx, 0.2, 0.42)
		eye.material_override = em
		_visual.add_child(eye)
	_eye_mat = em
	home = global_position
	_puppet_pos = global_position
	if puppet:
		bm.albedo_color = Color(0.35, 0.05, 0.12, 0.45)


func puppet_state(pos: Vector3, stunned: bool) -> void:
	_puppet_pos = pos
	_stun = 1.0 if stunned else 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	if puppet:
		if global_position.distance_to(_puppet_pos) > 3.0:
			global_position = _puppet_pos
		else:
			global_position = global_position.lerp(_puppet_pos, 1.0 - exp(-12.0 * delta))
		_visual.scale = Vector3.ONE * (0.6 if _stun > 0.0 else 1.0 + 0.06 * sin(_t * 6.0))
		return
	if target == null or target.is_dead():
		velocity = Vector3.ZERO
		return
	var to := target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	# Aturdida por el destello: quieta, translúcida e inofensiva
	if _stun > 0.0:
		_stun -= delta
		velocity = Vector3.ZERO
		_visual.scale = Vector3.ONE * 0.6
		_body_mat.albedo_color.a = 0.35 + 0.15 * sin(_t * 20.0)
		if _stun <= 0.0:
			_body_mat.albedo_color.a = 0.9
		return
	var lit: bool = stage.is_lit(global_position) or stage.near_lamp(global_position)
	if lit:
		velocity = -to.normalized() * FLEE_SPEED
		_visual.scale = Vector3.ONE * (0.75 + 0.08 * sin(_t * 40.0))
	elif dist < SIGHT:
		velocity = to.normalized() * CHASE_SPEED
		_visual.scale = Vector3.ONE * (1.0 + 0.06 * sin(_t * 6.0))
	else:
		velocity = Vector3.ZERO
	move_and_slide()
	position.y = 0.0
	if dist > 0.05:
		_visual.rotation.y = atan2(to.x, to.z)
	if dist < 0.75:
		target.die()


func stun(seconds: float) -> void:
	_stun = seconds


func reset() -> void:
	global_position = home
	velocity = Vector3.ZERO
	_stun = 0.0
	_body_mat.albedo_color.a = 0.9
