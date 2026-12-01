extends Node
## Authoritative Online Multiplayer & Friends Presence Manager for MOTO LIFE.
## Supports direct Godot ENetMultiplayerPeer LAN host/client rooms AND
## Direct Cloud Firestore Multiplayer Relay (non-LAN cross-device rooms,
## friend invites, bet pots, and 3D race telemetry).

signal connection_state_changed(status_text: String, connected: bool)
signal roster_changed
signal lobby_list_updated(rooms: Array)
signal match_launch_requested(match_cfg: Dictionary)
signal map_load_progress(loaded_count: int, total_count: int, waiting_names: Array)
signal match_countdown_started
signal official_results_received(results: Dictionary)
signal network_error(message: String)
signal friends_presence_updated(presence_map: Dictionary)
signal room_invite_received(invite: Dictionary)
signal room_invite_status(info: Dictionary)

const DEFAULT_ENET_PORT: int = 7777
const MAX_ENET_PEERS: int = 4
const CLOUD_WSS_PRESET_URL: String = "wss://ais-pre-lef5yvdvogwhifpikjmkz2-31543915213.asia-east1.run.app/ws/multiplayer"

enum TransportMode { NONE = 0, ENET = 1, CLOUD_WS = 2, CLOUD_FS = 3 }

var transport_mode: TransportMode = TransportMode.NONE
var is_online_match: bool = false
var is_host: bool = false
var room_code: String = ""
var cloud_room_id: String = ""
var active_mode_id: String = "DRAG_1V1" # DRAG_1V1, DRAG_ROOM, MOTOCROSS, CIRCUIT_GP
var active_board_key: String = "DRAG_402"
var selected_distance_m: int = 402
var selected_layout_index: int = 0
var selected_laps: int = 3
var selected_bet_mc: int = 0
var selected_payout_mode: String = "TOP_3" # WINNER_ALL, TOP_2, TOP_3, TOP_4
var active_match_bet_mc: int = 0
var active_match_pot_mc: int = 0
var active_match_payout_mode: String = "TOP_3"
var active_match_player_count: int = 0
var active_match_payout_claimed: bool = false
var cloud_ws_url: String = CLOUD_WSS_PRESET_URL

# peer_id (or uid key for Cloud) -> {id, uid, playerId, riderTag, bikeId, config, mcBalance, ready, progressM, speedKmh, rpm, lap, pos, yaw, finishTimeS, trapSpeedKmh, reactionTimeS, falseStart, rank, purseMc}
var peers: Dictionary = {}
var public_rooms: Array = []
var cloud_room_state: Dictionary = {}
var friends_presence: Dictionary = {} # friendUid -> {uid, status, roomId, roomCode, mode, trackLabel}

var _enet_peer: ENetMultiplayerPeer = null
var _ws_peer: WebSocketPeer = null
var _ws_connected: bool = false
var _last_telemetry_sent_ms: int = 0
var _watched_friend_uids: Array[String] = []
var _pending_ws_packet: Dictionary = {}

# Direct Cloud Firestore Relay runtime state
var _fs_poll_accum: float = 0.0
var _fs_poll_busy: bool = false
var _fs_invite_poll_accum: float = 0.0
var _fs_invite_poll_busy: bool = false
var _fs_telemetry_busy: bool = false
var _last_fs_telemetry_ms: int = 0
var _fs_finish_grace_start_ms: int = 0
var _fs_official_emitted: bool = false
var _fs_start_requested: bool = false
var _seen_invite_ids: Array[String] = []
var _countdown_started: bool = false
var _map_load_notified: bool = false
var _map_wait_start_ms: int = 0
var _enet_countdown_sent: bool = false
var _fs_countdown_promote_busy: bool = false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_enet_peer_connected)
	multiplayer.peer_disconnected.connect(_on_enet_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_enet_connected_to_server)
	multiplayer.connection_failed.connect(_on_enet_connection_failed)
	multiplayer.server_disconnected.connect(_on_enet_server_disconnected)
	AccountManager.account_changed.connect(identify_cloud_rider)
	GarageManager.active_bike_changed.connect(func(_id: String) -> void: identify_cloud_rider())


func is_cloud_transport() -> bool:
	return transport_mode == TransportMode.CLOUD_WS or transport_mode == TransportMode.CLOUD_FS


func _process(delta: float) -> void:
	# 1. Optional WebSocket Relay polling (never disrupts CLOUD_FS or ENet)
	if _ws_peer != null:
		_ws_peer.poll()
		var state := _ws_peer.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			if not _ws_connected:
				_ws_connected = true
				connection_state_changed.emit("Connected to MOTO LIFE Cloud Relay", true)
				identify_cloud_rider()
				if not _watched_friend_uids.is_empty():
					_ws_send("friends:watch", {"friendUids": _watched_friend_uids})
				if not _pending_ws_packet.is_empty():
					var cmd := _pending_ws_packet.duplicate(true)
					_pending_ws_packet.clear()
					_ws_send(str(cmd.get("type", "")), cmd.get("payload", {}))
			while _ws_peer.get_available_packet_count() > 0:
				var raw := _ws_peer.get_packet().get_string_from_utf8()
				_handle_ws_packet(raw)
		elif state == WebSocketPeer.STATE_CLOSED:
			if _ws_connected or transport_mode == TransportMode.CLOUD_WS:
				_ws_connected = false
				if transport_mode == TransportMode.CLOUD_WS:
					is_online_match = false
					transport_mode = TransportMode.NONE
					room_code = ""
					cloud_room_id = ""
					peers.clear()
					cloud_room_state.clear()
					roster_changed.emit()
				friends_presence.clear()
				friends_presence_updated.emit(friends_presence)
				if FirebaseClient.has_cloud_session():
					connection_state_changed.emit("Cloud Online Ready (Google Firestore Relay)", true)
				else:
					connection_state_changed.emit("Sign in with Google for Cloud Online", false)
			_ws_peer = null
			_pending_ws_packet.clear()

	# 2. Direct Cloud Firestore Room Polling (works across any phone/PC network)
	if transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		var r_status := str(cloud_room_state.get("status", "OPEN"))
		var poll_interval := 0.16 if (r_status == "COUNTDOWN" or r_status == "RACING") else 0.85
		_fs_poll_accum += delta
		if _fs_poll_accum >= poll_interval and not _fs_poll_busy:
			_fs_poll_accum = 0.0
			_poll_cloud_fs_room()

	# 3. Incoming Cloud Room Invites Polling when signed in & idle in garage
	if FirebaseClient.has_cloud_session() and transport_mode != TransportMode.CLOUD_WS and not is_online_match:
		_fs_invite_poll_accum += delta
		if _fs_invite_poll_accum >= 5.0 and not _fs_invite_poll_busy:
			_fs_invite_poll_accum = 0.0
			_poll_cloud_fs_invites()

	# 4. Synchronized Map-Load Wait Safety Timeout (host promotes after 12s if a peer stalled)
	if is_online_match and not _countdown_started and _map_wait_start_ms > 0:
		if Time.get_ticks_msec() - _map_wait_start_ms >= 12000:
			if transport_mode == TransportMode.ENET and is_host:
				_trigger_enet_countdown_if_ready(true)
			elif transport_mode == TransportMode.CLOUD_FS and is_host and cloud_room_id != "" and str(cloud_room_state.get("status", "")) == "COUNTDOWN" and not _fs_countdown_promote_busy:
				_promote_cloud_fs_countdown_to_racing()


# ------------------------------------------------------------------------------
# ENet Authoritative Host / Client
# ------------------------------------------------------------------------------
func host_enet_room(
	mode_id: String,
	dist_m: int,
	layout_idx: int,
	laps: int,
	bet_mc: int = 0,
	payout_mode: String = "TOP_3",
	port: int = DEFAULT_ENET_PORT
) -> Dictionary:
	var clean_bet := clampi(bet_mc, 0, 100000)
	if clean_bet > 0 and GarageManager.local_mc_balance < clean_bet:
		return {"ok": false, "reason": "Insufficient MOTO CASH to host a %d MC bet room." % clean_bet}
	disconnect_all()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_ENET_PEERS)
	if err != OK:
		return {"ok": false, "reason": "Failed to bind ENet server on port %d (code %d)." % [port, err]}

	_enet_peer = peer
	multiplayer.multiplayer_peer = peer
	transport_mode = TransportMode.ENET
	is_online_match = true
	is_host = true
	active_mode_id = mode_id
	selected_distance_m = dist_m
	selected_layout_index = layout_idx
	selected_laps = laps
	selected_bet_mc = clean_bet
	selected_payout_mode = _sanitize_payout_mode(payout_mode)
	active_board_key = _resolve_board_key(mode_id, dist_m, layout_idx)
	room_code = _generate_room_code()

	peers.clear()
	peers["1"] = _build_local_rider_payload("1", false)
	connection_state_changed.emit("Hosting ENet Room %s on port %d" % [room_code, port], true)
	roster_changed.emit()
	return {"ok": true, "room_code": room_code, "port": port}


func join_enet_room(ip: String, port: int = DEFAULT_ENET_PORT) -> Dictionary:
	disconnect_all()
	var clean_ip := ip.strip_edges()
	if clean_ip == "":
		clean_ip = "127.0.0.1"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_ip, port)
	if err != OK:
		return {"ok": false, "reason": "Unable to reach ENet host %s:%d (code %d)." % [clean_ip, port, err]}

	_enet_peer = peer
	multiplayer.multiplayer_peer = peer
	transport_mode = TransportMode.ENET
	is_online_match = true
	is_host = false
	peers.clear()
	connection_state_changed.emit("Connecting to %s:%d..." % [clean_ip, port], false)
	return {"ok": true}


