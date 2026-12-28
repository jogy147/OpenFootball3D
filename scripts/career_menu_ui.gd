extends Control
class_name CareerMenuUI

signal start_match_requested()
signal quick_sim_match_requested()
signal friendly_match_requested(home_idx: int, away_idx: int, at_home: bool)
signal keys_changed()
signal match_duration_changed(minutes: int)
signal goal_replay_changed(enabled: bool)
signal pre_match_changed(enabled: bool)
signal music_changed(enabled: bool)
signal effects_changed(enabled: bool)
signal fouls_changed(enabled: bool)
signal network_match_requested()
signal fan_volume_changed(step: int)
signal offside_changed(enabled: bool)
signal difficulty_changed(level: int)
signal commentary_changed(index: int)
signal training_requested(mode: String)
signal asset_quality_changed(lod: String, stadium_size: String)
signal graphics_settings_changed(preset_id: String, show_stadium: bool, shadows_on: bool, cam_zoom: float)

enum ScreenTab { MAIN_MENU, CAREER_HUB, SETTINGS, COACH, NETWORK, PREPARE, TABLE, TRAINING, STATS, KEYS, NEW_CAREER }

var career: CareerManager = null
var current_tab: ScreenTab = ScreenTab.MAIN_MENU
const HINT := "Stick/Steuerkreuz bewegen · ←/→ Wert ändern · A wählen · B zurück · LB/RB alles der Reihe nach · Start Spielfeld"
var focus_frame: Panel
var new_career_panel: Control
var new_clubs: ItemList
var new_from: OptionButton
var new_text: Label
var typing: LineEdit = null       # The controller writes into this field
var _focus_rect := Rect2()
var selected_squad_index: int = 9
var swap_source_index: int = -1

# Graphics Settings State (Optimized by default for Intel HD/UHD GPUs)
var gfx_preset: String = "Intel_Optimized"
var art_lod := "auto"
var auto_step := -1                     # What the automatic choice has found out about this computer
var art_stadium := "club"         # The home club's own ground
var gfx_show_stadium: bool = true
var gfx_shadows: bool = true
var gfx_cam_zoom: float = 1.0

# UI Containers
var main_menu_panel: Control
var career_hub_panel: Control
var settings_panel: Control
var coach_panel: Control
var network_panel: Control
var preparation: MatchPreparation
var table_panel: Control
var league_table: LeagueTable
var training_panel: Control
var stats_panel: Control
var stats_view: StatsView
var stats_next: ScreenTab = ScreenTab.MAIN_MENU
var coach_stats: StatsView
var keys := Bindings.new()      # Shared with the match
var keys_panel: Control
var keys_cells := {}            # "column/action" -> Button
var keys_status: Label
var _capture := []              # [column, action] while waiting for a key
var couch_mode := 0             # For the next match: 1 against, 2 with each other at this computer
var tutorial_done := false
var btn_intro: Button
var career_loaded := false      # The saved career has been read or a new one started
var net: NetGame = null
var network_status: Label
var network_address: LineEdit
var network_relay: LineEdit
var network_teams: Label
var network_buttons: Dictionary = {}

# Coach screen (substitutions and tactics during a match)
var coach_game: GameManager = null
var coach_title: Label
var coach_status: Label
var coach_pitch_list: ItemList
var coach_bench_list: ItemList
var coach_formation: OptionButton
var coach_tactic: OptionButton
var coach_continue: Button

# Career Hub Widgets
var header_label: Label
var status_label: Label
var standings_text: RichTextLabel
var hub_table: LeagueTable
var squad_list: ItemList
var market_list: ItemList
var club_selector: OptionButton
var formation_selector: OptionButton
var btn_continue_career: Button
var controller_hint: Label
var career_controller_hint: Label
var controller_hint_enabled := false

const SETTINGS_PATH := "user://settings.cfg"
var setting_controls: Dictionary = {} # key -> CheckButton or OptionButton
var loading_settings := false


func setup(p_career: CareerManager) -> void:
	career = p_career
	if not career.career_updated.is_connected(_refresh_ui):
		career.career_updated.connect(_refresh_ui)
	if is_inside_tree():
		_refresh_ui()


func _ready() -> void:
	_build_ui()
	show_tab(ScreenTab.MAIN_MENU)
	if career != null:
		_refresh_ui()


func show_tab(tab: ScreenTab) -> void:
	current_tab = tab
	set_controller_hint(controller_hint_enabled)
	if main_menu_panel != null:
		main_menu_panel.visible = (tab == ScreenTab.MAIN_MENU)
	if career_hub_panel != null:
		career_hub_panel.visible = (tab == ScreenTab.CAREER_HUB)
	if settings_panel != null:
		settings_panel.visible = (tab == ScreenTab.SETTINGS)
	if coach_panel != null:
		coach_panel.visible = (tab == ScreenTab.COACH)
	if network_panel != null:
		network_panel.visible = (tab == ScreenTab.NETWORK)
		if net != null:
			net.search_hosts(tab == ScreenTab.NETWORK)
			_refresh_network()
	if preparation != null:
		preparation.visible = (tab == ScreenTab.PREPARE)
	if table_panel != null:
		table_panel.visible = (tab == ScreenTab.TABLE)
	if training_panel != null:
		training_panel.visible = (tab == ScreenTab.TRAINING)
	if stats_panel != null:
		stats_panel.visible = (tab == ScreenTab.STATS)
	if new_career_panel != null:
		new_career_panel.visible = (tab == ScreenTab.NEW_CAREER)
		if tab == ScreenTab.NEW_CAREER:
			_refresh_new_career()
	if keys_panel != null:
		keys_panel.visible = (tab == ScreenTab.KEYS)
		_stop_capture()
	_refresh_ui()


func _build_ui() -> void:
	custom_minimum_size = Vector2(1280, 720)
	size = Vector2(1280, 720)
	z_index = 20

	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Color(0.05, 0.08, 0.13, 0.96)
	bg.position = Vector2(-1280, -720) # Also behind the edges of a window that is not 16:9
	bg.size = Vector2(3840, 2160)
	add_child(bg)

	_build_main_menu_panel()
	_build_career_hub_panel()
	_build_settings_panel()
	_build_coach_panel()
	_build_network_panel()
	_build_table_panel()
	_build_training_panel()
	_build_stats_panel()
	_build_keys_panel()
	_build_new_career_panel()
	preparation = MatchPreparation.new()
	add_child(preparation)
	preparation.kick_off.connect(_on_preparation_done)
	preparation.closed.connect(func(mode: String) -> void:
		show_tab({"career": ScreenTab.CAREER_HUB, "network": ScreenTab.NETWORK}.get(mode, ScreenTab.MAIN_MENU)))
	preparation.team_changed.connect(func() -> void:
		if net != null and preparation.mode == "network":
			net.send_team())
	_remember("style", preparation.style_select)
	controller_hint = Label.new()
	controller_hint.position = Vector2(16, 2)
	controller_hint.size = Vector2(1248, 24)
	controller_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controller_hint.add_theme_font_size_override("font_size", 13)
	controller_hint.text = HINT
	controller_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controller_hint.hide()
	add_child(controller_hint)
	focus_frame = Panel.new()
	focus_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = Color(0.78, 0.95, 0.29)
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(5)
	focus_frame.add_theme_stylebox_override("panel", frame)
	focus_frame.hide()
	add_child(focus_frame)



