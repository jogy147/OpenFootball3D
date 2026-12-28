extends Node
class_name NetGame
## Two players over the network. The host runs the whole match and plays the home team.
## The guest only sends inputs for the away team and shows what the host reports.

signal status_changed(text: String)
signal connection_changed()

const PORT := 24555
const DISCOVERY_PORT := 24556
const DISCOVERY_TAG := "OpenFootball3D"
const RELAY_PORT := 24560
const RELAY_DEFAULT := "jogys.no-ip.org"              # Built-in relay server; players may enter another one
const RELAY_MAGIC := "OF3D1 "
const CODE_LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const HEADER := 31
const PER_PLAYER := 8
const RENDER_DELAY := 0.1
const CLIPS := ["idle", "walk", "jog", "sprint", "turn_left", "turn_right", "pass_short", "shoot_power",
	"cross_corner", "throw_in", "tackle_slide", "header_jump", "gk_save_dive_left", "gk_save_dive_right",
	"gk_catch_high", "celebrate_knee_slide", "celebrate_fist_pump", "disappointment",
	"run_back", "strafe_left", "strafe_right", "celebrate_backflip", "celebrate_victory", "celebrate_pump", "celebrate_cheer",
	"celebrate_dance", "celebrate_charleston", "clap", "tired", "protest", "angry"]

var game: GameManager
var _hosting := false
var relay_server := RELAY_DEFAULT
var room_code := ""
var _relay_ip := ""
var _relay_port := RELAY_PORT
var _relay_token := ""
var _asking: PacketPeerUDP             # Talks to the relay before the match channel exists
var _ask_text := ""
var _ask_time := 0.0
var _ask_tries := 0
var _keep_time := 0.0
var other_team: TeamData = null      # Chosen by the other player
var guest_id := 0                    # Host: the connected guest
var match_active := false
var starting := false                # Another match started from the menu ends the network match
var guest_direction := Vector2.ZERO
var guest_sprint := false
var remote_pause := false            # Host: the guest has a menu open
var found_host := ""                 # Guest: found in the local network
var _tick := 0
var _snapshots: Array[PackedFloat32Array] = []
var _clock := 0.0
var _last_banner := []
var _last_message := ""
var _pause_banner := false
var _condition_time := 0.0
var _beacon: PacketPeerUDP
var _beacon_time := 0.0


func setup(p_game: GameManager) -> void:
	game = p_game
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: leave("Verbindung fehlgeschlagen. Stimmt der Code oder die Adresse, und ist das Spiel noch offen?"))
	multiplayer.server_disconnected.connect(func() -> void: leave("Der Gastgeber hat das Spiel verlassen."))
	game.audio.sound_played.connect(_forward_sound)
	game.commentary.line_spoken.connect(func(key: String, number: int) -> void: _forward_sound("say:" + key, number, true))


func is_online() -> bool:
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer


func is_host() -> bool:
	return is_online() and _hosting


func is_guest() -> bool:
	return is_online() and not _hosting


func hosting_match() -> bool:
	return match_active and is_host() and guest_id != 0


func guest_match() -> bool:
	return match_active and is_guest()


# ------------------------------------------------------------------ connection

func host_game() -> bool:
	leave("")
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, 1)
	if error != OK:
		status_changed.emit("Spiel konnte nicht eröffnet werden (Port %d belegt?)." % PORT)
		return false
	_hosting = true
	multiplayer.multiplayer_peer = peer
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	status_changed.emit("Spiel eröffnet. Deine Adresse: %s\nWarte auf Mitspieler …" % ", ".join(local_addresses()))
	connection_changed.emit()
	return true


func join_game(address: String) -> bool:
	leave("")
	var peer := ENetMultiplayerPeer.new()
	if address.strip_edges().is_empty() or peer.create_client(address.strip_edges(), PORT) != OK:
		status_changed.emit("Bitte eine gültige Adresse eingeben, zum Beispiel 192.168.178.20")
		return false
	multiplayer.multiplayer_peer = peer
	status_changed.emit("Verbinde mit %s …" % address.strip_edges())
	connection_changed.emit()
	return true


