extends Node
## Cooperativo entre 2 teléfonos en la misma Wi-Fi (Fase 2).
##
## - Anfitrión (jugador 1, Lía del PRESENTE): abre la SALA (servidor ENet) y la anuncia por
##   broadcast UDP. Es autoritativo en el inicio, el reinicio y la meta del stage.
## - Invitada (jugador 2, Lía del PASADO): escribe el código de 4 dígitos. Busca el anuncio
##   por broadcast; si no llega (algunos Android lo filtran), deduce la IP del código.
##
## Código de sala = último octeto de la IP del anfitrión (3 dígitos) + 1 dígito al azar.
##
## La sala sobrevive a los cortes: si la invitada se desconecta, el anfitrión la espera
## (vuelve a anunciar la sala) y, al volver, le manda el stage actual y el estado para
## continuar (posición, engranajes, botones). Salir a propósito envía un "adiós" para
## distinguirlo de un corte; si el anfitrión sale, la sala se cierra.
##
## Todas las RPC pasan por este autoload (misma ruta /root/Net en ambos teléfonos), así no
## fallan si un teléfono todavía está cargando la escena. El stage se registra en `stage`.

signal hosted(code: String)
signal peer_joined            # anfitrión en el lobby: llegó la invitada
signal connected              # invitada: dentro de la sala, el anfitrión está en el lobby
signal failed(msg: String)
signal partner_lost(left_on_purpose: bool)   # anfitrión: la invitada se fue; la sala sigue
signal partner_back                          # anfitrión: la invitada volvió a un stage
signal connection_lost                       # invitada: se cortó (puede volver)
signal room_closed                           # invitada: el anfitrión cerró la sala
signal rejoin_failed(msg: String)

const PORT := 7777
const DISCOVERY_PORT := 7778
const MAGIC := "RELOJERO1"
const BROADCAST_EVERY := 0.5
const DISCOVERY_WAIT := 1.5
const CONNECT_TIMEOUT := 7.0
const STATE_RATE := 1.0 / 30.0
const SAVED_ROOM := "user://ultima_sala.cfg"
const SAVED_ROOM_MAX_AGE := 2 * 3600   # segundos

enum Role { NONE, HOST, CLIENT }

var role: int = Role.NONE
var code := ""
var local_ip := ""
var host_ip := ""             # invitada: IP de la sala (para volver)
var partner_ready := false    # hay compañera conectada y validada ahora mismo
var in_session := false       # invitada: ya entró alguna vez a esta sala
var lost := false             # invitada: conexión cortada, puede volver
var stage: Node = null        # stage activo (lo registra stage.gd)
var resume := {}              # invitada: estado para continuar al cargar el stage

var _udp: PacketPeerUDP
var _broadcast_t := 0.0
var _discovery_t := -1.0
var _connect_t := -1.0
var _join_code := ""
var _fallback_ip := ""
var _state_t := 0.0
var _partner_id := 0
var _bye := false
var _rejoining := false
var _in_goal := {}
var _lingering: Array = []    # [peer, segundos]: conexiones que terminan de enviar el adiós


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_coop() -> bool:
	return role != Role.NONE


func is_host() -> bool:
	return role == Role.HOST


## Época fija de este teléfono en el cooperativo.
func my_era() -> int:
	return TimeManager.Era.PAST if role == Role.CLIENT else TimeManager.Era.PRESENT


func partner_era() -> int:
	return TimeManager.Era.PRESENT if role == Role.CLIENT else TimeManager.Era.PAST


func partner_name() -> String:
	return "La Lía del %s" % TimeManager.era_name(partner_era()).capitalize()


# --- Anfitrión ----------------------------------------------------------------

func host() -> void:
	leave()
	local_ip = best_local_ip()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, 1)
	if err != OK:
		failed.emit("No se pudo abrir la partida (puerto %d ocupado)." % PORT)
		return
	multiplayer.multiplayer_peer = peer
	role = Role.HOST
	var octet := local_ip.get_slice(".", 3) if local_ip != "" else "1"
	code = "%03d%d" % [int(octet), randi() % 10]
	_start_broadcast()
	hosted.emit(code)