func enet_toggle_ready(is_ready: bool) -> void:
	if transport_mode != TransportMode.ENET or multiplayer.multiplayer_peer == null:
		return
	if is_ready and selected_bet_mc > 0 and GarageManager.local_mc_balance < selected_bet_mc:
		network_error.emit("Need %d MC to bet in this room (balance: %d MC)." % [selected_bet_mc, GarageManager.local_mc_balance])
		return
	rpc_set_ready.rpc_id(1, is_ready, GarageManager.active_bike_id, GarageManager.get_active_config(), GarageManager.local_mc_balance)


func enet_update_room_settings(
	mode_id: String,
	dist_m: int,
	layout_idx: int,
	laps: int,
	bet_mc: int = 0,
	payout_mode: String = "TOP_3"
) -> void:
	if transport_mode != TransportMode.ENET or not is_host:
		return
	var clean_bet := clampi(bet_mc, 0, 100000)
	var clean_payout := _sanitize_payout_mode(payout_mode)
	var stakes_or_mode_changed := (clean_bet != selected_bet_mc) or (mode_id != active_mode_id) or (clean_payout != selected_payout_mode)
	active_mode_id = mode_id
	selected_distance_m = dist_m
	selected_layout_index = layout_idx
	selected_laps = laps
	selected_bet_mc = clean_bet
	selected_payout_mode = clean_payout
	active_board_key = _resolve_board_key(mode_id, dist_m, layout_idx)
	if stakes_or_mode_changed:
		for k in peers.keys():
			var p: Dictionary = peers[k]
			p["ready"] = false
			peers[k] = p
		rpc_sync_roster.rpc(peers)
	rpc_sync_room_settings.rpc(_build_enet_room_cfg())


func _build_enet_room_cfg() -> Dictionary:
	var p_count := maxi(1, peers.size())
	return {
		"mode_id": active_mode_id,
		"distance_m": selected_distance_m,
		"layout_idx": selected_layout_index,
		"laps": selected_laps,
		"bet_mc": selected_bet_mc,
		"payout_mode": selected_payout_mode,
		"player_count": p_count,
		"pot_mc": selected_bet_mc * p_count,
		"board_key": active_board_key,
		"room_code": room_code,
	}


func start_enet_match() -> void:
	if transport_mode != TransportMode.ENET or not is_host:
		return
	if selected_bet_mc > 0:
		for k in peers.keys():
			var p_chk: Dictionary = peers[k]
			if int(p_chk.get("mcBalance", 0)) < selected_bet_mc:
				network_error.emit("%s does not have enough MC (%d MC required)." % [str(p_chk.get("riderTag", "A rider")), selected_bet_mc])
				return
	for k in peers.keys():
		var p: Dictionary = peers[k]
		p["mapLoaded"] = false
		p["progressM"] = 0.0
		p["finishTimeS"] = -1.0
		p["falseStart"] = false
		p["rank"] = 0
		p["purseMc"] = 0
		peers[k] = p
	_countdown_started = false
	_map_load_notified = false
	_enet_countdown_sent = false
	_map_wait_start_ms = Time.get_ticks_msec()
	rpc_sync_roster.rpc(peers)
	rpc_start_match.rpc(_build_enet_room_cfg())


func _on_enet_peer_connected(peer_id: int) -> void:
	if is_host:
		connection_state_changed.emit("Peer #%d joined room %s" % [peer_id, room_code], true)


func _on_enet_peer_disconnected(peer_id: int) -> void:
	peers.erase(str(peer_id))
	if is_host:
		rpc_sync_roster.rpc(peers)
		if is_online_match and not _countdown_started and _map_wait_start_ms > 0:
			_trigger_enet_countdown_if_ready(false)
	roster_changed.emit()


func _on_enet_connected_to_server() -> void:
	var my_id := str(multiplayer.get_unique_id())
	connection_state_changed.emit("Connected to ENet Host as Peer #%s" % my_id, true)
	rpc_register_rider.rpc_id(1, _build_local_rider_payload(my_id, false))


func _on_enet_connection_failed() -> void:
	disconnect_all()
	network_error.emit("ENet connection failed. Verify host IP and port.")


func _on_enet_server_disconnected() -> void:
	disconnect_all()
	network_error.emit("Host closed the multiplayer session.")


@rpc("any_peer", "call_local", "reliable")
func rpc_register_rider(info: Dictionary) -> void:
	if not is_host:
		return
	var sender_id := str(multiplayer.get_remote_sender_id())
	if sender_id == "0":
		sender_id = "1"
	info["id"] = sender_id
	peers[sender_id] = info
	if sender_id != "1":
		rpc_sync_room_settings.rpc_id(int(sender_id), _build_enet_room_cfg())
	rpc_sync_roster.rpc(peers)
	roster_changed.emit()


@rpc("any_peer", "call_local", "reliable")
func rpc_set_ready(is_ready: bool, bike_id: String, bike_cfg: Dictionary, mc_bal: int = 0) -> void:
	if not is_host:
		return
	var sender_id := str(multiplayer.get_remote_sender_id())
	if sender_id == "0":
		sender_id = "1"
	if not peers.has(sender_id):
		return
	var p: Dictionary = peers[sender_id]
	p["mcBalance"] = mc_bal
	if is_ready and selected_bet_mc > 0 and mc_bal < selected_bet_mc:
		p["ready"] = false
		peers[sender_id] = p
		rpc_sync_roster.rpc(peers)
		if sender_id != "1":
			rpc_room_error.rpc_id(int(sender_id), "Need %d MC to bet in this room (balance: %d MC)." % [selected_bet_mc, mc_bal])
		else:
			network_error.emit("Need %d MC to bet in this room (balance: %d MC)." % [selected_bet_mc, mc_bal])
		return
	p["ready"] = is_ready
	if bike_id != "":
		p["bikeId"] = bike_id
	if not bike_cfg.is_empty():
		p["config"] = bike_cfg
	peers[sender_id] = p
	rpc_sync_roster.rpc(peers)
	roster_changed.emit()

	if peers.size() >= 2:
		var all_ready := true
		for k in peers.keys():
			if not bool((peers[k] as Dictionary).get("ready", false)):
				all_ready = false
				break
		if all_ready:
			start_enet_match()


@rpc("authority", "call_local", "reliable")
func rpc_room_error(msg: String) -> void:
	network_error.emit(msg)


@rpc("authority", "call_local", "reliable")
func rpc_sync_room_settings(match_cfg: Dictionary) -> void:
	active_mode_id = str(match_cfg.get("mode_id", active_mode_id))
	selected_distance_m = int(match_cfg.get("distance_m", selected_distance_m))
	selected_layout_index = int(match_cfg.get("layout_idx", selected_layout_index))
	selected_laps = int(match_cfg.get("laps", selected_laps))
	selected_bet_mc = maxi(0, int(match_cfg.get("bet_mc", selected_bet_mc)))
	selected_payout_mode = _sanitize_payout_mode(str(match_cfg.get("payout_mode", selected_payout_mode)))
	active_board_key = str(match_cfg.get("board_key", active_board_key))
	room_code = str(match_cfg.get("room_code", room_code))
	roster_changed.emit()


@rpc("authority", "call_local", "reliable")
func rpc_sync_roster(roster: Dictionary) -> void:
	peers = roster.duplicate(true)
	roster_changed.emit()
	if is_online_match and not _countdown_started and _map_wait_start_ms > 0:
		_emit_map_load_progress()


@rpc("authority", "call_local", "reliable")
func rpc_start_match(match_cfg: Dictionary) -> void:
	active_mode_id = str(match_cfg.get("mode_id", "DRAG_1V1"))
	selected_distance_m = int(match_cfg.get("distance_m", 402))
	selected_layout_index = int(match_cfg.get("layout_idx", 0))
	selected_laps = int(match_cfg.get("laps", 3))
	selected_bet_mc = maxi(0, int(match_cfg.get("bet_mc", 0)))
	selected_payout_mode = _sanitize_payout_mode(str(match_cfg.get("payout_mode", "TOP_3")))
	active_board_key = str(match_cfg.get("board_key", "DRAG_402"))
	room_code = str(match_cfg.get("room_code", room_code))
	is_online_match = true
	_countdown_started = false
	_map_load_notified = false
	_enet_countdown_sent = false
	_map_wait_start_ms = Time.get_ticks_msec()
	_begin_active_match_pot(
		selected_bet_mc,
		selected_payout_mode,
		int(match_cfg.get("player_count", maxi(1, peers.size())))
	)
	match_launch_requested.emit(match_cfg)


@rpc("any_peer", "call_local", "reliable")
func rpc_notify_map_loaded() -> void:
	if not is_host:
		return
	var sender_id := str(multiplayer.get_remote_sender_id())
	if sender_id == "0":
		sender_id = "1"
	if peers.has(sender_id):
		var p: Dictionary = peers[sender_id]
		p["mapLoaded"] = true
		peers[sender_id] = p
	rpc_sync_roster.rpc(peers)
	_emit_map_load_progress()
	_trigger_enet_countdown_if_ready(false)


func _trigger_enet_countdown_if_ready(force: bool) -> void:
	if not is_host or _countdown_started or _enet_countdown_sent:
		return
	if not force:
		if peers.is_empty():
			return
		for k in peers.keys():
			if not bool((peers[k] as Dictionary).get("mapLoaded", false)):
				return
	_enet_countdown_sent = true
	rpc_begin_synchronized_countdown.rpc()


