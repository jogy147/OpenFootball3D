extends VBoxContainer
class_name LeagueTable
## League table as a real grid; the full version also lists results and fixtures.

var compact := false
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
	_heading.text = "TABELLE  –  Saison %d/%d, Spieltag %d von %d" % [career.season_year, (career.season_year + 1) % 100, mini(career.current_matchday, career.total_matchdays), career.total_matchdays]
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var head := ["", "Verein", "Sp", "Diff", "Pkt"] if compact else ["", "Verein", "Sp", "S", "U", "N", "Tore", "Diff", "Pkt"]
	_grid.columns = head.size()
	_grid.add_theme_constant_override("h_separation", 10 if compact else 22)
	_grid.add_theme_constant_override("v_separation", 3 if compact else 9)
	for i in range(head.size()):
		_cell(head[i], i, Color(0.65, 0.75, 0.88))
	var place := 0
	for club in career.get_sorted_standings():
		place += 1
		var mine := club == career.get_user_club()
		var color := Color(1.0, 0.86, 0.30) if mine else Color(0.93, 0.95, 0.98)
		var values := ["%d." % place, club.team_name, str(club.played)]
		if not compact:
			values.append_array([str(club.wins), str(club.draws), str(club.losses), "%d:%d" % [club.goals_for, club.goals_against]])
		values.append_array(["%+d" % club.get_goal_difference() if club.get_goal_difference() != 0 else "0", str(club.points)])
		for i in range(values.size()):
			_cell(values[i], i, color)
	if compact:
		return
	if _fixtures == null:
		_fixtures = RichTextLabel.new()
		_fixtures.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_fixtures.bbcode_enabled = true
		_fixtures.focus_mode = Control.FOCUS_NONE
		add_child(_fixtures)
	_fixtures.text = _matchday(career, career.current_matchday - 1, "Letzter Spieltag") + _matchday(career, career.current_matchday, "Nächster Spieltag")


func _matchday(career: CareerManager, number: int, text: String) -> String:
	if number < 1 or number > career.schedule.size():
		return ""
	var result := "\n[color=#a6bfe0]%s (%d.)[/color]\n" % [text, number]
	for fixture in career.schedule[number - 1]:
		var score := "%d : %d" % [fixture.home_goals, fixture.away_goals] if fixture.played else "–"
		var mine: bool = int(fixture.home) == career.user_club_index or int(fixture.away) == career.user_club_index
		var line := "%s   %s   %s" % [career.clubs[int(fixture.home)].team_name, score, career.clubs[int(fixture.away)].team_name]
		result += ("[color=#ffdb4d]%s[/color]\n" if mine else "%s\n") % line
	return result


func _cell(text: String, column: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 15 if compact else 19)
	if column == 1:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size = Vector2(0 if compact else 300, 0)
	elif column > 1:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(label)
