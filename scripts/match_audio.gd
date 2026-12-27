extends Node
class_name MatchAudio
## Music, crowd and whistle. Own recordings in assets/audio/ win over the built-in "standard_" ones:
##   menuemusik, einlaufmusik, jubel1..jubel4 (1 = tap-in, 4 = wonder goal), kulisse, raunen, pfiff
## as .mp3, .ogg or .wav. Every file is measured once and brought to the same loudness.

# For the guest of a network match, who hears the same
signal sound_played(kind: String, value: int, home: bool)

const FOLDER := "res://assets/audio/"
const BUS := "Stadion"
# Wanted loudness (RMS of the loud parts, dBFS) after levelling
const LEVEL := {"menu": -23.0, "music": -18.0, "chant": -23.0, "cheer": [-18.0, -16.5, -15.0, -13.0], "murmur": -26.0, "gasp": -18.0, "whistle": -21.0}
const EXCITED_BOOST := 9.0
const FAN_VOLUME := [-7.0, 0.0, 5.0]

static var _gain_cache: Dictionary = {}

var music_enabled := true
var effects_enabled := true
var fan_volume_db := 0.0
var excitement := 0.0          # 0 midfield ... 1 big chance, set by the match
var match_running := false
var _music := AudioStreamPlayer.new()
var _cheer := AudioStreamPlayer.new()
var _menu := AudioStreamPlayer.new()
var menu_open := false         # Set by the match every frame
var _menu_db := -50.0
var _murmur := AudioStreamPlayer.new()
var _gasp := AudioStreamPlayer.new()
var _whistle := AudioStreamPlayer.new()
var _fade: Tween
var _whistle_tween: Tween
var _heat := 0.0
var _cheer_db := 0.0
var _murmur_db := -60.0
var _last_gasp := -10000
var chant_club := ""           # Whose fans are at home here
var _chant := AudioStreamPlayer.new()
var _chant_db := -50.0
var _chant_wait := 14.0        # Seconds until the next one
var _chant_out := false


func _ready() -> void:
	_setup_bus()
	for player: AudioStreamPlayer in [_menu, _music, _cheer, _murmur, _gasp, _whistle, _chant]:
		player.bus = BUS
		add_child(player)
	_murmur.stream = _sound("kulisse", "standard_kulisse")
	if _murmur.stream != null and "loop" in _murmur.stream:
		_murmur.stream.set("loop", true)
	_menu.stream = _sound("menuemusik", "standard_menue")
	if _menu.stream != null and "loop" in _menu.stream:
		_menu.stream.set("loop", true)
	_gasp.stream = _sound("raunen", "standard_raunen")
	_whistle.stream = _sound("pfiff", "standard_pfiff")


# The limiter catches the moments when cheer, murmur and whistle add up.
func _setup_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, BUS)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.8
	AudioServer.add_bus_effect(index, limiter)


static func find_sound(base_name: String) -> AudioStream:
	for extension in ["mp3", "ogg", "wav"]:
		var path := "%s%s.%s" % [FOLDER, base_name, extension]
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


func _sound(own: String, fallback: String) -> AudioStream:
	var stream := find_sound(own)
	return stream if stream != null else find_sound(fallback)


# dB needed to bring this file to the wanted loudness.
static func gain_for(stream: AudioStream, wanted: float) -> float:
	if stream == null:
		return -80.0
	if not _gain_cache.has(stream.resource_path):
		_gain_cache[stream.resource_path] = _measure(stream)
	return clampf(wanted - float(_gain_cache[stream.resource_path]), -30.0, 18.0)


static func _measure(stream: AudioStream) -> float:
	var playback := stream.instantiate_playback()
	if playback == null:
		return -18.0
	playback.start(0.0)
	var blocks: Array[float] = []
	var total := int(minf(stream.get_length(), 30.0) * AudioServer.get_mix_rate())
	const BLOCK := 8192
	for i in range(maxi(1, total / BLOCK)):
		var samples := playback.mix_audio(1.0, BLOCK)
		if samples.is_empty():
			break
		var energy := 0.0
		var count := 0
		for k in range(0, samples.size(), 16):
			energy += samples[k].length_squared() * 0.5
			count += 1
		blocks.append(energy / count)
	playback.stop()
	if blocks.is_empty():
		return -18.0
	# The louder half counts; quiet fade-outs must not make a file too loud.
	blocks.sort()
	var sum := 0.0
	var half := blocks.size() / 2
	for i in range(half, blocks.size()):
		sum += blocks[i]
	return linear_to_db(sqrt(maxf(sum / (blocks.size() - half), 0.0000001)))


func is_menu_music_playing() -> bool:
	return _menu.playing


# Fades in with the menu and pauses for the match; next time it goes on where it stopped.
func _update_menu_music(delta: float) -> void:
	if _menu.stream == null:
		return
	var on := menu_open and music_enabled
	_menu_db = move_toward(_menu_db, 0.0 if on else -50.0, delta * (45.0 if on else 70.0))
	if on and not _menu.playing:
		_menu.play()
	if _menu.playing:
		_menu.stream_paused = _menu_db <= -50.0
		_menu.volume_db = gain_for(_menu.stream, LEVEL.menu) + _menu_db