@rpc("authority", "call_local", "reliable")
func rpc_begin_synchronized_countdown() -> void:
	if _countdown_started:
		return
	_countdown_started = true
	match_countdown_started.emit()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_send_telemetry(pos: Vector3, yaw: float, speed_kmh: float, rpm: float, progress_m: float, lap: int) -> void:
	var sender_id := str(multiplayer.get_remote_sender_id())
	if not peers.has(sender_id):
		return
	var old_p: Dictionary = peers[sender_id]
	var now_ms := Time.get_ticks_msec()
	var old_rx := int(old_p.get("lastRxMsec", 0))
	var old_pos: Vector3 = old_p.get("pos", Vector3.ZERO) as Vector3
	var old_yaw := float(old_p.get("yaw", yaw))
	var old_spd := float(old_p.get("speedKmh", 0.0))
	var p: Dictionary = old_p
	if old_rx > 0:
		var dt := clampf(float(now_ms - old_rx) / 1000.0, 0.02, 1.0)
		p["vel"] = (pos - old_pos) / dt
		p["yawRate"] = clampf(angle_difference(old_yaw, yaw) / dt, -3.5, 3.5)
		p["brakeActive"] = (speed_kmh < old_spd - 2.5)
	else:
		var spd_mps := speed_kmh / 3.6
		p["vel"] = Vector3(-sin(yaw), 0.0, -cos(yaw)) * spd_mps
		p["yawRate"] = 0.0
		p["brakeActive"] = false
	p["lastRxMsec"] = now_ms
	p["pos"] = pos
	p["yaw"] = yaw
	p["speedKmh"] = speed_kmh
	p["rpm"] = rpm
	p["progressM"] = progress_m
	p["lap"] = lap
	peers[sender_id] = p


@rpc("any_peer", "call_local", "reliable")
func rpc_report_finish(et_s: float, trap_kmh: float, reaction_s: float, false_start: bool) -> void:
	if not is_host:
		return
	var sender_id := str(multiplayer.get_remote_sender_id())
	if sender_id == "0":
		sender_id = "1"
	if not peers.has(sender_id):
		return
	var p: Dictionary = peers[sender_id]
	p["falseStart"] = false_start
	p["finishTimeS"] = -1.0 if false_start else clampf(et_s, 4.0, 900.0)
	p["trapSpeedKmh"] = clampf(trap_kmh, 0.0, 280.0)
	p["reactionTimeS"] = clampf(reaction_s, 0.0, 10.0)
	peers[sender_id] = p

	var finishers: Array = []
	var dq_count := 0
	for key in peers.keys():
		var item: Dictionary = peers[key]
		if bool(item.get("falseStart", false)):
			dq_count += 1
			peers[key]["rank"] = peers.size()
			peers[key]["purseMc"] = 0
		elif float(item.get("finishTimeS", -1.0)) > 0.0:
			finishers.append(item)
	finishers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["finishTimeS"]) < float(b["finishTimeS"])
	)
	var eligible_count := maxi(finishers.size(), maxi(1, maxi(active_match_player_count, peers.size()) - dq_count))
	for i in range(finishers.size()):
		var f_item: Dictionary = finishers[i]
		var fid := str(f_item["id"])
		var rnk := i + 1
		peers[fid]["rank"] = rnk
		if active_match_bet_mc > 0 and active_match_pot_mc > 0:
			peers[fid]["purseMc"] = get_payout_for_rank(rnk, active_match_pot_mc, eligible_count, active_match_payout_mode)
		else:
			peers[fid]["purseMc"] = 0
	rpc_official_results.rpc(peers)


@rpc("authority", "call_local", "reliable")
func rpc_official_results(roster: Dictionary) -> void:
	peers = roster.duplicate(true)
	roster_changed.emit()
	official_results_received.emit({"peers": peers.duplicate(true)})


# ------------------------------------------------------------------------------
# Direct Cloud Firestore Multiplayer Relay (Primary Cloud Online Path)
# ------------------------------------------------------------------------------
func is_cloud_ws_open() -> bool:
	return _ws_peer != null and _ws_peer.get_ready_state() == WebSocketPeer.STATE_OPEN


func ensure_cloud_connected(url: String = "") -> Dictionary:
	var target := url.strip_edges()
	if target != "" and target != cloud_ws_url and not FirebaseClient.has_cloud_session():
		return connect_cloud_relay(target)
	if transport_mode == TransportMode.ENET and is_online_match:
		return {"ok": false, "reason": "Disconnect ENet LAN room before opening Cloud Online."}
	if FirebaseClient.has_cloud_session():
		if transport_mode == TransportMode.CLOUD_FS and room_code != "":
			connection_state_changed.emit("Cloud Room %s Active (Google Firestore Relay)" % room_code, true)
		else:
			connection_state_changed.emit("Cloud Online Ready (Google Firestore Relay)", true)
		refresh_cloud_rooms()
		return {"ok": true}
	connection_state_changed.emit("Sign in with Google to use Cloud Online Multiplayer", false)
	return {"ok": false, "reason": "Sign in with Google first to use Cloud Online Multiplayer."}


func connect_cloud_relay(url: String = "") -> Dictionary:
	if _enet_peer != null:
		_enet_peer.close()
		_enet_peer = null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	if _ws_peer != null:
		_ws_peer.close()
		_ws_peer = null
	_ws_connected = false
	_pending_ws_packet.clear()

	var target := url.strip_edges()
	if target != "":
		cloud_ws_url = target
	_ws_peer = WebSocketPeer.new()
	var err := _ws_peer.connect_to_url(cloud_ws_url)
	if err != OK:
		_ws_peer = null
		if FirebaseClient.has_cloud_session():
			connection_state_changed.emit("Cloud Online Ready (Google Firestore Relay)", true)
			return {"ok": true}
		return {"ok": false, "reason": "Could not open WebSocket to %s (err %d)." % [cloud_ws_url, err]}
	is_online_match = false
	transport_mode = TransportMode.NONE
	connection_state_changed.emit("Connecting to WSS Relay...", false)
	return {"ok": true}


func identify_cloud_rider() -> void:
	if not is_cloud_ws_open():
		return
	_ws_send("auth:identify", {
		"uid": AccountManager.uid if AccountManager.uid != "" else AccountManager.player_id,
		"playerId": AccountManager.player_id,
		"riderTag": AccountManager.rider_tag,
		"bikeId": GarageManager.active_bike_id,
		"clientType": "godot",
	})


func watch_friends(uids: Array) -> void:
	_watched_friend_uids.clear()
	for raw in uids:
		var u := str(raw).strip_edges()
		if u != "" and not _watched_friend_uids.has(u):
			_watched_friend_uids.append(u)
	if is_cloud_ws_open():
		_ws_send("friends:watch", {"friendUids": _watched_friend_uids})


func refresh_cloud_rooms() -> void:
	if FirebaseClient.has_cloud_session():
		FirebaseClient.fs_list_public_rooms(func(res: Dictionary) -> void:
			if bool(res.get("ok", false)):
				public_rooms = res.get("rooms", [])
				lobby_list_updated.emit(public_rooms)
		)
	if is_cloud_ws_open():
		_ws_send("lobby:list", {})


func send_room_invite(target_uid: String) -> void:
	if not is_cloud_transport() or room_code == "":
		network_error.emit("Open or join a Cloud room first before inviting a friend.")
		return
	if transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		var trk_label := _format_track_label(active_mode_id, selected_distance_m, selected_layout_index)
		FirebaseClient.fs_send_room_invite(target_uid, cloud_room_id, room_code, trk_label, active_mode_id, selected_bet_mc, func(res: Dictionary) -> void:
			var ok := bool(res.get("ok", false))
			room_invite_status.emit({"delivered": ok, "roomCode": room_code, "error": str(res.get("error", ""))})
		)
	elif is_cloud_ws_open():
		_ws_send("room:invite", {"targetUid": target_uid})


func accept_room_invite(invite: Dictionary) -> void:
	var inv_id := str(invite.get("inviteId", "")).strip_edges()
	var code := str(invite.get("roomCode", "")).strip_edges().to_upper()
	var rid := str(invite.get("roomId", "")).strip_edges()
	if inv_id != "" and FirebaseClient.has_cloud_session():
		FirebaseClient.fs_respond_room_invite(inv_id, true, func(_r: Dictionary) -> void: pass)
	if rid != "":
		cloud_join_room_id(rid)
	elif code != "":
		cloud_join_code(code)


func decline_room_invite(invite: Dictionary) -> void:
	var inv_id := str(invite.get("inviteId", "")).strip_edges()
	if inv_id != "" and FirebaseClient.has_cloud_session():
		FirebaseClient.fs_respond_room_invite(inv_id, false, func(_r: Dictionary) -> void: pass)


func cloud_quick_match(mode_id: String, dist_m: int, layout_idx: int, laps: int, bet_mc: int = 0, payout_mode: String = "TOP_3") -> void:
	if not FirebaseClient.has_cloud_session():
		network_error.emit("Sign in with Google first to use Cloud Quick Match.")
		return
	var clean_bet := clampi(bet_mc, 0, 100000)
	if clean_bet > 0 and GarageManager.local_mc_balance < clean_bet:
		network_error.emit("Need %d MC for this bet amount (balance: %d MC)." % [clean_bet, GarageManager.local_mc_balance])
		return
	connection_state_changed.emit("Searching Cloud Online rooms...", false)
	FirebaseClient.fs_list_public_rooms(func(res: Dictionary) -> void:
		if bool(res.get("ok", false)):
			var candidates: Array = res.get("rooms", [])
			for item in candidates:
				if typeof(item) != TYPE_DICTIONARY:
					continue
				var rm: Dictionary = item
				var r_bet := int(rm.get("betAmountMc", 0))
				if str(rm.get("status", "")) == "OPEN" \
					and str(rm.get("mode", "")) == mode_id \
					and str(rm.get("hostUid", "")) != AccountManager.uid \
					and int(rm.get("playerCount", 1)) < int(rm.get("maxPlayers", 4)) \
					and r_bet <= GarageManager.local_mc_balance:
					cloud_join_room_id(str(rm.get("roomId", "")))
					return
		cloud_create_room(mode_id, dist_m, layout_idx, laps, false, clean_bet, payout_mode)
	)


