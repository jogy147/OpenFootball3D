extends VBoxContainer
class_name LeagueTable
## League table as a real grid; the full version also lists results, fixtures and the cup.

var compact := false
var view := 0          # 0 the user's league, 1 or 2 a league, 3 the cup, 4 the scorers, 5 what the summer changed, 6 and 7 the third and fourth league, 8 the Königsklasse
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
	_grid.visible = not view in [3, 5, 8]
	if view == 3:
		_heading.text = "POKAL  –  Saison %d/%02d" % [career.season_year, (career.season_year + 1) % 100]
		_fixtures.text = _cup(career)
		return
	if view == 8:
		_heading.text = "%s  –  Saison %d/%02d" % [CareerManager.EURO.to_upper(), career.season_year, (career.season_year + 1) % 100]
		_fixtures.text = _euro(career)
		return
	if view == 5:
		_heading.text = "DEIN KADER  –  Sommer %d" % int(career.season_news.get("year", career.season_year))
		_fixtures.text = _news(career)
		return
	if view == 4:
		_scorers(career)
		return
	var tier: int = {1: 1, 2: 2, 6: 3, 7: 4}.get(view, career.get_user_club().division_tier)
	_heading.text = "%s  –  %d/%02d, Spieltag %d von %d" % [CareerManager.LEAGUES[tier].to_upper(), career.season_year, (career.season_year + 1) % 100, mini(career.current_matchday, career.total_matchdays), career.total_matchdays]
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
		if place <= CareerManager.PLACES:
			zone = Color(0.40, 0.92, 0.50)
		elif tier < CareerManager.LEAGUES.size() - 1 and place > standings.size() - CareerManager.PLACES:
			zone = Color(1.0, 0.45, 0.40)
		for i in range(values.size()):
			_cell(values[i], i, zone if i == 0 else color)
	if compact:
		return
	var text := ""
	if career.is_season_over():
		text += "\n[color=#ffdb4d]SAISON BEENDET[/color]   " + "   ·   ".join(career.season_report) + "\n"
	else:
		text += "[color=#66eb80]%s[/color]   [color=#ff7366]%s[/color]\n" % ["Königsklasse" if tier == 1 else "Aufstieg", "Abstieg" if tier < CareerManager.LEAGUES.size() - 1 else ""]
	_fixtures.text = text + _matchday(career, career.current_matchday - 1, "Letzter Spieltag", tier) + _matchday(career, career.current_matchday, "Nächster Spieltag", tier)


func _news(career: CareerManager) -> String:
	var news := career.season_news
	if news.is_empty():
		return "\nNach der ersten Saison steht hier, wer besser geworden ist, wer aufhört und wer nachrückt."
	var text := ""
	for entry in [["HÖREN AUF", "retired", "#ff9c8a", "Niemand hat aufgehört."], ["NEU AUS DER JUGEND", "youth", "#66eb80", "Niemand."]]:
		text += "[color=%s]%s[/color]\n" % [entry[2], entry[0]]
		var list: Array = news.get(entry[1], [])
		text += (entry[3] if list.is_empty() else "\n".join(list)) + "\n\n"
	text += "[color=#ffdb4d]ENTWICKLUNG[/color]\n[table=3]"
	for change: Array in news.get("changes", []):
		var up := int(change[4]) - int(change[3])
		text += "[cell]%s (%s, %d)      [/cell][cell]%d → %d      [/cell][cell][color=%s]%s[/color][/cell]" % [change[0], change[1], int(change[2]), int(change[3]), int(change[4]),
			"#66eb80" if up > 0 else "#ff9c8a", ("▲ %d" if up > 0 else "▼ %d") % absi(up)]
	text += "[/table]\n"
	var league: Array = news.get("league", [])
	if not league.is_empty():
		text += "\n[color=#a6bfe0]AUS DER LIGA[/color]\n" + "\n".join(league.slice(0, 6)) + "\n"
	return text


