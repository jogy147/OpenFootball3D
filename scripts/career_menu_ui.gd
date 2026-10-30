extends Control
class_name CareerMenuUI

signal start_match_requested()
signal quick_sim_match_requested()

var career: CareerManager = null
var selected_squad_index: int = 9 # Default striker #9

var header_label: Label
var status_label: Label
var standings_text: RichTextLabel
var squad_list: ItemList
var market_list: ItemList
var club_selector: OptionButton


func setup(p_career: CareerManager) -> void:
	career = p_career
	if not career.career_updated.is_connected(_refresh_ui):
		career.career_updated.connect(_refresh_ui)
	if is_inside_tree():
		_refresh_ui()


func _ready() -> void:
	_build_ui()
	if career != null:
		_refresh_ui()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Color(0.06, 0.09, 0.14, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(root_vbox)

	# Top Bar: Title + Club Selector + Play / Sim / Close Buttons
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 16)
	root_vbox.add_child(top_bar)

	header_label = Label.new()
	header_label.text = "OPENFOOTBALL 3D v1.0 – KARRIEREMODUS & LIGA-ZENTRALE"
	header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_label.add_theme_font_size_override("font_size", 20)
	top_bar.add_child(header_label)

	var club_lbl := Label.new()
	club_lbl.text = "Verein:"
	top_bar.add_child(club_lbl)

	club_selector = OptionButton.new()
	club_selector.custom_minimum_size = Vector2(190, 34)
	club_selector.item_selected.connect(_on_club_selected)
	top_bar.add_child(club_selector)

	var btn_play := Button.new()
	btn_play.name = "BtnPlayMatch"
	btn_play.text = "Anstoß (3D-Match spielen)"
	btn_play.custom_minimum_size = Vector2(210, 36)
	btn_play.pressed.connect(func() -> void:
		visible = false
		start_match_requested.emit()
	)
	top_bar.add_child(btn_play)

	var btn_sim := Button.new()
	btn_sim.name = "BtnSimMatch"
	btn_sim.text = "Spieltag simulieren"
	btn_sim.custom_minimum_size = Vector2(165, 36)
	btn_sim.pressed.connect(func() -> void:
		quick_sim_match_requested.emit()
	)
	top_bar.add_child(btn_sim)

	var btn_resume := Button.new()
	btn_resume.name = "BtnResume"
	btn_resume.text = "Zurück aufs Feld [ESC]"
	btn_resume.custom_minimum_size = Vector2(165, 36)
	btn_resume.pressed.connect(func() -> void:
		visible = false
	)
	top_bar.add_child(btn_resume)

	# 3-Column Content Area: League Standings | Squad & Training | Transfer Market
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 18)
	root_vbox.add_child(cols)

	# Column 1: League Table & Next Fixture
	var col_league := VBoxContainer.new()
	col_league.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_league.size_flags_stretch_ratio = 1.05
	cols.add_child(col_league)

	var lbl_standings := Label.new()
	lbl_standings.text = "LIGA-TABELLE & SPIELPLAN"
	lbl_standings.add_theme_font_size_override("font_size", 16)
	col_league.add_child(lbl_standings)

	standings_text = RichTextLabel.new()
	standings_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	standings_text.bbcode_enabled = false
	col_league.add_child(standings_text)

	# Column 2: Squad, Training & Contracts
	var col_squad := VBoxContainer.new()
	col_squad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_squad.size_flags_stretch_ratio = 1.25
	cols.add_child(col_squad)

	var lbl_squad := Label.new()
	lbl_squad.text = "KADER (11 SPIELER), TRAINING & VERTRÄGE"
	lbl_squad.add_theme_font_size_override("font_size", 16)
	col_squad.add_child(lbl_squad)

	squad_list = ItemList.new()
	squad_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	squad_list.item_selected.connect(func(idx: int) -> void:
		selected_squad_index = idx
	)
	col_squad.add_child(squad_list)

	var train_bar := HBoxContainer.new()
	train_bar.add_theme_constant_override("separation", 8)
	col_squad.add_child(train_bar)

	var btn_train_spd := Button.new()
	btn_train_spd.text = "Training: Tempo (+2)"
	btn_train_spd.pressed.connect(func() -> void: _on_train_pressed("speed"))
	train_bar.add_child(btn_train_spd)

	var btn_train_sht := Button.new()
	btn_train_sht.text = "Training: Schuss (+2)"
	btn_train_sht.pressed.connect(func() -> void: _on_train_pressed("shot_power"))
	train_bar.add_child(btn_train_sht)

	var btn_train_all := Button.new()
	btn_train_all.text = "Team-Drill (Alle)"
	btn_train_all.pressed.connect(func() -> void: _on_train_pressed("all"))
	train_bar.add_child(btn_train_all)

	var btn_contract := Button.new()
	btn_contract.text = "Vertrag +2J"
	btn_contract.pressed.connect(_on_extend_contract_pressed)
	train_bar.add_child(btn_contract)

	# Column 3: Transfer Market
	var col_market := VBoxContainer.new()
	col_market.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_market.size_flags_stretch_ratio = 1.1
	cols.add_child(col_market)

	var lbl_market := Label.new()
	lbl_market.text = "TRANSFERMARKT (SPIELER VERPFLICHTEN)"
	lbl_market.add_theme_font_size_override("font_size", 16)
	col_market.add_child(lbl_market)

	market_list = ItemList.new()
	market_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_market.add_child(market_list)

	var btn_buy := Button.new()
	btn_buy.name = "BtnBuyTransfer"
	btn_buy.text = "Ausgewählten Transfer-Spieler kaufen"
	btn_buy.custom_minimum_size = Vector2(0, 36)
	btn_buy.pressed.connect(_on_buy_pressed)
	col_market.add_child(btn_buy)

	# Bottom Status Bar
	status_label = Label.new()
	status_label.text = "Bereit. Wähle einen Verein, trainiere dein Team oder starte das nächste 3D-Match!"
	status_label.modulate = Color(0.85, 0.95, 0.75)
	root_vbox.add_child(status_label)