func cloud_create_room(mode_id: String, dist_m: int, layout_idx: int, laps: int, is_private: bool, bet_mc: int = 0, payout_mode: String = "TOP_3") -> void:
	if not FirebaseClient.has_cloud_session():
		network_error.emit("Sign in with Google first to create a Cloud Online room.")
		return
	var clean_bet := clampi(bet_mc, 0, 100000)
	if clean_bet > 0 and GarageManager.local_mc_balance < clean_bet:
		network_error.emit("Insufficient MOTO CASH to host a %d MC bet room." % clean_bet)
		return
	if transport_mode == TransportMode.ENET:
		disconnect_all()
	elif transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		FirebaseClient.fs_leave_cloud_room(cloud_room_id, is_host, func(_r: Dictionary) -> void: pass)

	var new_code := _generate_room_code()
	var new_room_id := "rm_%s" % new_code
	var clean_payout := _sanitize_payout_mode(payout_mode)
	var board_key := _resolve_board_key(mode_id, dist_m, layout_idx)
	var track_label := _format_track_label(mode_id, dist_m, layout_idx)
	var max_p := 2 if mode_id == "DRAG_1V1" else 4
	var safe_tag := FirebaseClient.sanitize_rider_tag(AccountManager.rider_tag)
	var clean_laps := clampi(laps, 1, 25)
	var clean_dist := clampi(dist_m, 0, 50000)

	var room_fields := {
		"roomId": new_room_id,
		"roomCode": new_code,
		"hostUid": AccountManager.uid,
		"hostPlayerId": AccountManager.player_id,
		"hostRiderTag": safe_tag,
		"mode": mode_id,
		"boardKey": board_key,
		"trackLabel": track_label,
		"distanceM": clean_dist,
		"laps": clean_laps,
		"isPrivate": is_private,
		"maxPlayers": max_p,
		"playerCount": 1,
		"betAmountMc": clean_bet,
		"payoutMode": clean_payout,
		"status": "OPEN",
		"enetHost": "",
		"enetPort": 0,
	}
	var player_fields := _build_fs_player_fields(new_room_id, false)

	connection_state_changed.emit("Creating Cloud Room %s..." % new_code, false)
	FirebaseClient.fs_create_cloud_room(new_room_id, room_fields, player_fields, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			var err_msg := str(res.get("error", "Could not create Cloud room."))
			network_error.emit(err_msg)
			return
		transport_mode = TransportMode.CLOUD_FS
		is_online_match = true
		is_host = true
		cloud_room_id = new_room_id
		room_code = new_code
		active_mode_id = mode_id
		active_board_key = board_key
		selected_distance_m = clean_dist
		selected_layout_index = layout_idx
		selected_laps = clean_laps
		selected_bet_mc = clean_bet
		selected_payout_mode = clean_payout
		cloud_room_state = room_fields.duplicate(true)
		_fs_official_emitted = false
		_fs_finish_grace_start_ms = 0
		_fs_start_requested = false
		_fs_poll_accum = 0.0

		peers.clear()
		peers[AccountManager.uid] = _fs_player_to_peer_dict(player_fields)
		connection_state_changed.emit("Hosting Cloud Room %s (%s)" % [room_code, track_label], true)
		roster_changed.emit()
		refresh_cloud_rooms()
	)


func cloud_update_room_settings(mode_id: String, dist_m: int, layout_idx: int, laps: int, bet_mc: int, payout_mode: String) -> void:
	if not is_host:
		return
	var clean_bet := clampi(bet_mc, 0, 100000)
	var clean_payout := _sanitize_payout_mode(payout_mode)
	var clean_laps := clampi(laps, 1, 25)
	var clean_dist := clampi(dist_m, 0, 50000)
	var board_key := _resolve_board_key(mode_id, dist_m, layout_idx)
	var track_label := _format_track_label(mode_id, dist_m, layout_idx)
	var max_p := 2 if mode_id == "DRAG_1V1" else 4

	active_mode_id = mode_id
	selected_distance_m = clean_dist
	selected_layout_index = layout_idx
	selected_laps = clean_laps
	selected_bet_mc = clean_bet
	selected_payout_mode = clean_payout
	active_board_key = board_key

	if transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		var fields := {
			"mode": mode_id,
			"boardKey": board_key,
			"trackLabel": track_label,
			"distanceM": clean_dist,
			"laps": clean_laps,
			"maxPlayers": maxi(max_p, peers.size()),
			"betAmountMc": clean_bet,
			"payoutMode": clean_payout,
		}
		var paths := ["mode", "boardKey", "trackLabel", "distanceM", "laps", "maxPlayers", "betAmountMc", "payoutMode"]
		FirebaseClient.fs_update_cloud_room(cloud_room_id, fields, paths, func(res: Dictionary) -> void:
			if bool(res.get("ok", false)):
				_poll_cloud_fs_room()
		)
	elif transport_mode == TransportMode.CLOUD_WS and is_cloud_ws_open():
		_ws_send("room:update_settings", {
			"mode": mode_id,
			"boardKey": active_board_key,
			"distanceM": dist_m,
			"laps": laps,
			"betAmountMc": selected_bet_mc,
			"payoutMode": selected_payout_mode,
		})


func cloud_join_code(code: String) -> void:
	var clean := code.strip_edges().to_upper()
	if clean == "":
		network_error.emit("Enter a 6-character Room Code first.")
		return
	if not FirebaseClient.has_cloud_session():
		network_error.emit("Sign in with Google first to join Cloud Online rooms.")
		return
	connection_state_changed.emit("Looking up Cloud Room %s..." % clean, false)
	FirebaseClient.fs_find_room_by_code(clean, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)) or typeof(res.get("room")) != TYPE_DICTIONARY:
			network_error.emit(str(res.get("error", "Room code %s not found." % clean)))
			return
		var rm: Dictionary = res["room"]
		cloud_join_room_id(str(rm.get("roomId", "")))
	)


func cloud_join_room_id(room_id: String) -> void:
	var clean := room_id.strip_edges()
	if clean == "":
		return
	if not FirebaseClient.has_cloud_session():
		network_error.emit("Sign in with Google first to join Cloud Online rooms.")
		return
	if transport_mode == TransportMode.ENET:
		disconnect_all()
	elif transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "" and cloud_room_id != clean:
		FirebaseClient.fs_leave_cloud_room(cloud_room_id, is_host, func(_r: Dictionary) -> void: pass)

	connection_state_changed.emit("Joining Cloud Room...", false)
	FirebaseClient.fs_get_room_bundle(clean, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			network_error.emit(str(res.get("error", "Could not load Cloud room.")))
			return
		var rm: Dictionary = res.get("room", {})
		var plist: Array = res.get("players", [])
		var st := str(rm.get("status", "OPEN"))
		if st != "OPEN":
			network_error.emit("Room %s is already %s." % [str(rm.get("roomCode", clean)), st])
			return
		var r_bet := int(rm.get("betAmountMc", 0))
		if r_bet > 0 and GarageManager.local_mc_balance < r_bet:
			network_error.emit("Need %d MC to join this bet room (balance: %d MC)." % [r_bet, GarageManager.local_mc_balance])
			return
		var already_in := false
		for p_raw in plist:
			if typeof(p_raw) == TYPE_DICTIONARY and str((p_raw as Dictionary).get("uid", "")) == AccountManager.uid:
				already_in = true
				break
		if not already_in and plist.size() >= int(rm.get("maxPlayers", 4)):
			network_error.emit("Cloud Room %s is full." % str(rm.get("roomCode", "")))
			return

		var p_fields := _build_fs_player_fields(clean, false)
		FirebaseClient.fs_join_cloud_room(clean, p_fields, already_in, func(j_res: Dictionary) -> void:
			if not bool(j_res.get("ok", false)):
				network_error.emit("Failed to join room: %s" % str(j_res.get("error", "Unknown error")))
				return
			transport_mode = TransportMode.CLOUD_FS
			is_online_match = true
			cloud_room_id = clean
			cloud_room_state.clear()
			_fs_official_emitted = false
			_fs_finish_grace_start_ms = 0
			_fs_start_requested = false
			_fs_poll_accum = 0.0
			connection_state_changed.emit("Joined Cloud Room %s!" % str(rm.get("roomCode", "")), true)
			_poll_cloud_fs_room()
		)
	)


func leave_cloud_room() -> void:
	if transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		FirebaseClient.fs_leave_cloud_room(cloud_room_id, is_host, func(_r: Dictionary) -> void:
			refresh_cloud_rooms()
		)
	elif is_cloud_ws_open() and room_code != "":
		_ws_send("room:leave", {})
	if is_cloud_transport():
		transport_mode = TransportMode.NONE
	is_online_match = false
	is_host = false
	room_code = ""
	cloud_room_id = ""
	_fs_official_emitted = false
	_fs_finish_grace_start_ms = 0
	_fs_start_requested = false
	peers.clear()
	cloud_room_state.clear()
	if FirebaseClient.has_cloud_session():
		connection_state_changed.emit("Cloud Online Ready (Google Firestore Relay)", true)
	roster_changed.emit()


