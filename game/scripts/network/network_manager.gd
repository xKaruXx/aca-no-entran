extends Node
## Autoload de red modular LAN mediante ENetMultiplayerPeer: Host autoritativo y Cliente P2 remoto.

const NET_OFFLINE: String = "offline"
const NET_HOSTING: String = "hosting"
const NET_CONNECTING: String = "connecting"
const NET_CONNECTED: String = "connected"

var net_state: String = NET_OFFLINE
var last_error: String = ""
var default_port: int = 24567
var default_host: String = "127.0.0.1"
var max_players: int = 3
var sync_rate_hz: float = 15.0
var is_ready: bool = false

var _sync_timer: float = 0.0
var _remote_p2_input: Dictionary = {
	"move_x": 0.0,
	"move_y": 0.0,
	"sneak": false,
	"flashlight_pressed": false,
	"interact_pressed": false,
	"cycle_trap_pressed": false,
	"ability_1_pressed": false,
	"ability_2_pressed": false,
	"jump_pressed": false,
}


func _ready() -> void:
	if not ConfigLoader.is_valid:
		push_error("[NetworkManager] FAIL FAST: ConfigLoader no es valido.")
		return

	var net_cfg: Dictionary = ConfigLoader.get_network_config()
	default_port = ConfigLoader.get_lan_port()
	default_host = str(net_cfg.get("default_lan_host", "127.0.0.1"))
	max_players = int(net_cfg.get("max_players", 3))
	sync_rate_hz = maxf(2.0, float(net_cfg.get("sync_rate_hz", 15.0)))

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	is_ready = true


func _physics_process(delta: float) -> void:
	if not is_ready or net_state == NET_OFFLINE:
		return

	_sync_timer += delta
	var interval: float = 1.0 / sync_rate_hz
	if _sync_timer < interval:
		return
	_sync_timer = 0.0

	if is_lan_host():
		if get_peer_count() > 0:
			_rpc_sync_world_state.rpc(_build_world_snapshot())
	elif net_state == NET_CONNECTED:
		_rpc_submit_p2_input.rpc(_capture_local_client_p2_input())


func host_lan(port: int = -1) -> Error:
	disconnect_lan()
	var target_port: int = port if port > 0 else default_port
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(target_port, maxi(1, max_players - 1))
	if err != OK:
		last_error = error_string(err)
		net_state = NET_OFFLINE
		_emit_state(last_error)
		return err

	multiplayer.multiplayer_peer = peer
	last_error = ""
	net_state = NET_HOSTING
	if InputRouter != null:
		InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	_emit_state("")
	return OK


func join_lan(address: String = "", port: int = -1) -> Error:
	disconnect_lan()
	var target_host: String = address.strip_edges() if not address.strip_edges().is_empty() else default_host
	var target_port: int = port if port > 0 else default_port
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(target_host, target_port)
	if err != OK:
		last_error = error_string(err)
		net_state = NET_OFFLINE
		_emit_state(last_error)
		return err

	multiplayer.multiplayer_peer = peer
	last_error = ""
	net_state = NET_CONNECTING
	_emit_state("%s:%d" % [target_host, target_port])
	return OK


func disconnect_lan() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	net_state = NET_OFFLINE
	_clear_remote_p2_input()
	_emit_state("")


func is_lan_active() -> bool:
	return net_state != NET_OFFLINE


func is_lan_host() -> bool:
	return net_state == NET_HOSTING


func get_peer_count() -> int:
	if multiplayer.multiplayer_peer == null or net_state == NET_OFFLINE:
		return 0
	return multiplayer.get_peers().size()


func has_remote_p2() -> bool:
	return is_lan_host() and get_peer_count() > 0


func get_remote_p2_input() -> Dictionary:
	return _remote_p2_input


func consume_remote_p2_edge(key: String) -> bool:
	var val: bool = bool(_remote_p2_input.get(key, false))
	_remote_p2_input[key] = false
	return val


