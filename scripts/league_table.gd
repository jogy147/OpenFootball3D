extends VBoxContainer
class_name LeagueTable
## League table as a real grid; the full version also lists results, fixtures and the cup.

var compact := false
var view := 0          # 0 the user's league, 1 or 2 a league, 3 the cup
var _grid: GridContainer
var _heading: Label
var _fixtures: RichTextLabel


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_heading = Label.new()
	add_child(_heading)
	_grid = GridContainer.new()
	add_child(_grid)


func show_career(career: CareerManager) -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	if not compact and _fixtures == null:
		_fixtures = RichTextLabel.new()
		_fixtures.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_fixtures.bbcode_enabled = true
		_fixtures.focus_mode = Control.FOCUS_NONE
		add_child(_fixtures)
	_grid.visible = view != 3
	if view == 3:
		_heading.text = "POKAL  –  Saison %d/%02d" % [career.season_year, (career.season_year + 1) % 100]
		_fixtures.text = _cup(career)
		return
	var tier := view if view > 0 else career.get_user_club().division_tier
	_heading.text = "%d. LIGA  –  %d/%02d, Spieltag %d von %d" % [tier, career.season_year, (career.season_year + 1) % 100, mini(career.current_matchday, career.total_matchdays), career.total_matchdays]
	var head := ["", "Verein", "Sp", "Diff", "Pkt"] if compact else ["", "Verein", "Sp", "S", "U", "N", "Tore", "Diff", "Pkt"]
	_grid.columns = head.size()
	_grid.add_theme_constant_override("h_separation", 10 if compact else 22)
	_grid.add_theme_constant_override("v_separation", 2 if compact else 4)
	for i in range(head.size()):
		_cell(head[i], i, Color(0.65, 0.75, 0.88))
	var place := 0
	var standings := career.get_sorted_standings(tier)
	for club in standings:
		place += 1
		var mine := club == career.get_user_club()
		var color := Color(1.0, 0.86, 0.30) if mine else Color(0.93, 0.95, 0.98)
		var values := ["%d." % place, club.team_name, str(club.played)]
		if not compact:
			values.append_array([str(club.wins), str(club.draws), str(club.losses), "%d:%d" % [club.goals_for, club.goals_against]])
		values.append_array(["%+d" % club.get_goal_difference() if club.get_goal_difference() != 0 else "0", str(club.points)])
		# Going up, going down
		var zone := color
		if tier == 2 and place <= CareerManager.PLACES or tier == 1 and place == 1:
			zone = Color(0.40, 0.92, 0.50)
		elif tier == 1 and place > standings.size() - CareerManager.PLACES:
			zone = Color(1.0, 0.45, 0.40)
		for i in range(values.size()):
			_cell(values[i], i, zone if i == 0 else color)
	if compact:
		return
	var text := ""
	if career.is_season_over():
		text += "\n[color=#ffdb4d]SAISON BEENDET[/color]   " + "   ·   ".join(career.season_report) + "\n"
	else:
		text += "[color=#66eb80]%s[/color]   [color=#ff7366]%s[/color]\n" % ["Meister" if tier == 1 else "Aufstieg", "Abstieg" if tier == 1 else ""]
	_fixtures.text = text + _matchday(career, career.current_matchday - 1, "Letzter Spieltag", tier) + _matchday(career, career.current_matchday, "Nächster Spieltag", tier)


func _matchday(career: CareerManager, number: int, text: String, tier: int) -> String:
	if number < 1 or number > career.schedule.size():
		return ""
	var result := "\n[color=#a6bfe0]%s (%d.)[/color]\n" % [text, number]
	for fixture in career.schedule[number - 1]:
		if career.clubs[int(fixture.home)].division_tier == tier:
			result += _line(career, fixture)
	return result


func _cup(career: CareerManager) -> String:
	var result := ""
	if int(career.cup.winner) >= 0:
		result += "[color=#ffdb4d]Pokalsieger: %s[/color]\n" % career.clubs[int(career.cup.winner)].team_name
	else:
		result += "[color=#a6bfe0]%s[/color]   (nach dem %d. Spieltag)\n" % [career.cup_round_name(), CareerManager.CUP_AFTER[clampi(int(career.cup.round), 0, 3)]]
		for fixture in career.cup.fixtures:
			result += _line(career, fixture)
	var rounds: Array = career.cup.results.duplicate()
	rounds.reverse()
	for entry in rounds:
		result += "\n[color=#a6bfe0]%s[/color]\n" % entry.name
		for fixture in entry.fixtures:
			result += _line(career, fixture)
	return result


func _line(career: CareerManager, fixture: Dictionary) -> String:
	var score := "%d : %d%s" % [int(fixture.home_goals), int(fixture.away_goals), fixture.get("note", "")] if fixture.played else "–"
	var mine: bool = int(fixture.home) == career.user_club_index or int(fixture.away) == career.user_club_index
	var line := "%s   %s   %s" % [career.clubs[int(fixture.home)].team_name, score, career.clubs[int(fixture.away)].team_name]
	return ("[color=#ffdb4d]%s[/color]\n" if mine else "%s\n") % line


func _cell(text: String, column: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 14 if compact else 18)
	if column == 1:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size = Vector2(0 if compact else 300, 0)
	elif column > 1:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(label)