func cloud_toggle_ready(is_ready: bool) -> void:
	if is_ready and selected_bet_mc > 0 and GarageManager.local_mc_balance < selected_bet_mc:
		network_error.emit("Need %d MC to bet in this room (balance: %d MC)." % [selected_bet_mc, GarageManager.local_mc_balance])
		return
	if transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		var my_uid := AccountManager.uid
		var cfg := GarageManager.get_active_config()
		var p_hex := _clean_hex(str(cfg.get("primary_hex", "d92626")), "d92626")
		var a_hex := _clean_hex(str(cfg.get("accent_hex", "1d4ed8")), "1d4ed8")
		var r_hex := _clean_hex(str(cfg.get("rim_hex", "1f2937")), "1f2937")
		var liv := clampi(int(cfg.get("livery", 0)), 0, 32)
		if peers.has(my_uid):
			peers[my_uid]["ready"] = is_ready
			peers[my_uid]["bikeId"] = GarageManager.active_bike_id
			peers[my_uid]["config"] = cfg
			peers[my_uid]["mcBalance"] = GarageManager.local_mc_balance
			roster_changed.emit()
		var fields := {
			"riderTag": FirebaseClient.sanitize_rider_tag(AccountManager.rider_tag),
			"bikeId": GarageManager.active_bike_id,
			"primaryHex": p_hex,
			"accentHex": a_hex,
			"rimHex": r_hex,
			"livery": liv,
			"mcBalance": clampi(GarageManager.local_mc_balance, 0, 100000000),
			"ready": is_ready,
			"mapLoaded": false,
			"progressM": 0.0,
			"finishTimeS": 0.0,
			"falseStart": false,
			"lap": 1,
		}
		var paths := ["riderTag", "bikeId", "primaryHex", "accentHex", "rimHex", "livery", "mcBalance", "ready", "mapLoaded", "progressM", "finishTimeS", "falseStart", "lap"]
		FirebaseClient.fs_update_room_player(cloud_room_id, fields, paths, func(_res: Dictionary) -> void:
			_poll_cloud_fs_room()
		)
	elif is_cloud_ws_open():
		_ws_send("room:ready", {"ready": is_ready, "bikeId": GarageManager.active_bike_id, "mcBalance": GarageManager.local_mc_balance})


func cloud_start_race() -> void:
	if selected_bet_mc > 0:
		if GarageManager.local_mc_balance < selected_bet_mc:
			network_error.emit("Need %d MC to start this bet match." % selected_bet_mc)
			return
		for k in peers.keys():
			var p_chk: Dictionary = peers[k]
			if int(p_chk.get("mcBalance", 0)) < selected_bet_mc:
				network_error.emit("%s does not have enough MC (%d MC required)." % [str(p_chk.get("riderTag", "A rider")), selected_bet_mc])
				return
	if transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		if not is_host or _fs_start_requested:
			return
		_fs_start_requested = true
		var p_cnt := clampi(peers.size(), 1, int(cloud_room_state.get("maxPlayers", 4)))
		FirebaseClient.fs_update_cloud_room(
			cloud_room_id,
			{"status": "COUNTDOWN", "playerCount": p_cnt},
			["status", "playerCount"],
			func(res: Dictionary) -> void:
				if not bool(res.get("ok", false)):
					_fs_start_requested = false
					network_error.emit("Could not start Cloud race: %s" % str(res.get("error", "")))
					return
				_poll_cloud_fs_room()
		)
	elif is_cloud_ws_open():
		_ws_send("room:start", {})


func _poll_cloud_fs_room() -> void:
	if cloud_room_id == "" or _fs_poll_busy:
		return
	_fs_poll_busy = true
	var target_rid := cloud_room_id
	FirebaseClient.fs_get_room_bundle(target_rid, func(res: Dictionary) -> void:
		_fs_poll_busy = false
		if transport_mode != TransportMode.CLOUD_FS or cloud_room_id != target_rid:
			return
		if not bool(res.get("ok", false)):
			var code := int(res.get("code", 0))
			if code == 404:
				leave_cloud_room()
				network_error.emit("Cloud room was closed by the host.")
			return
		_apply_cloud_fs_bundle(res.get("room", {}), res.get("players", []))
	)


func _apply_cloud_fs_bundle(rm: Dictionary, plist: Array) -> void:
	var prev_status := str(cloud_room_state.get("status", "OPEN"))
	var next_status := str(rm.get("status", "OPEN"))
	if next_status == "CLOSED":
		leave_cloud_room()
		network_error.emit("Host closed the Cloud room.")
		return

	cloud_room_state = rm.duplicate(true)
	room_code = str(rm.get("roomCode", room_code))
	active_mode_id = str(rm.get("mode", active_mode_id))
	active_board_key = str(rm.get("boardKey", active_board_key))
	selected_distance_m = int(rm.get("distanceM", selected_distance_m))
	selected_laps = int(rm.get("laps", selected_laps))
	selected_bet_mc = maxi(0, int(rm.get("betAmountMc", selected_bet_mc)))
	selected_payout_mode = _sanitize_payout_mode(str(rm.get("payoutMode", selected_payout_mode)))
	selected_layout_index = 1 if (active_board_key == "MX_CORDILLERA" or active_board_key == "GP_BATANGAS") else 0
	is_host = (str(rm.get("hostUid", "")) == AccountManager.uid)

	var next_peers: Dictionary = {}
	var now_ms := Time.get_ticks_msec()
	var my_uid := AccountManager.uid
	for raw_p in plist:
		if typeof(raw_p) != TYPE_DICTIONARY:
			continue
		var p_dict := _fs_player_to_peer_dict(raw_p as Dictionary)
		var p_uid := str(p_dict.get("uid", ""))
		if p_uid != "":
			if peers.has(p_uid):
				var old_p: Dictionary = peers[p_uid]
				p_dict["rank"] = int(old_p.get("rank", 0))
				p_dict["purseMc"] = int(old_p.get("purseMc", 0))
				if p_uid == my_uid and (bool(old_p.get("falseStart", false)) or float(old_p.get("finishTimeS", -1.0)) > 0.0) and not bool(p_dict.get("falseStart", false)) and float(p_dict.get("finishTimeS", -1.0)) < 0.0:
					p_dict["falseStart"] = old_p.get("falseStart", false)
					p_dict["finishTimeS"] = old_p.get("finishTimeS", -1.0)
					p_dict["trapSpeedKmh"] = old_p.get("trapSpeedKmh", 0.0)
					p_dict["reactionTimeS"] = old_p.get("reactionTimeS", 0.0)
				if p_uid != my_uid and next_status == "RACING":
					var old_prog := float(old_p.get("progressM", 0.0))
					var new_prog := float(p_dict.get("progressM", 0.0))
					var old_lap := int(old_p.get("lap", 1))
					var new_lap := int(p_dict.get("lap", 1))
					var old_rx := int(old_p.get("lastRxMsec", 0))
					var old_pos: Vector3 = old_p.get("pos", Vector3.ZERO) as Vector3
					var new_pos: Vector3 = p_dict.get("pos", Vector3.ZERO) as Vector3
					var old_yaw := float(old_p.get("yaw", 0.0))
					var new_yaw := float(p_dict.get("yaw", 0.0))
					var old_spd := float(old_p.get("speedKmh", 0.0))
					var new_spd := float(p_dict.get("speedKmh", 0.0))
					var stale_or_backwards := (prev_status == "RACING") and (
						new_lap < old_lap
						or (new_lap == old_lap and new_prog + 1.5 < old_prog and float(p_dict.get("finishTimeS", -1.0)) < 0.0)
					)
					if stale_or_backwards:
						p_dict["progressM"] = old_prog
						p_dict["lap"] = old_lap
						p_dict["pos"] = old_pos
						p_dict["yaw"] = old_yaw
						p_dict["speedKmh"] = old_spd
						p_dict["lastRxMsec"] = old_rx
						p_dict["vel"] = old_p.get("vel", Vector3.ZERO)
						p_dict["yawRate"] = float(old_p.get("yawRate", 0.0))
						p_dict["brakeActive"] = bool(old_p.get("brakeActive", false))
					else:
						var upd_changed := (str(p_dict.get("updatedAt", "")) != "" and str(p_dict.get("updatedAt", "")) != str(old_p.get("updatedAt", "")))
						var val_changed := upd_changed or (new_pos.distance_to(old_pos) > 0.02) or (absf(new_prog - old_prog) > 0.02) or (absf(new_spd - old_spd) > 0.5)
						if val_changed:
							if old_rx > 0 and prev_status == "RACING":
								var dt := clampf(float(now_ms - old_rx) / 1000.0, 0.05, 1.5)
								var raw_vel := (new_pos - old_pos) / dt
								if raw_vel.length() > 85.0:
									raw_vel = raw_vel.normalized() * (new_spd / 3.6)
								p_dict["vel"] = raw_vel
								p_dict["yawRate"] = clampf(angle_difference(old_yaw, new_yaw) / dt, -2.5, 2.5)
								p_dict["brakeActive"] = (new_spd < old_spd - 3.5)
							else:
								var spd_mps := new_spd / 3.6
								p_dict["vel"] = Vector3(-sin(new_yaw), 0.0, -cos(new_yaw)) * spd_mps
								p_dict["yawRate"] = 0.0
								p_dict["brakeActive"] = false
							p_dict["lastRxMsec"] = now_ms
						else:
							# Identical Firestore snapshot: preserve lastRxMsec & velocity so dead-reckoning continues smoothly!
							p_dict["lastRxMsec"] = old_rx if old_rx > 0 else now_ms
							p_dict["vel"] = old_p.get("vel", Vector3.ZERO)
							p_dict["yawRate"] = float(old_p.get("yawRate", 0.0))
							p_dict["brakeActive"] = bool(old_p.get("brakeActive", false))
				elif next_status != "RACING":
					p_dict["lastRxMsec"] = 0
					p_dict["vel"] = Vector3.ZERO
					p_dict["yawRate"] = 0.0
					p_dict["brakeActive"] = false
			next_peers[p_uid] = p_dict
	peers = next_peers

	# Host keeps room playerCount synced with subcollection size
	if is_host and next_status == "OPEN" and peers.size() >= 1 and peers.size() != int(rm.get("playerCount", 1)):
		var clamped_cnt := clampi(peers.size(), 1, int(rm.get("maxPlayers", 4)))
		FirebaseClient.fs_update_cloud_room(cloud_room_id, {"playerCount": clamped_cnt}, ["playerCount"], func(_r: Dictionary) -> void: pass)

	# Host auto-start when >= 2 riders are in room and all are READY
	if is_host and next_status == "OPEN" and not _fs_start_requested and peers.size() >= 2:
		var all_ready := true
		for k in peers.keys():
			if not bool((peers[k] as Dictionary).get("ready", false)):
				all_ready = false
				break
		if all_ready:
			cloud_start_race()

	# Transition OPEN -> COUNTDOWN/RACING launches the 3D race on all devices
	if prev_status == "OPEN" and (next_status == "COUNTDOWN" or next_status == "RACING"):
		_fs_official_emitted = false
		_fs_finish_grace_start_ms = 0
		_countdown_started = false
		_map_load_notified = false
		_fs_countdown_promote_busy = false
		_map_wait_start_ms = Time.get_ticks_msec()
		_begin_active_match_pot(selected_bet_mc, selected_payout_mode, maxi(1, peers.size()))
		match_launch_requested.emit({
			"mode_id": active_mode_id,
			"distance_m": selected_distance_m,
			"layout_idx": selected_layout_index,
			"laps": selected_laps,
			"bet_mc": selected_bet_mc,
			"payout_mode": selected_payout_mode,
			"board_key": active_board_key,
			"room_code": room_code,
		})

	# Wait for all peers to load the 3D map before promoting COUNTDOWN -> RACING
	if next_status == "COUNTDOWN":
		_emit_map_load_progress()
		if is_host and not _fs_countdown_promote_busy:
			var all_loaded := not peers.is_empty()
			for k in peers.keys():
				if not bool((peers[k] as Dictionary).get("mapLoaded", false)):
					all_loaded = false
					break
			var wait_timed_out := (_map_wait_start_ms > 0 and (Time.get_ticks_msec() - _map_wait_start_ms) >= 12000)
			if all_loaded or wait_timed_out:
				_promote_cloud_fs_countdown_to_racing()

	if next_status == "RACING" and not _countdown_started:
		_countdown_started = true
		match_countdown_started.emit()

	# Check finish settlement in RACING / FINISHED
	if next_status == "RACING" or next_status == "FINISHED":
		_recompute_cloud_fs_ranks_and_purses(next_status)

	roster_changed.emit()


