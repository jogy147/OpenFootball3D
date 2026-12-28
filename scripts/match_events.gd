extends Node
class_name MatchEvents
## Everything around open play: fouls, cards, free kicks, penalties, injuries, substitutions and half-time.
## GameManager owns the state machine and calls tick_*() for the states handled here.

const BOX_DEPTH := 12.5        # Same lines as the pitch model
const BOX_HALF_WIDTH := 12.5
const PENALTY_DISTANCE := 8.5
const PENALTY_BEST := Vector2(0.55, 0.78) # Share of the power bar that is just right
const MAX_SUBSTITUTIONS := 5
const YELLOW := Color(1.0, 0.86, 0.10)
const RED := Color(0.90, 0.10, 0.12)

var game: GameManager
var referee: Referee
var fouls_enabled := true
var offside_enabled := true
var offside_players: Array[Player] = []  # In an offside position when the ball was last played
var offside_x := 0.0
const OFFSIDE_MARGIN := 0.4         # Level is onside, and so is a shoulder
var _still := {}                    # Where everybody stood when the ball was played: player -> transform
var _still_ball := Vector3.ZERO
var _before_still := {}             # Where they were when the whistle blew
var yellow_cards: Dictionary = {}   # PlayerData -> count
var sent_off: Array[PlayerData] = []
var injured: Array[PlayerData] = []
var substitutions_left := {"Home": MAX_SUBSTITUTIONS, "Away": MAX_SUBSTITUTIONS}
var bench := {"Home": [], "Away": []}
var tactic := {"Home": 0, "Away": 0} # Style of play, -2 to 2, see STYLES
var wanted_style := 0                # What the player has chosen for his team; kept from match to match
var guest_style := 0
const STYLES := ["Mauern", "Kontern", "Ausgewogen", "Offensiv", "Alles nach vorn"]
const STYLE_TEXTS := ["Alle stehen tief, nur der Sturm wartet vorn.", "Hinten sicher, bei Ballgewinn geht es schnell nach vorn.", "Das Mittelfeld rückt mit auf.",
	"Mittelfeld und ein Außenverteidiger bieten sich vorn an.", "Fast alle greifen an. Hinten ist offen!"]
var formation := {"Home": "4-3-3", "Away": "4-3-3"}
var foul_count := {"Home": 0, "Away": 0}
var awaiting_kick := false          # A human free kick or penalty waits for input
var half_time_menu_shown := false
var penalty_keeper: Player = null   # The human in goal, if there is one
var penalty_open := true            # The referee has released the ball
var penalty_wait := 0.0             # Until he does
var penalty_dance := 0.0            # How far the keeper has moved on his line
const DANCE_SECONDS := 3.4
var penalty_aim := Vector2(0.0, 1.0)  # Where the ball should go: metres to the right of the goal's middle, height

var _foul := {}
var _timer := 0.0
var _foul_applied := false
var _walkers: Array[Dictionary] = []
var _walk_time := 0.0
var _last_ai_change := -100.0


func setup(p_game: GameManager) -> void:
	game = p_game
	referee = Referee.new()
	referee.name = "Referee"
	game.add_child(referee)


func begin_match() -> void:
	yellow_cards.clear()
	_waiting_changes.clear()
	sent_off.clear()
	injured.clear()
	_still.clear()
	_before_still.clear()
	_foul = {}
	offside_players.clear()
	awaiting_kick = false
	half_time_menu_shown = false
	_last_ai_change = -100.0
	referee.hide_card()
	referee.show()
	if game.net.hosting_match() or game.net.starting:
		guest_style = clampi(int(game.net.other_team.get_meta("style", 0)) if game.net.other_team != null else 0, -2, 2)
	else:
		guest_style = 0
	for side in ["Home", "Away"]:
		var team: TeamData = game.team_of(side)
		substitutions_left[side] = MAX_SUBSTITUTIONS
		tactic[side] = wanted_style if side == "Home" else guest_style
		foul_count[side] = 0
		formation[side] = team.formation_name
		bench[side] = team.squad.slice(11).filter(func(d: PlayerData) -> bool: return d.matches_out <= 0)


# ------------------------------------------------------------------ fouls & cards

# Called for a challenge that did not win the ball. True when the referee blows.
func check_foul(offender: Player, victim: Player, weight: float = 1.0) -> bool:
	if not fouls_enabled or game.training.active or victim == null or game.match_state != GameManager.MatchState.PLAYING:
		return false
	var gap := offender.global_position - victim.global_position
	gap.y = 0.0
	if gap.length() > 1.9:
		return false
	var from_behind := victim.facing_direction.dot(gap.normalized()) < -0.20
	var chance := (0.45 if from_behind else 0.24) * weight
	if offender.talent == "fair":
		chance *= 0.35
	if _in_own_box(offender, victim.global_position):
		chance *= 0.12 # Defenders are careful there
	if randf() > chance:
		return false
	commit_foul(offender, victim, from_behind)
	return true


# About one injury in ten matches, and never a whole hospital in one team
const HURT := 0.02
const HURT_FROM_BEHIND := 0.04
const MOST_INJURED := 2


func _may_be_hurt(victim: Player) -> bool:
	var squad := game.team_of(victim.team_side).squad
	return squad.filter(func(d: PlayerData) -> bool: return d in injured or (d.matches_out > 0 and d.out_reason == "Verletzt")).size() < MOST_INJURED