func _start_broadcast() -> void:
	if _udp:
		_udp.close()
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	_udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_broadcast_t = 0.0


func _on_peer_connected(id: int) -> void:
	_fast_timeout(id)
	if role == Role.HOST and partner_ready:
		# Ya hay compañera: rechaza a un tercero
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)


## Detecta un corte en ~3-6 s en lugar de ~30 s.
func _fast_timeout(id: int) -> void:
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp:
		var p := mp.get_peer(id)
		if p:
			p.set_timeout(32, 3000, 6000)


@rpc("any_peer", "reliable")
func _hello(their_code: String) -> void:
	if role != Role.HOST:
		return
	var id := multiplayer.get_remote_sender_id()
	if their_code != code or partner_ready:
		print("Net: rechazo a %d (código %s, ocupada %s)" % [id, their_code, partner_ready])
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)
		return
	print("Net: entra la compañera ", id)
	partner_ready = true
	_partner_id = id
	_bye = false
	if _udp:
		_udp.close()
		_udp = null
	# Si ya hay un stage en marcha, la invitada vuelve a él con el estado actual
	var path := ""
	var data := {}
	if stage and stage.has_method("resume_data"):
		path = Game.level_path
		data = stage.resume_data()
	_welcome.rpc_id(id, path, data)
	if path == "":
		peer_joined.emit()
	else:
		partner_back.emit()


@rpc("authority", "reliable")
func _welcome(path: String, data: Dictionary) -> void:
	partner_ready = true
	in_session = true
	lost = false
	_rejoining = false
	_connect_t = -1.0
	_save_room()
	if path == "":
		connected.emit()
		return
	if stage and Game.level_path == path and stage.has_method("on_rejoined"):
		stage.on_rejoined(data)   # sigue en el mismo stage: continúa donde estaba
	else:
		resume = data
		Game.goto_level(path)


# --- Invitada -----------------------------------------------------------------

func join(room_code: String) -> void:
	leave()
	if room_code.length() != 4 or not room_code.is_valid_int():
		failed.emit("El código tiene 4 dígitos.")
		return
	local_ip = best_local_ip()
	_find_room(room_code, _ip_from_code(room_code))


## Vuelve a la sala tras un corte (desde el stage o desde el lobby).
func rejoin() -> void:
	if code == "":
		var saved := saved_room()
		if saved.is_empty():
			rejoin_failed.emit("No hay ninguna sala a la que volver.")
			return
		code = saved["code"]
		host_ip = saved["ip"]
	var room := code
	local_ip = best_local_ip()
	var ip := host_ip if host_ip != "" else _ip_from_code(room)
	_close_peer()
	role = Role.CLIENT
	lost = true
	_rejoining = true
	_find_room(room, ip)


## Busca el anuncio de la sala por broadcast; si no llega, prueba `fallback_ip`.
func _find_room(room_code: String, fallback_ip: String) -> void:
	_join_code = room_code
	_fallback_ip = fallback_ip
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	if _udp.bind(DISCOVERY_PORT) != OK:
		_udp = null   # sin escucha: se usa directamente la IP de respaldo
		_connect_to(fallback_ip)
		return
	_discovery_t = DISCOVERY_WAIT


func _ip_from_code(room_code: String) -> String:
	var octet := int(room_code.substr(0, 3))
	if local_ip == "":
		return "127.0.0.1"
	var p := local_ip.split(".")
	return "%s.%s.%s.%d" % [p[0], p[1], p[2], octet]


func _connect_to(ip: String) -> void:
	_discovery_t = -1.0
	if _udp:
		_udp.close()
		_udp = null
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, PORT)
	if err != OK:
		_connect_failed("No se pudo conectar a %s." % ip)
		return
	multiplayer.multiplayer_peer = peer
	role = Role.CLIENT
	code = _join_code
	host_ip = ip
	_connect_t = CONNECT_TIMEOUT


func _on_connected_to_server() -> void:
	_fast_timeout(1)
	_hello.rpc_id(1, code)


func _on_connection_failed() -> void:
	_connect_failed("No se encontró la partida. Revisa el código y que ambos estén en la misma Wi-Fi.")