# Internet: both sides only open outgoing connections to a small relay server. The host
# registers a code there, the guest names it, and the relay passes the packets on.
func host_online() -> bool:
	leave("")
	if not _find_relay():
		return false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(0, 1) != OK:
		status_changed.emit("Spiel konnte nicht eröffnet werden.")
		return false
	_hosting = true
	multiplayer.multiplayer_peer = peer
	_relay_token = Crypto.new().generate_random_bytes(16).hex_encode()
	_new_code()
	connection_changed.emit()
	return true


func _new_code() -> void:
	room_code = ""
	for byte in Crypto.new().generate_random_bytes(6):
		room_code += CODE_LETTERS[byte % CODE_LETTERS.length()]
	_ask("HOST %s %s" % [room_code, _relay_token])


# Accepts "abc-234" as well as "ABC234"; anything else is a network address.
static func read_code(text: String) -> String:
	var code := text.to_upper().replace("-", "").replace(" ", "")
	if code.length() != 6:
		return ""
	for letter in code:
		if not letter in CODE_LETTERS:
			return ""
	return code


static func show_code(code: String) -> String:
	return code.left(3) + "-" + code.right(3)


func join_online(code: String) -> bool:
	leave("")
	if not _find_relay():
		return false
	room_code = code
	_ask("JOIN " + code)
	connection_changed.emit()
	return true


func is_connecting() -> bool:
	return _asking != null


func _find_relay() -> bool:
	var address := relay_server.strip_edges()
	if address.is_empty():
		status_changed.emit("Es ist noch kein Vermittlungsserver eingetragen.")
		return false
	_relay_port = RELAY_PORT
	if address.count(":") == 1:
		_relay_port = clampi(address.get_slice(":", 1).to_int(), 1, 65535)
		address = address.get_slice(":", 0)
	_relay_ip = address if address.is_valid_ip_address() else IP.resolve_hostname(address, IP.TYPE_IPV4)
	if _relay_ip.is_empty():
		status_changed.emit("Der Vermittlungsserver „%s“ wurde nicht gefunden." % address)
		return false
	return true


func _ask(text: String) -> void:
	_asking = PacketPeerUDP.new()
	_asking.set_dest_address(_relay_ip, _relay_port)
	_ask_text = text
	_ask_time = 0.0
	_ask_tries = 0
	status_changed.emit("Verbinde mit dem Vermittlungsserver …")


func _send_from_match_channel(text: String) -> void:
	(multiplayer.multiplayer_peer as ENetMultiplayerPeer).host.socket_send(_relay_ip, _relay_port, (RELAY_MAGIC + text).to_ascii_buffer())


func _process_relay(delta: float) -> void:
	if _asking != null:
		_ask_time -= delta
		if _ask_time <= 0.0:
			_ask_time = 0.7
			_ask_tries += 1
			if _ask_tries > 9:
				leave("Der Vermittlungsserver antwortet nicht. Bitte später noch einmal versuchen.")
				return
			_asking.put_packet((RELAY_MAGIC + _ask_text).to_ascii_buffer())
		while _asking != null and _asking.get_available_packet_count() > 0:
			var words := _asking.get_packet().get_string_from_ascii().split(" ")
			if words.size() == 3 and words[0] == RELAY_MAGIC.strip_edges() and words[2] == room_code:
				_on_relay_answer(words[1])
	elif room_code != "" and is_host():
		# Keeps the way through the host's router open
		_keep_time -= delta
		if _keep_time <= 0.0:
			_keep_time = 4.0
			_send_from_match_channel("BIND %s %s" % [room_code, _relay_token])


