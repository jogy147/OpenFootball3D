extends RefCounted
## Shared static assets; material overrides are player-local.
static var _library: AnimationLibrary
static var _models: Dictionary = {}
const LOOP_ANIMS := ["idle","walk","jog","sprint"]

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
	# Natural motions (Mesh2Motion, CC0) take the place of the first ones and bring new ones.
	var natural := load("res://assets/animations/bewegungen.res") as AnimationLibrary
	if natural != null:
		for clip in natural.get_animation_list():
			if _library.has_animation(clip):
				_library.remove_animation(clip)
			_library.add_animation(clip, natural.get_animation(clip))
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