func _connect_failed(msg: String) -> void:
	if _rejoining:
		# La sala no responde: sigue "perdida" para poder reintentar
		_close_peer()
		_rejoining = false
		rejoin_failed.emit("La sala no responde. ¿Sigue abierta en el otro teléfono?")
	else:
		leave()
		failed.emit(msg)


func _on_server_disconnected() -> void:
	print("Net: desconectada de la sala (adiós: %s)" % _bye)
	if not partner_ready:
		_connect_failed("La partida rechazó el código.")
		return
	partner_ready = false
	_close_peer()
	if _bye:
		_forget_room()
		_reset()
		room_closed.emit()
	else:
		lost = true
		connection_lost.emit()


func _on_peer_disconnected(id: int) -> void:
	if role != Role.HOST or id != _partner_id:
		return
	print("Net: se fue la compañera %d (adiós: %s)" % [id, _bye])
	partner_ready = false
	_partner_id = 0
	_in_goal.erase(id)
	_start_broadcast()   # la sala sigue abierta: vuelve a anunciarse
	var on_purpose := _bye
	_bye = false
	partner_lost.emit(on_purpose)


## Aviso de salida voluntaria (para distinguirla de un corte).
@rpc("any_peer", "reliable")
func _goodbye() -> void:
	_bye = true


## Sale de la sala a propósito y vuelve al modo solo. Si es el anfitrión, la cierra.
func leave() -> void:
	if partner_ready:
		# El adiós tiene que llegar antes de cortar: la conexión vieja sigue enviando
		# un momento por su cuenta y se desconecta cuando se vacía la cola.
		_goodbye.rpc()
		var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if mp:
			var target := _partner_id if role == Role.HOST else 1
			var p := mp.get_peer(target)
			if p:
				p.peer_disconnect_later()
			_lingering.append([mp, 1.5])
			multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if role == Role.CLIENT:
		_forget_room()
	_close_peer()
	_reset()


## Invitada sin conexión que se va al menú: no hay a quién despedirse y se conserva la
## sala guardada, así el lobby le ofrece volver.
func abandon() -> void:
	_close_peer()
	_reset()


func _close_peer() -> void:
	if _udp:
		_udp.close()
		_udp = null
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_discovery_t = -1.0
	_connect_t = -1.0


func _reset() -> void:
	role = Role.NONE
	partner_ready = false
	in_session = false
	lost = false
	code = ""
	host_ip = ""
	_partner_id = 0
	_bye = false
	_rejoining = false
	_in_goal.clear()
	resume = {}


# --- Sala guardada (para volver tras cerrar la app o ir al menú por un corte) ---

func _save_room() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sala", "code", code)
	cfg.set_value("sala", "ip", host_ip)
	cfg.set_value("sala", "time", int(Time.get_unix_time_from_system()))
	cfg.save(SAVED_ROOM)


func _forget_room() -> void:
	if FileAccess.file_exists(SAVED_ROOM):
		DirAccess.remove_absolute(SAVED_ROOM)


## {code, ip} de la última sala a la que entró la invitada, si es reciente.
func saved_room() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVED_ROOM) != OK:
		return {}
	var age := int(Time.get_unix_time_from_system()) - int(cfg.get_value("sala", "time", 0))
	if age > SAVED_ROOM_MAX_AGE:
		return {}
	return {"code": str(cfg.get_value("sala", "code", "")), "ip": str(cfg.get_value("sala", "ip", ""))}


