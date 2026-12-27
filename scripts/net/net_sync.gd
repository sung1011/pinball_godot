class_name NetSync
extends RefCounted

## Deterministic Multiplayer & Lockstep / Rollback Synchronization Foundation:
## Built directly on top of Pinball Godot's pure deterministic scripts/core/ simulation layer.
## - Packs/unpacks compact binary player input frames (24 bytes) for low-bandwidth transfer
## - Computes deterministic FNV-1a state checksums across all KnightBody states & scores
## - Supports ENetMultiplayerPeer (Desktop LAN UDP) and WebSocketMultiplayerPeer (Web / cross-platform)

const DEFAULT_PORT: int = 24680
const DEFAULT_WS_PORT: int = 24681
const MAX_PEERS: int = 8

var peer: MultiplayerPeer = null
var transport: String = "enet" # "enet" | "websocket"
var is_host: bool = false
var is_active: bool = false
var bound_port: int = DEFAULT_PORT
var remote_host_ip: String = "127.0.0.1"
var remote_ws_url: String = "wss://localhost:24681"
var force_web_mode: bool = false
var frame_index: int = 0
var last_checksum: int = 0
var remote_inputs: Dictionary = {} # frame -> Dictionary(unit_id -> sample)
var connected_peers: Array[int] = []


func is_web_mode() -> bool:
	return force_web_mode or OS.has_feature("web")


static func compute_state_checksum(session: MatchSession) -> int:
	if session == null:
		return 0
	var h: int = 2166136261
	h = _mix(h, session.mode.hash())
	h = _mix(h, session.red_kills)
	h = _mix(h, session.blue_kills)
	h = _mix(h, int(round(session.play_elapsed * 100.0)))
	for b in session.bodies:
		h = _mix(h, b.id)
		h = _mix(h, int(round(b.pos.x * 100.0)))
		h = _mix(h, int(round(b.pos.y * 100.0)))
		h = _mix(h, int(round(b.vel.x * 100.0)))
		h = _mix(h, int(round(b.vel.y * 100.0)))
		h = _mix(h, int(round(b.hp * 10.0)))
		h = _mix(h, int(round(b.ult_energy * 10.0)))
		h = _mix(h, 1 if b.in_play else 0)
	return h & 0x7FFFFFFF


static func _mix(h: int, v: int) -> int:
	return ((h ^ v) * 16777619) & 0x7FFFFFFF


static func pack_input(frame: int, unit_id: int, sample: Dictionary) -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.put_32(frame)
	buf.put_16(unit_id)
	var flags: int = 0
	if bool(sample.get("has_aim", false)):
		flags |= 1
	if bool(sample.get("confirm_release", false)):
		flags |= 2
	if bool(sample.get("cancel_aim", false)):
		flags |= 4
	if bool(sample.get("has_pointer", false)):
		flags |= 8
	buf.put_u8(flags)
	buf.put_u8(int(sample.get("skill_press", 0)))
	var aim: Vector2 = sample.get("aim", Vector2.RIGHT)
	var ptr: Vector2 = sample.get("pointer_pos", Vector2.ZERO)
	buf.put_float(aim.x)
	buf.put_float(aim.y)
	buf.put_float(ptr.x)
	buf.put_float(ptr.y)
	return buf.data_array


static func unpack_input(data: PackedByteArray) -> Dictionary:
	if data.size() < 24:
		return {}
	var buf := StreamPeerBuffer.new()
	buf.data_array = data
	var frame := buf.get_32()
	var unit_id := buf.get_16()
	var flags := buf.get_u8()
	var skill_press := buf.get_u8()
	var aim_x := buf.get_float()
	var aim_y := buf.get_float()
	var ptr_x := buf.get_float()
	var ptr_y := buf.get_float()
	return {
		"frame": frame,
		"unit_id": unit_id,
		"sample": {
			"has_aim": (flags & 1) != 0,
			"confirm_release": (flags & 2) != 0,
			"cancel_aim": (flags & 4) != 0,
			"has_pointer": (flags & 8) != 0,
			"skill_press": skill_press,
			"aim": Vector2(aim_x, aim_y),
			"pointer_pos": Vector2(ptr_x, ptr_y),
		},
	}


