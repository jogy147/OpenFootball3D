extends Control
class_name TvHud
## Score, clock, player cards and a small map, the way television shows it.

const INK := Color(0.04, 0.07, 0.12, 0.88)
const PALE := Color(0.95, 0.97, 1.0)
const HELP := ["{move}  Laufen", "{sprint}  Sprint", "{pass}  Pass (halten = weiter)", "{shoot}  Schuss (halten = fest)", "{curl}  Angeschnitten", "{chip}  Lupfer",
	"{tackle}  Zweikampf", "{switch}  Spieler wechseln", "{style}  Spielweise", "{coach}  Trainer"]
const MAP := Rect2(1070, 566, 190, 130)

var game: GameManager
var help_time := 0.0              # The key card shows for a while after kick-off, F1 brings it back
var message := ""
var message_time := 0.0
var _tick := 0.0
var _font: Font


func setup(p_game: GameManager) -> void:
	game = p_game
	name = "TvHud"
	size = Vector2(1280, 720) # The whole layer is moved to the middle of wide or tall windows
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func say(text: String) -> void:
	if text != message:
		message = text
		message_time = 4.5


func toggle_help() -> void:
	help_time = 0.0 if help_time > 0.0 else 30.0


func _process(delta: float) -> void:
	message_time = maxf(0.0, message_time - delta)
	if game != null and game.match_state == GameManager.MatchState.PLAYING:
		help_time = maxf(0.0, help_time - delta)
	_tick -= delta
	if _tick <= 0.0 and visible:
		_tick = 0.05
		queue_redraw()


func _draw() -> void:
	if game == null or game.home_team_data == null or game.away_team_data == null:
		return
	_draw_score()
	var running := not game._is_presentation() and not game.ceremony.active
	if not running:
		return
	_draw_card(game.active_player, 1, Vector2(20, 640))
	if game.second_player() != null and game.couch > 0:
		_draw_card(game.second_player(), 2, Vector2(20, 562))
	if not game.training.active:
		_draw_map()
	if help_time > 0.0:
		_draw_help(0, 980.0)
		if game.couch > 0 and not game.goal_panel.visible:
			_draw_help(1, 690.0)


func _text(text: String, at: Vector2, size: int, color: Color = PALE, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font, at, text, align, width, size, color)