func _build_main_menu_panel() -> void:
	main_menu_panel = CenterContainer.new()
	main_menu_panel.name = "MainMenuPanel"
	main_menu_panel.custom_minimum_size = Vector2(1280, 720)
	main_menu_panel.size = Vector2(1280, 720)
	add_child(main_menu_panel)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 500)
	main_menu_panel.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "OPENFOOTBALL 3D – VERSION 2.5.3"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "3D-Fußballsimulation & Karrieremodus (Intel-GPU Optimiert)"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.modulate = Color(0.75, 0.88, 1.0)
	vbox.add_child(subtitle)

	# 1. Freundschaftsspiel
	var btn_friendly := Button.new()
	btn_friendly.name = "BtnFriendlyMatch"
	btn_friendly.text = "Freundschaftsspiel (Mannschaft & Aufstellung wählen)"
	btn_friendly.custom_minimum_size = Vector2(0, 42)
	btn_friendly.pressed.connect(func() -> void: open_preparation("friendly"))
	vbox.add_child(btn_friendly)

	# 2. Neue Karriere
	var btn_new_career := Button.new()
	btn_new_career.name = "BtnNewCareer"
	btn_new_career.text = "Neue Karriere starten"
	btn_new_career.custom_minimum_size = Vector2(0, 42)
	btn_new_career.pressed.connect(func() -> void: show_tab(ScreenTab.NEW_CAREER))
	vbox.add_child(btn_new_career)

	# 3. Karriere fortsetzen
	btn_continue_career = Button.new()
	btn_continue_career.name = "BtnContinueCareer"
	btn_continue_career.text = "Karriere fortsetzen (Spielstand laden)"
	btn_continue_career.custom_minimum_size = Vector2(0, 42)
	btn_continue_career.pressed.connect(func() -> void:
		if career != null:
			career_loaded = career.load_career()
		show_tab(ScreenTab.CAREER_HUB)
		if career != null and career.migrated:
			career.migrated = false
			status_label.text = "Neu in 2.0: zwei Ligen mit 16 Vereinen und Pokal. Dein Verein, Kader und Geld sind geblieben, die Saison beginnt neu."
	)
	vbox.add_child(btn_continue_career)

	var together := _menu_row(vbox)
	_menu_button(together, "BtnCouch", "Zu zweit an diesem PC", func() -> void: open_preparation("couch"))
	_menu_button(together, "BtnNetwork", "Zu zweit übers Netz", func() -> void: show_tab(ScreenTab.NETWORK))
	var learning := _menu_row(vbox)
	btn_intro = _menu_button(learning, "BtnIntro", "Einführung", func() -> void: training_requested.emit("einfuehrung"))
	btn_intro.modulate = Color(1.0, 0.88, 0.35)
	btn_intro.text = "Neu hier? Einführung"
	_menu_button(learning, "BtnTraining", "Trainingsplatz", func() -> void: show_tab(ScreenTab.TRAINING))

	var btn_table := Button.new()
	btn_table.name = "BtnTable"
	btn_table.text = "Tabelle & Spielplan"
	btn_table.custom_minimum_size = Vector2(0, 42)
	btn_table.pressed.connect(func() -> void:
		if career != null and not career_loaded and career.has_saved_career():
			career_loaded = career.load_career()
		show_tab(ScreenTab.TABLE))
	vbox.add_child(btn_table)

	# 4. Einstellungen
	var btn_settings := Button.new()
	btn_settings.name = "BtnSettings"
	btn_settings.text = "Einstellungen (Grafik & Intel-GPU Profile)"
	btn_settings.custom_minimum_size = Vector2(0, 42)
	btn_settings.pressed.connect(func() -> void:
		show_tab(ScreenTab.SETTINGS)
	)
	vbox.add_child(btn_settings)

	# 5. Spiel beenden
	var btn_quit := Button.new()
	btn_quit.name = "BtnQuitGame"
	btn_quit.text = "Spiel beenden"
	btn_quit.custom_minimum_size = Vector2(0, 42)
	btn_quit.pressed.connect(func() -> void:
		if career != null:
			career.save_career()
		get_tree().quit()
	)
	vbox.add_child(btn_quit)


func _menu_row(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	return row


func _menu_button(parent: Container, node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func set_tutorial_done() -> void:
	tutorial_done = true
	_show_tutorial_done()
	save_settings()


func _show_tutorial_done() -> void:
	btn_intro.text = "Einführung" if tutorial_done else "Neu hier? Einführung"
	btn_intro.modulate = Color.WHITE if tutorial_done else Color(1.0, 0.88, 0.35)


# ------------------------------------------------------------------ keys

const KEY_COLUMNS := ["Tastatur", "Spieler 2 (Tastatur)", "Controller"]


func _build_keys_panel() -> void:
	var made := _screen("KeysPanel", 860)
	keys_panel = made[0]
	var rows: VBoxContainer = made[1]
	rows.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "TASTEN ÄNDERN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	rows.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	rows.add_child(grid)
	for text: String in [""] + KEY_COLUMNS:
		var head := Label.new()
		head.text = text
		head.modulate = Color(0.65, 0.78, 0.95)
		grid.add_child(head)
	for entry: Array in Bindings.ACTIONS:
		var label := Label.new()
		label.text = entry[1]
		label.custom_minimum_size = Vector2(190, 0)
		grid.add_child(label)
		for column in 3:
			var action: String = entry[0]
			var fixed := column == 2 and not Bindings.PAD.has(action) or column == 1 and action in ["next", "coach", "style"]
			var cell := Button.new()
			cell.custom_minimum_size = Vector2(200, 31)
			cell.disabled = fixed
			cell.pressed.connect(func() -> void: _start_capture(column, action))
			grid.add_child(cell)
			keys_cells["%d/%s" % [column, action]] = cell
	keys_status = Label.new()
	keys_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_status.modulate = Color(0.85, 0.96, 0.75)
	rows.add_child(keys_status)
	var buttons := _menu_row(rows)
	_menu_button(buttons, "BtnKeysReset", "Alles auf Standard", func() -> void:
		keys.reset()
		_keys_were_changed())
	_menu_button(buttons, "BtnKeysBack", "Zurück", func() -> void: show_tab(ScreenTab.SETTINGS))


func _start_capture(column: int, action: String) -> void:
	_stop_capture()
	_capture = [column, action]
	keys_cells["%d/%s" % _capture].text = "…"
	keys_status.text = "Jetzt die neue Taste am Controller drücken (Start bricht ab)" if column == 2 else "Jetzt die neue Taste drücken ([Esc] bricht ab)"


func _stop_capture() -> void:
	_capture = []
	keys_status.text = "Feld anklicken, dann die neue Taste drücken. Der rechte Trigger (RT) sprintet immer, LT schneidet an."
	for id: String in keys_cells:
		var column := int(id.get_slice("/", 0))
		var action := id.get_slice("/", 1)
		keys_cells[id].text = keys.button_name(action) if column == 2 else keys.key_name(action, column)


func _keys_were_changed() -> void:
	_stop_capture()
	keys_changed.emit()
	save_settings()


# The menu sees the event before the match does.
func _input(event: InputEvent) -> void:
	if _capture.is_empty() or not visible:
		return
	var column: int = _capture[0]
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE or column == 2:
			_stop_capture()
		elif event.keycode in [KEY_F1, KEY_META, KEY_NONE]:
			keys_status.text = "Diese Taste geht nicht. Bitte eine andere drücken."
		else:
			keys.set_key(column, _capture[1], event.keycode)
			_keys_were_changed()
	elif event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		var button: int = event.button_index
		if column != 2 or button == JOY_BUTTON_START:
			_stop_capture()
		elif button in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			keys_status.text = "Das Steuerkreuz bewegt den Spieler. Bitte eine andere Taste drücken."
		else:
			keys.set_button(_capture[1], button)
			_keys_were_changed()


func _build_settings_panel() -> void:
	settings_panel = CenterContainer.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.custom_minimum_size = Vector2(1280, 720)
	settings_panel.size = Vector2(1280, 720)
	add_child(settings_panel)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1120, 400)
	settings_panel.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	card.add_child(margin)

	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 16)
	margin.add_child(frame)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	frame.add_child(columns)
	var sides: Array[VBoxContainer] = []
	for text in ["GRAFIK & TON", "SPIEL"]:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 9)
		columns.add_child(column)
		var heading := Label.new()
		heading.text = text
		heading.add_theme_font_size_override("font_size", 18)
		column.add_child(heading)
		sides.append(column)
	var vbox := sides[0]

	var chk_stadium := CheckButton.new()
	chk_stadium.text = "Stadiontribünen & Werbebanden anzeigen"
	chk_stadium.button_pressed = true
	_remember("stadium", chk_stadium)
	chk_stadium.toggled.connect(func(on: bool) -> void:
		gfx_show_stadium = on
		graphics_settings_changed.emit(gfx_preset, gfx_show_stadium, gfx_shadows, gfx_cam_zoom)
	)
	vbox.add_child(chk_stadium)

	var chk_shadows := CheckButton.new()
	chk_shadows.text = "Schatten auf dem Rasen (Aus = schneller)"
	chk_shadows.button_pressed = true
	_remember("shadows_new", chk_shadows) # A new name: the old settings had the shadows off
	chk_shadows.toggled.connect(func(on: bool) -> void:
		gfx_shadows = on
		graphics_settings_changed.emit(gfx_preset, gfx_show_stadium, gfx_shadows, gfx_cam_zoom)
	)
	vbox.add_child(chk_shadows)

	var zoom_hbox := HBoxContainer.new()
	vbox.add_child(zoom_hbox)
	var zoom_lbl := Label.new()
	zoom_lbl.text = "TV-Kamera Zoom-Faktor:"
	zoom_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_hbox.add_child(zoom_lbl)

	var zoom_opt := OptionButton.new()
	zoom_opt.add_item("Nah (0.85x)", 0)
	zoom_opt.add_item("TV Standard (1.0x)", 1)
	zoom_opt.add_item("Weitwinkel Übersicht (1.2x)", 2)
	zoom_opt.select(1)
	_remember("zoom", zoom_opt)
	zoom_opt.item_selected.connect(func(idx: int) -> void:
		gfx_cam_zoom = 0.85 if idx == 0 else (1.0 if idx == 1 else 1.2)
		graphics_settings_changed.emit(gfx_preset, gfx_show_stadium, gfx_shadows, gfx_cam_zoom)
	)
	zoom_hbox.add_child(zoom_opt)

	var replay := CheckButton.new()
	replay.name = "GoalReplayToggle"
	replay.text = "Torwiederholungen anzeigen (überspringbar)"
	replay.button_pressed = true
	replay.toggled.connect(func(enabled: bool) -> void: goal_replay_changed.emit(enabled))
	_remember("replay", replay)
	sides[1].add_child(replay)

	for entry in [["PreMatchToggle", "pre_match", "Einlaufen & Choreo vor dem Anpfiff (überspringbar)", pre_match_changed],
			["MusicToggle", "music", "Musik", music_changed],
			["FoulsToggle", "fouls", "Fouls, Karten & Verletzungen", fouls_changed],
			["OffsideToggle", "offside", "Abseits", offside_changed],
			["EffectsToggle", "effects", "Stadiongeräusche (Fans & Pfiffe)", effects_changed]]:
		var toggle := CheckButton.new()
		toggle.name = entry[0]
		toggle.text = entry[2]
		toggle.button_pressed = true
		var changed: Signal = entry[3]
		toggle.toggled.connect(func(enabled: bool) -> void: changed.emit(enabled))
		_remember(entry[1], toggle)
		sides[0 if entry[1] in ["music", "effects"] else 1].add_child(toggle)

	var volume_row := HBoxContainer.new()
	var volume_label := Label.new()
	volume_label.text = "Lautstärke der Fans:"
	volume_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_row.add_child(volume_label)
	var fan_volume := OptionButton.new()
	fan_volume.name = "FanVolume"
	for label in ["Leise", "Normal", "Laut"]:
		fan_volume.add_item(label)
	fan_volume.select(1)
	fan_volume.item_selected.connect(func(idx: int) -> void: fan_volume_changed.emit(idx))
	_remember("fan_volume", fan_volume)
	volume_row.add_child(fan_volume)
	vbox.add_child(volume_row)
	_option_row(vbox, "Commentary", "commentary", "Kommentator:", ["Stimme und Text", "Nur Text", "Aus"], 0, commentary_changed)
	_option_row(sides[1], "Difficulty", "difficulty", "Schwierigkeit (steigt mit der Liga):", ["Leicht", "Normal", "Schwer"], 1, difficulty_changed)

	var duration_row := HBoxContainer.new()
	var duration_label := Label.new()
	duration_label.text = "Spieldauer (reine Spielzeit):"
	duration_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duration_row.add_child(duration_label)
	var duration := OptionButton.new()
	for minutes in [3, 6, 10, 15]:
		duration.add_item("%d Minuten" % minutes, minutes)
	duration.select(1)
	_remember("duration", duration)
	duration.item_selected.connect(func(idx: int) -> void:
		match_duration_changed.emit(duration.get_item_id(idx))
	)
	duration_row.add_child(duration)
	sides[1].add_child(duration_row)

	var quality := OptionButton.new()
	quality.name = "ArtQuality"
	for label in ["Grafik: Niedrig (schnell)", "Grafik: Mittel", "Grafik: Hoch", "Grafik: Automatisch"]:
		quality.add_item(label)
	quality.select(3)
	_remember("quality_new", quality)
	quality.item_selected.connect(func(idx: int) -> void:
		art_lod = ["low", "medium", "high", "auto"][idx]
		if idx == 3 and not loading_settings:
			auto_step = -1 # Chosen again: measure anew
		asset_quality_changed.emit(art_lod,art_stadium)
	)
	vbox.add_child(quality)
	var stadium := OptionButton.new()
	stadium.name = "ArtStadium"
	for label in ["Stadion: passend zum Heimverein","Stadion: Klein","Stadion: Mittel","Stadion: Groß"]:
		stadium.add_item(label)
	stadium.select(0)
	_remember("stadium_choice", stadium)
	stadium.item_selected.connect(func(idx: int) -> void:
		art_stadium = ["club","small","medium","large"][idx]
		asset_quality_changed.emit(art_lod,art_stadium)
	)
	vbox.add_child(stadium)
	_menu_button(sides[1], "BtnKeys", "Tasten und Controller ändern …", func() -> void: show_tab(ScreenTab.KEYS))
	var btn_back := Button.new()
	btn_back.text = "Zurück zum Hauptmenü"
	btn_back.custom_minimum_size = Vector2(0, 40)
	btn_back.pressed.connect(func() -> void:
		show_tab(ScreenTab.MAIN_MENU)
	)
	frame.add_child(btn_back)