func _bind_peer_signals(p: MultiplayerPeer) -> void:
	p.peer_connected.connect(func(pid: int) -> void:
		if not connected_peers.has(pid):
			connected_peers.append(pid)
	)
	p.peer_disconnected.connect(func(pid: int) -> void:
		connected_peers.erase(pid)
	)


func host_lan_server(port: int = DEFAULT_PORT) -> Error:
	close()
	if is_web_mode():
		return ERR_UNAVAILABLE
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_server(port, MAX_PEERS)
	if err == OK:
		peer = enet
		transport = "enet"
		is_host = true
		is_active = true
		bound_port = port
		_bind_peer_signals(peer)
	return err


func join_lan_server(address: String, port: int = DEFAULT_PORT) -> Error:
	close()
	if is_web_mode():
		return ERR_UNAVAILABLE
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_client(address, port)
	if err == OK:
		peer = enet
		transport = "enet"
		is_host = false
		is_active = true
		remote_host_ip = address
		bound_port = port
		_bind_peer_signals(peer)
	return err


func host_ws_server(port: int = DEFAULT_WS_PORT) -> Error:
	close()
	if is_web_mode():
		return ERR_UNAVAILABLE
	var ws := WebSocketMultiplayerPeer.new()
	var err := ws.create_server(port)
	if err == OK:
		peer = ws
		transport = "websocket"
		is_host = true
		is_active = true
		bound_port = port
		_bind_peer_signals(peer)
	return err


func join_ws_server(url: String) -> Error:
	close()
	var clean := url.strip_edges()
	if not (clean.begins_with("ws://") or clean.begins_with("wss://")):
		return ERR_INVALID_PARAMETER
	var ws := WebSocketMultiplayerPeer.new()
	var err := ws.create_client(clean)
	if err == OK:
		peer = ws
		transport = "websocket"
		is_host = false
		is_active = true
		remote_ws_url = clean
		_bind_peer_signals(peer)
	return err


func poll_and_exchange(unit_id: int, local_sample: Dictionary, session: MatchSession = null) -> void:
	if not is_active or peer == null:
		return
	peer.poll()
	frame_index += 1
	if session != null and frame_index % 30 == 0:
		last_checksum = compute_state_checksum(session)
	if peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		var pkt := pack_input(frame_index, unit_id, local_sample)
		peer.set_target_peer(MultiplayerPeer.TARGET_PEER_BROADCAST)
		peer.put_packet(pkt)
		while peer.get_available_packet_count() > 0:
			var raw := peer.get_packet()
			var dec := unpack_input(raw)
			if not dec.is_empty():
				var f: int = int(dec["frame"])
				if not remote_inputs.has(f):
					remote_inputs[f] = {}
				remote_inputs[f][int(dec["unit_id"])] = dec["sample"]


func get_status_text() -> String:
	if not is_active or peer == null:
		if is_web_mode():
			return "🌐 浏览器单机模式 · 支持接入 WebSocket (wss://) 联机房；UDP 局域网建房请使用桌面版"
		return "离线单机模式 · 随时可创建或加入局域网 / WebSocket 房间"
	var st := peer.get_connection_status()
	var proto := "WebSocket" if transport == "websocket" else "ENet UDP"
	if is_host:
		return "● [房主运行中] %s (端口 %d) · 已连入骑士：%d 名 · 校验 0x%08X" % [proto, bound_port, connected_peers.size(), last_checksum]
	var target := remote_ws_url if transport == "websocket" else ("%s:%d" % [remote_host_ip, bound_port])
	if st == MultiplayerPeer.CONNECTION_CONNECTED:
		return "● [已连接] %s 房主 %s · 帧 #%d · 校验 0x%08X" % [proto, target, frame_index, last_checksum]
	if st == MultiplayerPeer.CONNECTION_CONNECTING:
		return "● [连接中] 正在连接 %s 房主 %s ..." % [proto, target]
	return "● [已断开] 连接已断开"


func close() -> void:
	if peer != null:
		peer.close()
		peer = null
	is_host = false
	is_active = false
	frame_index = 0
	last_checksum = 0
	remote_inputs.clear()
	connected_peers.clear()
