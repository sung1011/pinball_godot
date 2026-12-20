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
var frame_index: int = 0
var remote_inputs: Dictionary = {} # frame -> Dictionary(unit_id -> sample)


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
	else:
		peer = null
	return err


func join_lan_server(address: String, port: int = DEFAULT_PORT) -> Error:
	close()
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err == OK:
		is_host = false
	else:
		peer = null
	return err


func close() -> void:
	if peer != null:
		peer.close()
		peer = null
	is_host = false
	frame_index = 0
	remote_inputs.clear()
