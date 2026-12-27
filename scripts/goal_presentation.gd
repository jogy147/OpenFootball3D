extends RefCounted
class_name GoalPresentation

# Render-only replay. Live collision bodies, score and match clock are never
# rewound. A new asset system can supply a visual root and replay pose nodes.
const HISTORY_SECONDS := 8.0
const SAMPLE_INTERVAL := 0.05
const PLAYBACK_RATE := 0.8

var frames: Array[Dictionary] = []
var elapsed := 0.0
var last_sample := -SAMPLE_INTERVAL
var replay_time := 0.0
var replay_root: Node3D
var tracks: Array[Dictionary] = []
var ball_source: Node3D
var ball_proxy: Node3D
var ball_was_visible := true

func configure(players: Array[Player], ball: Ball) -> void:
	finish()
	tracks.clear()
	for p in players:
		var visual := p.visual
		if visual == null:
			continue
		var paths: Array[NodePath] = []
		var joints: Array[Node3D] = []
		for joint in [visual.torso_pivot, visual.head_pivot, visual.left_arm_pivot,
				visual.right_arm_pivot, visual.left_leg_pivot, visual.right_leg_pivot,
				visual.left_knee_pivot, visual.right_knee_pivot]:
			if joint != null:
				joints.append(joint)
				paths.append(visual.get_path_to(joint))
		var rigs: Array[Skeleton3D] = []
		var rig_paths: Array[NodePath] = []
		for node in visual.find_children("*", "Skeleton3D", true, false):
			var rig := node as Skeleton3D
			rigs.append(rig)
			rig_paths.append(visual.get_path_to(rig))
		tracks.append({"source": visual, "joints": joints, "paths": paths,
			"rigs": rigs, "rig_paths": rig_paths, "proxy_rigs": [],
			"proxy": null, "proxy_joints": [], "was_visible": true})
	ball_source = ball.get_replay_visual()
	clear_history()

func clear_history() -> void:
	frames.clear()
	elapsed = 0.0
	last_sample = -SAMPLE_INTERVAL

func record(delta: float, force := false) -> void:
	if not is_instance_valid(ball_source) or tracks.is_empty():
		return
	elapsed += delta
	if not force and elapsed - last_sample + 0.00001 < SAMPLE_INTERVAL:
		return
	last_sample = elapsed
	var poses: Array = []
	for track in tracks:
		var visual: Node3D = track.source
		var joints: Array[Node3D] = track.joints
		var local_poses: Array[Transform3D] = []
		for joint in joints:
			local_poses.append(joint.transform)
		var rig_poses: Array = []
		for rig: Skeleton3D in track.rigs:
			var bones: Array[Transform3D] = []
			for i in range(rig.get_bone_count()):
				bones.append(rig.get_bone_pose(i))
			rig_poses.append(bones)
		poses.append({"world": visual.global_transform, "joints": local_poses, "rigs": rig_poses})
	var frame := {"time": elapsed, "ball": ball_source.global_transform, "players": poses}
	# A goal callback can arrive in the same physics tick as the last sample.
	# Replace that sample instead of creating a zero-duration final interval.
	if not frames.is_empty() and is_equal_approx(float(frames[-1].time), elapsed):
		frames[-1] = frame
	else:
		frames.append(frame)
	while frames.size() > 1 and elapsed - float(frames[0].time) > HISTORY_SECONDS:
		frames.pop_front()

func duration() -> float:
	if frames.size() < 2:
		return 0.0
	return float(frames[-1].time) - float(frames[0].time)

func begin_replay(parent: Node3D) -> bool:
	if duration() < 0.05:
		return false
	replay_root = Node3D.new()
	replay_root.name = "GoalReplayVisuals"
	parent.add_child(replay_root)
	for track in tracks:
		var source: Node3D = track.source
		var proxy := source.duplicate(0) as Node3D
		# No game logic or rig builder on the render copy.
		proxy.set_script(null)
		proxy.process_mode = Node.PROCESS_MODE_DISABLED
		for ap in proxy.find_children("*","AnimationPlayer",true,false):
			ap.active = false
		replay_root.add_child(proxy)
		var joints: Array[Node3D] = []
		for path in track.paths:
			joints.append(proxy.get_node(path) as Node3D)
		for name in ["ActiveIndicatorRing", "OverheadPlayerTag"]:
			var marker := proxy.get_node_or_null(name) as Node3D
			if marker != null:
				marker.hide()
		track.proxy = proxy
		track.proxy_joints = joints
		var rigs: Array[Skeleton3D] = []
		for path in track.rig_paths:
			rigs.append(proxy.get_node(path) as Skeleton3D)
		track.proxy_rigs = rigs
		track.was_visible = source.visible
		proxy.visible = source.visible
		source.hide()
	ball_proxy = ball_source.duplicate(0) as Node3D
	ball_proxy.set_script(null)
	replay_root.add_child(ball_proxy)
	ball_was_visible = ball_source.visible
	ball_proxy.visible = ball_source.visible
	ball_source.hide()
	replay_time = 0.0
	apply_frame(0.0)
	return true

func apply_frame(time: float) -> void:
	if not is_instance_valid(replay_root) or frames.is_empty():
		return
	var absolute := float(frames[0].time) + clampf(time, 0.0, duration())
	var next := 1
	while next < frames.size() - 1 and float(frames[next].time) < absolute:
		next += 1
	var a: Dictionary = frames[next - 1]
	var b: Dictionary = frames[next]
	var factor := clampf((absolute - float(a.time)) / maxf(float(b.time) - float(a.time), 0.00001), 0.0, 1.0)
	var ball_a: Transform3D = a.ball
	var ball_b: Transform3D = b.ball
	ball_proxy.global_transform = ball_a.interpolate_with(ball_b, factor)
	for i in range(tracks.size()):
		var track: Dictionary = tracks[i]
		var first: Dictionary = a.players[i]
		var second: Dictionary = b.players[i]
		var proxy: Node3D = track.proxy
		var first_world: Transform3D = first.world
		var second_world: Transform3D = second.world
		proxy.global_transform = first_world.interpolate_with(second_world, factor)
		var joints: Array[Node3D] = track.proxy_joints
		for j in range(joints.size()):
			var pose_a: Transform3D = first.joints[j]
			var pose_b: Transform3D = second.joints[j]
			joints[j].transform = pose_a.interpolate_with(pose_b, factor)
		for j in range(track.proxy_rigs.size()):
			var rig: Skeleton3D = track.proxy_rigs[j]
			for k in range(rig.get_bone_count()):
				var bone_a: Transform3D = first.rigs[j][k]
				var bone_b: Transform3D = second.rigs[j][k]
				rig.set_bone_pose(k, bone_a.interpolate_with(bone_b, factor))

func tick(delta: float) -> bool:
	replay_time = minf(replay_time + delta * PLAYBACK_RATE, duration())
	apply_frame(replay_time)
	return replay_time >= duration()

func finish() -> void:
	if is_instance_valid(replay_root):
		for track in tracks:
			var source: Node3D = track.source
			if is_instance_valid(source):
				source.visible = track.was_visible
			track.proxy = null
			track.proxy_joints = []
			track.proxy_rigs = []
		if is_instance_valid(ball_source):
			ball_source.visible = ball_was_visible
		replay_root.hide()
		replay_root.queue_free()
	replay_root = null
	ball_proxy = null
	replay_time = 0.0
	clear_history()
