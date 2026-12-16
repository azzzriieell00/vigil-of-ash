class_name RigPoses
extends RefCounted
## Hand-authored pose library (Euler degrees, YXZ) for the humanoid KnightRig.
## Conventions (character faces -Z, right side is +X):
##   Shoulder/Thigh +X = limb swings forward/up.  Elbow +X = forearm bends up.
##   Knee -X = shin bends back.  Spine/Chest -X = lean forward.  +Y = twist left.
##   Right arm +Z = raise out to the side; left side mirrors (negate Y and Z).
## "HipsPos" is an offset added to the hip rest position (metres, pre-scale).

const JOINTS: Array[StringName] = [
	&"Hips", &"Spine", &"Chest", &"Neck", &"Head",
	&"ShoulderR", &"ElbowR", &"HandR", &"ShoulderL", &"ElbowL", &"HandL",
	&"ThighR", &"KneeR", &"FootR", &"ThighL", &"KneeL", &"FootL",
]

const POSES := {
	&"rest": {},
	&"idle": {
		&"Spine": Vector3(-4, -8, 0), &"Chest": Vector3(-3, -6, 0), &"Head": Vector3(4, 12, 0),
		&"ShoulderR": Vector3(22, 0, 12), &"ElbowR": Vector3(38, 0, 0), &"HandR": Vector3(-30, 0, 0),
		&"ShoulderL": Vector3(8, 0, -10), &"ElbowL": Vector3(22, 0, 0),
		&"ThighR": Vector3(-6, 0, 4), &"KneeR": Vector3(-12, 0, 0), &"FootR": Vector3(14, 0, 0),
		&"ThighL": Vector3(14, 0, -4), &"KneeL": Vector3(-10, 0, 0), &"FootL": Vector3(-4, 0, 0),
		&"HipsPos": Vector3(0, -0.04, 0),
	},
	&"guard": {
		&"Spine": Vector3(-6, 10, 0), &"Chest": Vector3(-4, 10, 0), &"Head": Vector3(6, -14, 0),
		&"ShoulderR": Vector3(68, -18, -6), &"ElbowR": Vector3(72, 0, 0), &"HandR": Vector3(-6, 58, 0),
		&"ShoulderL": Vector3(62, 18, 16), &"ElbowL": Vector3(84, 0, 0), &"HandL": Vector3(0, 0, 0),
		&"ThighR": Vector3(-10, 0, 6), &"KneeR": Vector3(-20, 0, 0), &"FootR": Vector3(20, 0, 0),
		&"ThighL": Vector3(20, 0, -6), &"KneeL": Vector3(-18, 0, 0),
		&"HipsPos": Vector3(0, -0.07, 0),
	},
	&"parry": {
		&"Spine": Vector3(-6, 30, 0), &"Chest": Vector3(0, 18, 0),
		&"ShoulderR": Vector3(96, -40, 30), &"ElbowR": Vector3(30, 0, 0), &"HandR": Vector3(-6, 40, 0),
		&"ShoulderL": Vector3(30, 0, -30), &"ElbowL": Vector3(40, 0, 0),
		&"ThighR": Vector3(-14, 0, 6), &"KneeR": Vector3(-18, 0, 0), &"ThighL": Vector3(22, 0, -6), &"KneeL": Vector3(-16, 0, 0),
		&"HipsPos": Vector3(0, -0.06, 0),
	},
	# --- light combo 1: diagonal cut, high right -> low left
	&"l1_windup": {
		&"Spine": Vector3(-2, -38, 0), &"Chest": Vector3(0, -22, 0), &"Head": Vector3(0, 40, 0),
		&"ShoulderR": Vector3(118, 30, 70), &"ElbowR": Vector3(70, 0, 0), &"HandR": Vector3(20, 0, 0),
		&"ShoulderL": Vector3(40, 0, -30), &"ElbowL": Vector3(50, 0, 0),
		&"ThighR": Vector3(-12, 0, 6), &"KneeR": Vector3(-16, 0, 0), &"ThighL": Vector3(18, 0, -4), &"KneeL": Vector3(-14, 0, 0),
		&"HipsPos": Vector3(0, -0.06, 0),
	},
	&"l1_strike": {
		&"Spine": Vector3(-14, 22, 0), &"Chest": Vector3(-8, 16, 0), &"Head": Vector3(10, -26, 0),
		&"ShoulderR": Vector3(84, -10, -12), &"ElbowR": Vector3(14, 0, 0), &"HandR": Vector3(-52, 0, 0),
		&"ShoulderL": Vector3(20, 0, -40), &"ElbowL": Vector3(30, 0, 0),
		&"ThighR": Vector3(-26, 0, 6), &"KneeR": Vector3(-10, 0, 0), &"ThighL": Vector3(34, 0, -4), &"KneeL": Vector3(-30, 0, 0),
		&"HipsPos": Vector3(0, -0.1, -0.08),
	},
	&"l1_follow": {
		&"Spine": Vector3(-18, 42, 0), &"Chest": Vector3(-8, 24, 0), &"Head": Vector3(10, -46, 0),
		&"ShoulderR": Vector3(52, -30, -48), &"ElbowR": Vector3(16, 0, 0), &"HandR": Vector3(-62, 0, 0),
		&"ShoulderL": Vector3(10, 0, -46), &"ElbowL": Vector3(24, 0, 0),
		&"ThighR": Vector3(-28, 0, 6), &"KneeR": Vector3(-12, 0, 0), &"ThighL": Vector3(36, 0, -4), &"KneeL": Vector3(-34, 0, 0),
		&"HipsPos": Vector3(0, -0.12, -0.1),
	},
	# --- light combo 2: rising backhand, low left -> high right
	&"l2_windup": {
		&"Spine": Vector3(-14, 40, 0), &"Chest": Vector3(-6, 22, 0), &"Head": Vector3(8, -44, 0),
		&"ShoulderR": Vector3(40, -30, -50), &"ElbowR": Vector3(30, 0, 0), &"HandR": Vector3(-80, 0, 0),
		&"ShoulderL": Vector3(10, 0, -40), &"ElbowL": Vector3(24, 0, 0),
		&"ThighR": Vector3(-24, 0, 6), &"KneeR": Vector3(-12, 0, 0), &"ThighL": Vector3(30, 0, -4), &"KneeL": Vector3(-30, 0, 0),
		&"HipsPos": Vector3(0, -0.12, -0.06),
	},
	&"l2_strike": {
		&"Spine": Vector3(-8, -24, 0), &"Chest": Vector3(-4, -14, 0), &"Head": Vector3(4, 30, 0),
		&"ShoulderR": Vector3(96, 0, 40), &"ElbowR": Vector3(10, 0, 0), &"HandR": Vector3(-42, 0, 0),
		&"ShoulderL": Vector3(30, 0, -20), &"ElbowL": Vector3(40, 0, 0),
		&"ThighR": Vector3(30, 0, 4), &"KneeR": Vector3(-28, 0, 0), &"ThighL": Vector3(-20, 0, -4), &"KneeL": Vector3(-12, 0, 0),
		&"HipsPos": Vector3(0, -0.1, -0.1),
	},
	&"l2_follow": {
		&"Spine": Vector3(-2, -40, 0), &"Chest": Vector3(0, -20, 0), &"Head": Vector3(0, 46, 0),
		&"ShoulderR": Vector3(126, 20, 66), &"ElbowR": Vector3(30, 0, 0), &"HandR": Vector3(20, 0, 0),
		&"ShoulderL": Vector3(30, 0, -26), &"ElbowL": Vector3(44, 0, 0),
		&"ThighR": Vector3(30, 0, 4), &"KneeR": Vector3(-30, 0, 0), &"ThighL": Vector3(-22, 0, -4), &"KneeL": Vector3(-12, 0, 0),
		&"HipsPos": Vector3(0, -0.1, -0.12),
	},
	# --- thrust (light 3 / critical)
	&"thrust_windup": {
		&"Spine": Vector3(2, -30, 0), &"Chest": Vector3(0, -14, 0), &"Head": Vector3(0, 36, 0),
		&"ShoulderR": Vector3(-20, -10, 24), &"ElbowR": Vector3(100, 0, 0), &"HandR": Vector3(-40, 0, 0),
		&"ShoulderL": Vector3(60, 0, -20), &"ElbowL": Vector3(30, 0, 0),
		&"ThighR": Vector3(-18, 0, 6), &"KneeR": Vector3(-26, 0, 0), &"ThighL": Vector3(22, 0, -4), &"KneeL": Vector3(-26, 0, 0),
		&"HipsPos": Vector3(0, -0.12, 0.05),
	},
	&"thrust_strike": {
		&"Spine": Vector3(-20, 12, 0), &"Chest": Vector3(-8, 6, 0), &"Head": Vector3(14, -14, 0),
		&"ShoulderR": Vector3(92, 6, 4), &"ElbowR": Vector3(4, 0, 0), &"HandR": Vector3(-50, 0, 0),
		&"ShoulderL": Vector3(-10, 0, -30), &"ElbowL": Vector3(20, 0, 0),
		&"ThighR": Vector3(-34, 0, 6), &"KneeR": Vector3(-6, 0, 0), &"ThighL": Vector3(50, 0, -4), &"KneeL": Vector3(-44, 0, 0),
		&"HipsPos": Vector3(0, -0.18, -0.2),
	},
	&"thrust_follow": {
		&"Spine": Vector3(-22, 10, 0), &"Chest": Vector3(-8, 4, 0),
		&"ShoulderR": Vector3(88, 6, 2), &"ElbowR": Vector3(10, 0, 0), &"HandR": Vector3(-50, 0, 0),
		&"ShoulderL": Vector3(-10, 0, -30), &"ElbowL": Vector3(20, 0, 0),
		&"ThighR": Vector3(-34, 0, 6), &"KneeR": Vector3(-6, 0, 0), &"ThighL": Vector3(50, 0, -4), &"KneeL": Vector3(-44, 0, 0),
		&"HipsPos": Vector3(0, -0.18, -0.2),
	},
	# --- heavy: two-handed overhead cleave
	&"heavy_windup": {
		&"Spine": Vector3(14, -10, 0), &"Chest": Vector3(10, -6, 0), &"Head": Vector3(-6, 10, 0),
		&"ShoulderR": Vector3(172, 0, 10), &"ElbowR": Vector3(70, 0, 0), &"HandR": Vector3(10, 0, 0),
		&"ShoulderL": Vector3(166, 0, -24), &"ElbowL": Vector3(78, 0, 0),
		&"ThighR": Vector3(-16, 0, 6), &"KneeR": Vector3(-14, 0, 0), &"ThighL": Vector3(26, 0, -4), &"KneeL": Vector3(-16, 0, 0),
		&"HipsPos": Vector3(0, -0.05, 0.04),
	},
	&"heavy_strike": {
		&"Spine": Vector3(-30, 0, 0), &"Chest": Vector3(-14, 0, 0), &"Head": Vector3(20, 0, 0),
		&"ShoulderR": Vector3(76, 0, -8), &"ElbowR": Vector3(6, 0, 0), &"HandR": Vector3(-40, 0, 0),
		&"ShoulderL": Vector3(70, 0, 18), &"ElbowL": Vector3(10, 0, 0),
		&"ThighR": Vector3(-30, 0, 6), &"KneeR": Vector3(-14, 0, 0), &"ThighL": Vector3(48, 0, -4), &"KneeL": Vector3(-48, 0, 0),
		&"HipsPos": Vector3(0, -0.2, -0.15),
	},
	&"heavy_follow": {
		&"Spine": Vector3(-38, 0, 0), &"Chest": Vector3(-14, 0, 0), &"Head": Vector3(24, 0, 0),
		&"ShoulderR": Vector3(36, 0, -6), &"ElbowR": Vector3(6, 0, 0), &"HandR": Vector3(-60, 0, 0),
		&"ShoulderL": Vector3(34, 0, 16), &"ElbowL": Vector3(10, 0, 0),
		&"ThighR": Vector3(-30, 0, 6), &"KneeR": Vector3(-14, 0, 0), &"ThighL": Vector3(50, 0, -4), &"KneeL": Vector3(-52, 0, 0),
		&"HipsPos": Vector3(0, -0.24, -0.15),
	},
	# --- wide horizontal sweep (boss / greatweapons), right -> left at chest height
	&"sweep_windup": {
		&"Spine": Vector3(-6, -55, 0), &"Chest": Vector3(-4, -30, 0), &"Head": Vector3(6, 60, 0),
		&"ShoulderR": Vector3(80, 50, 60), &"ElbowR": Vector3(20, 0, 0), &"HandR": Vector3(20, 0, 0),
		&"ShoulderL": Vector3(80, 30, 20), &"ElbowL": Vector3(40, 0, 0),
		&"ThighR": Vector3(-20, 0, 12), &"KneeR": Vector3(-24, 0, 0), &"ThighL": Vector3(24, 0, -10), &"KneeL": Vector3(-24, 0, 0),
		&"HipsPos": Vector3(0, -0.14, 0),
	},
	&"sweep_strike": {
		&"Spine": Vector3(-8, 10, 0), &"Chest": Vector3(-4, 8, 0), &"Head": Vector3(6, -10, 0),
		&"ShoulderR": Vector3(84, 0, 0), &"ElbowR": Vector3(4, 0, 0), &"HandR": Vector3(36, 0, 0),
		&"ShoulderL": Vector3(84, 0, 20), &"ElbowL": Vector3(14, 0, 0),
		&"ThighR": Vector3(-22, 0, 12), &"KneeR": Vector3(-22, 0, 0), &"ThighL": Vector3(26, 0, -10), &"KneeL": Vector3(-26, 0, 0),
		&"HipsPos": Vector3(0, -0.16, -0.05),
	},
	&"sweep_follow": {
		&"Spine": Vector3(-8, 60, 0), &"Chest": Vector3(-4, 30, 0), &"Head": Vector3(6, -60, 0),
		&"ShoulderR": Vector3(76, -50, -40), &"ElbowR": Vector3(10, 0, 0), &"HandR": Vector3(30, 0, 0),
		&"ShoulderL": Vector3(70, -30, -10), &"ElbowL": Vector3(20, 0, 0),
		&"ThighR": Vector3(-22, 0, 12), &"KneeR": Vector3(-22, 0, 0), &"ThighL": Vector3(26, 0, -10), &"KneeL": Vector3(-26, 0, 0),
		&"HipsPos": Vector3(0, -0.16, -0.05),
	},
	# --- leap slam windup (crouch) uses heavy_strike / heavy_follow afterwards
	&"crouch_windup": {
		&"Spine": Vector3(-30, 0, 0), &"Chest": Vector3(-10, 0, 0), &"Head": Vector3(30, 0, 0),
		&"ShoulderR": Vector3(150, 0, 20), &"ElbowR": Vector3(60, 0, 0),
		&"ShoulderL": Vector3(146, 0, -30), &"ElbowL": Vector3(66, 0, 0),
		&"ThighR": Vector3(70, 0, 8), &"KneeR": Vector3(-110, 0, 0), &"FootR": Vector3(30, 0, 0),
		&"ThighL": Vector3(70, 0, -8), &"KneeL": Vector3(-110, 0, 0), &"FootL": Vector3(30, 0, 0),
		&"HipsPos": Vector3(0, -0.42, 0.1),
	},
	&"airborne": {
		&"Spine": Vector3(10, 0, 0), &"Chest": Vector3(10, 0, 0), &"Head": Vector3(-10, 0, 0),
		&"ShoulderR": Vector3(176, 0, 10), &"ElbowR": Vector3(60, 0, 0),
		&"ShoulderL": Vector3(170, 0, -20), &"ElbowL": Vector3(66, 0, 0),
		&"ThighR": Vector3(40, 0, 8), &"KneeR": Vector3(-70, 0, 0), &"ThighL": Vector3(10, 0, -8), &"KneeL": Vector3(-50, 0, 0),
		&"HipsPos": Vector3(0, 0.0, 0),
	},
	&"roar": {
		&"Spine": Vector3(18, 0, 0), &"Chest": Vector3(14, 0, 0), &"Neck": Vector3(10, 0, 0), &"Head": Vector3(-30, 0, 0),
		&"ShoulderR": Vector3(40, 0, 80), &"ElbowR": Vector3(30, 0, 0),
		&"ShoulderL": Vector3(40, 0, -80), &"ElbowL": Vector3(30, 0, 0),
		&"ThighR": Vector3(-10, 0, 18), &"KneeR": Vector3(-20, 0, 0), &"ThighL": Vector3(-10, 0, -18), &"KneeL": Vector3(-20, 0, 0),
		&"HipsPos": Vector3(0, -0.1, 0),
	},
	&"charge_hold": {
		&"Spine": Vector3(16, -14, 0), &"Chest": Vector3(12, -6, 0), &"Head": Vector3(-8, 14, 0),
		&"ShoulderR": Vector3(178, 0, 12), &"ElbowR": Vector3(76, 0, 0), &"HandR": Vector3(16, 0, 0),
		&"ShoulderL": Vector3(170, 0, -24), &"ElbowL": Vector3(82, 0, 0),
		&"ThighR": Vector3(-18, 0, 6), &"KneeR": Vector3(-24, 0, 0), &"ThighL": Vector3(30, 0, -4), &"KneeL": Vector3(-26, 0, 0),
		&"HipsPos": Vector3(0, -0.1, 0.06),
	},
	&"hit": {
		&"Spine": Vector3(22, 14, 0), &"Chest": Vector3(12, 6, 0), &"Head": Vector3(-20, 0, 10),
		&"ShoulderR": Vector3(10, 0, 40), &"ElbowR": Vector3(40, 0, 0),
		&"ShoulderL": Vector3(20, 0, -40), &"ElbowL": Vector3(30, 0, 0),
		&"ThighR": Vector3(-24, 0, 6), &"KneeR": Vector3(-18, 0, 0), &"ThighL": Vector3(10, 0, -4), &"KneeL": Vector3(-20, 0, 0),
		&"HipsPos": Vector3(0, -0.1, 0.12),
	},
	&"stagger": {
		&"Spine": Vector3(30, -20, 0), &"Chest": Vector3(18, -10, 0), &"Head": Vector3(-30, 0, -14),
		&"ShoulderR": Vector3(-10, 0, 60), &"ElbowR": Vector3(20, 0, 0), &"HandR": Vector3(-30, 0, 0),
		&"ShoulderL": Vector3(-10, 0, -50), &"ElbowL": Vector3(20, 0, 0),
		&"ThighR": Vector3(-36, 0, 10), &"KneeR": Vector3(-30, 0, 0), &"ThighL": Vector3(16, 0, -10), &"KneeL": Vector3(-36, 0, 0),
		&"HipsPos": Vector3(0, -0.18, 0.2),
	},
	&"drink": {
		&"Spine": Vector3(8, 0, 0), &"Head": Vector3(-22, 0, 0),
		&"ShoulderR": Vector3(20, 0, 14), &"ElbowR": Vector3(40, 0, 0), &"HandR": Vector3(-20, 0, 0),
		&"ShoulderL": Vector3(112, 30, -10), &"ElbowL": Vector3(118, 0, 0),
		&"ThighR": Vector3(-6, 0, 4), &"KneeR": Vector3(-12, 0, 0), &"ThighL": Vector3(14, 0, -4), &"KneeL": Vector3(-10, 0, 0),
		&"HipsPos": Vector3(0, -0.04, 0),
	},
	&"kneel": {
		&"Spine": Vector3(-14, 0, 0), &"Head": Vector3(26, 0, 0),
		&"ShoulderR": Vector3(60, -20, 0), &"ElbowR": Vector3(50, 0, 0), &"HandR": Vector3(-60, 0, 0),
		&"ShoulderL": Vector3(56, 20, 0), &"ElbowL": Vector3(56, 0, 0),
		&"ThighR": Vector3(90, 0, 6), &"KneeR": Vector3(-90, 0, 0), &"FootR": Vector3(0, 0, 0),
		&"ThighL": Vector3(-6, 0, -6), &"KneeL": Vector3(-96, 0, 0), &"FootL": Vector3(60, 0, 0),
		&"HipsPos": Vector3(0, -0.44, 0.1),
	},
	&"death_fall": {
		&"Hips": Vector3(80, 0, 10), &"Spine": Vector3(6, 0, 0), &"Head": Vector3(10, 30, 0),
		&"ShoulderR": Vector3(20, 0, 70), &"ElbowR": Vector3(20, 0, 0),
		&"ShoulderL": Vector3(10, 0, -60), &"ElbowL": Vector3(30, 0, 0),
		&"ThighR": Vector3(-60, 0, 14), &"KneeR": Vector3(-30, 0, 0), &"ThighL": Vector3(-70, 0, -8), &"KneeL": Vector3(-10, 0, 0),
		&"HipsPos": Vector3(0, -0.78, 0.55),
	},
	&"fall": {
		&"Spine": Vector3(6, 0, 0), &"Head": Vector3(-6, 0, 0),
		&"ShoulderR": Vector3(30, 0, 50), &"ElbowR": Vector3(40, 0, 0),
		&"ShoulderL": Vector3(30, 0, -50), &"ElbowL": Vector3(40, 0, 0),
		&"ThighR": Vector3(30, 0, 6), &"KneeR": Vector3(-50, 0, 0), &"ThighL": Vector3(-10, 0, -6), &"KneeL": Vector3(-30, 0, 0),
	},
	&"land": {
		&"Spine": Vector3(-24, 0, 0), &"Head": Vector3(18, 0, 0),
		&"ShoulderR": Vector3(30, 0, 30), &"ElbowR": Vector3(40, 0, 0),
		&"ShoulderL": Vector3(30, 0, -30), &"ElbowL": Vector3(40, 0, 0),
		&"ThighR": Vector3(60, 0, 8), &"KneeR": Vector3(-90, 0, 0), &"FootR": Vector3(30, 0, 0),
		&"ThighL": Vector3(60, 0, -8), &"KneeL": Vector3(-90, 0, 0), &"FootL": Vector3(30, 0, 0),
		&"HipsPos": Vector3(0, -0.32, 0.06),
	},
	&"tuck": {
		&"Spine": Vector3(-50, 0, 0), &"Chest": Vector3(-30, 0, 0), &"Head": Vector3(40, 0, 0),
		&"ShoulderR": Vector3(70, 0, 10), &"ElbowR": Vector3(100, 0, 0),
		&"ShoulderL": Vector3(70, 0, -10), &"ElbowL": Vector3(100, 0, 0),
		&"ThighR": Vector3(110, 0, 6), &"KneeR": Vector3(-130, 0, 0), &"ThighL": Vector3(110, 0, -6), &"KneeL": Vector3(-130, 0, 0),
	},
}


static func get_pose(pose_name: StringName) -> Dictionary:
	if POSES.has(pose_name):
		return POSES[pose_name]
	push_warning("RigPoses: unknown pose '%s'" % pose_name)
	return {}


## Linear blend of two poses (joint-wise), used to author in-between keys.
static func mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	var keys := a.keys()
	for k in b.keys():
		if not keys.has(k):
			keys.append(k)
	for k in keys:
		out[k] = (a.get(k, Vector3.ZERO) as Vector3).lerp(b.get(k, Vector3.ZERO) as Vector3, t)
	return out


## Swap left/right joints (mirror across the character's YZ plane).
static func mirrored(p: Dictionary) -> Dictionary:
	var out := {}
	for k: StringName in p:
		var v: Vector3 = p[k]
		var nk := k
		var s := String(k)
		if s.ends_with("R"):
			nk = StringName(s.left(-1) + "L")
		elif s.ends_with("L"):
			nk = StringName(s.left(-1) + "R")
		if k == &"HipsPos":
			out[k] = Vector3(-v.x, v.y, v.z)
		else:
			out[nk] = Vector3(v.x, -v.y, -v.z)
	return out