func _clear_remote_p2_input() -> void:
	_remote_p2_input["move_x"] = 0.0
	_remote_p2_input["move_y"] = 0.0
	_remote_p2_input["sneak"] = false
	_remote_p2_input["flashlight_pressed"] = false
	_remote_p2_input["interact_pressed"] = false
	_remote_p2_input["cycle_trap_pressed"] = false
	_remote_p2_input["ability_1_pressed"] = false
	_remote_p2_input["ability_2_pressed"] = false
	_remote_p2_input["jump_pressed"] = false


func _capture_local_client_p2_input() -> Dictionary:
	var move_v: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return {
		"move_x": move_v.x,
		"move_y": move_v.y,
		"sneak": Input.is_action_pressed("sneak"),
		"flashlight_pressed": Input.is_action_just_pressed("tool_use"),
		"interact_pressed": Input.is_action_just_pressed("interact"),
		"cycle_trap_pressed": Input.is_action_just_pressed("cycle_trap"),
		"ability_1_pressed": Input.is_action_just_pressed("ability_1"),
		"ability_2_pressed": Input.is_action_just_pressed("ability_2"),
		"jump_pressed": Input.is_action_just_pressed("jump"),
	}


func _build_world_snapshot() -> Dictionary:
	var twins_data: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter:
			var tw: BaseCharacter = node as BaseCharacter
			twins_data[tw.character_id] = {
				"pos": tw.global_position,
				"fl": tw.is_flashlight_on,
				"bat": tw.battery_level,
				"fear": tw.fear_level,
				"hidden": tw.is_hidden,
				"cap": tw.is_captured,
			}
	return {
		"phase": GameState.phase if GameState != null else "",
		"exp": GameState.session_exp if GameState != null else 0,
		"routed": GameState.routed_thieves if GameState != null else 0,
		"twins": twins_data,
	}


@rpc("any_peer", "unreliable_ordered")
func _rpc_submit_p2_input(input_dict: Dictionary) -> void:
	if not is_lan_host():
		return
	_remote_p2_input["move_x"] = clampf(float(input_dict.get("move_x", 0.0)), -1.0, 1.0)
	_remote_p2_input["move_y"] = clampf(float(input_dict.get("move_y", 0.0)), -1.0, 1.0)
	_remote_p2_input["sneak"] = bool(input_dict.get("sneak", false))
	for edge_key: String in ["flashlight_pressed", "interact_pressed", "cycle_trap_pressed", "ability_1_pressed", "ability_2_pressed", "jump_pressed"]:
		if bool(input_dict.get(edge_key, false)):
			_remote_p2_input[edge_key] = true


@rpc("authority", "unreliable_ordered")
func _rpc_sync_world_state(snapshot: Dictionary) -> void:
	if is_lan_host() or net_state != NET_CONNECTED:
		return
	var twins_dict: Dictionary = snapshot.get("twins", {})
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter:
			var tw: BaseCharacter = node as BaseCharacter
			if twins_dict.has(tw.character_id):
				var info: Dictionary = twins_dict[tw.character_id]
				var target_pos: Variant = info.get("pos", tw.global_position)
				if target_pos is Vector3:
					tw.global_position = tw.global_position.lerp(target_pos as Vector3, 0.35)


func _on_peer_connected(_id: int) -> void:
	_emit_state("")


func _on_peer_disconnected(_id: int) -> void:
	_clear_remote_p2_input()
	_emit_state("")


func _on_connected_to_server() -> void:
	net_state = NET_CONNECTED
	_emit_state("")


func _on_connection_failed() -> void:
	net_state = NET_OFFLINE
	last_error = "CONNECTION_FAILED"
	_emit_state(last_error)


func _on_server_disconnected() -> void:
	net_state = NET_OFFLINE
	last_error = "SERVER_DISCONNECTED"
	_emit_state(last_error)


func _emit_state(detail: String) -> void:
	if EventBus != null:
		EventBus.network_state_changed.emit(net_state, detail, get_peer_count())