func _on_club_selected(idx: int) -> void:
	if career != null:
		career.select_user_club(idx)


func _on_train_pressed(attr: String) -> void:
	if career == null:
		return
	var msg := career.train_player(selected_squad_index, attr)
	status_label.text = msg


func _on_extend_contract_pressed() -> void:
	if career == null:
		return
	var msg := career.extend_player_contract(selected_squad_index)
	status_label.text = msg


func _on_buy_pressed() -> void:
	if career == null:
		return
	var sel := market_list.get_selected_items()
	var idx := sel[0] if not sel.is_empty() else 0
	var msg := career.buy_transfer_player(idx, selected_squad_index)
	status_label.text = msg


func _refresh_ui() -> void:
	if career == null or header_label == null:
		return

	var club := career.get_user_club()
	var opp := career.get_next_opponent_club()
	header_label.text = "OPENFOOTBALL 3D v1.0 | %s | Budget: %.2f Mio EUR | Spieltag %d/%d" % [
		club.team_name,
		float(club.budget) / 1000000.0,
		mini(career.current_matchday, career.total_matchdays),
		career.total_matchdays
	]

	# Populate club selector if needed
	if club_selector.item_count != career.clubs.size():
		club_selector.clear()
		for i in range(career.clubs.size()):
			club_selector.add_item(career.clubs[i].team_name, i)
	club_selector.select(career.user_club_index)

	# Standings text
	var lines := "Pl. Verein                Sp  S  U  N   Tore   Diff  Pkt\n"
	lines += "--------------------------------------------------------\n"
	var sorted := career.get_sorted_standings()
	for i in range(sorted.size()):
		var c := sorted[i]
		var marker := "*" if c.team_id == club.team_id else " "
		lines += "%d.%s %-20s %2d %2d %2d %2d  %2d:%-2d   %+3d   %2d\n" % [
			i + 1, marker, c.team_name, c.played, c.wins, c.draws, c.losses,
			c.goals_for, c.goals_against, c.get_goal_difference(), c.points
		]
	lines += "\nNächstes Spiel:\n%s vs. %s (Team-OVR: %d vs %d)\nOffene Trainingseinheiten: %d" % [
		club.team_name, opp.team_name, club.get_team_rating(), opp.get_team_rating(), career.training_sessions_left
	]
	standings_text.text = lines

	# Squad list
	squad_list.clear()
	for i in range(club.squad.size()):
		var p := club.squad[i]
		var entry := "#%02d [%s] %-16s | OVR %d (SPD:%d SHT:%d PAS:%d) | %d J." % [
			p.shirt_number, p.role, p.player_name, p.get_overall_rating(),
			int(p.speed), int(p.shot_power), int(p.pass_accuracy), p.contract_years
		]
		squad_list.add_item(entry)
	if selected_squad_index >= 0 and selected_squad_index < squad_list.item_count:
		squad_list.select(selected_squad_index)

	# Transfer market list
	market_list.clear()
	for i in range(career.transfer_market.size()):
		var tp := career.transfer_market[i]
		var m_entry := "[%s] %-16s | OVR %d | %.2f Mio EUR" % [
			tp.role, tp.player_name, tp.get_overall_rating(), float(tp.market_value) / 1000000.0
		]
		market_list.add_item(m_entry)
	if market_list.item_count > 0:
		market_list.select(0)
