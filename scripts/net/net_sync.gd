class_name NetSync
extends RefCounted

## Deterministic Multiplayer & Lockstep / Rollback Synchronization Foundation:
## Built directly on top of Pinball Godot's pure deterministic scripts/core/ simulation layer.
## - Packs/unpacks compact binary player input frames for low-bandwidth UDP/ENet transfer
## - Computes deterministic FNV-1a state checksums across all KnightBody states & scores
## - Provides ready-to-use ENetMultiplayerPeer LAN host / join helpers for 2v2 online play

const DEFAULT_PORT: int = 24680
const MAX_PEERS: int = 8

var peer: ENetMultiplayerPeer = null
var is_host: bool = false
var is_active: bool = false
var bound_port: int = DEFAULT_PORT
var remote_host_ip: String = "127.0.0.1"
var frame_index: int = 0
var last_checksum: int = 0
var remote_inputs: Dictionary = {} # frame -> Dictionary(unit_id -> sample)
var connected_peers: Array[int] = []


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


func host_lan_server(port: int = DEFAULT_PORT) -> Error:
	close()
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PEERS)
	if err == OK:
		is_host = true
		is_active = true
		bound_port = port
		peer.peer_connected.connect(func(pid: int) -> void:
			if not connected_peers.has(pid):
				connected_peers.append(pid)
		)
		peer.peer_disconnected.connect(func(pid: int) -> void:
			connected_peers.erase(pid)
		)
	else:
		peer = null
	return err


func join_lan_server(address: String, port: int = DEFAULT_PORT) -> Error:
	close()
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err == OK:
		is_host = false
		is_active = true
		remote_host_ip = address
		bound_port = port
		peer.peer_connected.connect(func(pid: int) -> void:
			if not connected_peers.has(pid):
				connected_peers.append(pid)
		)
		peer.peer_disconnected.connect(func(pid: int) -> void:
			connected_peers.erase(pid)
		)
	else:
		peer = null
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
		return "离线单机模式 · 随时可创建或加入局域网房间"
	var st := peer.get_connection_status()
	if is_host:
		return "🟢 房主运行中 (端口 %d) · 已连入骑士：%d 名 · 校验 0x%08X" % [bound_port, connected_peers.size(), last_checksum]
	if st == MultiplayerPeer.CONNECTION_CONNECTED:
		return "🟢 已连接房主 %s:%d · 帧 #%d · 校验 0x%08X" % [remote_host_ip, bound_port, frame_index, last_checksum]
	if st == MultiplayerPeer.CONNECTION_CONNECTING:
		return "🟡 正在连接房主 %s:%d ..." % [remote_host_ip, bound_port]
	return "🔴 连接已断开"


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
