extends Node
## Sonido (autoload `Sfx`): efectos (tools/gen_sfx.py) y música (tools/gen_music.py).
## Dos buses, "Musica" y "Efectos", con su volumen guardado en user://ajustes.cfg.
##   Sfx.play("jump")                 suena siempre
##   Sfx.play_at("press", posición)   más flojo cuanto más lejos de Lía (y nada si está lejos)

const NAMES := ["jump", "land", "death", "gear", "checkpoint", "goal", "eco", "to_past", "to_present",
	"rec_start", "rec_stop", "plate", "door", "press", "lever", "flash", "lamp", "splash", "hit", "click"]
const VOICES := 10
const VOLUME := {"land": -8.0, "plate": -4.0, "click": -6.0, "door": -3.0, "jump": -4.0}

const SETTINGS := "user://ajustes.cfg"
const MUSIC := ["menu", "bosque", "puerto", "fabrica", "cueva", "jefe"]
const FADE := 0.8

var enabled := true
var listener: Node3D
var music_volume := 0.7    # 0..1
var sfx_volume := 0.9
var _music_streams := {}
var _music: Array[AudioStreamPlayer] = []   # dos, para el fundido cruzado
var _music_name := ""
var _music_i := 0
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {}   # nombre -> ms: evita que el mismo sonido se apile en el mismo instante


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Musica", "Efectos"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for n in MUSIC:
		var path := "res://assets/music/%s.wav" % n
		if ResourceLoader.exists(path):
			_music_streams[n] = load(path)
	for i in 2:
		var mp := AudioStreamPlayer.new()
		mp.bus = "Musica"
		add_child(mp)
		_music.append(mp)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		music_volume = float(cfg.get_value("sonido", "musica", music_volume))
		sfx_volume = float(cfg.get_value("sonido", "efectos", sfx_volume))
	_apply_volumes()
	for n in NAMES:
		var path := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Efectos"
		add_child(p)
		_players.append(p)
	# Clic en cualquier botón de la interfaz (menús, HUD, ventanas)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is BaseButton:
			(n as BaseButton).pressed.connect(func() -> void: play("click")))


func play(sound: String, volume_db := 0.0, pitch_var := 0.05) -> void:
	if not enabled or not _streams.has(sound):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sound, -1000)) < 40:
		return
	_last_play[sound] = now
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[sound]
	p.volume_db = volume_db + float(VOLUME.get(sound, 0.0))
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


## Sonido de algo del escenario: más flojo cuanto más lejos de Lía (`listener`, lo pone el
## stage), y nada si está a más de `max_dist`.
func play_at(sound: String, pos: Vector3, max_dist := 16.0) -> void:
	var d := 0.0
	if is_instance_valid(listener):
		d = listener.global_position.distance_to(pos)
	if d > max_dist:
		return
	play(sound, linear_to_db(lerpf(1.0, 0.2, d / max_dist)))


# --- Música ---------------------------------------------------------------------

## Pone la pista `track` (con fundido cruzado). Si ya suena, no hace nada; "" la apaga.
func music(track: String) -> void:
	if track == _music_name:
		return
	_music_name = track
	var old := _music[_music_i]
	if old.playing:
		var t := create_tween()
		t.tween_property(old, "volume_db", -40.0, FADE)
		t.tween_callback(old.stop)
	if track == "" or not _music_streams.has(track):
		return
	_music_i = 1 - _music_i
	var mp := _music[_music_i]
	mp.stream = _music_streams[track]
	mp.volume_db = -40.0
	mp.play()
	create_tween().tween_property(mp, "volume_db", 0.0, FADE)


func current_music() -> String:
	return _music_name


## Música según el stage: jefe, vista cenital (cueva; la fábrica con ecos), o el mundo.
func music_for_level(path: String, directives: Dictionary) -> String:
	var file := path.get_file()
	if directives.has("jefe"):
		return "jefe"
	if file.begins_with("taller"):
		return "menu"
	if directives.get("modo", "") == "topdown":
		return "fabrica" if directives.has("ecos") else "cueva"
	if file.begins_with("w2_"):
		return "puerto"
	if file.begins_with("w3_"):
		return "fabrica"
	return "bosque"


# --- Volumen --------------------------------------------------------------------

func set_volumes(music_v: float, sfx_v: float) -> void:
	music_volume = clampf(music_v, 0.0, 1.0)
	sfx_volume = clampf(sfx_v, 0.0, 1.0)
	_apply_volumes()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("sonido", "musica", music_volume)
	cfg.set_value("sonido", "efectos", sfx_volume)
	cfg.save(SETTINGS)


func _apply_volumes() -> void:
	for pair in [["Musica", music_volume], ["Efectos", sfx_volume]]:
		var i := AudioServer.get_bus_index(pair[0])
		var v: float = pair[1]
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))
