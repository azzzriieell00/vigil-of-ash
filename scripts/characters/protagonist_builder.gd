class_name ProtagonistBuilder
extends RefCounted
## The Last Keeper's signature armour, "the Ashen Vigil": blackened steel with gold-inlaid
## filigree and a band of runes that glows ember-orange (the inscriptions are the keeper's
## oaths, still burning). Silhouette: layered spiked pauldrons, a pointed visor with ember eyes
## and swept horns, a high cowl, a long royal cloak.
##
## Parts are tagged with appearance slots so equipment can swap looks at runtime:
##   set_ashen | set_vigil  (body sets)    helm_visor | helm_greathelm | hood  (head)    cloak
## TEMPORARY ASSET: assembled from primitives (see documentation/ASSET_PIPELINE.md). There is
## no face, skin or hair model: with the helm removed the keeper wears a cowl over a shadowed face.

static var _engraved: StandardMaterial3D


static func engraved() -> StandardMaterial3D:
	if _engraved:
		return _engraved
	var m := StandardMaterial3D.new()
	var base := "res://assets/textures/engraved_blacksteel/"
	m.albedo_texture = load(base + "albedo.png")
	m.normal_enabled = true
	m.normal_texture = load(base + "normal.png")
	m.roughness_texture = load(base + "roughness.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	m.metallic_texture = load(base + "metallic.png")
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	m.metallic = 1.0
	m.roughness = 1.0
	m.emission_enabled = true
	m.emission_texture = load(base + "emission.png")
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY  # the rune mask selects where it glows
	m.emission = Color(1.0, 0.45, 0.12)
	m.emission_energy_multiplier = 0.35
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 2.2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_engraved = m
	return m


static func build(rig: KnightRig) -> void:
	# per-character copy so this keeper's inscriptions can glow independently
	var steel := engraved().duplicate() as StandardMaterial3D
	rig.inscription_mat = steel
	var gold := MaterialLib.armor("blackened_bronze", Color(1.0, 0.78, 0.42), -0.25)
	var leather := MaterialLib.textured("old_wood", Color(0.18, 0.12, 0.08), 6.0, 0.0, false, -0.1)
	var mail := MaterialLib.textured("steel", Color(0.16, 0.16, 0.17), 9.0, 0.85, false, 0.1)
	var cloth := MaterialLib.cloth(Color(0.07, 0.065, 0.07))
	var eye := MaterialLib.emissive(Color(1.0, 0.42, 0.08), 7.0)
	rig.current_slot = &"set_ashen"
	# ---------------------------------------------------------------- torso and hips
	rig._p(&"Hips", KnightRig._box(Vector3(0.32, 0.15, 0.22)), mail, Vector3.ZERO)
	rig._p(&"Hips", KnightRig._cyl(0.21, 0.21, 0.06), leather, Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	rig._p(&"Hips", KnightRig._box(Vector3(0.08, 0.07, 0.03)), gold, Vector3(0, 0.06, -0.17))
	for i in 3:  # layered tassets, front and sides
		var y := -0.04 - i * 0.075
		var r := 0.215 + i * 0.02
		rig._p(&"Hips", KnightRig._cyl(r, r + 0.03, 0.09), steel, Vector3(0, y, -0.01), Vector3(-6, 0, 0), Vector3(1, 1, 0.82))
	rig._p(&"Spine", KnightRig._cyl(0.17, 0.165, 0.22), mail, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	rig._p(&"Chest", KnightRig._sph(0.23), steel, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.0, 1.08, 0.75))
	# overlapping upper plate with a V ridge at the sternum
	rig._p(&"Chest", KnightRig._sph(0.2, true), steel, Vector3(0, 0.15, -0.035), Vector3(-80, 0, 0), Vector3(1.1, 0.55, 0.7))
	for sx in [-1.0, 1.0]:
		rig._p(&"Chest", KnightRig._box(Vector3(0.025, 0.2, 0.025)), gold, Vector3(sx * 0.05, 0.1, -0.175), Vector3(-8, 0, sx * 24))
	rig._p(&"Chest", KnightRig._cyl(0.2, 0.17, 0.09), steel, Vector3(0, -0.04, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	# baldric: leather strap across the chest with gold studs
	rig._p(&"Chest", KnightRig._box(Vector3(0.06, 0.62, 0.02)), leather, Vector3(0.02, 0.06, -0.178), Vector3(0, 0, 38))
	for k in 4:
		rig._p(&"Chest", KnightRig._sph(0.012), gold, Vector3(-0.12 + k * 0.08, -0.06 + k * 0.065, -0.19))
	# high gorget and cowl
	rig._p(&"Chest", KnightRig._cyl(0.12, 0.17, 0.12), steel, Vector3(0, 0.27, 0), Vector3.ZERO, Vector3(1, 1, 0.92))
	var cowl := TorusMesh.new()
	cowl.inner_radius = 0.075
	cowl.outer_radius = 0.145
	rig._p(&"Chest", cowl, MaterialLib.cloth(Color(0.035, 0.03, 0.03)), Vector3(0, 0.31, 0.03), Vector3(-10, 0, 0), Vector3(1, 1.25, 1))
	# ---------------------------------------------------------------- spiked layered pauldrons
	for side in [&"R", &"L"]:
		var sx := 1.0 if side == &"R" else -1.0
		var sh := StringName("Shoulder" + side)
		for layer in 3:
			var r := 0.16 - layer * 0.02
			rig._p(sh, KnightRig._sph(r, true), steel, Vector3(sx * (0.045 + layer * 0.012), -layer * 0.06, 0), Vector3(0, 0, -sx * (24 + layer * 10)), Vector3(1.2, 0.9, 1.12))
			rig._p(sh, TorusMesh.new(), gold, Vector3(sx * (0.045 + layer * 0.012), -layer * 0.06 - 0.005, 0), Vector3(0, 0, -sx * (24 + layer * 10)), Vector3(r * 1.15, r * 0.4, r * 1.1))
		for k in 3:  # swept-back spikes
			var spike := KnightRig._cyl(0.0, 0.03 - k * 0.005, 0.2 - k * 0.04, 8)
			rig._p(sh, spike, steel, Vector3(sx * (0.06 + k * 0.035), 0.1 - k * 0.02, 0.05 - k * 0.04), Vector3(-35 - k * 8, 0, -sx * (25 + k * 12)))
		rig._p(sh, KnightRig._cyl(0.058, 0.052, 0.3), mail, Vector3(0, -0.15, 0))
		var el := StringName("Elbow" + side)
		rig._p(el, KnightRig._sph(0.066), steel, Vector3(0, 0, 0.012))
		rig._p(el, KnightRig._cyl(0.0, 0.025, 0.12, 8), steel, Vector3(0, 0.0, 0.07), Vector3(-100, 0, 0))
		rig._p(el, KnightRig._cyl(0.075, 0.05, 0.25), steel, Vector3(0, -0.135, 0))
		rig._p(el, TorusMesh.new(), gold, Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(0.075, 0.05, 0.075))
		var ha := StringName("Hand" + side)
		rig._p(ha, KnightRig._box(Vector3(0.088, 0.11, 0.1)), steel, Vector3(0, -0.045, 0))
		rig._p(ha, KnightRig._box(Vector3(0.09, 0.03, 0.105)), gold, Vector3(0, -0.075, -0.005))
		var th := StringName("Thigh" + side)
		rig._p(th, KnightRig._cyl(0.094, 0.075, 0.42), steel, Vector3(0, -0.2, 0), Vector3.ZERO, Vector3(1, 1, 1.05))
		var kn := StringName("Knee" + side)
		rig._p(kn, KnightRig._sph(0.074), steel, Vector3(0, 0, -0.03), Vector3.ZERO, Vector3(1, 1, 0.9))
		rig._p(kn, KnightRig._cyl(0.0, 0.03, 0.12, 8), steel, Vector3(0, 0.02, -0.1), Vector3(-80, 0, 0))
		rig._p(kn, KnightRig._cyl(0.072, 0.054, 0.4), steel, Vector3(0, -0.21, 0))
		var ft := StringName("Foot" + side)
		rig._p(ft, KnightRig._box(Vector3(0.105, 0.08, 0.22)), steel, Vector3(0, -0.015, -0.04))
		rig._p(ft, KnightRig._cyl(0.0, 0.05, 0.12, 4), steel, Vector3(0, -0.02, -0.2), Vector3(-90, 45, 0), Vector3(1, 1, 0.6))
	# ---------------------------------------------------------------- the visor helm (primary)
	rig.current_slot = &"helm_visor"
	rig._p(&"Head", KnightRig._sph(0.135), steel, Vector3(0, 0.13, 0.01), Vector3.ZERO, Vector3(0.95, 1.22, 1.08))
	# the visor plate narrows into a point over the chin
	rig._p(&"Head", KnightRig._cyl(0.13, 0.0, 0.26, 24), steel, Vector3(0, 0.06, -0.05), Vector3(-12, 0, 0), Vector3(1, 1, 0.7))
	rig._p(&"Head", KnightRig._box(Vector3(0.016, 0.32, 0.03)), gold, Vector3(0, 0.15, -0.123), Vector3(-6, 0, 0))
	rig._p(&"Head", KnightRig._box(Vector3(0.016, 0.03, 0.3)), gold, Vector3(0, 0.29, 0.01))
	for sx in [-1.0, 1.0]:
		rig._p(&"Head", KnightRig._box(Vector3(0.05, 0.011, 0.02)), eye, Vector3(sx * 0.038, 0.15, -0.128), Vector3(0, 0, sx * -14))
		var horn := KnightRig._cyl(0.0, 0.022, 0.26, 8)
		rig._p(&"Head", horn, gold, Vector3(sx * 0.1, 0.26, 0.06), Vector3(55, 0, sx * -22))
		rig._p(&"Head", KnightRig._cyl(0.0, 0.03, 0.1, 6), steel, Vector3(sx * 0.12, 0.16, 0.02), Vector3(70, 0, sx * -70))
	# ---------------------------------------------------------------- alternative heads
	rig.current_slot = &"hood"
	rig._p(&"Head", KnightRig._sph(0.12), MaterialLib.flat(Color(0.015, 0.012, 0.01), 1.0), Vector3(0, 0.1, 0))
	rig._p(&"Head", KnightRig._sph(0.16, false, 0.36), cloth, Vector3(0, 0.12, 0.035), Vector3(-12, 0, 0), Vector3(1, 1, 1.05))
	rig._p(&"Head", KnightRig._cyl(0.0, 0.08, 0.18), cloth, Vector3(0, 0.28, 0.12), Vector3(-50, 0, 0))
	rig._p(&"Head", KnightRig._box(Vector3(0.24, 0.24, 0.04)), MaterialLib.flat(Color(0.005, 0.004, 0.004), 1.0), Vector3(0, 0.08, -0.13), Vector3.ZERO, Vector3(0.55, 0.62, 1))
	for sx in [-1.0, 1.0]:
		rig._p(&"Head", KnightRig._sph(0.011), MaterialLib.emissive(Color(1.0, 0.42, 0.08), 4.0), Vector3(sx * 0.036, 0.1, -0.15))
	rig.current_slot = &""
	# ---------------------------------------------------------------- long royal cloak (3 spring segments) and tabard
	rig.current_slot = &"cloak"
	var cloak_col := Color(0.055, 0.03, 0.035)
	var cloak := MaterialLib.cloth_sway(cloak_col, 0.6)
	var anchor := rig.joints[&"Chest"] as Node3D
	var radii := [0.25, 0.31, 0.37, 0.43]
	var parent := anchor
	var pos := Vector3(0, 0.27, 0.0)
	for i in 3:
		var seg := SecondaryMotion.new()
		seg.name = "CloakSeg%d" % i
		seg.model = rig.get_parent() as Node3D
		seg.stiffness = 40.0 - i * 9.0
		seg.damping = 7.5 - i * 1.2
		seg.drag = 0.14 + i * 0.05
		seg.rest = Vector3(deg_to_rad(8.0 if i == 0 else 4.0), 0, 0)
		seg.position = pos
		parent.add_child(seg)
		var panel := MeshInstance3D.new()
		panel.mesh = KnightRig.curved_panel(200.0 if i == 0 else 180.0, radii[i], radii[i + 1], 0.52, float(i) / 3.0, float(i + 1) / 3.0)
		panel.material_override = cloak
		seg.add_child(panel)
		rig.tag(panel)
		rig.cloak_segments.append(seg)
		parent = seg
		pos = Vector3(0, -0.47, 0)
	rig.current_slot = &"set_ashen"
	var tabard := MaterialLib.cloth_sway(Color(0.1, 0.03, 0.03), 0.5)
	for fb in [-1.0, 1.0]:
		var t := SecondaryMotion.new()
		t.model = rig.get_parent() as Node3D
		t.stiffness = 55.0
		t.drag = 0.07 * fb
		t.position = Vector3(0, -0.12, 0.16 * fb)
		(rig.joints[&"Hips"] as Node3D).add_child(t)
		var panel := MeshInstance3D.new()
		panel.mesh = KnightRig._cloth_panel(0.24, 0.62)
		panel.material_override = tabard
		panel.position = Vector3(0, -0.3, 0)
		panel.rotation_degrees = Vector3(0, 0 if fb < 0 else 180, 0)
		t.add_child(panel)
		rig.tag(panel)
	rig.current_slot = &""