func _promote_cloud_fs_countdown_to_racing() -> void:
	if transport_mode != TransportMode.CLOUD_FS or cloud_room_id == "" or _fs_countdown_promote_busy:
		return
	_fs_countdown_promote_busy = true
	FirebaseClient.fs_update_cloud_room(
		cloud_room_id,
		{"status": "RACING"},
		["status"],
		func(res: Dictionary) -> void:
			_fs_countdown_promote_busy = false
			if bool(res.get("ok", false)):
				_poll_cloud_fs_room()
	)


func _recompute_cloud_fs_ranks_and_purses(room_status: String) -> void:
	if peers.is_empty():
		return
	var settled_count := 0
	var finishers: Array = []
	var dq_count := 0
	for k in peers.keys():
		var item: Dictionary = peers[k]
		if bool(item.get("falseStart", false)):
			settled_count += 1
			dq_count += 1
		elif float(item.get("finishTimeS", -1.0)) > 0.0:
			settled_count += 1
			finishers.append(item)

	var all_settled := (settled_count >= peers.size())
	var grace_elapsed := (_fs_finish_grace_start_ms > 0 and (Time.get_ticks_msec() - _fs_finish_grace_start_ms) >= 4000)

	if is_host and room_status == "RACING" and all_settled and peers.size() >= 1:
		FirebaseClient.fs_update_cloud_room(cloud_room_id, {"status": "FINISHED"}, ["status"], func(_r: Dictionary) -> void: pass)

	if not (room_status == "FINISHED" or all_settled or grace_elapsed):
		return

	finishers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["finishTimeS"]) < float(b["finishTimeS"])
	)
	var eligible_count := maxi(finishers.size(), maxi(1, maxi(active_match_player_count, peers.size()) - dq_count))
	for k in peers.keys():
		if bool((peers[k] as Dictionary).get("falseStart", false)):
			peers[k]["rank"] = peers.size()
			peers[k]["purseMc"] = 0
	for i in range(finishers.size()):
		var fid := str((finishers[i] as Dictionary).get("uid", ""))
		var rnk := i + 1
		if peers.has(fid):
			peers[fid]["rank"] = rnk
			if active_match_bet_mc > 0 and active_match_pot_mc > 0:
				peers[fid]["purseMc"] = get_payout_for_rank(rnk, active_match_pot_mc, eligible_count, active_match_payout_mode)
			else:
				peers[fid]["purseMc"] = 0

	if not _fs_official_emitted:
		_fs_official_emitted = true
		official_results_received.emit({"room": cloud_room_state, "peers": peers.duplicate(true)})


func _poll_cloud_fs_invites() -> void:
	if _fs_invite_poll_busy:
		return
	_fs_invite_poll_busy = true
	FirebaseClient.fs_list_my_room_invites(func(res: Dictionary) -> void:
		_fs_invite_poll_busy = false
		if not bool(res.get("ok", false)):
			return
		for item in res.get("invites", []):
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var inv: Dictionary = item
			var inv_id := str(inv.get("inviteId", ""))
			if inv_id == "" or _seen_invite_ids.has(inv_id):
				continue
			_seen_invite_ids.append(inv_id)
			room_invite_received.emit(inv)
			break
	)


func _build_fs_player_fields(rid: String, ready_flag: bool) -> Dictionary:
	var cfg := GarageManager.get_active_config()
	return {
		"roomId": rid,
		"uid": AccountManager.uid,
		"playerId": AccountManager.player_id,
		"riderTag": FirebaseClient.sanitize_rider_tag(AccountManager.rider_tag),
		"bikeId": GarageManager.active_bike_id,
		"primaryHex": _clean_hex(str(cfg.get("primary_hex", "d92626")), "d92626"),
		"accentHex": _clean_hex(str(cfg.get("accent_hex", "1d4ed8")), "1d4ed8"),
		"rimHex": _clean_hex(str(cfg.get("rim_hex", "1f2937")), "1f2937"),
		"livery": clampi(int(cfg.get("livery", 0)), 0, 32),
		"mcBalance": clampi(GarageManager.local_mc_balance, 0, 100000000),
		"ready": ready_flag,
		"mapLoaded": false,
		"progressM": 0.0,
		"speedKmh": 0.0,
		"rpm": 1650.0,
		"lap": 1,
		"posX": 0.0,
		"posY": 0.0,
		"posZ": 0.0,
		"yaw": 0.0,
		"finishTimeS": 0.0,
		"trapSpeedKmh": 0.0,
		"reactionTimeS": 0.0,
		"falseStart": false,
	}


func _fs_player_to_peer_dict(doc: Dictionary) -> Dictionary:
	var uid := str(doc.get("uid", ""))
	var bike_id := str(doc.get("bikeId", "kalye_125"))
	var cfg := GarageManager._create_default_config(bike_id)
	cfg["primary_hex"] = str(doc.get("primaryHex", cfg.get("primary_hex", "d92626")))
	cfg["accent_hex"] = str(doc.get("accentHex", cfg.get("accent_hex", "1d4ed8")))
	cfg["rim_hex"] = str(doc.get("rimHex", cfg.get("rim_hex", "1f2937")))
	cfg["livery"] = int(doc.get("livery", 0))
	var raw_finish := float(doc.get("finishTimeS", 0.0))
	var fs_flag := bool(doc.get("falseStart", false))
	return {
		"id": uid,
		"uid": uid,
		"playerId": str(doc.get("playerId", "")),
		"riderTag": str(doc.get("riderTag", "Rider")),
		"bikeId": bike_id,
		"config": cfg,
		"mcBalance": int(doc.get("mcBalance", 0)),
		"ready": bool(doc.get("ready", false)),
		"mapLoaded": bool(doc.get("mapLoaded", false)),
		"progressM": float(doc.get("progressM", 0.0)),
		"speedKmh": float(doc.get("speedKmh", 0.0)),
		"rpm": float(doc.get("rpm", 1650.0)),
		"lap": int(doc.get("lap", 1)),
		"pos": Vector3(float(doc.get("posX", 0.0)), float(doc.get("posY", 0.0)), float(doc.get("posZ", 0.0))),
		"yaw": float(doc.get("yaw", 0.0)),
		"finishTimeS": (-1.0 if (fs_flag or raw_finish <= 0.0) else raw_finish),
		"trapSpeedKmh": float(doc.get("trapSpeedKmh", 0.0)),
		"reactionTimeS": float(doc.get("reactionTimeS", 0.0)),
		"falseStart": fs_flag,
		"updatedAt": str(doc.get("updatedAt", "")),
		"lastRxMsec": 0,
		"vel": Vector3.ZERO,
		"yawRate": 0.0,
		"brakeActive": false,
		"rank": 0,
		"purseMc": 0,
	}


func _clean_hex(raw: String, fallback: String) -> String:
	var s := raw.strip_edges().replace("#", "").substr(0, 12)
	if s.length() < 3:
		return fallback
	return s


func _format_track_label(mode_id: String, dist_m: int, layout_idx: int) -> String:
	if mode_id == "DRAG_1V1" or mode_id == "DRAG_ROOM":
		return "%dm Drag Strip" % dist_m
	if mode_id == "MOTOCROSS":
		return "Cordillera Ridge MX" if layout_idx == 1 else "Pampanga Lahar MX"
	return "Batangas Speed Circuit" if layout_idx == 1 else "Clark International GP"