func _option_row(parent: Container, node_name: String, key: String, text: String, options: Array, chosen: int, changed: Signal) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var option := OptionButton.new()
	option.name = node_name
	for entry: String in options:
		option.add_item(entry)
	option.select(chosen)
	option.item_selected.connect(func(index: int) -> void: changed.emit(index))
	_remember(key, option)
	row.add_child(option)


# Settings survive a restart. Deferred, so the control's own handler has already run.
func _remember(key: String, control: BaseButton) -> void:
	setting_controls[key] = control
	if control is OptionButton:
		control.item_selected.connect(func(_index: int) -> void: save_settings.call_deferred())
	else:
		control.toggled.connect(func(_enabled: bool) -> void: save_settings.call_deferred())


func save_settings() -> void:
	if loading_settings:
		return
	var config := ConfigFile.new()
	for key: String in setting_controls:
		var control: BaseButton = setting_controls[key]
		config.set_value("settings", key, control.selected if control is OptionButton else control.button_pressed)
	if net != null:
		config.set_value("network", "relay", "" if net.relay_server == NetGame.RELAY_DEFAULT else net.relay_server) # A new default must not be hidden by the old one
	config.set_value("intro", "done", tutorial_done)
	config.set_value("picture", "auto_step", auto_step)
	keys.store(config)
	if config.save(SETTINGS_PATH) != OK:
		push_warning("Einstellungen konnten nicht gespeichert werden: " + SETTINGS_PATH)


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	tutorial_done = config.get_value("intro", "done", false) == true
	auto_step = clampi(int(config.get_value("picture", "auto_step", -1)), -1, 4)
	_show_tutorial_done()
	keys.restore(config)
	keys_changed.emit()
	var relay := str(config.get_value("network", "relay", ""))
	if relay != "" and net != null:
		net.relay_server = relay
	loading_settings = true
	for key: String in setting_controls:
		var value: Variant = config.get_value("settings", key, null)
		var control: BaseButton = setting_controls[key]
		if control is OptionButton:
			if value is int and value >= 0 and value < control.item_count and value != control.selected:
				control.select(value)
				control.item_selected.emit(value)
		elif value is bool and value != control.button_pressed:
			control.button_pressed = value
	if net != null:
		network_relay.text = net.relay_server
	set_deferred("loading_settings", false)