func commit_foul(offender: Player, victim: Player, from_behind: bool, card: String = "?") -> void:
	if card == "?":
		var roll := randf()
		card = ""
		if roll < (0.045 if from_behind else 0.012):
			card = "red"
		elif roll < (0.42 if from_behind else 0.24):
			card = "yellow"
	var penalty := _in_own_box(offender, victim.global_position)
	var spot := victim.global_position
	_foul = {"offender": offender, "victim": victim, "penalty": penalty, "team": victim.team_side,
		"spot": Vector3(clampf(spot.x, -28.5, 28.5), 0.25, clampf(spot.z, -19.0, 19.0)),
		"hurt": _may_be_hurt(victim) and randf() < (HURT_FROM_BEHIND if from_behind else HURT), "send_off": false}
	foul_count[offender.team_side] += 1
	game.lose_time((0.6 if card != "" else 0.15) + (0.6 if penalty else 0.0) + (1.0 if _foul.hurt else 0.0))
	var line := "Foul von %s" % _name(offender)
	if card == "yellow":
		yellow_cards[offender.player_data] = int(yellow_cards.get(offender.player_data, 0)) + 1
		if yellow_cards[offender.player_data] >= 2:
			card = "second"
			line = "GELB-ROT für %s!" % _name(offender)
		else:
			line = "Gelbe Karte für %s" % _name(offender)
	elif card == "red":
		line = "ROTE KARTE für %s!" % _name(offender)
	_foul.send_off = card == "red" or card == "second"
	_foul.card = card
	_foul_applied = false
	_timer = 3.0 if card != "" else 1.5
	game.audio.play_whistle()
	if card != "" and offender.visual != null:
		offender.visual.trigger_art_action("protest")
	if card != "":
		game.audio.play_gasp()
	game.commentary.say("elfmeter" if penalty else ("foul" if card == "" else ("gelb" if card == "yellow" else "rot")))
	game.ball.reset_ball(_foul.spot)
	victim.visual.trigger_art_action("tackle_slide")
	game._transition_to_state(GameManager.MatchState.FOUL, line + ("  –  ELFMETER!" if penalty else ""))
	game.show_banner(game.last_event_message, "Freistoß für %s" % game.team_of(victim.team_side).team_name if not penalty else "Strafstoß für %s" % game.team_of(victim.team_side).team_name,
		Color.TRANSPARENT if card == "" else (YELLOW if card == "yellow" else RED))


func tick_foul(delta: float) -> void:
	var offender: Player = _foul.offender
	referee.attend(offender.global_position, delta)
	_timer -= delta
	if _foul.card != "" and _timer < 2.3 and not referee.card.visible and not _foul_applied:
		referee.show_card(YELLOW if _foul.card == "yellow" else RED, 2.2)
	if _timer > 0.0:
		return
	if not _foul_applied:
		_foul_applied = true
		referee.hide_card()
		if _foul.send_off:
			send_off(offender)
		if _foul.hurt:
			injure(_foul.victim)
			# The coach menu may be open now; the free kick follows when it is closed.
			if game.career_menu.visible:
				return
	game.hide_banner()
	_end_still()
	game.offside_mark.hide()
	if _foul.penalty:
		_setup_penalty(_foul.team)
	else:
		_setup_free_kick(_foul.team, _foul.spot, _foul.get("indirect", false))


# ------------------------------------------------------------------ offside

# Remembers who is offside at the moment a team-mate plays the ball.
func note_play(passer: Player) -> void:
	offside_players.clear()
	if not offside_enabled or game.match_state != GameManager.MatchState.PLAYING or game.training.active or game.shootout.active:
		return
	var line := game.offside_line(passer.team_side)
	offside_x = line * game.attack_sign(passer.team_side)
	_still.clear()
	for p in game.home_players + game.away_players:
		_still[p] = p.global_transform
	_still_ball = game.ball.global_position
	for p in game.players_of(passer.team_side):
		if p != passer and p.global_position.x * game.attack_sign(p.team_side) > line + OFFSIDE_MARGIN:
			offside_players.append(p)


# True when the referee stops play because this player was offside.
func check_offside(p: Player) -> bool:
	var guilty := p in offside_players
	offside_players.clear()
	if not guilty or game.match_state != GameManager.MatchState.PLAYING:
		return false
	game.stats.team[p.team_side]["offsides"] += 1
	var spot := p.global_position
	var other := _other(p.team_side)
	_foul = {"offender": p, "victim": null, "penalty": false, "team": other, "hurt": false, "send_off": false, "card": "",
		"indirect": true, "spot": Vector3(clampf(spot.x, -28.5, 28.5), 0.25, clampf(spot.z, -19.0, 19.0))}
	_foul_applied = false
	_timer = 3.2
	game.audio.play_whistle()
	_show_still(p)
	game._transition_to_state(GameManager.MatchState.FOUL, "Abseits! %s" % _name(p))
	var beyond := absf(_still[p].origin.x - offside_x) if _still.has(p) else 0.0
	game.show_banner("ABSEITS", "Standbild beim Pass: %s war %s m zu weit vorn" % [_name(p), ("%.1f" % maxf(beyond, 0.1)).replace(".", ",")], Color.TRANSPARENT)
	game.show_offside_line(offside_x)
	game.commentary.say("abseits")
	return true


# By the time the pass arrives everybody has moved on, and the call looks wrong.
# So the picture goes back to the moment that counts.
func _show_still(offender: Player) -> void:
	_before_still.clear()
	for p: Player in _still:
		if is_instance_valid(p) and p in game.players_of(p.team_side):
			_before_still[p] = p.global_transform
			p.global_transform = _still[p]
			p.velocity = Vector3.ZERO
	game.ball.reset_ball(_still_ball)
	offender.visual.set_active_indicator(true, Color(1.0, 0.25, 0.2))
	if game.camera.target != null:
		game.camera.target = offender


func _end_still() -> void:
	if _before_still.is_empty():
		return
	for p: Player in _before_still:
		if is_instance_valid(p):
			p.global_transform = _before_still[p]
			p.set_human_controlled(p.is_human_controlled) # The ring as before
	_before_still.clear()
	if game.camera.target != null:
		game.camera.target = game.active_player
	game.ball.reset_ball(_foul.spot)


func _in_own_box(p: Player, point: Vector3) -> bool:
	var toward_own_goal := -game.attack_sign(p.team_side) * point.x
	return toward_own_goal > game.pitch.pitch_length * 0.5 - BOX_DEPTH and absf(point.z) < BOX_HALF_WIDTH


func _name(p: Player) -> String:
	return "#%d %s" % [p.shirt_number, p.player_data.player_name if p.player_data != null else ""]


func send_off(p: Player) -> void:
	sent_off.append(p.player_data)
	var team := game.players_of(p.team_side)
	var was_keeper := p.role == "GK"
	team.erase(p)
	p.leave_pitch()
	if was_keeper:
		# Somebody has to go in goal: the outfield player closest to it.
		var stand_in := game._closest_to_point(team, Vector3(-game.attack_sign(p.team_side) * 29.0, 0.0, 0.0))
		if stand_in != null:
			_dress(stand_in, stand_in.player_data, 0, p.home_position)
	if game.away_active == p:
		game.switch_away_player()
	if game.partner == p:
		game.switch_partner()
	if game.active_player == p:
		game.switch_to_closest_home_player(false)
	game.roster_changed()


# ------------------------------------------------------------------ injuries & substitutions