# ------------------------------------------------------------------------------
# Legacy WebSocket Relay Support (when explicitly connected to /ws/multiplayer)
# ------------------------------------------------------------------------------
func _ws_send(msg_type: String, payload: Dictionary) -> void:
	if _ws_peer == null or _ws_peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ws_peer.send_text(JSON.stringify({"type": msg_type, "payload": payload}))


func _handle_ws_packet(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var envelope: Dictionary = parsed
	var msg_type := str(envelope.get("type", ""))
	var payload: Variant = envelope.get("payload", {})
	if typeof(payload) != TYPE_DICTIONARY:
		return
	var data: Dictionary = payload

	if msg_type == "lobby:list":
		public_rooms = data.get("rooms", [])
		lobby_list_updated.emit(public_rooms)
	elif msg_type == "friends:presence":
		var map_raw: Variant = data.get("friends", {})
		if typeof(map_raw) == TYPE_DICTIONARY:
			var m_dict: Dictionary = map_raw
			for k in m_dict.keys():
				friends_presence[str(k)] = m_dict[k]
			friends_presence_updated.emit(friends_presence)
	elif msg_type == "room:invite_received":
		room_invite_received.emit(data)
	elif msg_type == "room:invite_status":
		room_invite_status.emit(data)
	elif msg_type == "error":
		network_error.emit(str(data.get("message", "Multiplayer relay error")))
	elif msg_type == "room:state":
		var prev_status := str(cloud_room_state.get("status", "OPEN"))
		cloud_room_state = data
		transport_mode = TransportMode.CLOUD_WS
		is_online_match = true
		room_code = str(data.get("roomCode", ""))
		active_mode_id = str(data.get("mode", active_mode_id))
		active_board_key = str(data.get("boardKey", active_board_key))
		selected_distance_m = int(data.get("distanceM", selected_distance_m))
		selected_laps = int(data.get("laps", selected_laps))
		selected_bet_mc = maxi(0, int(data.get("betAmountMc", selected_bet_mc)))
		selected_payout_mode = _sanitize_payout_mode(str(data.get("payoutMode", selected_payout_mode)))
		if active_board_key == "MX_CORDILLERA" or active_board_key == "GP_BATANGAS":
			selected_layout_index = 1
		else:
			selected_layout_index = 0
		var my_uid := AccountManager.uid if AccountManager.uid != "" else AccountManager.player_id
		is_host = (str(data.get("hostUid", "")) == my_uid)

		var old_peers := peers.duplicate(true)
		var now_ms := Time.get_ticks_msec()
		peers.clear()
		var plist: Array = data.get("players", [])
		for p_raw in plist:
			if typeof(p_raw) != TYPE_DICTIONARY:
				continue
			var p: Dictionary = (p_raw as Dictionary).duplicate(true)
			if p.has("pos") and typeof(p["pos"]) == TYPE_ARRAY and (p["pos"] as Array).size() == 3:
				var arr: Array = p["pos"]
				p["pos"] = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
			var p_uid := str(p.get("uid", ""))
			if old_peers.has(p_uid):
				var old_p: Dictionary = old_peers[p_uid]
				var old_rx := int(old_p.get("lastRxMsec", 0))
				var old_pos: Vector3 = old_p.get("pos", Vector3.ZERO) as Vector3
				var new_pos: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
				var new_yaw := float(p.get("yaw", 0.0))
				var old_yaw := float(old_p.get("yaw", new_yaw))
				var new_spd := float(p.get("speedKmh", 0.0))
				var old_spd := float(old_p.get("speedKmh", 0.0))
				if old_rx > 0 and (new_pos.distance_to(old_pos) > 0.01 or absf(new_spd - old_spd) > 0.2):
					var dt := clampf(float(now_ms - old_rx) / 1000.0, 0.02, 1.0)
					p["vel"] = (new_pos - old_pos) / dt
					p["yawRate"] = clampf(angle_difference(old_yaw, new_yaw) / dt, -3.5, 3.5)
					p["brakeActive"] = (new_spd < old_spd - 2.5)
					p["lastRxMsec"] = now_ms
				else:
					p["vel"] = old_p.get("vel", Vector3.ZERO)
					p["yawRate"] = float(old_p.get("yawRate", 0.0))
					p["brakeActive"] = bool(old_p.get("brakeActive", false))
					p["lastRxMsec"] = old_rx if old_rx > 0 else now_ms
			else:
				p["vel"] = Vector3.ZERO
				p["yawRate"] = 0.0
				p["brakeActive"] = false
				p["lastRxMsec"] = now_ms
			peers[p_uid] = p
		roster_changed.emit()

		var next_status := str(data.get("status", "OPEN"))
		if prev_status == "OPEN" and (next_status == "COUNTDOWN" or next_status == "RACING"):
			_countdown_started = false
			_map_load_notified = false
			_map_wait_start_ms = Time.get_ticks_msec()
			_begin_active_match_pot(selected_bet_mc, selected_payout_mode, maxi(1, peers.size()))
			match_launch_requested.emit({
				"mode_id": active_mode_id,
				"distance_m": selected_distance_m,
				"layout_idx": selected_layout_index,
				"laps": selected_laps,
				"bet_mc": selected_bet_mc,
				"payout_mode": selected_payout_mode,
				"board_key": active_board_key,
				"room_code": room_code,
			})
		if next_status == "COUNTDOWN":
			var c_step := int(data.get("countdownStep", 0))
			if c_step == 0:
				_emit_map_load_progress()
			elif not _countdown_started:
				_countdown_started = true
				match_countdown_started.emit()
		elif next_status == "RACING":
			if not _countdown_started:
				_countdown_started = true
				match_countdown_started.emit()
		elif next_status == "FINISHED":
			official_results_received.emit({"room": data, "peers": peers.duplicate(true)})


# ------------------------------------------------------------------------------
# Synchronized Map-Load Handshake Helpers
# ------------------------------------------------------------------------------
func is_match_countdown_started() -> bool:
	return (not is_online_match) or _countdown_started


func get_map_load_counts() -> Dictionary:
	var loaded := 0
	var waiting_names: Array[String] = []
	for k in peers.keys():
		var p: Dictionary = peers[k]
		if bool(p.get("mapLoaded", false)):
			loaded += 1
		else:
			waiting_names.append(str(p.get("riderTag", "Rider")))
	return {
		"loaded": loaded,
		"total": maxi(1, peers.size()),
		"waiting_names": waiting_names,
	}


func _emit_map_load_progress() -> void:
	var counts := get_map_load_counts()
	map_load_progress.emit(int(counts["loaded"]), int(counts["total"]), counts["waiting_names"])


func notify_map_loaded() -> void:
	if not is_online_match:
		_countdown_started = true
		match_countdown_started.emit()
		return
	if _countdown_started:
		match_countdown_started.emit()
		return
	if _map_load_notified:
		_emit_map_load_progress()
		return
	_map_load_notified = true
	if transport_mode == TransportMode.ENET and multiplayer.multiplayer_peer != null:
		var my_key := get_my_peer_key()
		if peers.has(my_key):
			peers[my_key]["mapLoaded"] = true
		_emit_map_load_progress()
		rpc_notify_map_loaded.rpc_id(1)
	elif transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		var my_uid := AccountManager.uid
		if peers.has(my_uid):
			peers[my_uid]["mapLoaded"] = true
		_emit_map_load_progress()
		FirebaseClient.fs_update_room_player(
			cloud_room_id,
			{"mapLoaded": true},
			["mapLoaded"],
			func(_res: Dictionary) -> void:
				_poll_cloud_fs_room()
		)
	elif transport_mode == TransportMode.CLOUD_WS:
		var my_ws_uid := get_my_peer_key()
		if peers.has(my_ws_uid):
			peers[my_ws_uid]["mapLoaded"] = true
		_emit_map_load_progress()
		_ws_send("race:map_loaded", {})


# ------------------------------------------------------------------------------
# Shared Telemetry & Helpers
# ------------------------------------------------------------------------------
func send_live_telemetry(pos: Vector3, yaw: float, speed_kmh: float, rpm: float, progress_m: float, lap: int) -> void:
	if not is_online_match:
		return
	var now_ms := Time.get_ticks_msec()
	if transport_mode == TransportMode.ENET and multiplayer.multiplayer_peer != null:
		if now_ms - _last_telemetry_sent_ms < 50:
			return
		_last_telemetry_sent_ms = now_ms
		rpc_send_telemetry.rpc(pos, yaw, speed_kmh, rpm, progress_m, lap)
	elif transport_mode == TransportMode.CLOUD_WS:
		if now_ms - _last_telemetry_sent_ms < 50:
			return
		_last_telemetry_sent_ms = now_ms
		_ws_send("race:telemetry", {
			"progressM": progress_m,
			"speedKmh": speed_kmh,
			"rpm": rpm,
			"lap": lap,
			"pos": [pos.x, pos.y, pos.z],
			"yaw": yaw,
		})
	elif transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		if _fs_telemetry_busy or now_ms - _last_fs_telemetry_ms < 150:
			return
		_last_fs_telemetry_ms = now_ms
		_fs_telemetry_busy = true
		var fields := {
			"progressM": clampf(progress_m, -500.0, 100000.0),
			"speedKmh": clampf(speed_kmh, -50.0, 400.0),
			"rpm": clampf(rpm, 0.0, 25000.0),
			"lap": clampi(lap, 1, 50),
			"posX": clampf(pos.x, -20000.0, 20000.0),
			"posY": clampf(pos.y, -2000.0, 5000.0),
			"posZ": clampf(pos.z, -20000.0, 20000.0),
			"yaw": clampf(yaw, -100.0, 100.0),
		}
		FirebaseClient.fs_update_room_player(
			cloud_room_id,
			fields,
			["progressM", "speedKmh", "rpm", "lap", "posX", "posY", "posZ", "yaw"],
			func(_res: Dictionary) -> void:
				_fs_telemetry_busy = false
		)


func report_race_finish(et_s: float, trap_kmh: float, reaction_s: float, false_start: bool, total_dist_m: float) -> void:
	if not is_online_match:
		return
	if transport_mode == TransportMode.ENET and multiplayer.multiplayer_peer != null:
		rpc_report_finish.rpc_id(1, et_s, trap_kmh, reaction_s, false_start)
	elif transport_mode == TransportMode.CLOUD_WS:
		_ws_send("race:telemetry", {
			"progressM": total_dist_m if not false_start else 1.0,
			"speedKmh": trap_kmh,
			"clientFinishTimeS": et_s,
			"lap": selected_laps,
		})
	elif transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		if _fs_finish_grace_start_ms <= 0:
			_fs_finish_grace_start_ms = Time.get_ticks_msec()
		var my_uid := get_my_peer_key()
		var clean_et := 0.0 if false_start else clampf(et_s, 4.0, 3600.0)
		var clean_trap := clampf(trap_kmh, 0.0, 400.0)
		var clean_rx := clampf(reaction_s, 0.0, 60.0)
		var clean_prog := clampf(total_dist_m if not false_start else 1.0, -500.0, 100000.0)
		if peers.has(my_uid):
			peers[my_uid]["falseStart"] = false_start
			peers[my_uid]["finishTimeS"] = -1.0 if false_start else clean_et
			peers[my_uid]["trapSpeedKmh"] = clean_trap
			peers[my_uid]["reactionTimeS"] = clean_rx
			peers[my_uid]["progressM"] = clean_prog
		var fields := {
			"progressM": clean_prog,
			"speedKmh": clean_trap,
			"lap": clampi(selected_laps, 1, 50),
			"finishTimeS": clean_et,
			"trapSpeedKmh": clean_trap,
			"reactionTimeS": clean_rx,
			"falseStart": false_start,
		}
		FirebaseClient.fs_update_room_player(
			cloud_room_id,
			fields,
			["progressM", "speedKmh", "lap", "finishTimeS", "trapSpeedKmh", "reactionTimeS", "falseStart"],
			func(_res: Dictionary) -> void:
				_poll_cloud_fs_room()
		)


func get_my_peer_key() -> String:
	if transport_mode == TransportMode.ENET:
		return str(multiplayer.get_unique_id()) if multiplayer.multiplayer_peer != null else "1"
	return AccountManager.uid if AccountManager.uid != "" else AccountManager.player_id


func _begin_active_match_pot(bet_mc: int, payout_mode: String, player_count: int) -> void:
	active_match_bet_mc = maxi(0, bet_mc)
	active_match_payout_mode = _sanitize_payout_mode(payout_mode)
	active_match_player_count = maxi(1, player_count)
	active_match_pot_mc = active_match_bet_mc * active_match_player_count
	active_match_payout_claimed = false
	if active_match_bet_mc > 0:
		GarageManager.deduct_bet_stake(
			active_match_bet_mc,
			"Bet Entry %d MC (%s · %s)" % [active_match_bet_mc, active_mode_id, room_code]
		)


func claim_my_bet_payout() -> Dictionary:
	if active_match_bet_mc <= 0 or active_match_pot_mc <= 0:
		return {"bet_active": false, "claimed_mc": 0, "rank": 0, "pot_mc": 0}
	var my_key := get_my_peer_key()
	var my_p: Dictionary = peers.get(my_key, {})
	var rank := int(my_p.get("rank", 0))
	var false_start := bool(my_p.get("falseStart", false))
	var official_purse := int(my_p.get("purseMc", 0))
	if active_match_payout_claimed:
		return {"bet_active": true, "already_claimed": true, "claimed_mc": official_purse, "rank": rank, "pot_mc": active_match_pot_mc}
	if false_start:
		active_match_payout_claimed = true
		return {"bet_active": true, "claimed_mc": 0, "rank": rank, "pot_mc": active_match_pot_mc, "false_start": true}
	if rank <= 0:
		return {"bet_active": true, "pending": true, "claimed_mc": 0, "rank": 0, "pot_mc": active_match_pot_mc}
	var final_purse := official_purse if official_purse > 0 else get_payout_for_rank(rank, active_match_pot_mc, active_match_player_count, active_match_payout_mode)
	active_match_payout_claimed = true
	if final_purse > 0:
		GarageManager.award_mc(final_purse, "Bet Win P#%d (%s · %s)" % [rank, active_mode_id, room_code])
	return {"bet_active": true, "claimed_mc": final_purse, "rank": rank, "pot_mc": active_match_pot_mc}


func compute_payout_breakdown(total_pot: int, player_count: int, payout_mode: String) -> Array[Dictionary]:
	var n_players := maxi(1, player_count)
	var clean_mode := _sanitize_payout_mode(payout_mode)
	var base_weights: Array[int] = [100]
	if clean_mode == "TOP_2":
		base_weights = [70, 30]
	elif clean_mode == "TOP_3":
		base_weights = [60, 30, 10]
	elif clean_mode == "TOP_4":
		base_weights = [50, 25, 15, 10]
	var paid_places := mini(n_players, base_weights.size())
	var active_weights: Array[int] = []
	var w_sum := 0
	for i in range(paid_places):
		active_weights.append(base_weights[i])
		w_sum += base_weights[i]
	var out: Array[Dictionary] = []
	var distributed := 0
	for i in range(paid_places):
		var w := active_weights[i]
		var pct := int(round(float(w) * 100.0 / float(w_sum)))
		var amt := int(floor(float(total_pot) * float(w) / float(w_sum))) if total_pot > 0 else 0
		distributed += amt
		out.append({"rank": i + 1, "pct": pct, "mc": amt})
	if total_pot > 0 and not out.is_empty():
		out[0]["mc"] = int(out[0]["mc"]) + (total_pot - distributed)
	return out


func get_payout_for_rank(rank: int, total_pot: int, player_count: int, payout_mode: String) -> int:
	if rank <= 0 or total_pot <= 0:
		return 0
	var brk := compute_payout_breakdown(total_pot, player_count, payout_mode)
	for row in brk:
		if int(row.get("rank", 0)) == rank:
			return int(row.get("mc", 0))
	return 0


func _sanitize_payout_mode(raw: String) -> String:
	if raw == "WINNER_ALL" or raw == "TOP_2" or raw == "TOP_3" or raw == "TOP_4":
		return raw
	return "TOP_3"


func get_remote_peers_list() -> Array[Dictionary]:
	var my_key := get_my_peer_key()
	var out: Array[Dictionary] = []
	for k in peers.keys():
		if str(k) == my_key:
			continue
		out.append(peers[k])
	return out


func disconnect_all() -> void:
	if transport_mode == TransportMode.CLOUD_FS and cloud_room_id != "":
		FirebaseClient.fs_leave_cloud_room(cloud_room_id, is_host, func(_r: Dictionary) -> void: pass)
	if _enet_peer != null:
		_enet_peer.close()
		_enet_peer = null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	if _ws_peer != null:
		_ws_peer.close()
		_ws_peer = null
	_ws_connected = false
	_pending_ws_packet.clear()
	transport_mode = TransportMode.NONE
	is_online_match = false
	is_host = false
	room_code = ""
	cloud_room_id = ""
	_fs_official_emitted = false
	_fs_finish_grace_start_ms = 0
	_fs_start_requested = false
	_countdown_started = false
	_map_load_notified = false
	_map_wait_start_ms = 0
	_enet_countdown_sent = false
	_fs_countdown_promote_busy = false
	active_match_bet_mc = 0
	active_match_pot_mc = 0
	active_match_player_count = 0
	active_match_payout_claimed = false
	peers.clear()
	cloud_room_state.clear()
	friends_presence.clear()
	friends_presence_updated.emit(friends_presence)
	roster_changed.emit()


func _build_local_rider_payload(id_str: String, ready_flag: bool) -> Dictionary:
	return {
		"id": id_str,
		"uid": AccountManager.uid,
		"playerId": AccountManager.player_id,
		"riderTag": AccountManager.rider_tag,
		"bikeId": GarageManager.active_bike_id,
		"config": GarageManager.get_active_config(),
		"mcBalance": GarageManager.local_mc_balance,
		"ready": ready_flag,
		"mapLoaded": false,
		"progressM": 0.0,
		"speedKmh": 0.0,
		"rpm": 1650.0,
		"lap": 1,
		"pos": Vector3.ZERO,
		"yaw": 0.0,
		"finishTimeS": -1.0,
		"falseStart": false,
		"rank": 0,
		"purseMc": 0,
	}


func _resolve_board_key(mode_id: String, dist_m: int, layout_idx: int) -> String:
	if mode_id == "DRAG_1V1" or mode_id == "DRAG_ROOM":
		return "DRAG_%d" % dist_m
	if mode_id == "MOTOCROSS":
		return "MX_CORDILLERA" if layout_idx == 1 else "MX_PAMPANGA"
	return "GP_BATANGAS" if layout_idx == 1 else "GP_CLARK"


func get_local_lan_ips() -> Array[String]:
	var ips: Array[String] = []
	for raw in IP.get_local_addresses():
		var s := str(raw)
		if s.find(".") != -1 and not s.begins_with("127.") and not s.begins_with("169.254."):
			if not ips.has(s):
				ips.append(s)
	return ips


func _generate_room_code() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var code := ""
	for _i in range(6):
		code += chars[rng.randi_range(0, chars.length() - 1)]
	return code
