extends RefCounted

## Domain test suite: MetaProgression persistence, NetSync transport/framing,
## multi-mode cross-hero deterministic lockstep replay matrix, and core RNG hygiene audit.


static func run(t) -> void:
	_test_meta_progression_and_save(t)
	_test_net_sync_transports(t)
	_test_deterministic_replay_matrix(t)
	_test_core_zero_unseeded_global_rng(t)


static func _test_meta_progression_and_save(t) -> void:
	var test_path := "user://test_meta_v1_save.json"
	var m := MetaProgression.new(test_path, false)
	m.gold = 2000
	t.check(m.get_rank_info()["name"] == "青铜骑士", "Default 120 trophies starts at Bronze Knight")
	m.trophies = 2900
	t.check(m.get_rank_info()["name"] == "荣耀王者", "2900 trophies reaches Glory King rank")

	# Tech Tree upgrade
	var up := m.upgrade_hero_tech("hook", "offense")
	t.check(bool(up["ok"]) and m.get_tech_level("hook", "offense") == 1, "Hero tech tree upgrades Hook Offense to Lv.1")

	# Royal Mount Stable purchase + 2-star synthesis + coat dye
	var m_res := m.buy_or_upgrade_mount("crimson_hare")
	t.check(bool(m_res["ok"]) and m.equipped_mount == "crimson_hare" and int(m.mount_stars["crimson_hare"]) == 1, "Royal Stable recruits and equips Crimson Hare")

	# Blacksmith Gear Forge
	var g_res := m.forge_gear("armor")
	t.check(bool(g_res["ok"]) and int(m.gear_tiers["armor"]) == 1, "Blacksmith forges Armor to Fine tier")

	# Apply bonuses to KnightBody
	var body := KnightBody.create(1, "red", 1, true, Vector2(10, 10), Vector2.RIGHT, "hook")
	var base_hp := body.max_hp
	m.apply_to_player_body(body)
	t.check(body.max_hp > base_hp + 40.0 and body.royale_dmg_mul > 1.10 and body.royale_speed_bonus > 0.5, "MetaProgression applies HP, Damage, and Speed bonuses to player body")
	t.check(body.mount_coat_color.r > 0.65 and body.mount_coat_color.b < 0.2, "MetaProgression applies Crimson Hare 3D coat dye color")

	# Post-match reward, PvE first-clear, and Daily Bounty claim
	var rew := m.record_match_result("pve_ch1", true, 10)
	t.check(bool(rew["first_clear"]) and int(rew["gold_gain"]) == 220 and bool(m.pve_cleared.get("pve_ch1", false)), "PvE Ch1 win grants first-clear 220g and marks chapter cleared")
	var b_claim := m.claim_bounty("kills_10")
	t.check(bool(b_claim["ok"]) and int(b_claim["reward"]) == 220, "Daily Bounty kills_10 auto-completes and pays 220g")

	# Player preference settings (v3) roundtrip + reset + v2 backwards compatibility
	m.set_setting("quality_level", 1, false)
	m.set_setting("camera_mode", 2, false)
	m.set_setting("bgm_enabled", false, false)
	m.set_setting("sfx_volume", 0.45, false)
	m.set_setting("bgm_volume", 0.85, false)
	m.set_setting("screen_shake", false, false)
	m.set_setting("hitstop", false, false)
	m.set_setting("quick_cast", true, false)
	m.set_setting("last_hero_id", "prism", false)
	m.set_setting("last_mode_id", ModeCatalog.MODE_ROYAL_PINBALL, false)

	# Persistent JSON save/load roundtrip
	t.check(m.save_to_disk(test_path), "MetaProgression writes save JSON to disk")
	var m2 := MetaProgression.new(test_path, false)
	t.check(m2.load_from_disk(test_path), "MetaProgression loads save JSON from disk")
	t.check(
		m2.gold == m.gold
		and m2.trophies == m.trophies
		and m2.equipped_mount == "crimson_hare"
		and m2.get_tech_level("hook", "offense") == 1
		and int(m2.gear_tiers["armor"]) == 1
		and bool(m2.pve_cleared.get("pve_ch1", false)),
		"Save/load roundtrip preserves gold, trophies, tech, mounts, gear, and PvE clears"
	)
	t.check(
		int(m2.get_setting("quality_level")) == 1
		and int(m2.get_setting("camera_mode")) == 2
		and not bool(m2.get_setting("bgm_enabled"))
		and is_equal_approx(float(m2.get_setting("sfx_volume")), 0.45)
		and is_equal_approx(float(m2.get_setting("bgm_volume")), 0.85)
		and not bool(m2.get_setting("screen_shake"))
		and not bool(m2.get_setting("hitstop"))
		and bool(m2.get_setting("quick_cast"))
		and str(m2.get_setting("last_hero_id")) == "prism"
		and str(m2.get_setting("last_mode_id")) == ModeCatalog.MODE_ROYAL_PINBALL,
		"MetaProgression v3 persists all audio, visual, camera, quick-cast, and last-pick preferences"
	)
	m2.reset_settings()
	t.check(
		bool(m2.get_setting("bgm_enabled"))
		and not bool(m2.get_setting("quick_cast"))
		and str(m2.get_setting("last_hero_id")) == "prism",
		"reset_settings restores default toggles while preserving last_hero_id"
	)
	var m_legacy := MetaProgression.new(test_path, false)
	m_legacy.from_dict({"version": 2, "gold": 999, "trophies": 450})
	t.check(
		m_legacy.gold == 999
		and bool(m_legacy.get_setting("bgm_enabled"))
		and bool(m_legacy.get_setting("hitstop")),
		"MetaProgression loads legacy v2 saves cleanly with default v3 settings"
	)
	var abs_save := ProjectSettings.globalize_path(test_path)
	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)