func injure(p: Player) -> void:
	if p.talent == "eisern" or p.player_data in injured or p.player_data in sent_off:
		return
	injured.append(p.player_data)
	p.injured = true
	var text := "%s ist verletzt!" % _name(p)
	game.last_event_message = text
	game.commentary.say("verletzung")
	if p.team_side == "Away" and game.net.hosting_match():
		if can_substitute("Away"):
			game.net.send_condition() # He must see who is hurt
			game.net.open_guest_coach(text + " Bitte auswechseln.")
	elif p.team_side == "Away":
		var data := _best_replacement(p)
		if data != null:
			substitute(p, data)
	elif substitutions_left.Home > 0 and not bench.Home.is_empty():
		game.open_coach_menu(text + " Bitte auswechseln.", p)


func can_substitute(side: String) -> bool:
	return substitutions_left[side] > 0 and not bench[side].is_empty()


# Players are only exchanged while the ball is dead. During play the change is noted for the next stop.
var _waiting_changes: Array = []


func request_substitution(p: Player, data: PlayerData) -> String:
	if game.match_state != GameManager.MatchState.PLAYING or game.training.active or game._kick_off_pending() or p.injured: # For an injured man play has been stopped already
		return substitute(p, data)
	_waiting_changes = _waiting_changes.filter(func(c: Array) -> bool: return c[0] != p and c[1] != data)
	if substitutions_left[p.team_side] <= _waiting_changes.filter(func(c: Array) -> bool: return c[0].team_side == p.team_side).size():
		return "Keine Wechsel mehr übrig."
	_waiting_changes.append([p, data])
	return "%s steht bereit – kommt bei der nächsten Unterbrechung für %s." % [data.player_name, p.player_data.player_name]


func run_substitutions() -> void:
	var due := _waiting_changes
	_waiting_changes = []
	for change: Array in due:
		if change[0] in game.players_of(change[0].team_side) and change[1] in bench[change[0].team_side]:
			var text := substitute(change[0], change[1])
			if game.tv != null:
				game.tv.say(text)


func substitute(p: Player, data: PlayerData) -> String:
	var side := p.team_side
	if substitutions_left[side] <= 0:
		return "Keine Wechsel mehr übrig."
	if not data in bench[side]:
		return "Dieser Spieler sitzt nicht auf der Bank."
	var slot := game.roster_of(side).find(p)
	if p.role == "GK":
		slot = 0
		if data.role != "GK" and bench[side].any(func(d: PlayerData) -> bool: return d.role == "GK"):
			return "Ins Tor gehört ein Torwart."
	elif data.role == "GK":
		return "Der Ersatztorwart kann nur den Torwart ersetzen."
	var out := p.player_data
	bench[side].erase(data) # Who leaves may not come back
	substitutions_left[side] -= 1
	data.current_stamina = 100.0
	_dress(p, data, slot, p.home_position)
	p.came_on = true
	p.fatigue = 0.0 if game.is_friendly_match else data.tired
	p.injured = false
	p.current_stamina = 100.0 - p.fatigue
	game.roster_changed()
	game.lose_time(0.5)
	var text := "Wechsel %s: %s für %s" % [game.team_of(side).short_name, data.player_name, out.player_name]
	game.last_event_message = text
	game.commentary.say("wechsel")
	return text


func _dress(p: Player, data: PlayerData, slot: int, home: Vector3) -> void:
	var team := game.team_of(p.team_side)
	var jersey := team.primary_color
	if slot == 0:
		jersey = game.keeper_colors[p.team_side]
	var keep := p.global_position
	p.setup_from_data(data, p.team_side, home, jersey, team.shorts_color, team.socks_color, slot)
	p.global_position = keep
	p.visual.set_active_indicator(p == game.active_player)


func _best_replacement(p: Player) -> PlayerData:
	if not can_substitute(p.team_side):
		return null
	var best: PlayerData = null
	for data: PlayerData in bench[p.team_side]:
		if (data.role == "GK") != (p.role == "GK"):
			continue
		if best == null or (data.role == p.role and best.role != p.role) or (data.role == best.role and data.get_overall_rating() > best.get_overall_rating()):
			best = data
	return best


# From the menus (step 0) or by button during the match, where it goes round
func choose_style(side: String, style: int) -> void:
	style = clampi(style, -2, 2)
	if game.net.guest_match():
		game.net.send_coach("tactic", style, 0)
		tactic.Away = style
	else:
		tactic[side] = style
	if side == "Home" or game.net.guest_match():
		wanted_style = style
	if game.tv != null:
		game.tv.say("Spielweise: %s" % STYLES[style + 2])


# The opponent's coach reacts to tired legs and the score. Called whenever play is stopped.
func ai_coach() -> void:
	var minute := game.match_minute
	if game.net.hosting_match() or game.couch == 1:
		return # The other player is the coach
	var lead := game.score_away - game.score_home
	tactic.Away = 0
	if minute > 65.0:
		tactic.Away = -1 if lead > 0 else (1 if lead < 0 else 0)
	if minute < 55.0 or minute - _last_ai_change < 8.0 or not can_substitute("Away"):
		return
	var tired: Player = null
	for p in game.away_players:
		if p.role != "GK" and (tired == null or p.fatigue > tired.fatigue):
			tired = p
	if tired == null or tired.fatigue < 14.0:
		return
	var data := _best_replacement(tired)
	if data != null:
		_last_ai_change = minute
		substitute(tired, data)


func set_formation(side: String, name_of_formation: String) -> void:
	formation[side] = name_of_formation
	var offsets := TeamData.get_formation_offsets(name_of_formation)
	var roster := game.roster_of(side)
	var direction := game.attack_sign(side)
	for i in range(mini(roster.size(), offsets.size())):
		if roster[i].role != "GK" or i == 0:
			roster[i].home_position = Vector3(offsets[i].x * direction, 0.0, offsets[i].z * direction)


# ------------------------------------------------------------------ free kicks & penalties

var _indirect := false                  # After offside: a goal only counts when a second player has touched the ball


