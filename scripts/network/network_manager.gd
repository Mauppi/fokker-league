extends Node

class_name NetworkManagerNode

signal network_error(message)

var _peer: ENetMultiplayerPeer


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host_session(config: Dictionary, player_name: String, dedicated_server: bool = false) -> int:
	stop_session(false)

	var server_port: int = int(config.get("port", 7000))
	_peer = ENetMultiplayerPeer.new()
	var error: int = _peer.create_server(server_port, int(config.get("max_players", 8)))
	if error != OK:
		AppState.set_connection_state("error", {"message": "Failed to host on port %d." % server_port})
		network_error.emit("Failed to host on port %d." % server_port)
		return error

	multiplayer.multiplayer_peer = _peer
	multiplayer.server_relay = false
	AppState.set_connection_state("hosting", {"port": server_port, "dedicated_server": dedicated_server})
	MatchService.create_hosted_lobby(player_name, config)
	return OK


func join_session(address: String, port: int, player_name: String) -> int:
	stop_session(false)

	_peer = ENetMultiplayerPeer.new()
	var error: int = _peer.create_client(address, port)
	if error != OK:
		AppState.set_connection_state("error", {"message": "Failed to connect to %s:%d." % [address, port]})
		network_error.emit("Failed to connect to %s:%d." % [address, port])
		return error

	multiplayer.multiplayer_peer = _peer
	AppState.set_player_name(player_name)
	AppState.set_connection_state("connecting", {"address": address, "port": port})
	return OK


func stop_session(reset_state: bool = true) -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	_peer = null
	MatchService.reset_state()

	if reset_state:
		AppState.reset_session_state()


func is_network_active() -> bool:
	return multiplayer.multiplayer_peer != null


func is_server() -> bool:
	return is_network_active() and multiplayer.is_server()


func get_local_peer_id() -> int:
	if not is_network_active():
		return 1
	return multiplayer.get_unique_id()


func request_player_ready(ready: bool) -> void:
	if is_server():
		MatchService.set_player_ready(1, ready)
	else:
		_rpc_set_ready.rpc_id(1, ready)


func request_match_start() -> void:
	if is_server():
		MatchService.request_match_start(1)
	else:
		_rpc_request_match_start.rpc_id(1)


func request_submit_words(words: Array) -> void:
	if is_server():
		MatchService.submit_words(1, words)
	else:
		_rpc_submit_words.rpc_id(1, words)


func broadcast_match_snapshot(snapshot: Dictionary) -> void:
	if is_server():
		_rpc_sync_match_snapshot.rpc(snapshot)


func send_server_message_to_peer(peer_id: int, message: String) -> void:
	if is_server():
		_rpc_receive_server_message.rpc_id(peer_id, message)


@rpc("any_peer", "reliable")
func _rpc_register_player(player_name: String) -> void:
	if not is_server():
		return
	MatchService.register_or_restore_player(multiplayer.get_remote_sender_id(), player_name)


@rpc("any_peer", "reliable")
func _rpc_set_ready(ready: bool) -> void:
	if not is_server():
		return
	MatchService.set_player_ready(multiplayer.get_remote_sender_id(), ready)


@rpc("any_peer", "reliable")
func _rpc_request_match_start() -> void:
	if not is_server():
		return
	MatchService.request_match_start(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func _rpc_submit_words(words: Array) -> void:
	if not is_server():
		return
	MatchService.submit_words(multiplayer.get_remote_sender_id(), words)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_match_snapshot(snapshot: Dictionary) -> void:
	MatchService.apply_remote_snapshot(snapshot)


@rpc("authority", "call_local", "reliable")
func _rpc_receive_server_message(message: String) -> void:
	AppState.push_status_message(message)


func _on_peer_connected(peer_id: int) -> void:
	if is_server():
		AppState.push_status_message("Peer %d connected." % peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if is_server():
		MatchService.handle_peer_disconnected(peer_id)
	else:
		AppState.set_connection_state("offline", {"message": "Disconnected from server."})


func _on_connected_to_server() -> void:
	AppState.set_connection_state("connected", {"peer_id": multiplayer.get_unique_id()})
	_rpc_register_player.rpc_id(1, String(AppState.player_profile.get("display_name", "Player")))


func _on_connection_failed() -> void:
	AppState.set_connection_state("error", {"message": "Connection failed."})
	network_error.emit("Connection failed.")


func _on_server_disconnected() -> void:
	AppState.set_connection_state("offline", {"message": "Server disconnected."})
	AppState.request_screen("main_menu")