func _on_relay_answer(word: String) -> void:
	_asking.close()
	_asking = null
	match word:
		"TAKEN":
			_new_code()
		"NOROOM":
			leave("Zu diesem Code gibt es kein offenes Spiel.")
		"FULL":
			leave("In diesem Spiel ist schon jemand.")
		"OK":
			if is_host():
				_keep_time = 0.0
				status_changed.emit("Spiel eröffnet. Dein Code:  %s\nSchick ihn deinem Mitspieler." % show_code(room_code))
			else:
				var peer := ENetMultiplayerPeer.new()
				if peer.create_client(_relay_ip, _relay_port) != OK:
					leave("Verbindung fehlgeschlagen.")
					return
				multiplayer.multiplayer_peer = peer
				for i in range(3): # Must arrive before the match channel's first packet
					_send_from_match_channel("GUEST " + room_code)
				status_changed.emit("Spiel gefunden, verbinde …")
			connection_changed.emit()


func leave(reason: String) -> void:
	if room_code != "" and is_host():
		_send_from_match_channel("CLOSE %s %s" % [room_code, _relay_token])
	if _asking != null:
		_asking.close()
		_asking = null
	room_code = ""
	var was_guest := guest_match()
	match_active = false
	_hosting = false
	guest_id = 0
	remote_pause = false
	other_team = null
	guest_direction = Vector2.ZERO
	guest_sprint = false
	_snapshots.clear()
	if _beacon != null:
		_beacon.close()
		_beacon = null
	if is_online():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if game.away_active != null:
		game.release_away_player()
	if was_guest:
		game.end_guest_match()
	if reason != "":
		status_changed.emit(reason)
	connection_changed.emit()


func leave_for_local_match() -> void:
	if is_online() and not starting:
		leave("Verbindung getrennt.")
		game.career_menu.visible = false


static func local_addresses() -> PackedStringArray:
	var result := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254.") and not address.begins_with("172.17."):
			result.append(address)
	return result


# Listens for hosts in the same network while the network menu is open.
func search_hosts(active: bool) -> void:
	if is_online():
		return
	if active and _beacon == null:
		_beacon = PacketPeerUDP.new()
		if _beacon.bind(DISCOVERY_PORT) != OK:
			_beacon = null
	elif not active and _beacon != null:
		_beacon.close()
		_beacon = null


func _process(delta: float) -> void:
	_process_relay(delta)
	if _beacon == null:
		return
	if is_host():
		_beacon_time -= delta
		if _beacon_time <= 0.0 and guest_id == 0:
			_beacon_time = 1.0
			_beacon.put_packet(DISCOVERY_TAG.to_utf8_buffer())
	elif not is_online():
		while _beacon.get_available_packet_count() > 0:
			var packet := _beacon.get_packet()
			if packet.get_string_from_utf8() == DISCOVERY_TAG and found_host != _beacon.get_packet_ip():
				found_host = _beacon.get_packet_ip()
				status_changed.emit("Spiel gefunden: " + found_host)
				connection_changed.emit()


func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


func _on_connected() -> void:
	status_changed.emit("Verbunden. Der Gastgeber wählt die Teams und pfeift an.")
	_hello.rpc_id(1, _version())
	send_team()
	connection_changed.emit()


func _on_peer_connected(_id: int) -> void:
	pass # The guest introduces himself with _hello()


@rpc("any_peer", "call_remote", "reliable")
func _hello(version: String) -> void:
	if not is_host() or guest_id != 0:
		return
	var id := multiplayer.get_remote_sender_id()
	if version != _version():
		_refuse.rpc_id(id, "Verschiedene Versionen: Gastgeber %s, du %s. Bitte beide die gleiche installieren." % [_version(), version.left(12)])
		return
	guest_id = id
	send_team.call_deferred()
	status_changed.emit("Mitspieler ist da! Teams wählen und anpfeifen.")
	connection_changed.emit()


# Both sides tell each other which team they have picked, line-up included.
func send_team() -> void:
	if is_online() and (guest_id != 0 or is_guest()):
		_team.rpc_id(guest_id if is_host() else 1, game.career_menu.my_network_team().to_dict().merged({"style": game.events.wanted_style}))


@rpc("any_peer", "call_remote", "reliable")
func _team(d: Dictionary) -> void:
	var squad: Variant = d.get("squad")
	if match_active or not squad is Array or squad.size() < 11 or squad.size() > 30:
		return
	if is_host() and guest_id != 0 and multiplayer.get_remote_sender_id() != guest_id:
		return
	var team := _team_from(d)
	if team.squad.size() < 11:
		return
	team.team_name = team.team_name.left(24)
	team.short_name = team.short_name.left(4)
	for p in team.squad:
		p.player_name = p.player_name.left(24)
	team.set_meta("style", clampi(int(d.get("style", 0)), -2, 2))
	other_team = team
	connection_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	leave.call_deferred(reason)