func _setup_free_kick(side: String, spot: Vector3, indirect: bool = false) -> void:
	_indirect = indirect
	game._setup_set_piece(GameManager.MatchState.FREE_KICK, side, spot)
	var goal := Vector3(game.attack_sign(side) * game.pitch.pitch_length * 0.5, 0.0, 0.0)
	var to_goal := goal - spot
	to_goal.y = 0.0
	_place_taker(game.set_piece_taker, spot, to_goal.normalized())
	var opponents := game.players_of(_other(side))
	for p in opponents:
		var away := p.global_position - spot
		away.y = 0.0
		if p.role != "GK" and away.length() < GameManager.CIRCLE:
			var direction := away.normalized() if away.length() > 0.1 else to_goal.normalized()
			_place(p, spot + direction * (GameManager.CIRCLE + 0.3))
			away = p.global_position - spot
			away.y = 0.0
			if away.length() < GameManager.CIRCLE: # Too close to the touchline: the other way
				_place(p, spot + Vector3(to_goal.normalized().x, 0.0, -signf(spot.z) if spot.z != 0.0 else 1.0).normalized() * (GameManager.CIRCLE + 0.3))
		if p.role != "GK" and _in_own_box(taker_of_free_kick(), spot) and _in_own_box(taker_of_free_kick(), p.global_position):
			# A free kick out of the own area: opponents wait outside, as at a goal kick
			_place(p, Vector3(game.attack_sign(side) * (BOX_DEPTH - game.pitch.pitch_length * 0.5 + 0.6), 0.02, p.global_position.z))
	if to_goal.length() < 22.0:
		# Three players form a wall in front of the near half of the goal.
		var line := to_goal.normalized()
		var across := line.cross(Vector3.UP)
		var wall := opponents.filter(func(p: Player) -> bool: return p.role != "GK")
		wall.sort_custom(func(a: Player, b: Player) -> bool: return a.global_position.distance_squared_to(spot) < b.global_position.distance_squared_to(spot))
		for i in range(mini(3, wall.size())):
			_place(wall[i], spot + line * (GameManager.CIRCLE + 0.05) + across * (0.35 + 0.72 * i))
	_begin_waiting(side, 1.4, "Indirekter Freistoß!" if indirect else "Freistoß!")


func taker_of_free_kick() -> Player:
	return game.set_piece_taker


func _setup_penalty(side: String, chosen: Player = null) -> void:
	var sign_x := game.attack_sign(side)
	var spot := Vector3(sign_x * (game.pitch.pitch_length * 0.5 - PENALTY_DISTANCE), 0.25, 0.0)
	game._setup_set_piece(GameManager.MatchState.PENALTY, side, spot)
	var taker := chosen
	for p in game.players_of(side):
		if chosen == null and p.role != "GK" and (taker == null or p.attr_shot_power > taker.attr_shot_power):
			taker = p
	game.set_piece_taker = taker
	# Everybody else waits outside the box.
	var row := 0
	for p in game.home_players + game.away_players:
		if p == taker or p.role == "GK":
			continue
		if p.global_position.x * sign_x > 13.0:
			_place(p, Vector3(sign_x * (13.2 - (row % 2) * 1.3), 0.02, -12.0 + row * 1.6))
			row += 1
	_place_taker(taker, spot, Vector3(sign_x, 0.0, 0.0))
	var keeper := game.keeper_of(_other(side))
	if keeper != null:
		_place(keeper, Vector3(sign_x * 29.8, 0.02, 0.0))
		keeper.facing_direction = Vector3(-sign_x, 0.0, 0.0)
		keeper.rotation.y = atan2(sign_x, 0.0)
	penalty_aim = Vector2(0.0, 1.0)
	var defended := keeper != null and game.human_defends(_other(side))
	_begin_waiting(side, 1.8, "ELFMETER!")
	if awaiting_kick:
		game.set_piece_timer = 15.0
		game.goal_banner.text = penalty_help("ELFMETER!")
	penalty_open = not defended
	penalty_keeper = keeper if defended else null
	penalty_dance = 0.0
	if defended:
		keeper.penalty_human = true
		if side == "Away":
			game.set_active_human_player(keeper)
		else:
			game.set_away_human_player(keeper)
		penalty_wait = DANCE_SECONDS
		game.set_piece_timer = DANCE_SECONDS + (15.0 if awaiting_kick else randf_range(0.7, 2.2))
		_keeper_banner("ELFMETER!" if game.human_away() else "ELFMETER GEGEN DICH!")


# What the human in goal can do, before and after the whistle
func _keeper_banner(title: String) -> void:
	var help := _fill_for(penalty_keeper.team_side, "Auf der Linie tanzen: {move}  –  gleich kommt der Pfiff" if not penalty_open else "Ecke halten: {move} und {shoot} oder {tackle} = springen")
	if awaiting_kick:
		var taker := _fill_for(game.set_piece_team, "{move} zielen, {shoot} halten und loslassen" if penalty_open else "{move} zielen, {shoot} erst nach dem Pfiff")
		var keeper := _fill_for(penalty_keeper.team_side, "{move} und {shoot} = springen" if penalty_open else "{move} tanzen")
		help = "Schütze: %s   ·   Torwart: %s" % [taker, keeper]
	game.show_banner(title, help, Color.TRANSPARENT)


# Key names of whoever plays this team, at this computer or as a guest
func _fill_for(side: String, text: String) -> String:
	if side == "Away" and game.couch == 1:
		return game.keys.fill(text, game.second_pad >= 0, 1)
	return game.keys.fill(text, game.controller_prompt if side == "Home" else false, 0)


func _tick_penalty(delta: float) -> void:
	if penalty_keeper == null or not is_instance_valid(penalty_keeper):
		penalty_open = true
		return
	var side := signf(game.ball.global_position.x)
	var steer := side * game.human_direction(penalty_keeper).x * 2.9
	var z := penalty_keeper.global_position.z
	if absf(z) > 1.7 and z * steer > 0.0:
		steer = 0.0
	penalty_keeper.velocity = Vector3(0.0, 0.0, steer)
	penalty_dance += absf(steer) * delta
	if not penalty_open:
		penalty_wait -= delta
		if penalty_wait <= 0.0:
			penalty_open = true
			game.audio.play_whistle()
			_keeper_banner("DER BALL IST FREI!")


func penalty_help(title: String) -> String:
	var second := game.set_piece_team == "Away"
	if second and game.couch != 1:
		return title + "\nEcke wählen, Schuss halten und im grünen Bereich loslassen"
	return title + "\n" + game.keys.fill("Zielen: {move} · {shoot} halten, im grünen Bereich loslassen", game.second_pad >= 0 if second else game.controller_prompt, 1 if second else 0)


