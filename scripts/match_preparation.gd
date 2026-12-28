extends MarginContainer
class_name MatchPreparation
## Before kick-off: choose the club, the opponent, home or away, and the line-up.
## "friendly" and "network" work on copies, "career" edits the real squad.

signal kick_off(mode: String, club: int, opponent: int, at_home: bool)
signal closed(mode: String)
signal team_changed()

var career: CareerManager
signal style_changed(style: int)
var style_select: OptionButton
var mode := "friendly"
var club_select: OptionButton
var opponent_select: OptionButton
var venue_select: OptionButton
var formation_select: OptionButton
var starters: ItemList
var bench: ItemList
var title: Label
var ground_label: Label
var hint: Label
var kick_off_button: Button
var opponent_row: Control
var venue_row: Control
var weather_select: OptionButton
var decision_select: OptionButton
var weather_row: Control
var couch_row: Control
var couch_select: OptionButton
var decision_row: Control
var _opened := false
var table: LeagueTable
var _copies := {}     # team_id -> TeamData


func _init() -> void:
	name = "PreparationPanel"
	custom_minimum_size = Vector2(1280, 720)
	size = Vector2(1280, 720)
	for side in ["left", "right"]:
		add_theme_constant_override("margin_" + side, 28)
	add_theme_constant_override("margin_top", 30)
	add_theme_constant_override("margin_bottom", 22)
	hide()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	add_child(rows)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	rows.add_child(title)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	rows.add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(370, 0)
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	club_select = _choice(left, "Deine Mannschaft")
	club_select.name = "ClubSelect"
	opponent_select = _choice(left, "Gegner")
	opponent_row = opponent_select.get_parent()
	venue_select = _choice(left, "Spielort")
	venue_row = venue_select.get_parent()
	venue_select.add_item("Heimspiel")
	venue_select.add_item("Auswärtsspiel")
	weather_select = _choice(left, "Wetter")
	weather_row = weather_select.get_parent()
	for text in ["Zufällig", "Sonne", "Regen", "Schnee"]:
		weather_select.add_item(text)
	weather_select.select(1)
	decision_select = _choice(left, "Unentschieden")
	decision_row = decision_select.get_parent()
	decision_select.add_item("ist erlaubt")
	decision_select.add_item("Verlängerung + Elfmeter")
	style_select = _choice(left, "Spielweise")
	style_select.name = "StyleSelect"
	for i in range(MatchEvents.STYLES.size()):
		style_select.add_item(MatchEvents.STYLES[i])
	style_select.select(2)
	style_select.item_selected.connect(func(index: int) -> void:
		style_changed.emit(index - 2)
		hint.text = "%s: %s" % [MatchEvents.STYLES[index], MatchEvents.STYLE_TEXTS[index]])
	couch_select = _choice(left, "Zu zweit")
	couch_row = couch_select.get_parent()
	couch_select.add_item("Gegeneinander")
	couch_select.add_item("Miteinander")
	ground_label = Label.new()
	ground_label.modulate = Color(0.75, 0.88, 1.0)
	left.add_child(ground_label)
	table = LeagueTable.new()
	table.compact = true
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(table)

	starters = _list(columns, "STARTELF  –  wer soll raus?", 1.08)
	starters.name = "Starters"
	bench = _list(columns, "BANK  –  wer soll rein?", 1.0)
	bench.name = "Bench"

	hint = Label.new()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color(0.85, 0.96, 0.75)
	rows.add_child(hint)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	rows.add_child(buttons)
	formation_select = OptionButton.new()
	formation_select.custom_minimum_size = Vector2(170, 44)
	for formation in ["4-3-3", "4-4-2", "3-5-2"]:
		formation_select.add_item("Formation " + formation)
	formation_select.item_selected.connect(_on_formation)
	buttons.add_child(formation_select)
	_button(buttons, "BtnSwap", "Spieler tauschen", _on_swap)
	kick_off_button = _button(buttons, "BtnKickOff", "Anpfiff!", _on_kick_off)
	kick_off_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(buttons, "BtnBack", "Zurück", func() -> void: closed.emit(mode))

	club_select.item_selected.connect(func(_i: int) -> void: _on_club_changed())
	opponent_select.item_selected.connect(func(_i: int) -> void: _on_club_changed())
	venue_select.item_selected.connect(func(_i: int) -> void: refresh())
	starters.item_selected.connect(func(i: int) -> void: _explain(i))
	bench.item_selected.connect(func(i: int) -> void: _explain(11 + i))


func _choice(parent: Control, text: String) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(150, 0)
	row.add_child(label)
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(240, 38)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(option)
	return option


func _list(parent: Control, text: String, share: float) -> ItemList:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = share
	parent.add_child(column)
	var label := Label.new()
	label.text = text
	column.add_child(label)
	var list := ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(list)
	return list