func _on_peer_disconnected(id: int) -> void:
	if not is_host() or id != guest_id:
		return
	guest_id = 0
	other_team = null
	remote_pause = false
	guest_direction = Vector2.ZERO
	guest_sprint = false
	if match_active:
		match_active = false
		game.release_away_player()
		game.show_banner("Mitspieler getrennt", "Der Computer übernimmt sein Team", Color.TRANSPARENT)
		get_tree().create_timer(3.0).timeout.connect(game.hide_banner)
	game._pause_ball(game.is_paused())
	status_changed.emit("Mitspieler hat die Verbindung getrennt. Warte auf Mitspieler …" + ("\nCode:  " + show_code(room_code) if room_code != "" else ""))
	connection_changed.emit()


# ------------------------------------------------------------------ host -> guest

func start_match() -> void:
	match_active = true
	remote_pause = false
	guest_direction = Vector2.ZERO
	_last_banner = []
	_last_message = ""
	_start.rpc_id(guest_id, game.home_team_data.to_dict(), game.away_team_data.to_dict(), game.weather_kind)
	send_lineup()


@rpc("authority", "call_remote", "reliable")
func _start(home: Dictionary, away: Dictionary, weather_kind: int) -> void:
	match_active = true
	_snapshots.clear()
	_pause_banner = false
	game.begin_guest_match(_team_from(home), _team_from(away), weather_kind)


# At half-time, at the end and whenever the guest opens a menu
func send_stats() -> void:
	if hosting_match():
		_stats.rpc_id(guest_id, game.stats.summary(game))


@rpc("authority", "call_remote", "reliable")
func _stats(data: Dictionary) -> void:
	if not guest_match() or not data.get("rows") is Array:
		return
	game.guest_stats = data
	game.career_menu.refresh_coach_stats()


func _team_from(d: Dictionary) -> TeamData:
	var team := TeamData.new(str(d.get("team_id", "")), str(d.get("team_name", "Team")), str(d.get("short_name", "XXX")),
		Color.from_string(str(d.get("primary_color", "")), Color.BLUE), Color.from_string(str(d.get("shorts_color", "")), Color.WHITE), Color.from_string(str(d.get("socks_color", "")), Color.BLUE))
	team.load_from_dict(d)
	return team


# After every substitution and red card
func send_lineup() -> void:
	if not hosting_match():
		return
	var sides := {}
	for side in ["Home", "Away"]:
		var on_pitch := []
		var roster := game.roster_of(side)
		for i in range(roster.size()):
			on_pitch.append([roster[i].player_data.to_dict(), 0 if roster[i].role == "GK" else maxi(i, 1), roster[i] in game.players_of(side)])
		sides[side] = {"pitch": on_pitch, "bench": game.events.bench[side].map(func(p: PlayerData) -> Dictionary: return p.to_dict()),
			"left": game.events.substitutions_left[side], "formation": game.events.formation[side], "tactic": game.events.tactic[side]}
	_lineup.rpc_id(guest_id, sides)


@rpc("authority", "call_remote", "reliable")
func _lineup(sides: Dictionary) -> void:
	if guest_match():
		game.apply_guest_lineup(sides)


func host_tick(delta: float) -> void:
	_tick += 1
	var banner := [game.goal_panel.visible, game.goal_banner.text, game.banner_card.visible, game.banner_card.color]
	if banner != _last_banner:
		_last_banner = banner
		_banner.rpc_id(guest_id, banner[0], banner[1], banner[2], banner[3])
	if game.last_event_message != _last_message:
		_last_message = game.last_event_message
		_message.rpc_id(guest_id, _last_message)
	_condition_time -= delta
	if _condition_time <= 0.0:
		_condition_time = 1.0
		send_condition()
	if _tick % 2 == 0:
		_snapshot.rpc_id(guest_id, _collect())