func _build_network_panel() -> void:
	network_panel = CenterContainer.new()
	network_panel.name = "NetworkPanel"
	network_panel.custom_minimum_size = Vector2(1280, 720)
	network_panel.size = Vector2(1280, 720)
	network_panel.hide()
	add_child(network_panel)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 480)
	network_panel.add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	card.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	margin.add_child(rows)
	var title := Label.new()
	title.text = "ZU ZWEIT SPIELEN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	rows.add_child(title)
	network_status = Label.new()
	network_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	network_status.custom_minimum_size = Vector2(0, 74)
	network_status.modulate = Color(0.85, 0.96, 0.75)
	network_status.text = "Einer eröffnet das Spiel und bekommt einen Code. Der andere tippt ihn ein."
	rows.add_child(network_status)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 10)
	rows.add_child(host_row)
	_network_button(host_row, "host_online", "Internet-Spiel eröffnen", func() -> void: net.host_online())
	_network_button(host_row, "host", "Heimnetz-Spiel eröffnen", func() -> void: net.host_game())
	for key in ["host_online", "host"]:
		network_buttons[key].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 10)
	rows.add_child(join_row)
	network_address = LineEdit.new()
	network_address.placeholder_text = "Code, z. B. K7M-4PX"
	network_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	network_address.text_submitted.connect(func(_text: String) -> void: _join())
	join_row.add_child(network_address)
	_network_button(join_row, "join", "Beitreten", _join)

	var relay_row := HBoxContainer.new()
	rows.add_child(relay_row)
	var relay_label := Label.new()
	relay_label.text = "Vermittlungsserver:  "
	relay_label.modulate = Color(0.65, 0.72, 0.82)
	relay_row.add_child(relay_label)
	network_relay = LineEdit.new()
	network_relay.placeholder_text = "Name oder Adresse des Servers"
	network_relay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	network_relay.text_changed.connect(func(text: String) -> void:
		net.relay_server = text.strip_edges()
		save_settings())
	relay_row.add_child(network_relay)
	_network_button(rows, "team", "Mannschaft & Aufstellung wählen", func() -> void: open_preparation("network"))
	network_teams = Label.new()
	network_teams.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(network_teams)
	_network_button(rows, "start", "Anpfiff!", func() -> void: network_match_requested.emit())
	_network_button(rows, "leave", "Verbindung trennen", func() -> void: net.leave("Verbindung getrennt."))
	_network_button(rows, "back", "Zurück zum Hauptmenü", func() -> void: show_tab(ScreenTab.MAIN_MENU))


func _join() -> void:
	var code := NetGame.read_code(network_address.text)
	if code != "":
		net.join_online(code)
	else:
		net.join_game(network_address.text)


func _network_button(parent: Container, key: String, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 42)
	button.pressed.connect(action)
	parent.add_child(button)
	network_buttons[key] = button


func setup_network(p_net: NetGame) -> void:
	net = p_net
	net.status_changed.connect(func(text: String) -> void: network_status.text = text)
	net.connection_changed.connect(_refresh_network)
	network_relay.text = net.relay_server


func _refresh_network() -> void:
	if network_buttons.is_empty() or net == null or career == null:
		return
	if net.found_host != "" and network_address.text == "":
		network_address.text = net.found_host
	var online := net.is_online() or net.is_connecting()
	network_buttons["host_online"].disabled = online
	network_relay.editable = not online
	network_buttons["host"].disabled = online
	network_buttons["join"].disabled = online
	network_address.editable = not online
	network_buttons["leave"].disabled = not online
	network_buttons["start"].disabled = not (net.is_host() and net.guest_id != 0)
	var mine := my_network_team().team_name
	var other := net.other_team.team_name if net.other_team != null else "?"
	network_teams.text = "Du: %s" % mine if not online else ("%s (Heim)  gegen  %s" % [mine, other] if net.is_host() else "%s (Heim)  gegen  %s" % [other, mine])


func open_preparation(mode: String) -> void:
	preparation.open(career, mode)
	show_tab(ScreenTab.PREPARE)


func my_network_team() -> TeamData:
	return preparation.team_for(maxi(preparation.club_select.selected, 0), career)


func _on_preparation_done(mode: String, club: int, opponent: int, at_home: bool) -> void:
	if mode == "network":
		show_tab(ScreenTab.NETWORK)
		return
	visible = false
	couch_mode = preparation.couch_select.selected + 1 if mode == "couch" else 0
	if mode == "career":
		start_match_requested.emit()
	else:
		friendly_match_requested.emit(club, opponent, at_home)


func _build_table_panel() -> void:
	table_panel = CenterContainer.new()
	table_panel.name = "TablePanel"
	table_panel.custom_minimum_size = Vector2(1280, 720)
	table_panel.size = Vector2(1280, 720)
	table_panel.hide()
	add_child(table_panel)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size = Vector2(900, 670)
	rows.add_theme_constant_override("separation", 10)
	table_panel.add_child(rows)
	var views := HBoxContainer.new()
	views.add_theme_constant_override("separation", 6)
	rows.add_child(views)
	for entry in [["1. Liga", 1], ["2. Liga", 2], ["3. Liga", 6], ["Regional", 7], ["Pokal", 3], ["Königsklasse", 8], ["Torjäger", 4], ["Kader-News", 5]]:
		var choose := Button.new()
		choose.name = "View%d" % entry[1]
		choose.text = entry[0]
		choose.custom_minimum_size = Vector2(0, 38)
		choose.add_theme_font_size_override("font_size", 14)
		choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var number: int = entry[1]
		choose.pressed.connect(func() -> void:
			league_table.view = number
			league_table.show_career(career))
		views.add_child(choose)
	league_table = LeagueTable.new()
	league_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(league_table)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	rows.add_child(buttons)
	for entry in [["Zur Karriere", ScreenTab.CAREER_HUB], ["Hauptmenü", ScreenTab.MAIN_MENU]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(0, 44)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var target: ScreenTab = entry[1]
		button.pressed.connect(func() -> void: show_tab(target))
		buttons.add_child(button)


# The guest coaches the away team.
func _coach_side() -> String:
	return "Away" if net != null and net.guest_match() else "Home"


func _build_coach_panel() -> void:
	coach_panel = MarginContainer.new()
	coach_panel.name = "CoachPanel"
	coach_panel.size = Vector2(1280, 720)
	coach_panel.custom_minimum_size = Vector2(1280, 720)
	for side in ["left", "right"]:
		coach_panel.add_theme_constant_override("margin_" + side, 28)
	coach_panel.add_theme_constant_override("margin_top", 34)
	coach_panel.add_theme_constant_override("margin_bottom", 34)
	add_child(coach_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	coach_panel.add_child(rows)
	coach_title = Label.new()
	coach_title.add_theme_font_size_override("font_size", 24)
	coach_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(coach_title)
	coach_status = Label.new()
	coach_status.modulate = Color(0.85, 0.96, 0.75)
	coach_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(coach_status)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 20)
	rows.add_child(columns)
	coach_pitch_list = _coach_column(columns, "AUF DEM PLATZ – wer geht raus?", 1.35)
	coach_bench_list = _coach_column(columns, "ERSATZBANK – wer kommt rein?", 0.95)
	coach_stats = StatsView.new()
	coach_stats.compact = true
	coach_stats.custom_minimum_size = Vector2(290, 0)
	columns.add_child(coach_stats)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	rows.add_child(bar)
	coach_formation = OptionButton.new()
	for entry in ["4-3-3", "4-4-2", "3-5-2"]:
		coach_formation.add_item("Formation " + entry)
	coach_formation.item_selected.connect(func(index: int) -> void:
		if net.guest_match():
			net.send_coach("formation", index, 0)
		else:
			coach_game.events.set_formation("Home", coach_formation.get_item_text(index).trim_prefix("Formation "))
		coach_status.text = "Neue Formation: " + coach_formation.get_item_text(index).trim_prefix("Formation "))
	bar.add_child(coach_formation)
	coach_tactic = OptionButton.new()
	for entry: String in MatchEvents.STYLES:
		coach_tactic.add_item(entry)
	coach_tactic.item_selected.connect(func(index: int) -> void:
		coach_game.events.choose_style(_coach_side(), index - 2)
		preparation.style_select.select(index)
		save_settings()
		coach_status.text = "%s: %s" % [MatchEvents.STYLES[index], MatchEvents.STYLE_TEXTS[index]])
	bar.add_child(coach_tactic)
	var swap := Button.new()
	swap.name = "BtnSubstitute"
	swap.text = "Auswechseln"
	swap.custom_minimum_size = Vector2(220, 42)
	swap.pressed.connect(_on_coach_substitute)
	bar.add_child(swap)
	coach_continue = Button.new()
	coach_continue.name = "BtnCoachContinue"
	coach_continue.custom_minimum_size = Vector2(0, 42)
	coach_continue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_continue.pressed.connect(func() -> void: visible = false)
	bar.add_child(coach_continue)


func _coach_column(parent: Container, title: String, stretch: float) -> ItemList:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = stretch
	parent.add_child(column)
	var label := Label.new()
	label.text = title
	column.add_child(label)
	var list := ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_font_size_override("font_size", 15)
	column.add_child(list)
	return list


func open_coach(message: String, focus: Player) -> void:
	var half_time := coach_game.match_state == GameManager.MatchState.HALF_TIME
	coach_title.text = message if half_time else "TRAINER  –  %d. Minute" % int(coach_game.match_minute)
	coach_status.text = "Zeit für Wechsel und Taktik. Danach werden die Seiten getauscht." if half_time else message
	coach_continue.text = "2. Halbzeit anpfeifen" if half_time else "Weiterspielen"
	show_tab(ScreenTab.COACH)
	_refresh_coach(focus)
	refresh_coach_stats()
	visible = true
	if controller_hint_enabled:
		controller_focus_first()


func refresh_coach_stats() -> void:
	var data := coach_game.stats_summary()
	coach_stats.visible = not data.is_empty()
	if not data.is_empty():
		coach_stats.show_summary(data)


# ------------------------------------------------------------------ training ground & statistics

func _screen(node_name: String, width: float) -> Array:
	var panel := CenterContainer.new()
	panel.name = node_name
	panel.custom_minimum_size = Vector2(1280, 720)
	panel.size = Vector2(1280, 720)
	panel.hide()
	add_child(panel)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size = Vector2(width, 0)
	rows.add_theme_constant_override("separation", 12)
	panel.add_child(rows)
	return [panel, rows]


func _build_training_panel() -> void:
	var made := _screen("TrainingPanel", 620)
	training_panel = made[0]
	var rows: VBoxContainer = made[1]
	var title := Label.new()
	title.text = "TRAININGSPLATZ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	rows.add_child(title)
	for mode: String in Training.MODES:
		var button := Button.new()
		button.name = "Train_" + mode
		button.text = "%s  –  %s" % Training.MODES[mode]
		button.custom_minimum_size = Vector2(0, 44)
		button.pressed.connect(func() -> void: training_requested.emit(mode))
		rows.add_child(button)
	var hint := Label.new()
	hint.text = "Beenden: [ESC] oder Start. Du trainierst mit der zuletzt gewählten Mannschaft."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color(0.75, 0.88, 1.0)
	rows.add_child(hint)
	var back := Button.new()
	back.text = "Zurück zum Hauptmenü"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(func() -> void: show_tab(ScreenTab.MAIN_MENU))
	rows.add_child(back)


# ------------------------------------------------------------------ a new career

func _build_new_career_panel() -> void:
	var made := _screen("NewCareerPanel", 760)
	new_career_panel = made[0]
	var rows: VBoxContainer = made[1]
	var title := Label.new()
	title.text = "NEUE KARRIERE  –  WELCHER VEREIN?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	rows.add_child(title)
	new_clubs = ItemList.new()
	new_clubs.name = "NewClubs"
	new_clubs.custom_minimum_size = Vector2(0, 340)
	new_clubs.max_columns = 1
	new_clubs.item_selected.connect(func(_index: int) -> void: _describe_new_career())
	rows.add_child(new_clubs)
	new_from = OptionButton.new()
	new_from.name = "NewFrom"
	new_from.custom_minimum_size = Vector2(0, 42)
	new_from.add_item("Ganz unten anfangen: Regionalliga")
	new_from.add_item("In der Liga des Vereins anfangen")
	new_from.item_selected.connect(func(_index: int) -> void: _describe_new_career())
	rows.add_child(new_from)
	new_text = Label.new()
	new_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	new_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	new_text.custom_minimum_size = Vector2(0, 76)
	new_text.modulate = Color(0.85, 0.96, 0.75)
	rows.add_child(new_text)
	var bar := _menu_row(rows)
	_menu_button(bar, "BtnStartCareer", "Karriere starten", _start_new_career)
	_menu_button(bar, "BtnNewCareerBack", "Zurück", func() -> void: show_tab(ScreenTab.MAIN_MENU))


func _refresh_new_career() -> void:
	if new_clubs.item_count == 0:
		for i in range(CareerManager.CLUBS.size()):
			var club: Array = CareerManager.CLUBS[i]
			if int(club[6]) == 0:
				continue
			var index := new_clubs.add_item("%s   –   %s, Stärke %d" % [club[1], CareerManager.LEAGUES[club[6]], int(club[5])], _badge(club[3], club[4]))
			new_clubs.set_item_metadata(index, i)
		new_clubs.select(0)
	_describe_new_career()


# A little shirt in the club's colours
static func _badge(shirt: Color, shorts: Color) -> Texture2D:
	var image := Image.create(22, 18, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, 22, 12), shirt)
	image.fill_rect(Rect2i(0, 12, 22, 6), shorts)
	return ImageTexture.create_from_image(image)