func _process(delta: float) -> void:
	for i in range(_lingering.size() - 1, -1, -1):
		var l: Array = _lingering[i]
		l[1] -= delta
		(l[0] as ENetMultiplayerPeer).poll()
		if l[1] <= 0.0:
			(l[0] as ENetMultiplayerPeer).close()
			_lingering.remove_at(i)
	# Anfitrión: anuncia la sala mientras espera
	if role == Role.HOST and not partner_ready and _udp:
		_broadcast_t -= delta
		if _broadcast_t <= 0.0:
			_broadcast_t = BROADCAST_EVERY
			_udp.put_packet(("%s|%s|%d" % [MAGIC, code, PORT]).to_utf8_buffer())
	# Invitada: escucha anuncios con su código
	if _discovery_t >= 0.0 and _udp:
		while _udp.get_available_packet_count() > 0:
			var msg := _udp.get_packet().get_string_from_utf8()
			var ip := _udp.get_packet_ip()
			var parts := msg.split("|")
			if parts.size() >= 2 and parts[0] == MAGIC and parts[1] == _join_code:
				print("Net: sala encontrada por broadcast en ", ip)
				_connect_to(ip)
				return
		_discovery_t -= delta
		if _discovery_t < 0.0:
			print("Net: sin broadcast; pruebo ", _fallback_ip)
			_connect_to(_fallback_ip)
	# Tiempo límite de conexión
	if _connect_t >= 0.0:
		_connect_t -= delta
		if _connect_t < 0.0:
			_connect_failed("No se encontró la partida. Revisa el código y que ambos estén en la misma Wi-Fi.")


## IPv4 privada más probable de la Wi-Fi (prefiere 192.168.x.x).
static func best_local_ip() -> String:
	var best := ""
	var best_score := 0
	for ip: String in IP.get_local_addresses():
		if ip.count(".") != 3 or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		var score := 1
		if ip.begins_with("192.168."):
			score = 4
		elif ip.begins_with("10."):
			score = 3
		elif ip.begins_with("172."):
			var second := int(ip.get_slice(".", 1))
			score = 2 if second >= 16 and second <= 31 else 1
		if score > best_score:
			best_score = score
			best = ip
	return best


# --- Partida --------------------------------------------------------------------

## El anfitrión lanza (o reinicia) un stage en ambos teléfonos.
func start_level(path: String) -> void:
	if role == Role.HOST:
		_start.rpc(path)


@rpc("authority", "call_local", "reliable")
func _start(path: String) -> void:
	_in_goal.clear()
	resume = {}
	Game.goto_level(path)


## Tras completar el stage: el anfitrión lanza el siguiente (@coop_siguiente) o repite.
func request_continue() -> void:
	if role == Role.HOST:
		_continue_host()
	elif partner_ready:
		_ask_continue.rpc_id(1)


@rpc("any_peer", "reliable")
func _ask_continue() -> void:
	if role == Role.HOST:
		_continue_host()


func _continue_host() -> void:
	var next := ""
	if stage and stage.has_method("next_coop_level"):
		next = stage.next_coop_level()
	start_level(next if next != "" else Game.level_path)


## Cualquiera puede pedir reiniciar; el anfitrión lo ordena a las dos.
func request_restart() -> void:
	if role == Role.HOST:
		_start.rpc(Game.level_path)
	elif partner_ready:
		_ask_restart.rpc_id(1)


@rpc("any_peer", "reliable")
func _ask_restart() -> void:
	if role == Role.HOST:
		_start.rpc(Game.level_path)


## Envía el estado de la Lía local (limitado a ~30 Hz). `extra`: dato propio del stage
## (en el stage de sombra, el radio del halo).
func send_state(delta: float, pos: Vector3, facing: float, flags: int, extra := 0.0) -> void:
	if not partner_ready:
		return
	_state_t -= delta
	if _state_t > 0.0:
		return
	_state_t = STATE_RATE
	_state.rpc(pos, facing, flags, extra)


@rpc("any_peer", "unreliable_ordered")
func _state(pos: Vector3, facing: float, flags: int, extra: float) -> void:
	if stage and stage.has_method("on_partner_state"):
		stage.on_partner_state(pos, facing, flags, extra)


## Stage de sombra: quien lleva el farol simula las sombras y envía sus posiciones.
func send_shadows(positions: PackedVector3Array, stunned: int) -> void:
	if partner_ready:
		_shadows.rpc(positions, stunned)


@rpc("any_peer", "unreliable_ordered")
func _shadows(positions: PackedVector3Array, stunned: int) -> void:
	if stage and stage.has_method("on_partner_shadows"):
		stage.on_partner_shadows(positions, stunned)


## Stage de sombra: la guía encendió un farol en el Pasado (también alumbra en el Presente).
func send_lamp(index: int) -> void:
	if partner_ready:
		_lamp.rpc(index)