func send_condition() -> void:
	var tired := PackedFloat32Array()
	var marks := PackedByteArray()
	for p in game.away_roster:
		tired.append(p.fatigue)
		marks.append((1 if p.injured else 0) + (2 if int(game.events.yellow_cards.get(p.player_data, 0)) > 0 else 0))
	_condition.rpc_id(guest_id, tired, marks)


func _collect() -> PackedFloat32Array:
	var data := PackedFloat32Array()
	data.resize(HEADER + PER_PLAYER * 22)
	var own_camera := not game.camera.is_physics_processing()
	var referee := game.events.referee
	var flags := (1 if game.sides_swapped else 0) | (2 if game.is_paused() else 0) | (4 if game.ball.visible else 0) | (8 if referee.visible else 0) \
		| (16 if game.events.awaiting_kick and game.set_piece_team == "Away" else 0) | (32 if own_camera else 0)
	var spin := game.ball.global_basis.get_rotation_quaternion()
	var view := game.camera.global_basis.get_rotation_quaternion()
	var players := game.home_roster + game.away_roster
	var card := 0.0
	if referee.card.visible:
		card = 1.0 if (referee.card.mesh as BoxMesh).material.albedo_color.is_equal_approx(MatchEvents.YELLOW) else 2.0
	var at := game.ball.global_position
	var ref := referee.global_position
	var eye := game.camera.global_position
	var head := [Time.get_ticks_msec() / 1000.0, game.match_state, game.match_minute, game.score_home, game.score_away, game.current_half, flags,
		game.away_roster.find(game.away_active), at.x, at.y, at.z, spin.x, spin.y, spin.z, spin.w, ref.x, ref.y, ref.z, referee.rotation.y, card,
		game.audio.excitement, eye.x, eye.y, eye.z, view.x, view.y, view.z, view.w, game.camera.fov, players.find(game.ball.controlled_by), 0.0]
	for i in range(HEADER):
		data[i] = head[i]
	var k := HEADER
	for p in players:
		var animation := p.visual.art_animation
		data[k] = p.global_position.x
		data[k + 1] = p.global_position.y
		data[k + 2] = p.global_position.z
		data[k + 3] = p.rotation.y
		data[k + 4] = Vector2(p.velocity.x, p.velocity.z).length()
		data[k + 5] = maxi(0, CLIPS.find(p.visual.art_clip))
		data[k + 6] = animation.current_animation_position if animation != null and animation.is_playing() else 99.0
		data[k + 7] = 1.0 if p.visible else 0.0
		k += PER_PLAYER
	return data


@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(data: PackedFloat32Array) -> void:
	if not guest_match() or data.size() != HEADER + PER_PLAYER * 22:
		return
	_snapshots.append(data)
	while _snapshots.size() > 12:
		_snapshots.pop_front()


@rpc("authority", "call_remote", "reliable")
func _banner(shown: bool, text: String, card: bool, color: Color) -> void:
	if not guest_match():
		return
	_pause_banner = false
	game.goal_banner.text = text
	game.banner_card.visible = card
	game.banner_card.color = color
	game.goal_panel.visible = shown


@rpc("authority", "call_remote", "reliable")
func _message(text: String) -> void:
	game.last_event_message = text


@rpc("authority", "call_remote", "reliable")
func _condition(tired: PackedFloat32Array, marks: PackedByteArray) -> void:
	if not guest_match():
		return
	for i in range(mini(tired.size(), game.away_roster.size())):
		var p := game.away_roster[i]
		p.fatigue = tired[i]
		p.current_stamina = 100.0 - tired[i]
		p.injured = marks[i] & 1 == 1
		game.events.yellow_cards[p.player_data] = 1 if marks[i] & 2 == 2 else 0


func _forward_sound(kind: String, value: int, home: bool) -> void:
	if hosting_match():
		_sound.rpc_id(guest_id, kind, value, home)


