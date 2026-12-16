class_name RigAnimations
extends RefCounted
## Builds Animation resources for KnightRig from RigPoses.
## Every clip keys ALL joints so blending never falls back to undefined values.

const HIP_REST := Vector3(0, 0.98, 0)
const DEG := PI / 180.0


## keys: Array of [time: float, pose: Dictionary]
static func build(keys: Array, length: float, loop: bool, paths: Dictionary,
		cubic: bool = true) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var interp := Animation.INTERPOLATION_CUBIC if cubic else Animation.INTERPOLATION_LINEAR
	for j: StringName in RigPoses.JOINTS:
		var ti := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(ti, paths[j])
		anim.track_set_interpolation_type(ti, interp)
		for k: Array in keys:
			var e: Vector3 = (k[1] as Dictionary).get(j, Vector3.ZERO)
			anim.rotation_track_insert_key(ti, float(k[0]), Quaternion.from_euler(e * DEG))
	var pti := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pti, paths[&"Hips"])
	anim.track_set_interpolation_type(pti, interp)
	for k: Array in keys:
		anim.position_track_insert_key(pti, float(k[0]), HIP_REST + ((k[1] as Dictionary).get(&"HipsPos", Vector3.ZERO) as Vector3))
	return anim


static func static_pose(pose: StringName, paths: Dictionary, length: float = 1.0, loop: bool = true) -> Animation:
	var p := RigPoses.get_pose(pose)
	return build([[0.0, p], [length, p]], length, loop, paths)


## Procedural gait. forward: +1 forward, -1 backward, 0 = strafe; side: +1 right, -1 left.
static func gait(paths: Dictionary, cycle: float, stride: float, knee: float, lean: float,
		arm_swing: float, bob: float, forward: float, side: float, upper: Dictionary) -> Animation:
	var keys: Array = []
	var samples := 8
	for i in range(samples + 1):
		var p := float(i) / samples
		var s := sin(TAU * p)
		var c := cos(TAU * p)
		var pose := upper.duplicate()
		var f := forward
		pose[&"ThighR"] = Vector3(stride * s * f, 0, 4 + side * 16.0 * maxf(s, 0.0))
		pose[&"ThighL"] = Vector3(-stride * s * f, 0, -4 + side * 16.0 * maxf(-s, 0.0))
		pose[&"KneeR"] = Vector3(-(10 + knee * maxf(c * f, 0.0) + absf(side) * knee * maxf(s, 0.0)), 0, 0)
		pose[&"KneeL"] = Vector3(-(10 + knee * maxf(-c * f, 0.0) + absf(side) * knee * maxf(-s, 0.0)), 0, 0)
		pose[&"FootR"] = Vector3(stride * 0.3 * maxf(-s * f, 0.0), 0, 0)
		pose[&"FootL"] = Vector3(stride * 0.3 * maxf(s * f, 0.0), 0, 0)
		var sp: Vector3 = upper.get(&"Spine", Vector3.ZERO)
		pose[&"Spine"] = sp + Vector3(lean, 5.0 * s * f, 0)
		var sl: Vector3 = upper.get(&"ShoulderL", Vector3.ZERO)
		pose[&"ShoulderL"] = sl + Vector3(arm_swing * s * f, 0, 0)
		var sr: Vector3 = upper.get(&"ShoulderR", Vector3.ZERO)
		pose[&"ShoulderR"] = sr + Vector3(-arm_swing * 0.4 * s * f, 0, 0)
		pose[&"HipsPos"] = Vector3(0, -0.03 - bob * absf(s), 0)
		keys.append([p * cycle, pose])
	return build(keys, cycle, true, paths)


static func roll(paths: Dictionary, length: float) -> Animation:
	var t := RigPoses.get_pose(&"tuck")
	var keys: Array = []
	var steps := [[0.0, 0.0, 0.0], [0.12, -70.0, -0.3], [0.25, -160.0, -0.45], [0.38, -250.0, -0.42], [0.52, -340.0, -0.18], [0.66, 0.0, -0.06], [1.0, 0.0, -0.04]]
	for st: Array in steps:
		var frac: float = st[0]
		var pose := RigPoses.mix(RigPoses.get_pose(&"idle"), t, clampf(sin(PI * minf(frac / 0.66, 1.0)) * 1.4, 0.0, 1.0))
		pose[&"Hips"] = Vector3(float(st[1]), 0, 0)
		pose[&"HipsPos"] = Vector3(0, float(st[2]), 0)
		keys.append([frac * length, pose])
	return build(keys, length, false, paths, false)


static func backstep(paths: Dictionary, length: float) -> Animation:
	var lean := RigPoses.mix(RigPoses.get_pose(&"idle"), RigPoses.get_pose(&"hit"), 0.5)
	lean[&"HipsPos"] = Vector3(0, 0.06, 0)
	return build([[0.0, RigPoses.get_pose(&"idle")], [length * 0.35, lean], [length, RigPoses.get_pose(&"idle")]], length, false, paths)


static func reaction(paths: Dictionary, pose: StringName, length: float, hold: float = 0.3) -> Animation:
	var idle := RigPoses.get_pose(&"idle")
	var p := RigPoses.get_pose(pose)
	return build([[0.0, idle], [length * 0.15, p], [length * (0.15 + hold), p], [length, idle]], length, false, paths)


static func death(paths: Dictionary, length: float) -> Animation:
	var knees := RigPoses.mix(RigPoses.get_pose(&"kneel"), RigPoses.get_pose(&"stagger"), 0.3)
	return build([[0.0, RigPoses.get_pose(&"stagger")], [length * 0.35, knees], [length * 0.75, RigPoses.get_pose(&"death_fall")],
		[length, RigPoses.get_pose(&"death_fall")]], length, false, paths)


static func drink(paths: Dictionary, length: float) -> Animation:
	var idle := RigPoses.get_pose(&"idle")
	var d := RigPoses.get_pose(&"drink")
	return build([[0.0, idle], [length * 0.3, d], [length * 0.7, d], [length, idle]], length, false, paths)


## Attack clip timed from AttackData so the blade's sweep == the hitbox window.
static func attack(paths: Dictionary, a: AttackData) -> Animation:
	var rest := RigPoses.get_pose(a.rest_pose)
	var wind := RigPoses.get_pose(a.windup_pose)
	var strike := RigPoses.get_pose(a.strike_pose)
	var follow := RigPoses.get_pose(a.follow_pose)
	var total := a.total_time()
	var keys: Array = []
	if a.starts_from_windup:
		keys.append([0.0, wind])
	else:
		keys.append([0.0, rest])
		var reach := maxf((a.startup - a.delay_hold) * 0.82, 0.05)
		keys.append([reach, wind])
	# hold the windup (delayed attacks hold noticeably longer) and pull back slightly before release
	keys.append([a.startup * 0.97, RigPoses.mix(wind, rest, -0.06)])
	keys.append([a.startup + a.active * 0.55, strike])
	keys.append([a.startup + a.active, follow])
	keys.append([a.startup + a.active + a.recovery * 0.45, follow])
	keys.append([total, rest])
	return build(keys, total, false, paths, false)
