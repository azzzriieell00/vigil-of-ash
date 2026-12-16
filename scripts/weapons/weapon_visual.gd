class_name WeaponVisual
extends RefCounted
## Builds weapon meshes. Convention: grip at the origin, blade extends along -Z.
## These are deliberate temporary assets built from primitives (see ASSET_CREDITS.md).


static func build(style: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = "WeaponModel"
	match style:
		&"longsword":
			_sword(root, 0.95, 0.052, MaterialLib.armor("steel", Color(0.86, 0.86, 0.9), -0.1), MaterialLib.armor("blackened_bronze", Color(0.9, 0.75, 0.5)))
		&"rusted_sword":
			_sword(root, 0.8, 0.06, MaterialLib.armor("blackened_bronze", Color(0.55, 0.42, 0.32), 0.2), MaterialLib.armor("steel", Color(0.3, 0.28, 0.26)))
		&"greatsword":
			_sword(root, 1.35, 0.085, MaterialLib.armor("steel", Color(0.7, 0.7, 0.74), 0.05), MaterialLib.armor("steel", Color(0.35, 0.33, 0.32)))
		&"dagger":
			_sword(root, 0.34, 0.04, MaterialLib.armor("steel", Color(0.9, 0.9, 0.92), -0.15), MaterialLib.armor("blackened_bronze", Color(0.7, 0.5, 0.3)))
		&"clapper":
			_clapper(root)
		_:
			_sword(root, 0.9, 0.05, MaterialLib.armor("steel", Color.WHITE), MaterialLib.armor("steel", Color.GRAY))
	return root


static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _sword(root: Node3D, length: float, width: float, blade_mat: Material, hilt_mat: Material) -> void:
	var leather := MaterialLib.textured("old_wood", Color(0.25, 0.16, 0.1), 4.0, 0.0, false)
	var blade := BoxMesh.new()
	blade.size = Vector3(width, 0.011, length)
	_part(root, blade, blade_mat, Vector3(0, 0, -0.14 - length * 0.5))
	# fuller (central groove) and edge bevel read as darker / brighter strips
	var fuller := BoxMesh.new()
	fuller.size = Vector3(width * 0.22, 0.013, length * 0.7)
	# the fuller doubles as a rune channel: dark at rest, it fills with ember light when the blade is used
	var rune := StandardMaterial3D.new()
	rune.albedo_color = Color(0.12, 0.1, 0.09)
	rune.metallic = 0.9
	rune.roughness = 0.35
	rune.emission_enabled = true
	rune.emission = Color(1.0, 0.42, 0.1)
	rune.emission_energy_multiplier = 0.0
	_part(root, fuller, rune, Vector3(0, 0, -0.14 - length * 0.4))
	root.set_meta(&"rune_material", rune)
	var light := OmniLight3D.new()
	light.name = "BladeLight"
	light.light_color = Color(1.0, 0.5, 0.18)
	light.light_energy = 0.0
	light.omni_range = 3.5
	light.shadow_enabled = false
	light.position = Vector3(0, 0, -0.14 - length * 0.5)
	root.add_child(light)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = width * 0.7
	tip.height = width * 2.4
	tip.radial_segments = 4
	_part(root, tip, blade_mat, Vector3(0, 0, -0.14 - length - width * 1.2), Vector3(-90, 45, 0), Vector3(1, 1, 0.16))
	var guard := BoxMesh.new()
	guard.size = Vector3(width * 4.6, 0.035, 0.04)
	_part(root, guard, hilt_mat, Vector3(0, 0, -0.12))
	for s in [-1.0, 1.0]:
		var end := SphereMesh.new()
		end.radius = 0.026
		end.height = 0.052
		_part(root, end, hilt_mat, Vector3(s * width * 2.3, 0, -0.12))
	var grip := CylinderMesh.new()
	grip.top_radius = 0.017
	grip.bottom_radius = 0.019
	grip.height = 0.2
	_part(root, grip, leather, Vector3(0, 0, -0.01), Vector3(90, 0, 0))
	var pommel := SphereMesh.new()
	pommel.radius = 0.035
	pommel.height = 0.06
	_part(root, pommel, hilt_mat, Vector3(0, 0, 0.11))


static func _clapper(root: Node3D) -> void:
	var bronze := MaterialLib.armor("blackened_bronze", Color(0.62, 0.5, 0.36), 0.05)
	var iron := MaterialLib.armor("steel", Color(0.28, 0.26, 0.25), 0.15)
	var haft := CylinderMesh.new()
	haft.top_radius = 0.035
	haft.bottom_radius = 0.042
	haft.height = 1.55
	_part(root, haft, iron, Vector3(0, 0, -0.6), Vector3(90, 0, 0))
	for z in [0.12, -0.35, -0.95]:
		var band := CylinderMesh.new()
		band.top_radius = 0.05
		band.bottom_radius = 0.05
		band.height = 0.05
		_part(root, band, bronze, Vector3(0, 0, z), Vector3(90, 0, 0))
	# the clapper head: a pear-shaped bell tongue with a ring of studs
	var head := SphereMesh.new()
	head.radius = 0.19
	head.height = 0.5
	_part(root, head, bronze, Vector3(0, 0, -1.55), Vector3(90, 0, 0))
	var neck := CylinderMesh.new()
	neck.top_radius = 0.07
	neck.bottom_radius = 0.15
	neck.height = 0.25
	_part(root, neck, bronze, Vector3(0, 0, -1.32), Vector3(-90, 0, 0))
	for i in 8:
		var ang := TAU * i / 8.0
		var stud := CylinderMesh.new()
		stud.top_radius = 0.0
		stud.bottom_radius = 0.035
		stud.height = 0.1
		_part(root, stud, iron, Vector3(cos(ang) * 0.19, sin(ang) * 0.19, -1.58), Vector3(0, 0, rad_to_deg(ang) - 90))
	var pommel := SphereMesh.new()
	pommel.radius = 0.06
	pommel.height = 0.12
	_part(root, pommel, bronze, Vector3(0, 0, 0.2))