# right: +1 is to the right on the screen, seen from behind the taker
func move_penalty_aim(steer: Vector2, delta: float) -> void:
	penalty_aim.x = clampf(penalty_aim.x + steer.x * 4.2 * delta, -3.6, 3.6)
	penalty_aim.y = clampf(penalty_aim.y - steer.y * 2.4 * delta, 0.15, 2.35)


# How far the ball may stray from the target, and how much it climbs, for this power (0 to 1)
static func penalty_error(taker: Player, power: float) -> Vector2:
	var error := lerpf(0.34, 0.14, clampf((taker.attr_shot_power - 50.0) / 45.0, 0.0, 1.0))
	if taker.talent == "knipser":
		error *= 0.6
	var over := maxf(0.0, power - PENALTY_BEST.y) / (1.0 - PENALTY_BEST.y)
	return Vector2(error * (1.0 + over * 3.2), over * 3.4)


# Weak shots are easy to save, too hard ones miss. Between the two lies PENALTY_BEST.
func _take_penalty(kind: String, power: float) -> void:
	var taker := game.set_piece_taker
	var side := taker.team_side
	var ball := game.ball
	var keeper := game.keeper_of(_other(side))
	power = maxf(power, 0.08)
	var firm := clampf(power / PENALTY_BEST.x, 0.0, 1.0)
	if keeper != null:
		keeper.penalty_instinct = 1.5
		# Most keepers pick a corner before the kick; a weak shot they can wait for.
		var fooled := (0.28 if keeper.talent == "elferkiller" else 0.55) - 0.1 * keeper.ai_edge()
		fooled += {"curl": 0.18, "chip": 0.15}.get(kind, 0.0)
		keeper.penalty_fooled = randf() < fooled * lerpf(0.25, 1.0, firm)
	awaiting_kick = false
	game.hide_banner()
	game.goal_reset_cooldown = 0.0
	ball.restart_touch_lock = 0.0
	ball.take_control(taker)
	if penalty_keeper == null:
		game.audio.play_whistle()
	game._transition_to_state(GameManager.MatchState.PLAYING)
	game.begin_restart("penalty", taker)
	game.note_play(taker, false)
	var sign_x := game.attack_sign(side)
	var error := penalty_error(taker, power)
	var speed := lerpf(9.5, 20.0, firm) + maxf(0.0, power - PENALTY_BEST.x) * 12.0
	if kind == "chip":
		speed = lerpf(8.5, 11.5, power)
	elif kind == "curl":
		speed *= 0.94
		error.x *= 1.25
	var height := lerpf(0.35, 1.0, firm) * penalty_aim.y + error.y * randf_range(0.35, 1.0) + randfn(0.0, error.x * 0.6)
	var target := Vector3(sign_x * 30.0, 0.0, sign_x * penalty_aim.x + randfn(0.0, error.x))
	var way := target - ball.global_position
	way.y = 0.0
	ball.chip_to(target, way.length() / speed, maxf(0.14, height))
	ball.high_ball = false
	ball.pickup_lock = maxf(ball.pickup_lock, 0.2)
	ball.last_touch_team = side
	ball.last_touch_player = taker
	taker.dribble_touch_cooldown = 0.4
	taker.ai_decision_cooldown = 0.8
	game.register_shot(taker)
	_look_at(taker, target)
	if taker.visual != null:
		taker.visual.trigger_shoot_anim()


# The computer aims at a corner; better players dare more and meet the right power more often.
func _computer_penalty() -> void:
	var taker := game.set_piece_taker
	var skill := clampf((taker.attr_shot_power - 50.0) / 45.0, 0.0, 1.0) + 0.3 * taker.ai_edge()
	penalty_aim = Vector2(randf_range(1.4, 2.9 + 0.3 * skill) * (1.0 if randf() < 0.5 else -1.0), randf_range(0.2, 1.9))
	var middle := (PENALTY_BEST.x + PENALTY_BEST.y) * 0.5
	if penalty_keeper != null:
		# A keeper who stands to one side offers the other, and one who keeps moving gets on his nerves.
		var off := penalty_keeper.global_position.z * signf(game.ball.global_position.x)
		if absf(off) > 0.3 and randf() < 0.7:
			penalty_aim.x = -signf(off) * absf(penalty_aim.x)
		skill -= 0.7 * clampf(penalty_dance / 7.0, 0.0, 1.0)
	_take_penalty("curl" if randf() < 0.15 else "shoot", clampf(randfn(middle, lerpf(0.17, 0.08, skill)), 0.2, 1.0))


func _begin_waiting(side: String, ai_seconds: float, title: String) -> void:
	awaiting_kick = game.human_away() if side == "Away" else game.active_player != null and game.active_player.is_human_controlled
	game.set_piece_timer = 9.0 if awaiting_kick else ai_seconds
	if awaiting_kick and side == "Away":
		game.set_away_human_player(game.set_piece_taker)
		game.show_banner(title, "Ecke wählen und schießen oder passen" if game.couch == 0 else game.keys.fill("{move} Ecke · {shoot} Schuss · {curl} angeschnitten · {chip} Lupfer", game.second_pad >= 0, 1), Color.TRANSPARENT)
	elif awaiting_kick:
		game.set_active_human_player(game.set_piece_taker)
		game.show_banner(title, game.keys.fill("{move} Ecke · {shoot} Schuss · {curl} angeschnitten · {chip} Lupfer", game.controller_prompt), Color.TRANSPARENT)


# The human takes his goal kicks himself, the computer plays them as before.
func prepare_goal_kick(side: String) -> void:
	_early_kick = []
	var keeper := game.keeper_of(side)
	var human: bool = game.human_away() if side == "Away" else game.active_player != null and game.active_player.is_human_controlled
	if keeper == null or not human:
		return
	awaiting_kick = true
	game.set_piece_timer = 10.0
	if side == "Away":
		game.set_away_human_player(keeper)
	else:
		game.set_active_human_player(keeper)