static func _test_net_sync_transports(t) -> void:
	# 1. Binary input pack/unpack roundtrip
	var sample := {
		"has_aim": true,
		"aim": Vector2(0.6, -0.8),
		"has_pointer": true,
		"pointer_pos": Vector2(21.5, 11.25),
		"skill_press": 3,
		"confirm_release": true,
		"cancel_aim": false,
	}
	var bytes := NetSync.pack_input(42, 7, sample)
	var unpacked := NetSync.unpack_input(bytes)
	var us: Dictionary = unpacked.get("sample", {})
	t.check(
		int(unpacked.get("frame", -1)) == 42
		and int(unpacked.get("unit_id", -1)) == 7
		and bool(us.get("has_aim", false))
		and bool(us.get("confirm_release", false))
		and int(us.get("skill_press", 0)) == 3
		and Vector2(us.get("aim", Vector2.ZERO)).distance_to(Vector2(0.6, -0.8)) < 1e-4,
		"NetSync binary pack_input/unpack_input roundtrip is exact"
	)

	# 2. Desktop ENet LAN host, WebSocket host/validation, and Web-runtime ENet guard
	var ns := NetSync.new()
	var err := ns.host_lan_server(24689)
	t.check(err == OK and ns.is_active and ns.is_host and ns.get_status_text().contains("24689"), "NetSync LAN host starts cleanly on port 24689")
	ns.close()
	t.check(not ns.is_active, "NetSync LAN host closes cleanly")

	var ws_err := ns.host_ws_server(24691)
	t.check(ws_err == OK and ns.is_active and ns.transport == "websocket", "NetSync WebSocket host starts cleanly on port 24691")
	ns.close()

	ns.force_web_mode = true
	t.check(ns.host_lan_server(24689) == ERR_UNAVAILABLE and ns.join_lan_server("127.0.0.1", 24689) == ERR_UNAVAILABLE, "NetSync cleanly blocks ENet UDP calls on Web runtime")
	t.check(ns.join_ws_server("http://invalid") == ERR_INVALID_PARAMETER, "NetSync validates WebSocket URL scheme (ws:// or wss://)")
	t.check(ns.get_status_text().contains("WebSocket"), "NetSync Web status text guides players to WebSocket / desktop")
	ns.close()


static func _run_seeded_checksum(mode_id: String, match_seed: int, hero_id: String, skill_slot: int, frames: int = 60) -> int:
	var s := MatchSession.new(mode_id, match_seed, hero_id)
	s.skip_countdown()
	for i in range(frames):
		var ang := float(i) * 0.08
		var dir := Vector2(cos(ang), sin(ang)).normalized()
		var inp := {
			"has_aim": true,
			"aim": dir,
			"has_pointer": true,
			"pointer_pos": s.player_body.pos + dir * 4.5,
			"skill_press": skill_slot if i == 15 else 0,
			"confirm_release": i == 16,
			"cancel_aim": false,
		}
		s.step(1.0 / 60.0, inp)
	return NetSync.compute_state_checksum(s)


static func _test_deterministic_replay_matrix(t) -> void:
	var matrix: Array[Array] = [
		[ModeCatalog.MODE_EIGHT_KILL, 2026, "arc", 2],
		[ModeCatalog.MODE_CONTROL_POINT, 2027, "ring", 1],
		[ModeCatalog.MODE_BOMB_TAG, 2028, "gale", 1],
		[ModeCatalog.MODE_ROYAL_PINBALL, 2029, "prism", 1],
		["pve_ch10", 2030, "quake", 1],
	]
	for row in matrix:
		var mode_id: String = row[0]
		var match_seed: int = int(row[1])
		var hero_id: String = row[2]
		var slot: int = int(row[3])
		var chk_a := _run_seeded_checksum(mode_id, match_seed, hero_id, slot, 60)
		var chk_b := _run_seeded_checksum(mode_id, match_seed, hero_id, slot, 60)
		t.check(
			chk_a != 0 and chk_a == chk_b,
			"Deterministic lockstep checksum matches identically for %s/%s (seed %d)" % [mode_id, hero_id, match_seed]
		)

	# Verify checksum sensitivity: a different seed diverges
	var chk_base := _run_seeded_checksum(ModeCatalog.MODE_EIGHT_KILL, 2026, "arc", 2, 60)
	var chk_alt := _run_seeded_checksum(ModeCatalog.MODE_EIGHT_KILL, 2125, "arc", 2, 60)
	t.check(chk_base != chk_alt, "Deterministic checksum diverges cleanly across distinct match seeds")


static func _collect_gd_files(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var entry := d.get_next()
	while not entry.is_empty():
		if not entry.begins_with("."):
			var full := dir_path.path_join(entry)
			if d.current_is_dir():
				_collect_gd_files(full, out)
			elif entry.ends_with(".gd"):
				out.append(full)
		entry = d.get_next()
	d.list_dir_end()


static func _test_core_zero_unseeded_global_rng(t) -> void:
	var files: Array[String] = []
	_collect_gd_files("res://scripts/core", files)
	t.check(files.size() >= 25, "Core simulation directory scan discovers all scripts (%d files)" % files.size())

	var rx := RegEx.new()
	rx.compile("(?<![A-Za-z0-9_.])(randf|randi|randf_range|randi_range|randfn|randomize)\\s*\\(")
	var offenders: PackedStringArray = []
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		var lines := text.split("\n")
		for idx in range(lines.size()):
			var code_part := lines[idx].split("#")[0]
			if rx.search(code_part) != null:
				offenders.append("%s:%d" % [path, idx + 1])
	t.check(offenders.is_empty(), "scripts/core/ contains zero bare global RNG calls (offenders: %s)" % ", ".join(offenders))