# Both leagues side by side
func _scorers(career: CareerManager) -> void:
	_heading.text = "TORJÄGER  –  Saison %d/%02d" % [career.season_year, (career.season_year + 1) % 100]
	_grid.columns = 9
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 5)
	var grey := Color(0.65, 0.75, 0.88)
	# Your league and the one above it
	var upper := maxi(1, career.get_user_club().division_tier - 1)
	var lists := [career.top_scorers(upper), career.top_scorers(upper + 1)]
	for i in range(9):
		_entry(["", CareerManager.LEAGUES[upper].to_upper(), "Verein", "Tore", "", "", CareerManager.LEAGUES[upper + 1].to_upper(), "Verein", "Tore"][i], i, grey)
	for row in range(maxi(lists[0].size(), lists[1].size())):
		for half in 2:
			if half == 1:
				_entry("", 4, grey)
			var list: Array = lists[half]
			if row >= list.size():
				for i in 4:
					_entry("", i, grey)
				continue
			var p: PlayerData = list[row][0]
			var club: TeamData = list[row][1]
			var place := row
			while place > 0 and list[place - 1][0].goals == p.goals:
				place -= 1
			var color := Color(1.0, 0.86, 0.30) if club == career.get_user_club() else Color(0.93, 0.95, 0.98)
			_entry("%d." % (place + 1), 0, color)
			_entry(p.player_name, 1, color)
			_entry(club.short_name, 2, color)
			_entry(str(p.goals), 3, color)
	_fixtures.text = "" if not lists[0].is_empty() or not lists[1].is_empty() else "\nNoch keine Tore in dieser Saison. Die Liste füllt sich mit dem ersten Spieltag."


func _entry(text: String, column: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 17)
	column = column % 5
	label.custom_minimum_size = Vector2([30, 218, 64, 44, 44][column], 0)
	if column == 3 or column == 0:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(label)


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
		result += "[color=#a6bfe0]%s[/color]   (nach dem %d. Spieltag)\n" % [career.cup_round_name(), CareerManager.CUP_AFTER[clampi(int(career.cup.round), 0, 4)]]
		for fixture in career.cup.fixtures:
			result += _line(career, fixture)
	var rounds: Array = career.cup.results.duplicate()
	rounds.reverse()
	for entry in rounds:
		result += "\n[color=#a6bfe0]%s[/color]\n" % entry.name
		for fixture in entry.fixtures:
			result += _line(career, fixture)
	return result


func _euro(career: CareerManager) -> String:
	if career.euro.is_empty():
		return "\nDie Königsklasse beginnt mit der nächsten Saison. Dabei sind die zwei Besten der 1. Liga."
	var result := ""
	if int(career.euro.winner) >= 0:
		result += "[color=#ffdb4d]Sieger: %s[/color]\n" % career.clubs[int(career.euro.winner)].team_name
	else:
		result += "[color=#a6bfe0]%s[/color]   (nach dem %d. Spieltag)\n" % [career.euro_round_name(), CareerManager.EURO_AFTER[int(career.euro.round)]]
		for fixture in career.euro.fixtures:
			result += _line(career, fixture)
	result += "\n[table=2]"
	for g in 4:
		result += "[cell][color=#a6bfe0]GRUPPE %s[/color]\n" % "ABCD"[g]
		for row: Array in career.euro_table(g):
			var name := career.clubs[row[0]].team_name
			var text := "%s   %d Sp.   %d:%d   [b]%d[/b]" % [name, row[1], row[3], row[4], row[2]]
			result += ("[color=#ffdb4d]%s[/color]\n" if row[0] == career.user_club_index else ("[color=#66eb80]%s[/color]\n" if row[0] in career.euro_seeds else "%s\n")) % text
		result += "          [/cell]"
	result += "[/table]\n"
	var rounds: Array = career.euro.results.duplicate()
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
