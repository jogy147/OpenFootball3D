extends SceneTree
# See tools/retarget_motions.py
const RIG := "FootballPlayerRig/Skeleton3D:"


func _init() -> void:
	var clips: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var library := AnimationLibrary.new()
	for clip: String in clips:
		var data: Dictionary = clips[clip]
		var animation := Animation.new()
		animation.length = data.length
		animation.loop_mode = Animation.LOOP_LINEAR if int(data.loop) == 1 else Animation.LOOP_NONE
		var hips := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(hips, RIG + "Hips")
		for i in data.times.size():
			animation.position_track_insert_key(hips, data.times[i], Vector3(data.hips[i][0], data.hips[i][1], data.hips[i][2]))
		for bone: String in data.bones:
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, RIG + bone)
			for i in data.times.size():
				var q: Array = data.bones[bone][i]
				animation.rotation_track_insert_key(track, data.times[i], Quaternion(q[0], q[1], q[2], q[3]).normalized())
		animation.optimize(0.004, 0.006)
		library.add_animation(clip, animation)
	print("stored ", library.get_animation_list().size(), " ", ResourceSaver.save(library, "res://assets/animations/bewegungen.res", ResourceSaver.FLAG_COMPRESS))
	quit()
