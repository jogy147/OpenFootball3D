extends RefCounted
## Shared static assets; material overrides are player-local.
static var _library: AnimationLibrary
static var _models: Dictionary = {}
static var _kit_textures: Dictionary = {}
const LOOP_ANIMS := ["idle","walk","jog","sprint"]
const DIGITS := [
	["111","101","101","101","111"],["010","110","010","010","111"],
	["111","001","111","100","111"],["111","001","111","001","111"],
	["101","101","111","001","001"],["111","100","111","001","111"],
	["111","100","111","101","111"],["111","001","010","010","010"],
	["111","101","111","101","111"],["111","101","111","001","111"]]

static func instantiate(path: String) -> Node3D:
	if not _models.has(path):
		if not ResourceLoader.exists(path):
			return null
		_models[path] = load(path) as PackedScene
	var scene: PackedScene = _models[path]
	return scene.instantiate() as Node3D if scene != null else null

static func animation_library() -> AnimationLibrary:
	if _library != null:
		return _library
	var source := instantiate("res://assets/animations/football_animations_library.glb")
	if source == null:
		return null
	var players := source.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		source.free()
		return null
	var ap := players[0] as AnimationPlayer
	_library = AnimationLibrary.new()
	for lib in ap.get_animation_library_list():
		for clip in ap.get_animation_library(lib).get_animation_list():
			var animation := ap.get_animation_library(lib).get_animation(clip).duplicate(true) as Animation
			animation.loop_mode = Animation.LOOP_LINEAR if String(clip) in LOOP_ANIMS else Animation.LOOP_NONE
			_library.add_animation(clip,animation)
	source.free()
	return _library

static func bind_animation(model: Node3D) -> AnimationPlayer:
	var lib := animation_library()
	if lib == null:
		return null
	var players := model.find_children("*","AnimationPlayer",true,false)
	var ap := players[0] as AnimationPlayer if not players.is_empty() else AnimationPlayer.new()
	if ap.get_parent() == null:
		ap.name = "FootballAnimationPlayer"
		model.add_child(ap)
		ap.root_node = NodePath("..")
	if ap.has_animation_library(""):
		ap.remove_animation_library("")
	ap.add_animation_library("",lib)
	# We advance only on simulation ticks, so the real skeleton freezes in replay.
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return ap

static func _draw_number(img: Image, num: String, center: Vector2i, cell: int, color: Color) -> void:
	var width := (num.length()*4-1)*cell
	var origin := center-Vector2i(width/2,5*cell/2)
	for n in range(num.length()):
		var glyph: Array = DIGITS[int(num.substr(n,1))]
		for row in range(5):
			for col in range(3):
				if glyph[row].substr(col,1) == "1":
					img.fill_rect(Rect2i(origin+Vector2i((n*4+col)*cell,row*cell),Vector2i(cell,cell)),color)

static func jersey_texture(color: Color, number: int) -> Texture2D:
	var key := color.to_html()+":"+str(number)
	if _kit_textures.has(key):
		return _kit_textures[key]
	var img := Image.create_empty(256,256,false,Image.FORMAT_RGBA8)
	img.fill(color)
	var darker := color.darkened(0.20)
	var trim := Color(0.95,0.95,0.95) if color.get_luminance()<0.45 else Color(0.07,0.08,0.10)
	# UV atlas matches AGY's documented torso front/back & sleeves.
	for x in range(8,256,16):
		img.fill_rect(Rect2i(x,0,3,210),darker)
	img.fill_rect(Rect2i(0,200,256,7),trim)
	img.fill_rect(Rect2i(0,245,179,11),trim)
	img.fill_rect(Rect2i(179,210,77,46),trim)
	var num := str(clampi(number,1,99))
	if number > 0: # 0 = referee
		_draw_number(img,num,Vector2i(192,106),8,trim)
		_draw_number(img,num,Vector2i(32,79),3,trim)
	var tex := ImageTexture.create_from_image(img)
	_kit_textures[key]=tex
	return tex
