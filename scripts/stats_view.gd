extends VBoxContainer
class_name StatsView
## Shows MatchStatistics.summary(): bars for both teams, scorers, player of the match.

var compact := false


func show_summary(data: Dictionary) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", 3 if compact else 7)
	var size_text := 14 if compact else 18
	if not compact:
		_line("%s   %s   %s" % [data.home, data.score, data.away], 28, Color.WHITE)
		if data.extra != "":
			_line(data.extra, 18, Color(1.0, 0.86, 0.30))
	else:
		_line("STATISTIK", 16, Color(0.75, 0.88, 1.0))
	for row: Array in data.rows:
		var names := HBoxContainer.new()
		add_child(names)
		for i in range(3):
			var label := Label.new()
			label.text = [row[1], row[0], row[2]][i]
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.size_flags_stretch_ratio = 1.6 if i == 1 else 1.0
			label.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][i]
			label.add_theme_font_size_override("font_size", size_text)
			if i == 1:
				label.modulate = Color(0.72, 0.80, 0.90)
			names.add_child(label)
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 3)
		add_child(bar)
		var sum := float(row[3]) + float(row[4])
		for i in range(2):
			var part := ColorRect.new()
			part.color = _readable(data.home_color if i == 0 else data.away_color)
			part.custom_minimum_size = Vector2(4, 3 if compact else 5)
			part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			part.size_flags_stretch_ratio = maxf(float(row[3 + i]) / sum, 0.02) if sum > 0.0 else 1.0
			bar.add_child(part)
	for entry: Dictionary in data.goals:
		var label := _line(("%s" if entry.side == "Home" else "%s") % entry.text, size_text - 1, Color(1.0, 0.95, 0.75))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if entry.side == "Home" else HORIZONTAL_ALIGNMENT_RIGHT
	if data.star != "" and not compact:
		_line("★  Spieler des Spiels:  " + data.star, 20, Color(1.0, 0.86, 0.30))


func _line(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label


# Dark club colours would vanish on the dark background.
func _readable(color: Color) -> Color:
	return color if color.get_luminance() > 0.18 else color.lerp(Color(0.62, 0.66, 0.74), 0.6)