# The human throws in himself, with three team-mates on offer.
func prepare_throw_in(side: String) -> void:
	var taker := game.set_piece_taker
	var human: bool = game.human_away() if side == "Away" else game.active_player != null and game.active_player.is_human_controlled
	if taker == null or not human or game.training.active:
		return
	awaiting_kick = true
	game.set_piece_timer = 10.0
	if side == "Away":
		game.set_away_human_player(taker)
	else:
		game.set_active_human_player(taker)
	var spot := game.set_piece_spot
	var z := signf(spot.z)
	var way := game.attack_sign(side)
	var free := game.players_of(side).filter(func(p: Player) -> bool: return p.role != "GK" and p != taker)
	var guards := game.players_of(_other(side)).filter(func(p: Player) -> bool: return p.role != "GK")
	for offer: Vector2 in [Vector2(2.5, 6.5), Vector2(9.0, 4.0), Vector2(-6.0, 7.0)]:
		var point := Vector3(clampf(spot.x + offer.x * way, -27.0, 27.0), 0.02, spot.z - z * offer.y)
		for list: Array in [free, guards]:
			if list.is_empty():
				continue
			var best: Player = list[0]
			for p: Player in list:
				if p.global_position.distance_squared_to(point) < best.global_position.distance_squared_to(point):
					best = p
			list.erase(best)
			_place(best, point if list == free else point + Vector3(-way * 1.5, 0.0, -z * 3.6))
			_look_at(best, spot)
	_hold_ball_overhead()


func _hold_ball_overhead() -> void:
	var taker := game.set_piece_taker
	game.ball.reset_ball(taker.global_position + Vector3(0.0, 1.95, -signf(game.set_piece_spot.z) * 0.12))


# Where a throw-in comes down. Only into the pitch, further the longer the button is held.
func throw_target(taker: Player, aim: Vector3, charge: float, high: bool) -> Vector3:
	var from := taker.global_position
	var inward := Vector3(0.0, 0.0, -signf(from.z))
	var receiver := game.set_piece_receiver
	if aim.length() < 0.3:
		aim = receiver.global_position - from if receiver != null and receiver != taker else inward
	aim.y = 0.0
	aim = aim.normalized()
	if aim.dot(inward) < 0.12:
		aim = Vector3(signf(aim.x), 0.0, inward.z * 0.15).normalized() # Down the line
	var far := lerpf(9.0, 19.0, charge) if high else lerpf(4.0, 13.0, charge)
	if charge <= 0.0:
		far = 13.0 if high else 7.0
	var target := from + aim * far
	return Vector3(clampf(target.x, -28.5, 28.5), 0.0, clampf(target.z, -18.6, 18.6))


func _take_throw_in(kind: String, charge: float) -> void:
	awaiting_kick = false
	var taker := game.set_piece_taker
	var side := taker.team_side
	var ball := game.ball
	var steer := taker._get_movement_input()
	var aim := Vector3(steer.x, 0.0, steer.y)
	var high := kind in ["shoot", "chip"]
	var target := throw_target(taker, aim, charge, high)
	var mate: Player = null
	if charge <= 0.0 and not high:
		mate = game.set_piece_receiver if steer.length() < 0.3 else game.find_best_pass_target(taker, (target - taker.global_position).normalized())
	if mate == null or mate.global_position.distance_to(taker.global_position) > 15.0:
		mate = game.closest_mate_to(taker, target)
	if mate != null and mate != taker:
		var spot := Vector3(mate.global_position.x, 0.0, mate.global_position.z)
		if (charge <= 0.0 and not high) or spot.distance_to(target) < 2.5:
			target = spot.move_toward(Vector3(taker.global_position.x, 0.0, taker.global_position.z), 0.7) # To his feet
	taker.allow_out_of_bounds_for_set_piece = false
	game.goal_reset_cooldown = 0.0
	game._transition_to_state(GameManager.MatchState.PLAYING)
	taker.global_position.z = clampf(taker.global_position.z, -19.5, 19.5)
	var from := Vector3(clampf(ball.global_position.x, -29.5, 29.5), 1.9, signf(taker.global_position.z) * 19.4)
	ball.reset_ball(from)
	var distance := Vector2(target.x - from.x, target.z - from.z).length()
	ball.chip_to(target, 0.52 + distance * (0.052 if high else 0.040), 0.25)
	ball.high_ball = high # The short throw is taken down, not headed on
	ball.restart_touch_lock = 0.2
	ball.pickup_lock = maxf(ball.pickup_lock, 0.2)
	ball.last_touch_team = side
	ball.last_touch_player = taker
	ball.intended_receiver = mate
	ball.human_pass_side = side
	game.begin_restart("throw", taker)
	offside_players.clear() # No offside from a throw-in
	taker.dribble_touch_cooldown = 0.6
	_look_at(taker, target)
	if taker.visual != null:
		taker.visual.trigger_art_action("throw_in")
	if mate != null and mate != taker:
		game._receive(mate, taker)


# Goal kick: first everybody has to leave the penalty area. True when nobody but the keeper is left.
func clear_box(delta: float) -> bool:
	if game.training.active:
		return true
	var side := signf(game.ball.global_position.x) # The end where the goal kick is taken
	var front := game.pitch.pitch_length * 0.5 - BOX_DEPTH - 0.8
	var clear := true
	for p in game.home_players + game.away_players:
		if p == game.set_piece_taker:
			continue
		var at := p.global_position
		if at.x * side < front or absf(at.z) > BOX_HALF_WIDTH + 0.8:
			continue
		clear = false
		# The shortest way out, to the front or to the side
		var way := Vector3(-side, 0.0, 0.0) if at.x * side - front < BOX_HALF_WIDTH + 0.8 - absf(at.z) else Vector3(0.0, 0.0, signf(at.z) if at.z != 0.0 else 1.0)
		p.velocity = way * 6.2
		p.facing_direction = way
		p.rotation.y = rotate_toward(p.rotation.y, atan2(-way.x, -way.z), delta * 9.0)
	box_clear = clear
	return clear


var box_clear := true
var _early_kick := []             # The keeper's kick was chosen before the area was empty


func _take_goal_kick(kind: String, charge: float) -> void:
	if not clear_box(0.016):
		_early_kick = [kind, charge]
		return
	_early_kick = []
	awaiting_kick = false
	var keeper := game.set_piece_taker
	game.goal_reset_cooldown = 0.0
	game.ball.restart_touch_lock = 0.0
	game._transition_to_state(GameManager.MatchState.PLAYING)
	var mate := keeper.keeper_release(Player.keeper_kind(kind), charge)
	game.begin_restart("goalkick", keeper)
	offside_players.clear() # No offside from a goal kick
	if mate != null:
		game._receive(mate, keeper)
		game.ball.intended_receiver = mate


func _place_taker(p: Player, spot: Vector3, direction: Vector3) -> void:
	_place(p, spot - direction * 0.8)
	p.facing_direction = direction
	p.rotation.y = atan2(-direction.x, -direction.z)