func _button(parent: Control, node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(170, 44)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func open(p_career: CareerManager, p_mode: String) -> void:
	career = p_career
	mode = p_mode
	if not _opened:
		_opened = true
		weather_select.select(0)
	if club_select.item_count == 0:
		for club in career.clubs:
			club_select.add_item(club.team_name)
			opponent_select.add_item(club.team_name)
		opponent_select.select(1)
	if mode == "career":
		club_select.select(career.user_club_index)
		opponent_select.select(career.clubs.find(career.get_next_opponent_club()))
		venue_select.select(0 if career.is_user_home_in_next_match() else 1)
		var changes := career.replace_unavailable(career.get_user_club())
		hint.text = "" if changes.is_empty() else "Umgestellt: " + ", ".join(changes)
	else:
		hint.text = "Einen Spieler links und einen rechts anklicken, dann tauschen."
	for option in [club_select, opponent_select, venue_select]:
		option.disabled = mode == "career"
	opponent_row.visible = mode != "network"
	venue_row.visible = mode != "network"
	weather_row.visible = mode in ["friendly", "couch"]
	decision_row.visible = mode in ["friendly", "couch"]
	couch_row.visible = mode == "couch"
	if mode == "couch":
		var pads := Input.get_connected_joypads().size()
		hint.text = "Zwei Controller: jeder hat einen." if pads >= 2 else ("Spieler 1 nimmt die Tastatur, Spieler 2 den Controller." if pads == 1
			else "Kein Controller gefunden: Spieler 1 nimmt WASD, Spieler 2 die Pfeiltasten (Tasten siehe Einstellungen).")
	kick_off_button.text = "Fertig" if mode == "network" else "Anpfiff!"
	table.show_career(career)
	refresh()


func wanted_weather() -> int:
	return Weather.random_kind() if weather_select.selected == 0 else weather_select.selected - 1


func wants_decision() -> bool:
	return decision_select.selected == 1


# The squad as it will play. Without own changes that is the club itself.
func team_for(index: int, p_career: CareerManager) -> TeamData:
	var club := p_career.clubs[clampi(index, 0, p_career.clubs.size() - 1)]
	var copy: TeamData = _copies.get(club.team_id)
	if copy == null or copy.squad.size() != club.squad.size() or copy.squad.any(func(p: PlayerData) -> bool: return not p in club.squad):
		return club # Nothing prepared, or transfers have changed the squad since
	return copy


func my_team() -> TeamData:
	if mode == "career":
		return career.get_user_club()
	var team := team_for(club_select.selected, career)
	if team == career.clubs[club_select.selected]:
		team = team.copy()
		_copies[team.team_id] = team
	return team


func _on_club_changed() -> void:
	if opponent_select.selected == club_select.selected:
		opponent_select.select((club_select.selected + 1) % opponent_select.item_count)
	refresh()
	team_changed.emit()


func refresh() -> void:
	var team := my_team()
	var opponent := career.clubs[maxi(opponent_select.selected, 0)]
	# The host comes first.
	var first := team if venue_select.selected == 0 else opponent
	var second := opponent if venue_select.selected == 0 else team
	match mode:
		"career": title.text = "%s  –  %s gegen %s" % [career.next_match_title().to_upper(), first.team_name, second.team_name]
		"network": title.text = "DEINE MANNSCHAFT"
		_: title.text = "%s  gegen  %s" % [first.team_name, second.team_name]
	var host := team if mode == "network" or venue_select.selected == 0 else opponent
	ground_label.text = "Stadion: %s\nStärke: %d%s" % [StadiumLook.FINAL.name if mode == "career" and career.is_final() else StadiumLook.of(host.team_id).name, team.get_team_rating() if mode == "network" else first.get_team_rating(),
		"" if mode == "network" else "  gegen  %d" % second.get_team_rating()]
	var keep := [_selected(starters), _selected(bench)]
	starters.clear()
	bench.clear()
	for i in range(team.squad.size()):
		var p := team.squad[i]
		var list := starters if i < 11 else bench
		var index := list.add_item("%-3s  #%02d  %s   %d   ★ %s%s" % [p.role, p.shirt_number, p.player_name, p.get_overall_rating(), Talents.title(p.talent),
			("   %s" % p.out_reason if p.matches_out > 0 else "") + ("   Kraft %d%%" % roundi(100.0 - p.tired) if mode == "career" and p.tired >= 3.0 else "")])
		list.set_item_tooltip(index, Talents.text(p.talent))
		if p.matches_out > 0:
			list.set_item_custom_fg_color(index, Color(1.0, 0.45, 0.40))
	if starters.item_count > 0:
		starters.select(clampi(keep[0] if keep[0] >= 0 else 9, 0, starters.item_count - 1))
	if bench.item_count > 0:
		bench.select(clampi(keep[1], 0, bench.item_count - 1))
	for i in range(formation_select.item_count):
		if formation_select.get_item_text(i).ends_with(team.formation_name):
			formation_select.select(i)


func _selected(list: ItemList) -> int:
	var items := list.get_selected_items()
	return items[0] if not items.is_empty() else -1


func _explain(index: int) -> void:
	var team := my_team()
	if index >= team.squad.size():
		return
	var p := team.squad[index]
	hint.text = "%s  ★ %s: %s   |   Tempo %d  Ausdauer %d  Schuss %d  Pass %d  Technik %d" % [p.player_name, Talents.title(p.talent), Talents.text(p.talent),
		p.speed, p.stamina, p.shot_power, p.pass_accuracy, p.ball_control]


func _on_swap() -> void:
	var out := _selected(starters)
	var into := _selected(bench)
	if out < 0 or into < 0:
		return
	var team := my_team()
	var leaving := team.squad[out]
	var coming := team.squad[11 + into]
	if (out == 0) != (coming.role == "GK"):
		hint.text = "Ins Tor gehört ein Torwart, aufs Feld ein Feldspieler."
		return
	if coming.matches_out > 0:
		hint.text = "%s kann nicht spielen: %s." % [coming.player_name, coming.out_reason]
		return
	team.swap_lineup_players(out, 11 + into)
	hint.text = "%s spielt für %s." % [coming.player_name, leaving.player_name]
	_saved()


func _on_formation(index: int) -> void:
	my_team().set_formation(formation_select.get_item_text(index).trim_prefix("Formation "))
	_saved()


func _saved() -> void:
	if mode == "career":
		career.save_career()
	refresh()
	team_changed.emit()


func _on_kick_off() -> void:
	kick_off.emit(mode, club_select.selected, opponent_select.selected, venue_select.selected == 0)