@rpc("authority", "call_remote", "reliable")
func _sound(kind: String, value: int, home: bool) -> void:
	if not guest_match():
		return
	if kind.begins_with("say:"):
		game.commentary.speak(kind.trim_prefix("say:"), value)
		return
	var crowd := game.pitch.crowd
	match kind:
		"anthem":
			game.audio.play_anthem()
			if is_instance_valid(crowd):
				crowd.set_choreo(true)
		"anthem_stop":
			game.audio.stop_anthem()
			if is_instance_valid(crowd):
				crowd.set_choreo(false)
		"cheer":
			game.audio.play_cheer(clampi(value, 0, 3), home)
			if is_instance_valid(crowd):
				crowd.celebrate(home, 0.62 + 0.12 * value, 5.0 + value * 1.5)
		"gasp":
			game.audio.play_gasp()
		"chant":
			game.audio.play_chant(value == 1)
		"whistle":
			game.audio.play_whistle(clampi(value, 1, 3))


func open_guest_coach(message: String) -> void:
	if hosting_match():
		remote_pause = true
		_open_coach.rpc_id(guest_id, message)


@rpc("authority", "call_remote", "reliable")
func _open_coach(message: String) -> void:
	if guest_match():
		game.career_menu.open_coach(message, null)


# ------------------------------------------------------------------ guest -> host

func send_action(kind: String, charge: float = 0.0) -> void:
	_action.rpc_id(1, kind, charge)


@rpc("any_peer", "call_remote", "reliable")
func _action(kind: String, charge: float) -> void:
	if hosting_match() and multiplayer.get_remote_sender_id() == guest_id:
		if kind.begins_with("aim:"): # Where the guest wants to put his penalty
			var x := kind.get_slice(":", 1).to_float()
			var y := kind.get_slice(":", 2).to_float()
			if is_finite(x) and is_finite(y) and game.set_piece_team == "Away":
				game.events.penalty_aim = Vector2(clampf(x, -3.6, 3.6), clampf(y, 0.15, 2.35))
			return
		game.guest_action(kind, clampf(charge, 0.0, 1.0) if is_finite(charge) else 0.0)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _input_state(direction: Vector2, sprint: bool) -> void:
	if not is_host() or multiplayer.get_remote_sender_id() != guest_id or not direction.is_finite():
		return
	guest_direction = direction.limit_length()
	guest_sprint = sprint


func send_pause(paused: bool) -> void:
	_pause.rpc_id(1, paused)


@rpc("any_peer", "call_remote", "reliable")
func _pause(paused: bool) -> void:
	if not hosting_match() or multiplayer.get_remote_sender_id() != guest_id:
		return
	remote_pause = paused
	if paused:
		send_stats()
	game._pause_ball(game.is_paused())
	if game.match_state != GameManager.MatchState.HALF_TIME:
		if paused:
			game.show_banner("PAUSE", "Dein Mitspieler ist im Menü", Color.TRANSPARENT)
		else:
			game.hide_banner()


# kind: "sub" (roster slot, bench index), "formation" (0..2), "tactic" (-2..2)
func send_coach(kind: String, a: int, b: int) -> void:
	_coach.rpc_id(1, kind, a, b)


@rpc("any_peer", "call_remote", "reliable")
func _coach(kind: String, a: int, b: int) -> void:
	if not hosting_match() or multiplayer.get_remote_sender_id() != guest_id:
		return
	match kind:
		"sub":
			var bench: Array = game.events.bench.Away
			if a >= 0 and a < game.away_roster.size() and b >= 0 and b < bench.size() and game.away_roster[a] in game.away_players:
				_coach_reply.rpc_id(guest_id, game.events.request_substitution(game.away_roster[a], bench[b]))
		"formation":
			game.events.set_formation("Away", ["4-3-3", "4-4-2", "3-5-2"][clampi(a, 0, 2)])
		"tactic":
			game.events.tactic.Away = clampi(a, -2, 2)


@rpc("authority", "call_remote", "reliable")
func _coach_reply(text: String) -> void:
	if guest_match():
		game.career_menu.coach_status.text = text


# ------------------------------------------------------------------ guest display