func _place(p: Player, point: Vector3) -> void:
	p.global_position = Vector3(clampf(point.x, -29.6, 29.6), 0.02, clampf(point.z, -19.5, 19.5))
	p.velocity = Vector3.ZERO


func tick_kick(delta: float) -> void:
	referee.follow(game.ball.global_position, delta)
	game.set_piece_timer -= delta
	if game.match_state == GameManager.MatchState.PENALTY:
		_tick_penalty(delta)
	if game.match_state == GameManager.MatchState.GOAL_KICK:
		if not clear_box(delta):
			game.set_piece_timer = maxf(game.set_piece_timer, 3.0)
			return
		if not _early_kick.is_empty():
			_take_goal_kick(_early_kick[0], _early_kick[1])
			return
	if game.match_state == GameManager.MatchState.THROW_IN:
		_hold_ball_overhead()
		if game.set_piece_timer <= 0.0:
			take_kick("pass")
		return
	if game.set_piece_timer <= 0.0:
		if game.match_state == GameManager.MatchState.GOAL_KICK:
			take_kick("shoot", 0.5)
			return
		if game.match_state == GameManager.MatchState.CORNER:
			take_kick("pass" if not awaiting_kick and game.corner_variant == 0 else "shoot")
			return
		if game.match_state == GameManager.MatchState.PENALTY:
			take_kick("shoot", 0.5)
			return
		take_kick("shoot" if awaiting_kick or _ai_wants_to_shoot() else "pass")


func _ai_wants_to_shoot() -> bool:
	var goal := Vector3(game.attack_sign(game.set_piece_team) * 30.0, 0.0, 0.0)
	return not _indirect and game.ball.global_position.distance_to(goal) < 20.0 and absf(game.ball.global_position.z) < 12.0 and randf() < 0.7


func take_kick(kind: String, charge: float = 0.0) -> void:
	if game.match_state == GameManager.MatchState.CORNER:
		_take_corner(kind, charge)
		return
	if game.match_state == GameManager.MatchState.GOAL_KICK:
		_take_goal_kick(kind, charge)
		return
	if game.match_state == GameManager.MatchState.THROW_IN:
		_take_throw_in(kind, charge)
		return
	if game.match_state == GameManager.MatchState.PENALTY:
		if not penalty_open:
			return # Not before the whistle
		if awaiting_kick:
			_take_penalty(kind, charge)
		else:
			_computer_penalty()
		return
	var taker := game.set_piece_taker
	var human := awaiting_kick
	awaiting_kick = false
	game.hide_banner()
	game.goal_reset_cooldown = 0.0
	game.ball.restart_touch_lock = 0.0
	game.ball.take_control(taker)
	game.audio.play_whistle()
	game._transition_to_state(GameManager.MatchState.PLAYING)
	game.begin_restart("freekick", taker, _indirect)
	if kind == "curl" or kind == "chip":
		if kind == "curl":
			taker.perform_human_curl(charge)
		else:
			taker.perform_human_chip(charge)
	elif kind == "shoot":
		var goal := Vector3(game.attack_sign(taker.team_side) * 29.2, 0.0, 0.0)
		if human:
			taker.perform_human_shot(charge, 2.4)
		else:
			var aim := Vector3(goal.x, 0.0, randf_range(1.2, 3.1) * (1.0 if randf() < 0.5 else -1.0))
			if randf() < 0.5:
				taker.perform_curl(aim)
			else:
				taker.perform_shoot(aim - taker.global_position, randf_range(2.1, 2.6), 1.0)
	elif not (taker.perform_human_pass(charge) if human else taker.perform_pass()):
		taker.perform_pass(taker.facing_direction, 10.0)
	taker.ai_decision_cooldown = 0.8


# ------------------------------------------------------------------ corners

# Places everybody, then waits for the taker.
func prepare_corner(side: String) -> void:
	var spot := game.set_piece_spot
	var x := signf(spot.x)
	var z := signf(spot.z)
	var taker := game.set_piece_taker
	# Distance from the halfway line, height relative to the corner's side
	var slots := [Vector2(24.8, -2.6), Vector2(25.2, 2.8), Vector2(22.0, 0.2), Vector2(20.8, -5.0), Vector2(21.0, 5.2),
		Vector2(22.5, 13.0), Vector2(14.5, 2.0), Vector2(1.0, -6.0), Vector2(0.0, 5.0)]
	var order := {"ST": 0, "MID": 1, "DEF": 2, "GK": 3}
	var by_role := func(a: Player, b: Player) -> bool: return order.get(a.role, 1) < order.get(b.role, 1)
	var mates := game.players_of(side).filter(func(p: Player) -> bool: return p.role != "GK" and p != taker)
	mates.sort_custom(by_role)
	for i in range(mini(mates.size(), slots.size())):
		_place(mates[i], Vector3(x * slots[i].x, 0.02, z * slots[i].y))
		_look_at(mates[i], spot)
	var defenders := game.players_of(_other(side)).filter(func(p: Player) -> bool: return p.role != "GK")
	defenders.sort_custom(func(a: Player, b: Player) -> bool: return order.get(a.role, 1) > order.get(b.role, 1))
	for i in range(defenders.size()):
		var where := Vector3(x * 4.0, 0.02, z * 2.0) # The last one waits for the counter-attack
		if i < 7:
			where = Vector3(x * (slots[i].x + 1.2), 0.02, z * (slots[i].y - signf(slots[i].y) * 0.7))
		elif i == 7:
			where = Vector3(x * 28.6, 0.02, z * 3.2) # Near post
		elif i == 8:
			where = Vector3(x * 17.0, 0.02, z * -2.0)
		_place(defenders[i], where)
		_look_at(defenders[i], spot)
	var keeper := game.keeper_of(_other(side))
	if keeper != null:
		_place(keeper, Vector3(x * 29.0, 0.02, 0.0))
		_look_at(keeper, spot)
	if taker != null:
		var inward := (Vector3(x * 22.0, 0.0, 0.0) - spot)
		inward.y = 0.0
		inward = inward.normalized()
		taker.allow_out_of_bounds_for_set_piece = true
		taker.global_position = Vector3(spot.x, 0.02, spot.z) - inward * 0.75
		_look_at(taker, Vector3(x * 22.0, 0.0, 0.0))
	_begin_waiting(side, 2.6, "Ecke!")
	if awaiting_kick:
		game.set_piece_timer = 20.0
		if side == "Home" or game.couch == 1:
			var second := side == "Away"
			game.goal_banner.text = game.keys.fill("Ecke! Zielen: {move}\n{shoot} Flanke · {pass} flach · halten = weiter", game.second_pad >= 0 if second else game.controller_prompt, 1 if second else 0)