func _describe_new_career() -> void:
	var chosen := new_clubs.get_selected_items()
	if chosen.is_empty():
		return
	var club: Array = CareerManager.CLUBS[new_clubs.get_item_metadata(chosen[0])]
	var text := "%s, zu Hause im Stadion „%s“.  " % [club[1], StadiumLook.of(club[0]).name]
	if new_from.selected == 0:
		text += "Dein Verein startet mit einer kleinen Mannschaft in der Regionalliga. Drei Aufstiege bis zur 1. Liga, und dort wartet die Königsklasse!"
	else:
		text += "Los geht es in der %s mit Stärke %d." % [CareerManager.LEAGUES[club[6]], int(club[5])]
	if career != null and career.has_saved_career():
		text += "\nAchtung: Dein bisheriger Spielstand wird dabei ersetzt."
	new_text.text = text


func _start_new_career() -> void:
	var chosen := new_clubs.get_selected_items()
	if career == null or chosen.is_empty():
		return
	career.start_new_career(new_clubs.get_item_metadata(chosen[0]), new_from.selected == 0)
	career_loaded = true
	career.save_career()
	show_tab(ScreenTab.CAREER_HUB)
	status_label.text = "Willkommen bei %s! Ihr startet in der %s." % [career.get_user_club().team_name, CareerManager.LEAGUES[career.get_user_club().division_tier]]


func _build_stats_panel() -> void:
	var made := _screen("StatsPanel", 760)
	stats_panel = made[0]
	stats_view = StatsView.new()
	made[1].add_child(stats_view)
	var next := Button.new()
	next.name = "BtnStatsNext"
	next.text = "Weiter"
	next.custom_minimum_size = Vector2(0, 46)
	next.pressed.connect(func() -> void: show_tab(stats_next))
	made[1].add_child(next)


func show_statistics(data: Dictionary, next: ScreenTab) -> void:
	stats_next = next
	if data.is_empty():
		show_tab(next)
		return
	stats_view.show_summary(data)
	show_tab(ScreenTab.STATS)
	if controller_hint_enabled:
		controller_focus_first()


func _refresh_coach(focus: Player = null) -> void:
	var events := coach_game.events
	coach_pitch_list.clear()
	coach_bench_list.clear()
	var side := _coach_side()
	for p in coach_game.players_of(side):
		var marks := ""
		if p.injured:
			marks += "  VERLETZT"
		if int(events.yellow_cards.get(p.player_data, 0)) > 0:
			marks += "  Gelb"
		var index := coach_pitch_list.add_item("%-3s  #%02d  %s   %d   ★ %s   Kraft %d%%%s" % [p.role, p.shirt_number, p.player_data.player_name,
			p.player_data.get_overall_rating(), Talents.title(p.talent), roundi(100.0 - p.fatigue), marks])
		coach_pitch_list.set_item_metadata(index, p)
		if p.injured:
			coach_pitch_list.set_item_custom_fg_color(index, Color(1.0, 0.45, 0.40))
		elif p.fatigue > 22.0:
			coach_pitch_list.set_item_custom_fg_color(index, Color(1.0, 0.80, 0.40))
		if p == focus:
			coach_pitch_list.select(index)
	for data: PlayerData in events.bench[side]:
		var index := coach_bench_list.add_item("%-3s  #%02d  %s   %d   ★ %s" % [data.role, data.shirt_number, data.player_name, data.get_overall_rating(), Talents.title(data.talent)])
		coach_bench_list.set_item_metadata(index, data)
		if focus != null and data.role == focus.role and coach_bench_list.get_selected_items().is_empty():
			coach_bench_list.select(index)
	if coach_pitch_list.get_selected_items().is_empty() and coach_pitch_list.item_count > 0:
		# Suggest whoever needs it most
		var worst := 1 if coach_pitch_list.item_count > 1 else 0
		for i in range(coach_pitch_list.item_count):
			var p: Player = coach_pitch_list.get_item_metadata(i)
			var other: Player = coach_pitch_list.get_item_metadata(worst)
			if p.role != "GK" and p.fatigue + (100.0 if p.injured else 0.0) > other.fatigue + (100.0 if other.injured else 0.0):
				worst = i
		coach_pitch_list.select(worst)
	if coach_bench_list.get_selected_items().is_empty() and coach_bench_list.item_count > 0:
		coach_bench_list.select(0)
		var leaving: Player = coach_pitch_list.get_item_metadata(coach_pitch_list.get_selected_items()[0])
		for i in range(coach_bench_list.item_count):
			if (coach_bench_list.get_item_metadata(i) as PlayerData).role == leaving.role:
				coach_bench_list.select(i)
	(coach_panel.find_child("BtnSubstitute", true, false) as Button).text = "Auswechseln (noch %d)" % events.substitutions_left[side]
	for i in range(coach_formation.item_count):
		if coach_formation.get_item_text(i).ends_with(events.formation[side]):
			coach_formation.select(i)
	coach_tactic.select(clampi(int(events.tactic[side]) + 2, 0, 4))