# The home fans sing now and then; they stop for goals and while a menu is open.
func _update_chant(delta: float, leading: bool) -> void:
	var quiet := not match_running or not effects_enabled or _cheer.playing or _music.playing
	if _chant.playing:
		_chant_out = _chant_out or quiet
		var wanted := -50.0 if _chant_out else (-6.0 if speech else 0.0)
		_chant_db = move_toward(_chant_db, wanted, delta * (40.0 if _chant_out else 14.0))
		_chant.volume_db = gain_for(_chant.stream, LEVEL.chant) + fan_volume_db + _chant_db
		if _chant_out and _chant_db <= -49.0:
			_chant.stop()
		return
	if quiet or not leading:
		return
	_chant_wait -= delta
	if _chant_wait <= 0.0:
		play_chant(randf() < 0.3)


func play_chant(clapping: bool) -> void:
	sound_played.emit("chant", int(clapping), true)
	_chant_wait = randf_range(34.0, 62.0)
	var stream := find_sound("fans/klatschen") if clapping else find_sound("fans/" + chant_club)
	if stream == null or not effects_enabled:
		return
	_chant.stream = stream
	_chant_db = -26.0 # Starts far away and grows
	_chant_out = false
	_chant.volume_db = -50.0
	_chant.play()


func is_chant_playing() -> bool:
	return _chant.playing


var follows_host := false      # Guest of a network match: the host starts the chants


func _process(delta: float) -> void:
	_update_menu_music(delta)
	_update_chant(delta, not follows_host)
	# The music steps back while the commentator speaks.
	if _music.playing and (_fade == null or not _fade.is_running()):
		_music.volume_db = move_toward(_music.volume_db, gain_for(_music.stream, LEVEL.music) - (11.0 if speech else 0.0), delta * 22.0)
	if _cheer.playing:
		_cheer.volume_db = move_toward(_cheer.volume_db, _cheer_db - (4.5 if speech else 0.0), delta * 18.0)
	if _murmur.stream == null:
		return
	# Fans react quickly and calm down slowly.
	_heat = move_toward(_heat, excitement, delta * (1.6 if excitement > _heat else 0.28))
	var wanted := -60.0
	if match_running and effects_enabled:
		wanted = gain_for(_murmur.stream, LEVEL.murmur) + _heat * EXCITED_BOOST + fan_volume_db
		if _music.playing:
			wanted -= 8.0
	_murmur_db = move_toward(_murmur_db, wanted, delta * (45.0 if wanted > _murmur_db or wanted <= -60.0 else 12.0))
	_murmur.volume_db = _murmur_db
	if _murmur_db > -59.0 and not _murmur.playing:
		_murmur.play()
	elif _murmur_db <= -59.0 and _murmur.playing:
		_murmur.stop()


var speech := false


func play_anthem() -> void:
	sound_played.emit("anthem", 0, true)
	if not music_enabled:
		return
	var stream := _sound("einlaufmusik", "standard_fanfare")
	if stream == null:
		return
	if _fade != null:
		_fade.kill()
	_music.stream = stream
	_music.volume_db = gain_for(stream, LEVEL.music)
	_music.play()


func stop_anthem(seconds: float = 1.6) -> void:
	sound_played.emit("anthem_stop", 0, true)
	if not _music.playing:
		return
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_music, "volume_db", -50.0, seconds)
	_fade.tween_callback(_music.stop)


# level 0..3, see GameManager.rate_goal()
func play_cheer(level: int, home_scored: bool) -> void:
	sound_played.emit("cheer", level, home_scored)
	if not effects_enabled:
		return
	var stream := _sound("jubel%d" % (level + 1), "standard_jubel")
	if stream == null:
		return
	_gasp.stop()
	_cheer.stream = stream
	# A small away section is quieter than the whole stadium.
	_cheer.volume_db = gain_for(stream, LEVEL.cheer[level]) + fan_volume_db - (0.0 if home_scored else 7.0)
	_cheer_db = _cheer.volume_db
	_cheer.play()


# Save or near miss
func play_gasp() -> void:
	sound_played.emit("gasp", 0, true)
	var now := Time.get_ticks_msec()
	if not effects_enabled or _gasp.stream == null or now - _last_gasp < 1800:
		return
	_last_gasp = now
	_gasp.volume_db = gain_for(_gasp.stream, LEVEL.gasp) + fan_volume_db
	_gasp.play()


func play_whistle(times: int = 1) -> void:
	sound_played.emit("whistle", times, true)
	if not effects_enabled or _whistle.stream == null:
		return
	_whistle.volume_db = gain_for(_whistle.stream, LEVEL.whistle)
	if _whistle_tween != null:
		_whistle_tween.kill()
	_whistle_tween = create_tween()
	for i in range(times):
		_whistle_tween.tween_callback(_whistle.play)
		_whistle_tween.tween_interval(0.55)


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	if not enabled:
		stop_anthem(0.2)


func set_effects_enabled(enabled: bool) -> void:
	effects_enabled = enabled
	if not enabled:
		_cheer.stop()
		_gasp.stop()
		_whistle.stop()


func set_fan_volume(step: int) -> void:
	fan_volume_db = FAN_VOLUME[clampi(step, 0, 2)]


func is_music_playing() -> bool:
	return _music.playing


func is_murmur_playing() -> bool:
	return _murmur.playing