func _look_at(p: Player, point: Vector3) -> void:
	var way := point - p.global_position
	way.y = 0.0
	if way.length() < 0.1:
		return
	p.facing_direction = way.normalized()
	p.rotation.y = atan2(-way.x, -way.z)


# Where a corner goes. Also used for the aiming line on the pitch.
func corner_target(from: Vector3, steer: Vector2, charge: float) -> Vector3:
	var x := signf(from.x)
	var way := Vector3(x * 22.0, 0.0, 0.0) - from
	way.y = 0.0
	var inward := Vector3(-x, 0.0, -signf(from.z))
	var wish := Vector3(steer.x, 0.0, steer.y)
	if wish.length() > 0.3 and wish.normalized().dot(inward) > 0.05:
		way = wish
	var distance := 21.0 if charge <= 0.0 else lerpf(Player.SHORTEST_PASS, Player.LONGEST_PASS, charge)
	var target := from + way.normalized() * distance
	return Vector3(clampf(target.x, -28.5, 28.5), 0.0, clampf(target.z, -18.5, 18.5))


func _take_corner(kind: String, charge: float) -> void:
	var taker := game.set_piece_taker
	var human := awaiting_kick
	var side := game.set_piece_team
	awaiting_kick = false
	game.hide_banner()
	game.goal_reset_cooldown = 0.0
	game._transition_to_state(GameManager.MatchState.PLAYING)
	var ball := game.ball
	var from := Vector3(clampf(ball.global_position.x, -29.5, 29.5), 0.3, clampf(ball.global_position.z, -19.5, 19.5))
	ball.reset_ball(from)
	var x := signf(from.x)
	var z := signf(from.z)
	var target := Vector3.ZERO
	var receiver: Player = null
	if human:
		var steer := taker._get_movement_input()
		target = corner_target(from, steer, charge)
		if kind == "pass" and charge <= 0.0 and steer.length() < 0.3:
			receiver = game.closest_mate_to(taker, from) # Tapped without aiming: short corner
			if receiver != null:
				target = receiver.global_position
	elif kind == "pass":
		receiver = game.closest_mate_to(taker, from)
		target = receiver.global_position if receiver != null else Vector3(x * 22.0, 0.0, z * 10.0)
	else:
		target = Vector3(x * randf_range(21.5, 25.0), 0.0, z * (randf_range(1.5, 4.0) if game.corner_variant == 1 else randf_range(-4.5, 0.5)))
	if receiver == null:
		receiver = game.closest_mate_to(taker, target)
	var sway := 0.25 if taker.talent == "flanke" else 1.4
	target += Vector3(randf_range(-sway, sway), 0.0, randf_range(-sway, sway))
	var way := target - from
	way.y = 0.0
	if kind == "pass":
		ball.kick(way, Ball.pass_power_for(way.length()), 0.035)
	else:
		ball.lob_to(target)
	ball.restart_touch_lock = 0.25
	offside_players.clear()
	game.stats._pass = {"player": taker, "side": side} # A corner can be an assist
	ball.last_touch_team = side
	ball.last_touch_player = taker
	game.begin_restart("corner", taker)
	ball.intended_receiver = receiver
	if human:
		ball.human_pass_side = side
	taker.allow_out_of_bounds_for_set_piece = false
	taker.ai_decision_cooldown = 0.8
	_look_at(taker, target)
	if taker.visual != null:
		taker.visual.trigger_art_action("cross_corner")


func _other(side: String) -> String:
	return "Away" if side == "Home" else "Home"


# ------------------------------------------------------------------ half-time

func begin_half_time() -> void:
	half_time_menu_shown = false
	_walk_time = 0.0
	_walkers.clear()
	for p in game.home_players + game.away_players:
		var lane := (-0.95 if p.team_side == "Home" else 0.95)
		var front := Vector3(lane, 0.02, -19.5)
		_walkers.append({"player": p, "path": [front, Vector3(lane, 0.02, -27.5)], "speed": randf_range(2.9, 3.7)})
	referee.hide()


# Players jog into the tunnel, then the coach menu opens.
func tick_half_time(delta: float) -> void:
	if half_time_menu_shown:
		game.start_second_half() # Reached only when the menu has been closed
		return
	_walk_time += delta
	var walking := false
	for walker in _walkers:
		var p: Player = walker.player
		var path: Array = walker.path
		if path.is_empty():
			p.visible = false
			continue
		walking = true
		var gap: Vector3 = path[0] - p.global_position
		gap.y = 0.0
		if gap.length() < 0.35:
			path.remove_at(0)
			continue
		p.global_position += gap.normalized() * float(walker.speed) * delta
		p.rotation.y = rotate_toward(p.rotation.y, atan2(-gap.x, -gap.z), delta * 6.0)
		p.visual.update_animation(delta, walker.speed)
	var t := smoothstep(0.0, 9.0, _walk_time)
	game.camera.fov = 48.0
	game.camera.global_position = Vector3(lerpf(-9.0, -3.0, t), lerpf(8.0, 4.0, t), lerpf(9.0, -6.0, t))
	game.camera.look_at(Vector3(0.0, 1.5, -21.0))
	if not walking or _walk_time > 13.0:
		show_half_time_menu()


func show_half_time_menu() -> void:
	half_time_menu_shown = true
	for p in game.home_players + game.away_players:
		p.visible = true
	referee.show()
	ai_coach()
	game.hide_banner()
	var title := "HALBZEIT  " + game.result_line()
	game.net.open_guest_coach(title)
	game.open_coach_menu(title)


# ------------------------------------------------------------------ career

# Red cards mean one match off, injuries one to three.
func apply_career_consequences() -> void:
	for data in sent_off:
		data.matches_out = 1
		data.out_reason = "Gesperrt"
	for data: PlayerData in yellow_cards:
		if data in sent_off:
			continue
		data.yellows += 1
		if data.yellows % 5 == 0:
			data.matches_out = 1
			data.out_reason = "5. Gelbe"
	for data in injured:
		data.matches_out = 1 if randf() < 0.65 else (2 if randf() < 0.75 else 3)
		data.out_reason = "Verletzt"