func guest_tick(delta: float) -> void:
	_input_state.rpc_id(1, game.local_direction() if not game.career_menu.visible else Vector2.ZERO, game.local_sprint() and not game.career_menu.visible)
	if _snapshots.is_empty():
		return
	var newest: float = _snapshots[-1][0]
	_clock += delta
	# Stay a little behind the newest packet, so there is always one to blend towards.
	var wanted := newest - RENDER_DELAY
	_clock = wanted if absf(_clock - wanted) > 0.4 else lerpf(_clock, wanted, 0.08)
	while _snapshots.size() > 2 and _snapshots[1][0] <= _clock:
		_snapshots.pop_front()
	var a := _snapshots[0]
	var b := _snapshots[mini(1, _snapshots.size() - 1)]
	var span := b[0] - a[0]
	_show(a, b, clampf((_clock - a[0]) / span, 0.0, 1.0) if span > 0.0001 else 1.0, delta)


func _show(a: PackedFloat32Array, b: PackedFloat32Array, t: float, delta: float) -> void:
	var flags := int(b[6])
	game.apply_guest_state(int(b[1]), b[2], int(b[3]), int(b[4]), int(b[5]), flags & 1 == 1, int(b[7]), flags & 16 == 16)
	_show_pause(flags & 2 == 2)
	var ball := game.ball
	ball.visible = flags & 4 == 4
	ball.global_transform = Transform3D(Basis(_quat(a, 11).slerp(_quat(b, 11), t)), _mix(a, b, 8, t, 6.0))
	var players := game.home_roster + game.away_roster
	var holder := int(b[29])
	ball.controlled_by = players[holder] if holder >= 0 and holder < players.size() else null
	for p: Player in players:
		p.gk_holding = p == ball.controlled_by and p.role == "GK" and ball.global_position.y > 0.7
	var referee := game.events.referee
	referee.visible = flags & 8 == 8
	var before := referee.global_position
	referee.global_position = _mix(a, b, 15, t, 3.0)
	referee.rotation.y = lerp_angle(a[18], b[18], t)
	referee.visual.update_animation(delta, clampf(before.distance_to(referee.global_position) / delta, 0.0, 6.0))
	referee.card.visible = b[19] > 0.5
	if referee.card.visible:
		(referee.card.mesh as BoxMesh).material.albedo_color = MatchEvents.YELLOW if b[19] < 1.5 else MatchEvents.RED
	# During walk-out, goals and half-time the host directs the camera.
	var directed := flags & 32 == 32
	game.camera.set_physics_process(not directed)
	if directed:
		game.camera.global_transform = Transform3D(Basis(_quat(a, 24).slerp(_quat(b, 24), t)), _mix(a, b, 21, t, 8.0))
	game.camera.fov = b[28]
	var k := HEADER
	for p in players:
		p.global_position = _mix(a, b, k, t, 3.0)
		p.rotation.y = lerp_angle(a[k + 3], b[k + 3], t)
		p.visible = b[k + 7] > 0.5
		p.visual.show_network_pose(CLIPS[clampi(int(b[k + 5]), 0, CLIPS.size() - 1)], b[k + 6], b[k + 4], delta)
		k += PER_PLAYER


func _show_pause(paused: bool) -> void:
	if paused and not _pause_banner and not game.goal_panel.visible and not game.career_menu.visible:
		_pause_banner = true
		game.show_banner("PAUSE", "Der Gastgeber ist im Menü", Color.TRANSPARENT)
	elif not paused and _pause_banner:
		_pause_banner = false
		game.hide_banner()


# Jumps (restarts, substitutions) are shown as jumps, not as a fast slide across the pitch.
func _mix(a: PackedFloat32Array, b: PackedFloat32Array, at: int, t: float, jump: float) -> Vector3:
	var from := Vector3(a[at], a[at + 1], a[at + 2])
	var to := Vector3(b[at], b[at + 1], b[at + 2])
	return to if from.distance_to(to) > jump else from.lerp(to, t)


func _quat(d: PackedFloat32Array, at: int) -> Quaternion:
	return Quaternion(d[at], d[at + 1], d[at + 2], d[at + 3]).normalized()
