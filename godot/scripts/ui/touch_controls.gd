extends Control
## Controles táctiles multitouch:
##  - Mitad izquierda: joystick dinámico (aparece donde pones el dedo).
##    En modo lateral solo importa el eje horizontal; en top-down, ambos.
##  - Derecha: botón SALTO (A) y botón TIEMPO (B).
##    En top-down: un solo botón de LUZ (mantener = halo del tiempo, toque = destello).
##  - Deslizar a la izquierda en la mitad derecha (fuera de los botones) y mantener = rebobinar.
##  - Arriba a la derecha: reiniciar y menú.
## Presionan las mismas acciones del InputMap que el teclado/mando.

const DEADZONE := 16.0
const STICK_MAX := 70.0
const REWIND_SWIPE := 60.0

var topdown := false

var _stick_index := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _swipe_index := -1
var _swipe_start := Vector2.ZERO
var _touch_action := {}   # índice de dedo -> acción
var _buttons: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var s := get_viewport_rect().size
	var r := s.y * 0.105
	_buttons = [
		{"action": "restart", "center": Vector2(s.x - 44, 44), "radius": 28.0, "icon": "restart"},
		{"action": "menu", "center": Vector2(s.x - 114, 44), "radius": 28.0, "icon": "menu"},
	]
	if topdown:
		_buttons.append({"action": "time", "center": Vector2(s.x - r * 1.6, s.y - r * 1.5), "radius": r * 1.1, "icon": "halo"})
	else:
		_buttons.append({"action": "jump", "center": Vector2(s.x - r * 1.5, s.y - r * 1.5), "radius": r, "icon": "jump"})
		_buttons.append({"action": "time", "center": Vector2(s.x - r * 3.9, s.y - r * 1.15), "radius": r * 0.85, "icon": "time"})
	queue_redraw()


func set_topdown(value: bool) -> void:
	topdown = value
	_layout()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position)
		else:
			_on_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _stick_index:
			_stick_pos = event.position
			_update_stick()
		elif event.index == _swipe_index and not topdown:
			if _swipe_start.x - event.position.x > REWIND_SWIPE and not _touch_action.has(event.index):
				Input.action_press("rewind")
				_touch_action[event.index] = "rewind"
				queue_redraw()


func _on_press(index: int, pos: Vector2) -> void:
	for b in _buttons:
		if pos.distance_to(b["center"]) < b["radius"] * 1.35:
			Input.action_press(b["action"])
			_touch_action[index] = b["action"]
			queue_redraw()
			return
	var half := get_viewport_rect().size.x * 0.5
	if pos.x < half and _stick_index == -1:
		_stick_index = index
		_stick_origin = pos
		_stick_pos = pos
		_update_stick()
	elif pos.x >= half and _swipe_index == -1:
		_swipe_index = index
		_swipe_start = pos


func _on_release(index: int) -> void:
	if index == _stick_index:
		_stick_index = -1
		for a in ["move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(a)
	if index == _swipe_index:
		_swipe_index = -1
	if _touch_action.has(index):
		Input.action_release(_touch_action[index])
		_touch_action.erase(index)
	queue_redraw()


func _update_stick() -> void:
	var d := _stick_pos - _stick_origin
	# El origen sigue al dedo para que invertir dirección sea inmediato
	if d.length() > STICK_MAX:
		_stick_origin = _stick_pos - d.normalized() * STICK_MAX
		d = d.normalized() * STICK_MAX
	_axis(d.x, "move_left", "move_right")
	if topdown:
		_axis(d.y, "move_up", "move_down")
	elif d.y > STICK_MAX * 0.5 and d.y > absf(d.x):
		Input.action_press("move_down")   # lateral: abajo claro (p. ej. plantar una semilla)
	else:
		Input.action_release("move_down")
	queue_redraw()


func _axis(v: float, neg: String, pos: String) -> void:
	if v > DEADZONE:
		Input.action_release(neg)
		Input.action_press(pos)
	elif v < -DEADZONE:
		Input.action_release(pos)
		Input.action_press(neg)
	else:
		Input.action_release(neg)
		Input.action_release(pos)


func _is_pressed(action: String) -> bool:
	return _touch_action.values().has(action)


func _draw() -> void:
	var s := get_viewport_rect().size
	var r := s.y * 0.105
	# Joystick
	var base := _stick_origin if _stick_index != -1 else Vector2(r * 3.0, s.y - r * 1.9)
	var knob := base
	if _stick_index != -1:
		var d := _stick_pos - base
		if not topdown:
			d.y = 0.0
		knob = base + d.limit_length(STICK_MAX)
	var a := 0.35 if _stick_index != -1 else 0.15
	draw_circle(base, STICK_MAX + 10, Color(1, 1, 1, a * 0.5))
	draw_circle(knob, r * 0.45, Color(1, 1, 1, a + 0.15))
	# Indicador de rebobinado
	if _is_pressed("rewind"):
		var c := Vector2(s.x * 0.75, s.y * 0.45)
		for i in 2:
			var o := Vector2(i * 40 - 20, 0)
			draw_colored_polygon(PackedVector2Array([c + o + Vector2(-20, 0), c + o + Vector2(20, -24), c + o + Vector2(20, 24)]), Color(1, 0.85, 0.55, 0.8))
	# Botones
	for b in _buttons:
		var c: Vector2 = b["center"]
		var br: float = b["radius"]
		var pressed := _is_pressed(b["action"])
		draw_circle(c, br, Color(1, 1, 1, 0.42 if pressed else 0.2))
		draw_arc(c, br, 0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
		var ic := Color(1, 1, 1, 0.9)
		match b["icon"]:
			"jump":
				var k := br * 0.4
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k), c + Vector2(k, k * 0.6), c + Vector2(-k, k * 0.6)]), ic)
			"time":
				var k := br * 0.38
				draw_colored_polygon(PackedVector2Array([c + Vector2(-k, -k), c + Vector2(k, -k), c]), ic)
				draw_colored_polygon(PackedVector2Array([c, c + Vector2(k, k), c + Vector2(-k, k)]), ic)
			"halo":
				draw_circle(c, br * 0.16, Color(1, 0.85, 0.45, 0.95))
				draw_arc(c, br * 0.36, 0, TAU, 32, Color(1, 0.85, 0.45, 0.9), 3.0)
				draw_arc(c, br * 0.56, 0, TAU, 32, Color(1, 0.85, 0.45, 0.5), 2.0)
			"lantern":
				var k := br * 0.4
				draw_rect(Rect2(c + Vector2(-k * 0.5, -k), Vector2(k, k * 1.6)), ic)
				draw_colored_polygon(PackedVector2Array([c + Vector2(k * 0.5, -k * 0.6), c + Vector2(k * 1.6, -k * 1.2), c + Vector2(k * 1.6, k * 0.8), c + Vector2(k * 0.5, k * 0.2)]), Color(1, 0.85, 0.4, 0.8))
			"restart":
				draw_arc(c, br * 0.45, 0.6, TAU - 0.3, 20, ic, 3.0)
			"menu":
				for i in 3:
					var y := (i - 1) * br * 0.32
					draw_line(c + Vector2(-br * 0.45, y), c + Vector2(br * 0.45, y), ic, 3.0)