func _on_coach_substitute() -> void:
	var out := coach_pitch_list.get_selected_items()
	var into := coach_bench_list.get_selected_items()
	if out.is_empty() or into.is_empty():
		coach_status.text = "Bitte links und rechts je einen Spieler auswählen."
		return
	if net.guest_match():
		net.send_coach("sub", coach_game.away_roster.find(coach_pitch_list.get_item_metadata(out[0])), into[0])
		return
	var result := coach_game.events.request_substitution(coach_pitch_list.get_item_metadata(out[0]), coach_bench_list.get_item_metadata(into[0]))
	_refresh_coach()
	coach_status.text = result


func _build_career_hub_panel() -> void:
	career_hub_panel = MarginContainer.new()
	career_hub_panel.name = "CareerHubPanel"
	career_hub_panel.custom_minimum_size = Vector2(1280, 720)
	career_hub_panel.size = Vector2(1280, 720)
	career_hub_panel.add_theme_constant_override("margin_left", 16)
	career_hub_panel.add_theme_constant_override("margin_right", 16)
	career_hub_panel.add_theme_constant_override("margin_top", 14)
	career_hub_panel.add_theme_constant_override("margin_bottom", 14)
	add_child(career_hub_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	career_hub_panel.add_child(root_vbox)

	# Top Bar Row 1: Title + Club Selector
	var top_bar_1 := HBoxContainer.new()
	top_bar_1.add_theme_constant_override("separation", 10)
	root_vbox.add_child(top_bar_1)

	header_label = Label.new()
	header_label.text = "OPENFOOTBALL 3D v2.5.3 – KARRIEREMODUS"
	header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_label.add_theme_font_size_override("font_size", 16)
	top_bar_1.add_child(header_label)

	var club_lbl := Label.new()
	club_lbl.text = "Verein:"
	top_bar_1.add_child(club_lbl)

	club_selector = OptionButton.new()
	club_selector.custom_minimum_size = Vector2(180, 32)
	club_selector.item_selected.connect(_on_club_selected)
	top_bar_1.add_child(club_selector)
	club_lbl.hide() # You stay with your club; another one means a new career
	club_selector.hide()

	# Top Bar Row 2: Action Buttons (Play, Simulate, Save, Main Menu, Resume)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	root_vbox.add_child(top_bar)

	var btn_play := Button.new()
	btn_play.name = "BtnPlayMatch"
	btn_play.text = "Spieltag selbst spielen (3D-Match)"
	btn_play.custom_minimum_size = Vector2(240, 34)
	btn_play.pressed.connect(func() -> void:
		if career.is_season_over():
			status_label.text = career.start_new_season()
			league_table.view = 5
			show_tab(ScreenTab.TABLE)
		else:
			open_preparation("career"))
	top_bar.add_child(btn_play)

	var btn_sim := Button.new()
	btn_sim.name = "BtnSimMatch"
	btn_sim.text = "Spieltag simulieren"
	btn_sim.custom_minimum_size = Vector2(170, 34)
	btn_sim.pressed.connect(func() -> void:
		quick_sim_match_requested.emit()
	)
	top_bar.add_child(btn_sim)

	var btn_save := Button.new()
	btn_save.name = "BtnSaveCareer"
	btn_save.text = "Karriere speichern"
	btn_save.custom_minimum_size = Vector2(150, 34)
	btn_save.pressed.connect(func() -> void:
		if career != null and career.save_career():
			status_label.text = "Karriere-Spielstand erfolgreich gespeichert!"
	)
	top_bar.add_child(btn_save)

	var btn_main_menu := Button.new()
	btn_main_menu.name = "BtnToMainMenu"
	btn_main_menu.text = "Hauptmenü"
	btn_main_menu.custom_minimum_size = Vector2(120, 34)
	btn_main_menu.pressed.connect(func() -> void:
		show_tab(ScreenTab.MAIN_MENU)
	)
	top_bar.add_child(btn_main_menu)

	var btn_resume := Button.new()
	btn_resume.name = "BtnResume"
	btn_resume.text = "Zurück aufs Feld [ESC]"
	btn_resume.custom_minimum_size = Vector2(170, 34)
	btn_resume.pressed.connect(func() -> void:
		visible = false
	)
	top_bar.add_child(btn_resume)

	# 3-Column Content Area: League Standings | Squad, Lineup & Training | Transfer Market
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	root_vbox.add_child(cols)

	# Column 1: League Table & Schedule (360px)
	var col_league := VBoxContainer.new()
	col_league.custom_minimum_size = Vector2(360, 0)
	col_league.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(col_league)

	var lbl_standings := Label.new()
	lbl_standings.text = "LIGA"
	lbl_standings.add_theme_font_size_override("font_size", 14)
	col_league.add_child(lbl_standings)
	hub_table = LeagueTable.new()
	hub_table.compact = true
	col_league.add_child(hub_table)

	standings_text = RichTextLabel.new()
	standings_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	standings_text.bbcode_enabled = false
	col_league.add_child(standings_text)

	# Column 2: Squad, Lineup Editing (Formation + Swap), Training & Contracts (500px)
	var col_squad := VBoxContainer.new()
	col_squad.custom_minimum_size = Vector2(500, 0)
	col_squad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(col_squad)

	var squad_header_box := HBoxContainer.new()
	col_squad.add_child(squad_header_box)

	var lbl_squad := Label.new()
	lbl_squad.text = "KADER & AUFSTELLUNG"
	lbl_squad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_squad.add_theme_font_size_override("font_size", 14)
	squad_header_box.add_child(lbl_squad)

	var fmt_lbl := Label.new()
	fmt_lbl.text = "Formation:"
	squad_header_box.add_child(fmt_lbl)

	formation_selector = OptionButton.new()
	formation_selector.add_item("4-3-3", 0)
	formation_selector.add_item("4-4-2", 1)
	formation_selector.add_item("3-5-2", 2)
	formation_selector.item_selected.connect(func(idx: int) -> void:
		if career != null:
			var fmt_str := formation_selector.get_item_text(idx)
			status_label.text = career.change_club_formation(fmt_str)
	)
	squad_header_box.add_child(formation_selector)

	squad_list = ItemList.new()
	squad_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	squad_list.item_selected.connect(func(idx: int) -> void:
		selected_squad_index = idx
		status_label.text = _details(career.get_user_club().squad[idx])
	)
	col_squad.add_child(squad_list)

	# Lineup & Sell Action Row
	var lineup_bar := HBoxContainer.new()
	lineup_bar.add_theme_constant_override("separation", 6)
	col_squad.add_child(lineup_bar)

	var btn_swap := Button.new()
	btn_swap.name = "BtnSwapLineup"
	btn_swap.text = "Tauschen (Start-11/Bank)"
	btn_swap.pressed.connect(_on_swap_lineup_pressed)
	lineup_bar.add_child(btn_swap)

	var btn_sell := Button.new()
	btn_sell.name = "BtnSellPlayer"
	btn_sell.text = "Spieler verkaufen"
	btn_sell.pressed.connect(_on_sell_player_pressed)
	lineup_bar.add_child(btn_sell)

	var btn_contract := Button.new()
	btn_contract.text = "Vertrag +2J"
	btn_contract.pressed.connect(_on_extend_contract_pressed)
	lineup_bar.add_child(btn_contract)

	# Training Row
	var train_bar := HBoxContainer.new()
	train_bar.add_theme_constant_override("separation", 6)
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

	# Column 3: Transfer Market (350px)
	var col_market := VBoxContainer.new()
	col_market.custom_minimum_size = Vector2(350, 0)
	col_market.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(col_market)

	var lbl_market := Label.new()
	lbl_market.text = "TRANSFERMARKT (KAUFEN)"
	lbl_market.add_theme_font_size_override("font_size", 14)
	col_market.add_child(lbl_market)

	market_list = ItemList.new()
	market_list.item_selected.connect(func(idx: int) -> void: status_label.text = _details(career.transfer_market[idx]))
	market_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_market.add_child(market_list)

	var btn_buy := Button.new()
	btn_buy.name = "BtnBuyTransfer"
	btn_buy.text = "Transfer-Spieler kaufen"
	btn_buy.custom_minimum_size = Vector2(0, 34)
	btn_buy.pressed.connect(_on_buy_pressed)
	col_market.add_child(btn_buy)

	# Bottom Status Bar
	status_label = Label.new()
	status_label.text = "Bereit. Wähle einen Verein, bearbeite deine Aufstellung oder spiele den nächsten Spieltag!"
	status_label.modulate = Color(0.85, 0.96, 0.75)
	root_vbox.add_child(status_label)
	career_controller_hint = Label.new()
	career_controller_hint.text = HINT
	career_controller_hint.add_theme_font_size_override("font_size", 13)
	career_controller_hint.hide()
	root_vbox.add_child(career_controller_hint)


func _on_club_selected(idx: int) -> void:
	if career != null:
		career.select_user_club(idx)


func _on_swap_lineup_pressed() -> void:
	if career == null:
		return
	if swap_source_index < 0:
		swap_source_index = selected_squad_index
		var club := career.get_user_club()
		if swap_source_index >= 0 and swap_source_index < club.squad.size():
			status_label.text = "Tausch-Kandidat 1 markiert: %s. Wähle jetzt den 2. Spieler und klicke erneut 'Position tauschen'!" % club.squad[swap_source_index].player_name
	else:
		var msg := career.swap_club_lineup(swap_source_index, selected_squad_index)
		swap_source_index = -1
		status_label.text = msg


func _on_sell_player_pressed() -> void:
	if career == null:
		return
	var msg := career.sell_squad_player(selected_squad_index)
	selected_squad_index = clampi(selected_squad_index, 0, career.get_user_club().squad.size() - 1)
	status_label.text = msg


func _on_train_pressed(attr: String) -> void:
	if career == null:
		return
	status_label.text = career.train_player(selected_squad_index, attr)


func _on_extend_contract_pressed() -> void:
	if career == null:
		return
	status_label.text = career.extend_player_contract(selected_squad_index)


func _on_buy_pressed() -> void:
	if career == null:
		return
	var sel := market_list.get_selected_items()
	var idx := sel[0] if not sel.is_empty() else 0
	status_label.text = career.buy_transfer_player(idx, selected_squad_index)


func _refresh_ui() -> void:
	if career == null or header_label == null:
		return

	var club := career.get_user_club()
	var opp := career.get_next_opponent_club()
	header_label.text = "%s (%s) | Budget: %.2f Mio EUR | Gehälter: %dk/Sp. | %s, Spieltag %d/%d (Saison %d)" % [
		club.team_name,
		club.formation_name,
		float(club.budget) / 1000000.0,
		int(club.get_total_wage_bill() / 1000),
		CareerManager.LEAGUES[club.division_tier],
		mini(career.current_matchday, career.total_matchdays),
		career.total_matchdays,
		career.season_year
	]

	if btn_continue_career != null:
		btn_continue_career.disabled = not career.has_saved_career()

	if club_selector.item_count != career.clubs.size():
		club_selector.clear()
		for i in range(career.clubs.size()):
			var cname := career.clubs[i].team_name
			club_selector.add_item(cname, i)
	club_selector.select(career.user_club_index)

	# Standings & Schedule text
	hub_table.show_career(career)
	if league_table != null:
		league_table.show_career(career)
	var lines := ""
	var play := career_hub_panel.find_child("BtnPlayMatch", true, false) as Button
	play.text = "Neue Saison starten" if career.is_season_over() else ("Pokalspiel selbst spielen" if career.is_next_match_cup() else "Königsklasse selbst spielen" if career.is_next_match_euro() else "Spieltag selbst spielen (3D-Match)")
	(career_hub_panel.find_child("BtnSimMatch", true, false) as Button).disabled = career.is_season_over()
	if career.is_season_over():
		lines += "\nSAISON BEENDET\n" + "\n".join(career.season_report) + "\n"
	else:
		var at_home := career.is_user_home_in_next_match()
		var host := club if at_home else opp
		var guest := opp if at_home else club
		lines += "\nNächstes Spiel: %s\n%s gegen %s (Stärke: %d gegen %d)\n" % [
			career.next_match_title(),
			host.team_name, guest.team_name, host.get_team_rating(), guest.get_team_rating()]
	lines += "Pokal: %s\n" % ("gewonnen!" if career.is_in_cup() and int(career.cup.winner) >= 0 else ("noch dabei (%s)" % career.cup_round_name() if career.is_in_cup() else "ausgeschieden"))
	if club.division_tier == 1 and not career.euro.is_empty():
		lines += "%s: %s\n" % [CareerManager.EURO, ("gewonnen!" if int(career.euro.winner) >= 0 else "noch dabei (%s)" % career.euro_round_name()) if career.is_in_euro() else "nicht dabei"]
	if not career.honours.is_empty():
		lines += "Titel: %s\n" % ", ".join(career.honours)
	lines += "Offene Trainingseinheiten: %d | Kadergröße: %d Spieler" % [
		career.training_sessions_left, club.squad.size()
	]
	standings_text.text = lines

	# Squad list (First 11 = START-11, 12+ = BANK)
	squad_list.clear()
	for i in range(club.squad.size()):
		var p := club.squad[i]
		var entry := "#%02d %s  %s · %d J. · %s · %s Mio" % [p.shirt_number, p.role, p.player_name, p.age, _rating_text(p), _millions(p.market_value)]
		if i >= 11:
			entry = "Bank  " + entry
		if p.tired >= 3.0:
			entry += " · Kraft %d%%" % roundi(100.0 - p.tired)
		if p.yellows > 0:
			entry += " · Gelb %d" % p.yellows
		if p.matches_out > 0:
			entry += " · %s, %d Sp." % [p.out_reason, p.matches_out]
		squad_list.add_item(entry)
		squad_list.set_item_tooltip(i, _details(p))
		if p.matches_out > 0:
			squad_list.set_item_custom_fg_color(i, Color(1.0, 0.55, 0.45))
		elif p.tired >= 14.0:
			squad_list.set_item_custom_fg_color(i, Color(1.0, 0.80, 0.40))
		elif i >= 11:
			squad_list.set_item_custom_fg_color(i, Color(0.62, 0.70, 0.80))
	if selected_squad_index >= 0 and selected_squad_index < squad_list.item_count:
		squad_list.select(selected_squad_index)

	# Transfer market list
	market_list.clear()
	for i in range(career.transfer_market.size()):
		var tp := career.transfer_market[i]
		market_list.add_item("%s  %s · %d J. · %s · %s Mio" % [tp.role, tp.player_name, tp.age, _rating_text(tp, false), _millions(tp.market_value)])
		market_list.set_item_tooltip(i, _details(tp))
	if market_list.item_count > 0:
		market_list.select(0)


static func _millions(value: int) -> String:
	return ("%.1f" % (value / 1000000.0)).replace(".", ",")


func _details(p: PlayerData) -> String:
	return "%s, %d Jahre: %s (%s). Tempo %d, Ausdauer %d, Schuss %d, Pass %d, Ballkontrolle %d. Gehalt %dk, Vertrag %d Jahre." % [p.player_name, p.age,
		Talents.title(p.talent), Talents.text(p.talent), roundi(p.speed), roundi(p.stamina), roundi(p.shot_power), roundi(p.pass_accuracy), roundi(p.ball_control), p.wage / 1000, p.contract_years]


# "74 (bis 88)" for the young, an arrow for what the last summer changed
func _rating_text(p: PlayerData, with_trend: bool = true) -> String:
	var text := str(p.get_overall_rating())
	if Generations.football_age(p) <= 23 and roundi(p.potential) > p.get_overall_rating():
		text += " (bis %d)" % roundi(p.potential)
	return text + ("" if p.trend == 0 or not with_trend else (" ▲%d" if p.trend > 0 else " ▼%d") % absi(p.trend))


# Linear focus order works across all dynamically generated career screens.
func set_controller_hint(enabled: bool) -> void:
	controller_hint_enabled = enabled
	if controller_hint != null and typing == null:
		controller_hint.text = _hint()
	if controller_hint != null:
		controller_hint.visible = enabled and current_tab != ScreenTab.CAREER_HUB
	if career_controller_hint != null:
		career_controller_hint.visible = enabled

func _controller_collect(node: Node, result: Array[Control]) -> void:
	for child in node.get_children():
		if child is Control and child.is_visible_in_tree():
			if child is BaseButton and not child.disabled and child.focus_mode != Control.FOCUS_NONE:
				result.append(child)
			elif child is ItemList and child.focus_mode != Control.FOCUS_NONE:
				result.append(child)
			elif child is LineEdit and child.editable:
				result.append(child)
			_controller_collect(child, result)

func _controller_controls() -> Array[Control]:
	var result: Array[Control] = []
	_controller_collect(self, result)
	return result

func controller_focus_first() -> void:
	if not visible:
		return
	var options := _controller_controls()
	if not options.is_empty():
		_controller_focus(options[0])

func _controller_focus(control: Control) -> void:
	_stop_typing()
	control.grab_focus()
	_focus_rect = control.get_global_rect()
	if control is ItemList and control.item_count > 0 and control.get_selected_items().is_empty():
		_select_item(control, 0)

func _select_item(list: ItemList, index: int) -> void:
	list.select(index)
	list.ensure_current_is_visible()
	list.item_selected.emit(index)

func _controller_change(control: OptionButton, step: int) -> void:
	for offset in range(1, control.item_count + 1):
		var index := posmod(control.selected + offset * step, control.item_count)
		if not control.is_item_disabled(index) and not control.is_item_separator(index):
			control.select(index)
			control.item_selected.emit(index)
			return

# The closest control in this direction on the screen; null at the edge
func _controller_neighbour(from: Rect2, options: Array[Control], direction: Vector2i) -> Control:
	var best: Control = null
	var best_cost := INF
	var flat := direction.x != 0
	for option in options:
		var rect := option.get_global_rect()
		var ahead := 0.0
		var aside := 0.0
		if flat:
			ahead = rect.position.x - from.end.x if direction.x > 0 else from.position.x - rect.end.x
			aside = maxf(0.0, maxf(rect.position.y - from.end.y, from.position.y - rect.end.y))
		else:
			ahead = rect.position.y - from.end.y if direction.y > 0 else from.position.y - rect.end.y
			aside = maxf(0.0, maxf(rect.position.x - from.end.x, from.position.x - rect.end.x))
		if ahead < -6.0 or (flat and aside > 60.0):
			continue
		var cost := maxf(ahead, 0.0) + aside * 2.0 + (absf(rect.get_center().y - from.get_center().y) if flat else absf(rect.position.x - from.position.x)) * 0.05
		if cost < best_cost:
			best_cost = cost
			best = option
	return best

func controller_move(direction: Vector2i) -> void:
	var options := _controller_controls()
	if options.is_empty():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if not options.has(focus):
		_controller_focus(options[0])
		return
	if typing == focus and typing != null:
		_type(direction)
		return
	if focus is ItemList and direction.y != 0 and focus.item_count > 0:
		var chosen: PackedInt32Array = focus.get_selected_items()
		var index := (chosen[0] if not chosen.is_empty() else -1) + direction.y
		if index >= 0 and index < focus.item_count:
			_select_item(focus, index)
			return
	if focus is OptionButton and direction.x != 0:
		_controller_change(focus, direction.x)
		return
	options.erase(focus)
	var next := _controller_neighbour(focus.get_global_rect(), options, direction)
	if next == null and direction.y != 0:
		# Over the edge: around to the other end of the screen
		var edge := focus.get_global_rect()
		edge.position.y = -2000.0 if direction.y > 0 else 3000.0
		next = _controller_neighbour(edge, options, direction)
	if next != null:
		_controller_focus(next)

# LB and RB: one after the other through everything there is
func controller_step(step: int) -> void:
	var options := _controller_controls()
	if options.is_empty():
		return
	var index := options.find(get_viewport().gui_get_focus_owner())
	_controller_focus(options[posmod(index + step, options.size())] if index >= 0 else options[0])

func controller_accept() -> void:
	var options := _controller_controls()
	var focus := get_viewport().gui_get_focus_owner()
	if not options.has(focus):
		controller_focus_first()
		return
	var previous_tab := current_tab
	if focus is OptionButton:
		_controller_change(focus, 1)
		return
	if focus is ItemList:
		# The player is chosen: on to what can be done with him
		var next: Control = {coach_pitch_list: coach_bench_list, coach_bench_list: coach_panel.find_child("BtnSubstitute", true, false),
			preparation.starters: preparation.bench, preparation.bench: preparation.find_child("BtnSwap", true, false),
			new_clubs: new_career_panel.find_child("BtnStartCareer", true, false), squad_list: career_hub_panel.find_child("BtnSwapLineup", true, false), market_list: career_hub_panel.find_child("BtnBuyTransfer", true, false)}.get(focus)
		if next != null and options.has(next):
			_controller_focus(next)
		return
	if focus is LineEdit:
		if typing == focus:
			_stop_typing()
		else:
			typing = focus
			_show_typing()
		return
	if focus is BaseButton:
		if focus.toggle_mode:
			focus.button_pressed = not focus.button_pressed
		focus.pressed.emit()
	if visible and current_tab != previous_tab:
		controller_focus_first()

# B: one step back. False when there is nothing left to go back to.
func controller_back() -> bool:
	if typing != null:
		_stop_typing()
		return true
	match current_tab:
		ScreenTab.MAIN_MENU, ScreenTab.COACH:
			return false
		ScreenTab.KEYS:
			show_tab(ScreenTab.SETTINGS)
		ScreenTab.STATS:
			show_tab(stats_next)
		ScreenTab.PREPARE:
			show_tab({"career": ScreenTab.CAREER_HUB, "network": ScreenTab.NETWORK}.get(preparation.mode, ScreenTab.MAIN_MENU))
		_:
			show_tab(ScreenTab.MAIN_MENU)
	controller_focus_first()
	return true

# Right stick: long texts
func controller_scroll(amount: float) -> void:
	for text in find_children("*", "RichTextLabel", true, false):
		if text.is_visible_in_tree():
			text.get_v_scroll_bar().value += amount

# ---- writing a code or an address with the stick, letter by letter

func _type(direction: Vector2i) -> void:
	var letters := "abcdefghijklmnopqrstuvwxyz0123456789.-" if typing == network_relay else "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-"
	var text := typing.text
	if direction.x < 0:
		text = text.left(-1)
	elif direction.x > 0 or text == "":
		text += letters[0]
	else:
		var at := letters.find(text.right(1))
		text = text.left(-1) + letters[posmod(at - direction.y, letters.length())]
	typing.text = text
	typing.text_changed.emit(text)
	_show_typing()

func _show_typing() -> void:
	typing.caret_column = typing.text.length()
	typing.select(maxi(typing.text.length() - 1, 0))
	controller_hint.text = "SCHREIBEN:  ↑/↓ Buchstabe · → nächster · ← löschen · A fertig"

func _stop_typing() -> void:
	if typing != null:
		typing.deselect()
	typing = null
	controller_hint.text = _hint()

func _hint() -> String:
	return HINT.replace("Start Spielfeld", "Start Anpfiff") if current_tab == ScreenTab.PREPARE and preparation.mode != "network" else HINT

# A bright frame around the chosen control, and never without one
func _process(_delta: float) -> void:
	if not controller_hint_enabled or not visible:
		focus_frame.hide()
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or not is_ancestor_of(focus) or not focus.is_visible_in_tree() or (focus is BaseButton and focus.disabled):
		var options := _controller_controls()
		if options.is_empty():
			focus_frame.hide()
			return
		var best := options[0]
		if _focus_rect.has_area():
			for option in options:
				if option.get_global_rect().get_center().distance_to(_focus_rect.get_center()) < best.get_global_rect().get_center().distance_to(_focus_rect.get_center()):
					best = option
		_controller_focus(best)
		focus = best
	_focus_rect = focus.get_global_rect()
	focus_frame.global_position = _focus_rect.position - Vector2(3, 3)
	focus_frame.size = _focus_rect.size + Vector2(6, 6)
	focus_frame.show()