@rpc("any_peer", "reliable")
func _lamp(index: int) -> void:
	if stage and stage.has_method("on_partner_lamp"):
		stage.on_partner_lamp(index)


## Causalidad: la Lía del Pasado plantó una semilla (en el Presente crece un árbol).
func send_seed(index: int) -> void:
	if partner_ready:
		_seed.rpc(index)


@rpc("any_peer", "reliable")
func _seed(index: int) -> void:
	if stage and stage.has_method("on_partner_seed"):
		stage.on_partner_seed(index)


## Causalidad: la Lía del Pasado empujó una caja (en el Presente está donde la dejó).
func send_crate(index: int, pos: Vector3) -> void:
	if partner_ready:
		_crate.rpc(index, pos)


@rpc("any_peer", "reliable")
func _crate(index: int, pos: Vector3) -> void:
	if stage and stage.has_method("on_partner_crate"):
		stage.on_partner_crate(index, pos)


## Palanca movida (se queda puesta en los dos teléfonos).
func send_lever(ch: int, on: bool) -> void:
	if partner_ready:
		_lever.rpc(ch, on)


@rpc("any_peer", "reliable")
func _lever(ch: int, on: bool) -> void:
	if stage and stage.has_method("on_partner_lever"):
		stage.on_partner_lever(ch, on)


func send_plates(mask: int) -> void:
	if partner_ready:
		_plates.rpc(mask)


@rpc("any_peer", "reliable")
func _plates(mask: int) -> void:
	if stage and stage.has_method("on_partner_plates"):
		stage.on_partner_plates(mask)


func send_gear(index: int) -> void:
	if partner_ready:
		_gear.rpc(index)


@rpc("any_peer", "reliable")
func _gear(index: int) -> void:
	if stage and stage.has_method("on_partner_gear"):
		stage.on_partner_gear(index)


## Eco grabado por la Lía local: la compañera lo reproduce en su teléfono (pisa botones
## y sirve de plataforma a las dos).
func send_echo(frames: Array) -> void:
	if partner_ready:
		_echo.rpc(pack_frames(frames))


@rpc("any_peer", "reliable")
func _echo(packed: Dictionary) -> void:
	if stage and stage.has_method("on_partner_echo"):
		stage.on_partner_echo(unpack_frames(packed))


static func pack_frames(frames: Array) -> Dictionary:
	var pos := PackedVector3Array()
	var facing := PackedFloat32Array()
	for f in frames:
		pos.append(f["pos"])
		facing.append(f["facing"])
	return {"pos": pos, "facing": facing}


static func unpack_frames(packed: Dictionary) -> Array:
	var out := []
	var pos: PackedVector3Array = packed.get("pos", PackedVector3Array())
	var facing: PackedFloat32Array = packed.get("facing", PackedFloat32Array())
	for i in mini(pos.size(), facing.size()):
		out.append({"pos": pos[i], "facing": facing[i]})
	return out


func send_ping(pos: Vector3) -> void:
	if partner_ready:
		_ping.rpc(pos)


@rpc("any_peer", "reliable")
func _ping(pos: Vector3) -> void:
	if stage and stage.has_method("on_partner_ping"):
		stage.on_partner_ping(pos)


## La Lía local entró (o salió) de la meta. El anfitrión termina cuando están las dos.
func send_goal(inside: bool) -> void:
	if role == Role.HOST:
		_goal_state(1, inside)
	elif partner_ready:
		_goal.rpc_id(1, inside)


@rpc("any_peer", "reliable")
func _goal(inside: bool) -> void:
	_goal_state(multiplayer.get_remote_sender_id(), inside)


func _goal_state(id: int, inside: bool) -> void:
	_in_goal[id] = inside
	var count := 0
	for k in _in_goal:
		if _in_goal[k]:
			count += 1
	if count >= 2 and partner_ready:
		_in_goal.clear()
		_finish.rpc()


@rpc("authority", "call_local", "reliable")
func _finish() -> void:
	if stage and stage.has_method("on_coop_finished"):
		stage.on_coop_finished()