func _draw_score() -> void:
	var x := 20.0
	var y := 18.0
	if game.training.active:
		draw_rect(Rect2(x, y, 176, 40), INK)
		_text("TRAINING", Vector2(x, y + 28), 21, PALE, 176, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var sides := game.shown_sides()
	var home := game.team_of(sides[0])
	var away := game.team_of(sides[1])
	draw_rect(Rect2(x, y, 312, 40), INK)
	draw_rect(Rect2(x, y, 7, 40), home.primary_color)
	draw_rect(Rect2(x + 213, y, 7, 40), away.primary_color)
	_text(home.short_name, Vector2(x + 7, y + 28), 21, PALE, 66, HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(x + 73, y, 74, 40), Color(0.96, 0.97, 1.0, 0.96))
	_text("%d : %d" % [game.goals_of(sides[0]), game.goals_of(sides[1])], Vector2(x + 73, y + 29), 24, Color(0.05, 0.08, 0.14), 74, HORIZONTAL_ALIGNMENT_CENTER)
	_text(away.short_name, Vector2(x + 147, y + 28), 21, PALE, 66, HORIZONTAL_ALIGNMENT_CENTER)
	var minute := int(game.match_minute)
	var clock := "%02d:%02d" % [minute, int((game.match_minute - minute) * 60.0)] if game.match_minute <= game.half_limit() + 0.001 else game.minute_text()
	_text(clock, Vector2(x + 220, y + 28), 20, Color(1.0, 0.88, 0.35), 92, HORIZONTAL_ALIGNMENT_CENTER)
	var half: String = ["1. Halbzeit", "2. Halbzeit", "Verlängerung", "Verlängerung"][clampi(game.current_half - 1, 0, 3)]
	if game.shootout.active:
		half = "Elfmeterschießen  %s" % game.shootout.score_text()
	elif not game.is_friendly_match and game.competition != "":
		half += "  ·  " + game.competition
	draw_rect(Rect2(x, y + 40, 312, 22), Color(0.04, 0.07, 0.12, 0.66))
	_text(half, Vector2(x + 10, y + 56), 13, Color(0.78, 0.86, 0.96))
	if message_time > 0.0 and message != "" and not game._is_presentation():
		var alpha := clampf(message_time, 0.0, 1.0)
		var width := minf(_font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24.0, 620.0)
		draw_rect(Rect2(x, y + 68, width, 28), Color(INK, 0.80 * alpha))
		_text(message, Vector2(x + 12, y + 88), 16, Color(PALE, alpha), width - 16.0)


func _draw_card(p: Player, number: int, at: Vector2) -> void:
	if p == null or p.player_data == null:
		return
	var team := game.team_of(p.team_side)
	var tint: Color = game.RING_COLORS[number - 1]
	draw_rect(Rect2(at, Vector2(288, 62)), INK)
	draw_rect(Rect2(at, Vector2(7, 62)), tint)
	_text(str(p.shirt_number), at + Vector2(10, 40), 28, team.primary_color.lerp(Color.WHITE, 0.45), 48, HORIZONTAL_ALIGNMENT_CENTER)
	_text(p.player_data.player_name, at + Vector2(62, 24), 18, PALE, 218)
	_text("★ " + Talents.title(p.talent), at + Vector2(62, 42), 13, Color(1.0, 0.86, 0.40), 150)
	if game.couch > 0:
		_text("Spieler %d" % number, at + Vector2(200, 42), 13, tint, 80, HORIZONTAL_ALIGNMENT_RIGHT)
	var share := clampf(p.current_stamina / 100.0, 0.0, 1.0)
	draw_rect(Rect2(at + Vector2(62, 49), Vector2(218, 6)), Color(1, 1, 1, 0.14))
	draw_rect(Rect2(at + Vector2(62, 49), Vector2(218 * share, 6)), Color(0.90, 0.30, 0.25).lerp(Color(0.35, 0.88, 0.45), share))


func _draw_map() -> void:
	draw_rect(MAP.grow(4), Color(0.03, 0.06, 0.08, 0.70))
	draw_rect(MAP, Color(0.10, 0.30, 0.14, 0.62))
	var line := Color(1, 1, 1, 0.34)
	draw_rect(MAP, line, false, 1.0)
	draw_line(Vector2(MAP.get_center().x, MAP.position.y), Vector2(MAP.get_center().x, MAP.end.y), line)
	draw_arc(MAP.get_center(), 19.0, 0.0, TAU, 24, line)
	for x in [MAP.position.x, MAP.end.x - 30.0]:
		draw_rect(Rect2(x, MAP.get_center().y - 32.0, 30, 64), line, false, 1.0)
	for p in game.home_players + game.away_players:
		var at := _spot(p.global_position)
		var color := game.team_of(p.team_side).primary_color
		draw_circle(at, 4.4, Color(0, 0, 0, 0.75))
		draw_circle(at, 3.5, color if p.role != "GK" else color.lerp(Color.WHITE, 0.55))
		if p == game.active_player:
			draw_arc(at, 6.6, 0.0, TAU, 16, game.RING_COLORS[0], 1.8)
		elif game.couch > 0 and p == game.second_player():
			draw_arc(at, 6.6, 0.0, TAU, 16, game.RING_COLORS[1], 1.8)
	var ball := _spot(game.ball.global_position)
	draw_circle(ball, 3.4, Color.BLACK)
	draw_circle(ball, 2.6, Color.WHITE)


func _spot(at: Vector3) -> Vector2:
	return MAP.position + Vector2(clampf(at.x / 60.0 + 0.5, 0.0, 1.0) * MAP.size.x, clampf(at.z / 40.0 + 0.5, 0.0, 1.0) * MAP.size.y)


func _draw_help(who: int, x: float) -> void:
	var fade := clampf(help_time, 0.0, 1.0)
	var box := Rect2(x, 18, 280, 30 + HELP.size() * 21)
	draw_rect(box, Color(INK, 0.80 * fade))
	for i in range(HELP.size()):
		var line := game.keys.fill(HELP[i], game.second_pad >= 0 if who == 1 else game.controller_prompt, who)
		if who == 1 and "{coach}" in HELP[i]:
			continue
		var key := line.get_slice("  ", 0)
		_text(key, Vector2(x + 6, 40 + i * 21), 14, Color(game.RING_COLORS[who], fade), 108, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(line.substr(key.length()).strip_edges(), Vector2(x + 124, 40 + i * 21), 14, Color(PALE, fade), 154)
	_text("F1 blendet das ein und aus" if who == 0 else "Spieler 2", Vector2(x, box.end.y - 8), 12, Color(0.7, 0.8, 0.9, fade), 280, HORIZONTAL_ALIGNMENT_CENTER)
