class_name LevelBuilder
extends RefCounted
## Builds "The Stilled Belfry" vertical slice from modular, PBR-textured pieces.
##
##   Ashen Courtyard (start, lantern)  --gatehouse-->  Nave of the Stilled Bell
##        ^  shortcut gate (opens from corridor side)        |  east door
##        +------ Penitents' Corridor  <-------  Side Chapel <+
##   Nave north door -> stair ascent -> Ash Veil -> Belfry arena (boss)
##
## Collidable geometry is parented under the NavigationRegion3D so the navmesh
## bakes from it. Decorative props go elsewhere.

var world: Node3D
var nav_root: Node3D
var deco: Node3D
var rng := RandomNumberGenerator.new()
var info := {"lanterns": [], "enemies": [], "pickups": [], "inscriptions": [], "gates": [], "boss": {}, "zones": [], "breakables": []}

var m_wall: Material
var m_stone: Material
var m_floor: Material
var m_cobble: Material
var m_ground: Material
var m_wood: Material
var m_iron: Material
var m_bronze: Material
var m_bark: Material
var m_dark: Material


func build(w: Node3D, nav: Node3D) -> Dictionary:
	world = w
	nav_root = nav
	deco = Node3D.new()
	deco.name = "Props"
	world.add_child(deco)
	rng.seed = 7741
	m_wall = MaterialLib.weathered("castle_wall", Color(0.82, 0.8, 0.76), 0.45)
	m_stone = MaterialLib.weathered("cathedral_stone", Color(0.8, 0.77, 0.72), 0.3)
	m_floor = MaterialLib.weathered("flagstone", Color(0.85, 0.83, 0.8), 0.42, &"floor")
	m_cobble = MaterialLib.weathered("cobblestone", Color(0.8, 0.78, 0.74), 0.9, &"floor")
	m_ground = MaterialLib.weathered("ash_ground", Color(0.75, 0.73, 0.7), 0.2, &"floor")
	m_ground.set_meta(&"surface", &"earth")
	m_wood = MaterialLib.weathered("old_wood", Color(0.75, 0.7, 0.65), 0.6, &"wood")
	m_iron = MaterialLib.weathered("steel", Color(0.3, 0.28, 0.26), 1.2, &"metal")
	m_bronze = MaterialLib.textured("blackened_bronze", Color(0.7, 0.58, 0.45), 0.25, 0.85)
	m_bark = MaterialLib.textured("bark", Color(0.6, 0.55, 0.5), 0.8, 0.0, false)
	m_dark = MaterialLib.flat(Color(0.02, 0.02, 0.02), 1.0)
	_courtyard()
	_gatehouse()
	_nave()
	_chapel_and_corridor()
	_ascent_and_belfry()
	_kill_plane()
	return info


# ================================================================== primitives
func box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, collide := true, parent: Node3D = null) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = Layers.WORLD
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		sb.add_child(mi)
		sb.set_meta(&"surface", mat.get_meta(&"surface", &"stone") if mat else &"stone")
		(parent if parent else nav_root).add_child(sb)
		sb.position = pos
		sb.rotation_degrees = rot
		return sb
	(parent if parent else deco).add_child(mi)
	mi.position = pos
	mi.rotation_degrees = rot
	return mi


func invisible_wall(size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	world.add_child(sb)  # not under nav: walls should not become walkable tops
	sb.position = pos
	sb.rotation_degrees = rot


func cyl(top: float, bottom: float, h: float, pos: Vector3, mat: Material, collide := true, segs := 20, parent: Node3D = null) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(top, bottom)
		sh.height = h
		cs.shape = sh
		sb.add_child(cs)
		sb.add_child(mi)
		(parent if parent else nav_root).add_child(sb)
		sb.position = pos
		return sb
	(parent if parent else deco).add_child(mi)
	mi.position = pos
	return mi


## Straight wall between two XZ points with optional crenellations.
func wall(a: Vector2, b: Vector2, h: float, t: float, mat: Material, base_y := 0.0, crenels := false) -> void:
	var mid := (a + b) * 0.5
	var d := b - a
	var length := d.length()
	var yaw := rad_to_deg(atan2(-d.y, d.x))
	box(Vector3(length, h, t), Vector3(mid.x, base_y + h * 0.5, mid.y), mat, Vector3(0, yaw, 0))
	if crenels:
		var n := int(length / 1.6)
		for i in n:
			var k := (i + 0.5) / n
			var p := a.lerp(b, k)
			if i % 2 == 0:
				box(Vector3(0.9, 0.9, t + 0.1), Vector3(p.x, base_y + h + 0.45, p.y), mat, Vector3(0, yaw, 0), false)


func pillar(pos: Vector3, h: float, r: float, mat: Material, broken := false) -> void:
	cyl(r * 1.35, r * 1.5, 0.6, pos + Vector3(0, 0.3, 0), mat, true, 8)
	var shaft_h := h - 1.2
	cyl(r, r * 1.05, shaft_h, pos + Vector3(0, 0.6 + shaft_h * 0.5, 0), mat, true, 16)
	if not broken:
		box(Vector3(r * 2.8, 0.6, r * 2.8), pos + Vector3(0, h - 0.3, 0), mat, Vector3.ZERO, false)
		cyl(r * 1.35, r, 0.4, pos + Vector3(0, h - 0.8, 0), mat, false, 16)
	else:
		for i in 3:
			box(Vector3(0.5, 0.4, 0.4), pos + Vector3(rng.randf_range(-1.5, 1.5), 0.2, rng.randf_range(-1.5, 1.5)), mat,
				Vector3(rng.randf_range(0, 40), rng.randf_range(0, 90), rng.randf_range(0, 40)), false)


## Gothic equilateral (pointed) arch: two arcs of radius = span, each centred on the
## opposite springer, meeting at an apex 0.87 x span above the spring line.
func arch(a: Vector3, b: Vector3, spring_y: float, thickness: float, depth: float, mat: Material) -> void:
	var span := Vector2(b.x - a.x, b.z - a.z)
	var sl := span.length()
	var dir := Vector3(span.x, 0, span.y) / sl
	var yaw := atan2(-span.y, span.x)
	var segs := 6
	for side in 2:
		var center := b if side == 0 else a
		for i in segs:
			var t0 := PI / 3.0 * i / segs
			var t1 := PI / 3.0 * (i + 1) / segs
			var tm := (t0 + t1) * 0.5
			var ang := PI - tm if side == 0 else tm
			var p := Vector3(center.x, spring_y, center.z) + dir * cos(ang) * sl + Vector3.UP * sin(ang) * sl
			var seg_len := 2.0 * sl * sin((t1 - t0) * 0.5) + 0.04
			var tilt := rad_to_deg(ang) + 90.0
			box(Vector3(seg_len, thickness, depth), p, mat, Vector3(0, rad_to_deg(yaw), tilt), false)


## Rounded arch (kept for the Romanesque gatehouse vault, older than the cathedral).
func round_arch(a: Vector3, b: Vector3, spring_y: float, thickness: float, depth: float, mat: Material) -> void:
	var span := Vector2(b.x - a.x, b.z - a.z)
	var radius := span.length() * 0.5
	var center := (a + b) * 0.5
	var yaw := atan2(-span.y, span.x)
	var segs := 9
	for i in segs:
		var t0 := PI * i / segs
		var t1 := PI * (i + 1) / segs
		var tm := (t0 + t1) * 0.5
		var local := Vector3(cos(tm) * radius, sin(tm) * radius, 0)
		var p := center + Basis(Vector3.UP, yaw) * local
		p.y = spring_y + local.y
		var seg_len := 2.0 * radius * sin((t1 - t0) * 0.5) + 0.05
		box(Vector3(seg_len, thickness, depth), p, mat, Vector3(0, rad_to_deg(yaw), rad_to_deg(tm) + 90.0), false)


func stairs(from: Vector3, to: Vector3, width: float, mat: Material) -> void:
	var d := to - from
	var flat := Vector2(d.x, d.z)
	var steps := maxi(int(absf(d.y) / 0.22), 1)
	var yaw := rad_to_deg(atan2(-flat.y, flat.x)) + 90.0
	for i in steps:
		var k := (i + 0.5) / steps
		var p := from + Vector3(d.x * k, 0, d.z * k)
		var top := from.y + d.y * (i + 1) / steps
		var hgt := top - from.y + 0.05
		box(Vector3(width, hgt, flat.length() / steps + 0.02), Vector3(p.x, from.y + hgt * 0.5, p.z), mat, Vector3(0, yaw, 0), false)
	# smooth walkable ramp under the visual steps
	var length := Vector3(d.x, d.y, d.z).length()
	var pitch := rad_to_deg(atan2(d.y, flat.length()))
	var ramp := StaticBody3D.new()
	ramp.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, 0.2, length)
	cs.shape = sh
	ramp.add_child(cs)
	nav_root.add_child(ramp)
	ramp.position = (from + to) * 0.5 + Vector3(0, 0.02, 0)
	ramp.rotation_degrees = Vector3(pitch, yaw - 90.0 + 90.0, 0)
	ramp.look_at_from_position(ramp.position, to + Vector3(0, 0.02, 0), Vector3.UP)


# ================================================================== gothic elements
## A vault rib: an arc of boxes from a to b rising `rise` above the spring height.
func rib(a: Vector3, b: Vector3, rise: float, thick: float, mat: Material) -> void:
	var segs := 10
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var p0 := a.lerp(b, t0) + Vector3.UP * sin(PI * t0) * rise
		var p1 := a.lerp(b, t1) + Vector3.UP * sin(PI * t1) * rise
		var mid := (p0 + p1) * 0.5
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(thick, thick * 1.4, p0.distance_to(p1) + 0.04)
		mi.mesh = bm
		mi.material_override = mat
		deco.add_child(mi)
		mi.look_at_from_position(mid, p1, Vector3.UP if absf((p1 - p0).normalized().y) < 0.95 else Vector3.RIGHT)


func spired_tower(base: Vector3, radius: float, height: float, spire: float) -> void:
	cyl(radius, radius * 1.08, height, base + Vector3(0, height * 0.5, 0), m_stone, true, 8)
	cyl(radius * 1.15, radius * 1.15, 0.6, base + Vector3(0, height + 0.3, 0), m_stone, false, 8)
	cyl(0.0, radius * 0.95, spire, base + Vector3(0, height + 0.6 + spire * 0.5, 0), m_iron, false, 8)
	for i in 8:  # pinnacles around the spire's base
		var a := TAU * i / 8.0
		var p := base + Vector3(cos(a) * radius * 1.05, height + 0.6, sin(a) * radius * 1.05)
		cyl(0.0, 0.18, 1.8, p + Vector3(0, 0.9, 0), m_stone, false, 4)
	for k in 3:  # lancet slits
		var y := height * (0.35 + k * 0.2)
		for j in 4:
			var a := TAU * j / 4.0 + PI / 8.0
			box(Vector3(0.35, 1.6, 0.1), base + Vector3(cos(a) * (radius + 0.02), y, sin(a) * (radius + 0.02)), m_dark, Vector3(0, -rad_to_deg(a) + 90, 0), false)


func rose_window(center: Vector3, radius: float, yaw: float, tint: Color) -> void:
	var glass := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.05
	cm.radial_segments = 32
	glass.mesh = cm
	glass.material_override = MaterialLib.emissive(tint, 0.8)
	deco.add_child(glass)
	glass.position = center
	glass.rotation_degrees = Vector3(90, yaw, 0)
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.95
	tm.outer_radius = radius * 1.12
	ring.mesh = tm
	ring.material_override = m_stone
	deco.add_child(ring)
	ring.position = center
	ring.rotation_degrees = Vector3(90, yaw, 0)
	for i in 12:  # radiating tracery spokes and petals
		var a := TAU * i / 12.0
		var p := center + b * Vector3(cos(a) * radius * 0.5, sin(a) * radius * 0.5, 0.06)
		box(Vector3(radius, 0.07, 0.1), p, m_stone, Vector3(0, yaw, rad_to_deg(a)), false)
	var hub := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = radius * 0.18
	hm.outer_radius = radius * 0.28
	hub.mesh = hm
	hub.material_override = m_stone
	deco.add_child(hub)
	hub.position = center + b * Vector3(0, 0, 0.06)
	hub.rotation_degrees = Vector3(90, yaw, 0)


## Crouching winged gargoyle: an original grotesque, posed from the thrall rig in stone.
func gargoyle(pos: Vector3, yaw: float) -> void:
	var rig := KnightRig.new()
	deco.add_child(rig)
	rig.build(&"thrall", &"")
	rig.position = pos
	rig.rotation_degrees.y = yaw
	rig.scale = Vector3.ONE * 0.85
	rig.apply_pose(&"land")
	var stone := MaterialLib.weathered("cathedral_stone", Color(0.6, 0.6, 0.58), 1.2)
	for m in rig.meshes:
		m.material_override = stone
	var chest := rig.joints[&"Chest"] as Node3D
	for sx in [-1.0, 1.0]:
		for k in 3:
			var wing := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.04, 0.55 - k * 0.12, 0.5)
			wing.mesh = bm
			wing.material_override = stone
			chest.add_child(wing)
			wing.position = Vector3(sx * (0.2 + k * 0.05), 0.25 + k * 0.05, 0.22 + k * 0.12)
			wing.rotation_degrees = Vector3(-30 - k * 10, sx * 25, sx * (35 + k * 10))
	var head := rig.joints[&"Head"] as Node3D
	for sx in [-1.0, 1.0]:
		var horn := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.0
		hm.bottom_radius = 0.035
		hm.height = 0.22
		horn.mesh = hm
		horn.material_override = stone
		head.add_child(horn)
		horn.position = Vector3(sx * 0.08, 0.24, 0.02)
		horn.rotation_degrees = Vector3(-30, 0, sx * -25)


func bookshelf(pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	deco.add_child(holder)
	holder.position = pos
	holder.rotation_degrees.y = yaw
	box(Vector3(1.6, 2.2, 0.45), Vector3(0, 1.1, 0), m_wood, Vector3.ZERO, false, holder)
	var colors := [Color(0.3, 0.08, 0.06), Color(0.12, 0.16, 0.1), Color(0.25, 0.18, 0.1), Color(0.1, 0.1, 0.14)]
	for shelf in 4:
		var x := -0.7
		while x < 0.65:
			var w := rng.randf_range(0.04, 0.09)
			var h := rng.randf_range(0.22, 0.34)
			if rng.randf() > 0.15:
				var lean := rng.randf_range(-12, 12) if rng.randf() < 0.2 else 0.0
				box(Vector3(w, h, 0.28), Vector3(x, 0.15 + shelf * 0.52 + h * 0.5, -0.1), MaterialLib.cloth(colors[rng.randi() % colors.size()]), Vector3(0, 0, lean), false, holder)
			x += w + 0.008
	var col := StaticBody3D.new()
	col.collision_layer = Layers.WORLD
	col.set_meta(&"surface", &"wood")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.6, 2.2, 0.45)
	cs.shape = sh
	cs.position = Vector3(0, 1.1, 0)
	col.add_child(cs)
	nav_root.add_child(col)
	col.position = pos
	col.rotation_degrees.y = yaw


func sarcophagus(pos: Vector3, yaw: float, lid_open: bool) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	box(Vector3(1.0, 0.8, 2.2), pos + Vector3(0, 0.4, 0), m_stone, Vector3(0, yaw, 0))
	var lid_off := b * Vector3(0.35, 0, 0.25) if lid_open else Vector3.ZERO
	box(Vector3(1.1, 0.18, 2.3), pos + Vector3(0, 0.89, 0) + lid_off, m_stone, Vector3(0, yaw + (14.0 if lid_open else 0.0), 0), false)
	var effigy := KnightRig.new()
	deco.add_child(effigy)
	effigy.build(&"statue", &"longsword")
	effigy.apply_pose(&"rest")
	effigy.scale = Vector3.ONE * 0.5
	effigy.position = pos + Vector3(0, 1.0, 0) + lid_off + b * Vector3(0, 0, 0.45)
	effigy.rotation_degrees = Vector3(-90, yaw, 0)
	for m in effigy.meshes:
		m.material_override = m_stone


func weapon_rack(pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	deco.add_child(holder)
	holder.position = pos
	holder.rotation_degrees.y = yaw
	box(Vector3(1.8, 0.1, 0.12), Vector3(0, 1.5, 0), m_wood, Vector3.ZERO, false, holder)
	box(Vector3(1.8, 0.1, 0.25), Vector3(0, 0.12, 0), m_wood, Vector3.ZERO, false, holder)
	for i in 4:
		if i == 2:
			continue  # one taken long ago
		var sword := WeaponVisual.build(&"rusted_sword")
		holder.add_child(sword)
		sword.position = Vector3(-0.65 + i * 0.43, 0.2, 0)
		sword.rotation_degrees = Vector3(90 + rng.randf_range(-6, 6), 0, rng.randf_range(-4, 4))


# ================================================================== props
## A cold shaft of moonlight falling through a gap in a roof (lights the volumetric fog).
func moon_shaft(top: Vector3, energy: float) -> void:
	var sp := SpotLight3D.new()
	sp.light_color = Color(0.62, 0.7, 0.92)
	sp.light_energy = energy
	sp.light_volumetric_fog_energy = 3.0
	sp.spot_range = 20.0
	sp.spot_angle = 24.0
	sp.spot_attenuation = 0.6
	sp.shadow_enabled = true
	deco.add_child(sp)
	sp.position = top
	sp.rotation_degrees = Vector3(-90 + 12, 20, 0)



func brazier(pos: Vector3) -> void:
	for i in 3:
		var a := TAU * i / 3.0
		box(Vector3(0.06, 1.0, 0.06), pos + Vector3(cos(a) * 0.3, 0.5, sin(a) * 0.3), m_iron, Vector3(sin(a) * 12, 0, -cos(a) * 12), false)
	cyl(0.45, 0.25, 0.3, pos + Vector3(0, 1.05, 0), m_iron, true, 16)
	var coals := cyl(0.4, 0.4, 0.05, pos + Vector3(0, 1.18, 0), MaterialLib.emissive(Color(1.0, 0.35, 0.08), 3.0), false, 16)
	coals.name = "Coals"
	fire(pos + Vector3(0, 1.2, 0), 1.0)
	var l := FlickerLight.new()
	l.base_energy = 2.4
	l.light_color = Color(1.0, 0.55, 0.25)
	l.omni_range = 11.0
	l.shadow_enabled = true
	deco.add_child(l)
	l.position = pos + Vector3(0, 1.9, 0)
	var snd := Node3D.new()
	deco.add_child(snd)
	snd.position = pos + Vector3(0, 1.2, 0)
	AudioManager.attach_loop(snd, &"fire_loop", -8.0, 14.0)


func fire(pos: Vector3, scale: float) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.22 * scale
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.8 * scale
	pm.initial_velocity_max = 1.6 * scale
	pm.gravity = Vector3(0, 1.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.color_ramp = VFX._ramp(Color(1, 0.75, 0.3, 0.9), Color(0.6, 0.12, 0.02, 0))
	var flames := VFX.make_particles(40, 0.8, VFX._billboard(Color(1, 0.5, 0.15), 4.0), 0.35 * scale, pm, false)
	deco.add_child(flames)
	flames.position = pos
	flames.emitting = true
	var pe := ParticleProcessMaterial.new()
	pe.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pe.emission_sphere_radius = 0.3 * scale
	pe.direction = Vector3.UP
	pe.spread = 25.0
	pe.initial_velocity_min = 1.0
	pe.initial_velocity_max = 2.5
	pe.gravity = Vector3(0, 0.5, 0)
	pe.turbulence_enabled = true
	pe.turbulence_noise_strength = 1.2
	pe.color_ramp = VFX._ramp(Color(1, 0.7, 0.3, 1), Color(1, 0.3, 0.05, 0))
	var embers := VFX.make_particles(20, 3.0, VFX._billboard(Color(1, 0.6, 0.2), 5.0), 0.03, pe, false)
	deco.add_child(embers)
	embers.position = pos + Vector3(0, 0.3, 0)
	embers.emitting = true
	var ps := ParticleProcessMaterial.new()
	ps.direction = Vector3.UP
	ps.spread = 10.0
	ps.initial_velocity_min = 0.6
	ps.initial_velocity_max = 1.2
	ps.gravity = Vector3(0.2, 0.3, 0)
	ps.scale_min = 1.0
	ps.scale_max = 3.0
	ps.color_ramp = VFX._ramp(Color(0.15, 0.14, 0.13, 0.35), Color(0.1, 0.1, 0.1, 0))
	var smoke := VFX.make_particles(14, 4.0, VFX._billboard(Color(0.2, 0.2, 0.2), 0.0), 0.8 * scale, ps, false)
	deco.add_child(smoke)
	smoke.position = pos + Vector3(0, 0.9 * scale, 0)
	smoke.emitting = true


func candles(pos: Vector3, count: int, with_light := true) -> void:
	var wax := MaterialLib.flat(Color(0.85, 0.8, 0.68), 0.6)
	var flame := MaterialLib.emissive(Color(1.0, 0.68, 0.3), 5.0)
	for i in count:
		var off := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		var h := rng.randf_range(0.08, 0.35)
		cyl(0.025, 0.03, h, pos + off + Vector3(0, h * 0.5, 0), wax, false, 8)
		var f := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.012
		s.height = 0.04
		f.mesh = s
		f.material_override = flame
		deco.add_child(f)
		f.position = pos + off + Vector3(0, h + 0.02, 0)
	if with_light:
		var l := FlickerLight.new()
		l.base_energy = 0.9
		l.light_color = Color(1.0, 0.65, 0.35)
		l.omni_range = 4.5
		deco.add_child(l)
		l.position = pos + Vector3(0, 0.6, 0)


func gravestone(pos: Vector3, yaw: float) -> void:
	var tilt := Vector3(rng.randf_range(-8, 8), yaw, rng.randf_range(-6, 6))
	var holder := Node3D.new()
	deco.add_child(holder)
	holder.position = pos
	holder.rotation_degrees = tilt
	var w := rng.randf_range(0.5, 0.75)
	var h := rng.randf_range(0.7, 1.2)
	box(Vector3(w, h, 0.14), Vector3(0, h * 0.5 - 0.1, 0), m_stone, Vector3.ZERO, false, holder)
	if rng.randf() < 0.5:
		var top := cyl(w * 0.5, w * 0.5, 0.14, Vector3(0, h - 0.1, 0), m_stone, false, 16, holder)
		top.rotation_degrees = Vector3(90, 0, 0)
	else:
		box(Vector3(0.12, 0.6, 0.12), Vector3(0, h + 0.2, 0), m_stone, Vector3.ZERO, false, holder)
		box(Vector3(0.45, 0.12, 0.12), Vector3(0, h + 0.3, 0), m_stone, Vector3.ZERO, false, holder)
	var col := StaticBody3D.new()
	col.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(w, h, 0.2)
	cs.shape = sh
	cs.position = Vector3(0, h * 0.5, 0)
	col.add_child(cs)
	nav_root.add_child(col)
	col.position = pos
	col.rotation_degrees = Vector3(0, yaw, 0)


func dead_tree(pos: Vector3, height: float) -> void:
	cyl(0.18, 0.32, height, pos + Vector3(0, height * 0.5, 0), m_bark, true, 10)
	_branch(pos + Vector3(0, height * 0.75, 0), Vector3(0.6, 1, 0.2).normalized(), height * 0.45, 0.13, 3)
	_branch(pos + Vector3(0, height * 0.6, 0), Vector3(-0.7, 0.9, -0.3).normalized(), height * 0.4, 0.12, 3)
	_branch(pos + Vector3(0, height * 0.9, 0), Vector3(0.1, 1, -0.6).normalized(), height * 0.35, 0.1, 2)


func _branch(start: Vector3, dir: Vector3, length: float, r: float, depth: int) -> void:
	if depth <= 0 or length < 0.2:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.6
	cm.bottom_radius = r
	cm.height = length
	cm.radial_segments = 6
	mi.mesh = cm
	mi.material_override = m_bark
	deco.add_child(mi)
	mi.position = start + dir * length * 0.5
	mi.basis = _basis_up_to(dir)
	var end := start + dir * length
	for i in 2:
		var nd := (dir + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.1, 0.5), rng.randf_range(-0.8, 0.8))).normalized()
		_branch(end, nd, length * 0.62, r * 0.6, depth - 1)


static func _basis_up_to(dir: Vector3) -> Basis:
	var up := dir.normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := ref.cross(up).normalized()
	var z := x.cross(up).normalized()
	return Basis(x, up, z)


func rubble(center: Vector3, count: int, spread: float, mat: Material) -> void:
	for i in count:
		var s := rng.randf_range(0.2, 0.7)
		box(Vector3(s * rng.randf_range(0.8, 1.6), s * 0.7, s), center + Vector3(rng.randf_range(-spread, spread), s * 0.3, rng.randf_range(-spread, spread)),
			mat, Vector3(rng.randf_range(-20, 20), rng.randf_range(0, 180), rng.randf_range(-20, 20)), false)


func banner(pos: Vector3, yaw: float, color: Color, h := 3.0) -> void:
	var mi := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(1.2, h)
	p.orientation = PlaneMesh.FACE_Z
	p.subdivide_depth = 10
	p.subdivide_width = 3
	mi.mesh = p
	mi.material_override = MaterialLib.cloth_sway(color, 0.5)
	deco.add_child(mi)
	mi.position = pos + Vector3(0, -h * 0.5, 0)
	mi.rotation_degrees.y = yaw
	box(Vector3(1.4, 0.06, 0.06), pos + Vector3(0, 0.02, 0), m_iron, Vector3(0, yaw, 0), false)
	var sigil := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.16
	s.height = 0.32
	sigil.mesh = s
	sigil.material_override = MaterialLib.flat(Color(0.55, 0.42, 0.2), 0.5, 0.6)
	deco.add_child(sigil)
	sigil.position = pos + Vector3(0, -0.8, 0) + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0, 0.03)
	sigil.scale = Vector3(1, 1.3, 0.12)
	sigil.rotation_degrees.y = yaw


func window(pos: Vector3, yaw: float, w: float, h: float, tint: Color) -> void:
	var glass := MaterialLib.emissive(tint, 0.9)
	box(Vector3(w, h, 0.05), pos, glass, Vector3(0, yaw, 0), false)
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	for i in 3:
		box(Vector3(0.08, h, 0.12), pos + b * Vector3(-w * 0.5 + w * (i + 0.5) / 3.0 - w / 6.0 + w / 6.0, 0, 0.04), m_stone, Vector3(0, yaw, 0), false)
	for j in 3:
		box(Vector3(w, 0.08, 0.12), pos + b * Vector3(0, -h * 0.5 + h * (j + 1) / 4.0, 0.04), m_stone, Vector3(0, yaw, 0), false)
	# moonlight through coloured glass: a tinted shaft falling across the floor
	var sp := SpotLight3D.new()
	sp.light_color = tint.lerp(Color(0.7, 0.75, 0.9), 0.25)
	sp.light_energy = 4.0
	sp.light_volumetric_fog_energy = 2.5
	sp.spot_range = 18.0
	sp.spot_angle = 16.0
	sp.spot_attenuation = 0.8
	sp.shadow_enabled = false
	deco.add_child(sp)
	sp.position = pos + b * Vector3(0, 2.2, -1.5)
	sp.look_at(pos + b * Vector3(0, -8.5, 7.0), Vector3.UP)


func pew(pos: Vector3, yaw: float, broken := false) -> void:
	var holder := StaticBody3D.new()
	holder.collision_layer = Layers.WORLD
	nav_root.add_child(holder)
	holder.position = pos
	holder.rotation_degrees = Vector3(0 if not broken else rng.randf_range(-10, 10), yaw, 0 if not broken else rng.randf_range(-25, 25))
	box(Vector3(2.6, 0.08, 0.5), Vector3(0, 0.45, 0), m_wood, Vector3.ZERO, false, holder)
	box(Vector3(2.6, 0.6, 0.06), Vector3(0, 0.75, 0.24), m_wood, Vector3(-8, 0, 0), false, holder)
	for x in [-1.2, 1.2]:
		box(Vector3(0.08, 0.9, 0.5), Vector3(x, 0.45, 0.05), m_wood, Vector3.ZERO, false, holder)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.6, 0.9, 0.55)
	cs.shape = sh
	cs.position = Vector3(0, 0.45, 0)
	holder.add_child(cs)


func statue(pos: Vector3, yaw: float, pose: StringName, scale := 1.25) -> void:
	box(Vector3(1.6, 1.0, 1.6), pos + Vector3(0, 0.5, 0), m_stone)
	box(Vector3(1.8, 0.15, 1.8), pos + Vector3(0, 1.05, 0), m_stone, Vector3.ZERO, false)
	var rig := KnightRig.new()
	deco.add_child(rig)
	rig.build(&"statue", &"longsword")
	rig.position = pos + Vector3(0, 1.1, 0)
	rig.rotation_degrees.y = yaw
	rig.scale = Vector3.ONE * scale
	rig.apply_pose(pose)
	for m in rig.meshes:
		m.material_override = m_stone
	if rig.weapon_model:
		for c in rig.weapon_model.get_children():
			if c is MeshInstance3D:
				c.material_override = m_stone


func well(pos: Vector3) -> void:
	var ring := 12
	for i in ring:
		var a := TAU * i / ring
		box(Vector3(0.9, 0.9, 0.35), pos + Vector3(cos(a) * 1.2, 0.45, sin(a) * 1.2), m_wall, Vector3(0, -rad_to_deg(a) + 90, 0))
	cyl(1.05, 1.05, 0.05, pos + Vector3(0, 0.2, 0), m_dark, false, 24)
	for x in [-1.3, 1.3]:
		box(Vector3(0.15, 2.4, 0.15), pos + Vector3(x, 1.2, 0), m_wood)
	box(Vector3(2.8, 0.15, 0.15), pos + Vector3(0, 2.35, 0), m_wood, Vector3.ZERO, false)


func chains(pos: Vector3, length: float) -> void:
	var links := int(length / 0.12)
	for i in links:
		var t := TorusMesh.new()
		t.inner_radius = 0.025
		t.outer_radius = 0.05
		var mi := MeshInstance3D.new()
		mi.mesh = t
		mi.material_override = m_iron
		deco.add_child(mi)
		mi.position = pos - Vector3(0, i * 0.1, 0)
		mi.rotation_degrees = Vector3(90, 90 * (i % 2), 0)


func great_bell(pos: Vector3, yaw: float, tilt: float, size: float) -> void:
	var holder := Node3D.new()
	deco.add_child(holder)
	holder.position = pos
	holder.rotation_degrees = Vector3(tilt, yaw, 0)
	cyl(size * 0.55, size, size * 1.3, Vector3(0, size * 0.65, 0), m_bronze, false, 32, holder)
	var dome := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = size * 0.55
	s.height = size * 0.55
	s.is_hemisphere = true
	dome.mesh = s
	dome.material_override = m_bronze
	holder.add_child(dome)
	dome.position = Vector3(0, size * 1.3, 0)
	var lip := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = size * 0.92
	t.outer_radius = size * 1.08
	lip.mesh = t
	lip.material_override = m_bronze
	holder.add_child(lip)
	for i in 3:
		box(Vector3(0.06, size * 0.9, 0.08), Vector3(size * 0.2 * (i - 1), size * 0.7, size * 0.82 - i * 0.03), m_dark, Vector3(-18, 0, 15 * (i - 1)), false, holder)


# ================================================================== areas
func _courtyard() -> void:
	# ground: ash-strewn earth with a cobbled processional path
	box(Vector3(34, 1, 34), Vector3(0, -0.5, -14), m_ground)
	box(Vector3(5, 0.06, 32), Vector3(0, 0.03, -14), m_cobble, Vector3.ZERO, false)
	box(Vector3(7, 0.06, 5), Vector3(0, 0.03, -3), m_cobble, Vector3.ZERO, false)
	wall(Vector2(-17.5, 3), Vector2(17.5, 3), 9, 1.5, m_wall, 0, true)
	wall(Vector2(-16.75, 3), Vector2(-16.75, -30), 9, 1.5, m_wall, 0, true)
	# east wall with the shortcut gate opening at z -10..-7
	wall(Vector2(16.75, 3), Vector2(16.75, -7), 9, 1.5, m_wall, 0, true)
	wall(Vector2(16.75, -10), Vector2(16.75, -30), 9, 1.5, m_wall, 0, true)
	box(Vector3(1.5, 4.8, 3.0), Vector3(16.75, 6.6, -8.5), m_wall)
	round_arch(Vector3(16.75, 0, -7), Vector3(16.75, 0, -10), 2.8, 0.35, 1.7, m_stone)
	for c in [Vector3(-17, 0, 3), Vector3(17, 0, 3), Vector3(-17, 0, -31), Vector3(17, 0, -31)]:
		cyl(2.6, 2.9, 13, c + Vector3(0, 6.5, 0), m_wall, true, 18)
		for i in 6:
			var a := TAU * i / 6.0
			box(Vector3(1.0, 1.0, 0.6), c + Vector3(cos(a) * 2.4, 13.4, sin(a) * 2.4), m_wall, Vector3(0, -rad_to_deg(a), 0), false)
	# crumbled breach in the west wall, rubble spilling in
	rubble(Vector3(-14, 0, -20), 26, 2.4, m_wall)
	rubble(Vector3(9, 0, -27), 10, 1.5, m_wall)
	# graveyard of the keepers
	for i in 14:
		gravestone(Vector3(-12 + (i % 4) * 1.6 + rng.randf_range(-0.3, 0.3), 0, -7 - (i / 4) * 2.3 + rng.randf_range(-0.3, 0.3)), rng.randf_range(-15, 15))
	dead_tree(Vector3(-12, 0, -24), 6.5)
	dead_tree(Vector3(12, 0, -3), 5.0)
	well(Vector3(6.5, 0, -16))
	for b in [Vector3(13.8, 0, -27.5), Vector3(14.6, 0, -26.6), Vector3(-14.5, 0, -3.5)]:
		info["breakables"].append({"id": &"", "kind": Breakable.Kind.BARREL, "pos": b, "size": Vector3(0.8, 1.1, 0.8), "yaw": 0.0, "embers": 15})
	statue(Vector3(10.5, 0, -24), 200, &"kneel")
	info["inscriptions"].append({"pos": Vector3(10.5, 0, -22.6), "title": "Plinth of the First Keeper",
		"text": "AUREL KEPT THE FIRST FLAME WHEN THE BELL FELL SILENT.\nWHILE ONE LANTERN BURNS, OREMUND IS NOT YET DEAD.\n\n(Beneath, scratched later: \"there is only one left\")"})
	brazier(Vector3(-3.6, 0, -27.5))
	brazier(Vector3(3.6, 0, -27.5))
	brazier(Vector3(-9, 0, -2))
	banner(Vector3(-6, 8.2, -29.2), 0, Color(0.28, 0.06, 0.05), 4.0)
	banner(Vector3(6, 8.2, -29.2), 0, Color(0.28, 0.06, 0.05), 4.0)
	banner(Vector3(-15.9, 7.5, -12), 90, Color(0.12, 0.12, 0.16), 3.5)
	info["lanterns"].append({"id": &"courtyard_lantern", "name": "Courtyard Lantern", "pos": Vector3(0, 0, -3), "yaw": 180.0})
	info["enemies"].append({"id": &"court_thrall_a", "data": &"hollow_thrall", "pos": Vector3(-3, 0, -16), "yaw": 180.0,
		"patrol": [Vector3(-3, 0, -16), Vector3(4, 0, -22), Vector3(-5, 0, -24)]})
	# a pack of tallow hounds curled among the keepers' graves (ambush)
	info["enemies"].append({"id": &"court_hound_a", "data": &"tallow_hound", "pos": Vector3(-9.6, 0, -11.6), "yaw": 120.0, "patrol": []})
	info["enemies"].append({"id": &"court_hound_b", "data": &"tallow_hound", "pos": Vector3(-11.8, 0, -18.4), "yaw": 60.0, "patrol": []})
	info["enemies"].append({"id": &"court_thrall_b", "data": &"hollow_thrall", "pos": Vector3(8.5, 0, -20.5), "yaw": 160.0, "patrol": []})
	info["pickups"].append({"id": &"court_shard", "item": &"ember_shard", "count": 1, "pos": Vector3(-12.5, 0, -14)})
	# the watch-captain fell on the wall walk's collapse, greatsword still in hand
	info["pickups"].append({"id": &"court_greatsword", "item": &"keepers_greatsword", "count": 1, "pos": Vector3(-11.0, 0, -22.6)})
	info["zones"].append({"name": &"courtyard", "aabb": AABB(Vector3(-17, -2, -30), Vector3(34, 20, 34)), "ambience": &"wind_loop", "outdoors": true})


func _gatehouse() -> void:
	wall(Vector2(-16, -32), Vector2(-2.6, -32), 11, 4, m_wall, 0, true)
	wall(Vector2(2.6, -32), Vector2(16, -32), 11, 4, m_wall, 0, true)
	box(Vector3(5.2, 5.0, 4), Vector3(0, 8.5, -32), m_wall)
	round_arch(Vector3(-2.6, 0, -30.0), Vector3(2.6, 0, -30.0), 4.5, 0.4, 0.6, m_stone)
	round_arch(Vector3(-2.6, 0, -34.0), Vector3(2.6, 0, -34.0), 4.5, 0.4, 0.6, m_stone)
	# the cathedral's twin spired towers rise over the older gatehouse: the slice's landmark
	for x in [-7.5, 7.5]:
		spired_tower(Vector3(x, 0, -32.5), 2.4, 21.0, 10.0)
	rose_window(Vector3(0, 8.9, -29.92), 1.5, 0.0, Color(0.6, 0.3, 0.12))
	for g in [[Vector3(-16.75, 9.0, -6), -90.0], [Vector3(-16.75, 9.0, -22), -90.0], [Vector3(16.75, 9.0, -20), 90.0],
			[Vector3(-4.2, 11.0, -30.3), 180.0], [Vector3(4.2, 11.0, -30.3), 180.0]]:
		gargoyle(g[0], g[1])
	box(Vector3(5.2, 0.3, 4), Vector3(0, -0.15, -32), m_floor)
	box(Vector3(0.6, 1.5, 4), Vector3(0, 6.0, -32), m_dark, Vector3.ZERO, false)  # murder-hole shadow
	chains(Vector3(-2.2, 5.6, -31.0), 2.0)
	chains(Vector3(2.2, 5.6, -33.0), 1.4)


func _nave() -> void:
	box(Vector3(22, 1, 42), Vector3(0, -0.5, -54), m_floor)
	wall(Vector2(-10.5, -34), Vector2(-10.5, -59.5), 16, 1, m_stone)
	wall(Vector2(-10.5, -62.5), Vector2(-10.5, -75), 16, 1, m_stone)
	box(Vector3(1, 12.5, 3), Vector3(-10.5, 9.75, -61), m_stone)
	info["breakables"].append({"id": &"nave_illusory_wall", "kind": Breakable.Kind.ILLUSORY_WALL, "pos": Vector3(-10.5, 0, -61), "size": Vector3(1.0, 3.5, 3.0), "yaw": 0.0})
	# the hidden reliquary
	box(Vector3(4.5, 1, 5.5), Vector3(-13.25, -0.5, -61), m_floor)
	wall(Vector2(-15.5, -58.25), Vector2(-15.5, -63.75), 5, 1, m_stone)
	wall(Vector2(-11, -58.25), Vector2(-16, -58.25), 5, 1, m_stone)
	wall(Vector2(-11, -63.75), Vector2(-16, -63.75), 5, 1, m_stone)
	box(Vector3(5, 0.5, 6.5), Vector3(-13.25, 5.2, -61), m_stone)
	sarcophagus(Vector3(-14.2, 0, -61), 90, true)
	candles(Vector3(-12.0, 0, -59.2), 6)
	info["pickups"].append({"id": &"reliquary_shards", "item": &"ember_shard", "count": 3, "pos": Vector3(-12.4, 0, -62.6)})
	info["pickups"].append({"id": &"reliquary_psalter", "item": &"wardens_psalter", "count": 1, "pos": Vector3(-14.2, 1.1, -61.0)})
	wall(Vector2(10.5, -34), Vector2(10.5, -47.5), 16, 1, m_stone)
	wall(Vector2(10.5, -50.5), Vector2(10.5, -75), 16, 1, m_stone)
	box(Vector3(1, 12, 3), Vector3(10.5, 10, -49), m_stone)
	round_arch(Vector3(10.5, 0, -47.5), Vector3(10.5, 0, -50.5), 2.6, 0.3, 1.2, m_stone)
	# north wall with the stair doorway x -2.5..2.5
	wall(Vector2(-11, -75), Vector2(-2.5, -75), 16, 1, m_stone)
	wall(Vector2(2.5, -75), Vector2(11, -75), 16, 1, m_stone)
	box(Vector3(5, 11, 1), Vector3(0, 10.5, -75), m_stone)
	# columns and arcades
	for i in 6:
		var z := -39.0 - i * 6.0
		for x in [-5.0, 5.0]:
			pillar(Vector3(x, 0, z), 9.0, 0.55, m_stone, i == 3 and x > 0)
		if i < 5:
			for x in [-5.0, 5.0]:
				if not (i == 3 and x > 0) and not (i == 2 and x > 0):
					arch(Vector3(x, 0, z), Vector3(x, 0, z - 6.0), 8.4, 0.5, 1.0, m_stone)
			# ribbed vault over each bay; the ribs under the collapsed roof have fallen
			if i != 2:
				rib(Vector3(-5, 8.6, z), Vector3(5, 8.6, z), 5.6, 0.32, m_stone)
				rib(Vector3(-5, 8.6, z), Vector3(5, 8.6, z - 6.0), 5.9, 0.28, m_stone)
				if i != 1:
					rib(Vector3(5, 8.6, z), Vector3(-5, 8.6, z - 6.0), 5.9, 0.28, m_stone)
			for side in [-1.0, 1.0]:  # aisle ribs
				rib(Vector3(side * 5, 8.6, z), Vector3(side * 10, 8.6, z), 3.2, 0.24, m_stone)
	# vaulted aisle roofs, central roof broken open to the moon
	box(Vector3(6, 0.6, 41), Vector3(-7.75, 12.5, -54.5), m_stone)
	box(Vector3(6, 0.6, 41), Vector3(7.75, 12.5, -54.5), m_stone)
	box(Vector3(10, 0.6, 12), Vector3(0, 15.5, -40), m_stone)
	box(Vector3(10, 0.6, 11), Vector3(0, 15.5, -69.5), m_stone)
	box(Vector3(3, 0.6, 7), Vector3(-3.5, 15.5, -50), m_stone, Vector3(0, 0, -8))
	rubble(Vector3(1.5, 0, -55), 30, 3.0, m_stone)
	for z in [-49.0, -55.0, -60.0]:
		moon_shaft(Vector3(0.5, 15.0, z), 2.2)
	# pews, some overturned
	for row in 6:
		for x in [-3.1, 3.1]:  # leaves a 3.6 m processional aisle
			var z := -40.5 - row * 3.0
			if row == 4 and x > 0:
				continue
			pew(Vector3(x * 1.0, 0, z), 0.0 if rng.randf() > 0.25 else rng.randf_range(-25, 25), row in [2, 5])
	# altar dais
	stairs(Vector3(0, 0, -67.8), Vector3(0, 0.8, -69.7), 7.0, m_floor)
	box(Vector3(11, 0.8, 5.1), Vector3(0, 0.4, -72.2), m_floor)
	box(Vector3(3.6, 1.1, 1.3), Vector3(0, 1.35, -72.4), m_stone)
	box(Vector3(3.9, 0.12, 1.5), Vector3(0, 1.95, -72.4), m_stone, Vector3.ZERO, false)
	candles(Vector3(-1.4, 2.0, -72.4), 7)
	candles(Vector3(1.3, 2.0, -72.3), 6, false)
	candles(Vector3(-4.5, 0.8, -70.5), 9)
	candles(Vector3(4.6, 0.8, -70.2), 8)
	candles(Vector3(-9.3, 0, -44), 6)
	candles(Vector3(9.3, 0, -60), 5)
	# fallen chandelier
	var ch := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.3
	tm.outer_radius = 1.5
	ch.mesh = tm
	ch.material_override = m_iron
	deco.add_child(ch)
	ch.position = Vector3(-1.5, 0.25, -47)
	ch.rotation_degrees = Vector3(8, 0, 4)
	chains(Vector3(0, 15, -47), 4.0)
	# stained windows (cold blue/ember) and banners
	for i in 5:
		var z := -40.0 - i * 7.0
		window(Vector3(-9.95, 8.5, z), 90, 2.2, 5.5, Color(0.25, 0.35, 0.65) if i % 2 == 0 else Color(0.65, 0.3, 0.15))
		if z > -46.0 or z < -52.0:
			window(Vector3(9.95, 8.5, z), -90, 2.2, 5.5, Color(0.65, 0.3, 0.15) if i % 2 == 0 else Color(0.25, 0.35, 0.65))
	window(Vector3(0, 11, -74.45), 0, 3.5, 7.5, Color(0.7, 0.45, 0.2))
	banner(Vector3(-4.2, 9.5, -71.5), 0, Color(0.3, 0.05, 0.05), 5.0)
	banner(Vector3(4.2, 9.5, -71.5), 0, Color(0.3, 0.05, 0.05), 5.0)
	statue(Vector3(-8.2, 0, -73), 150, &"guard", 1.1)
	sarcophagus(Vector3(-8.2, 0, -66.5), 90, false)
	bookshelf(Vector3(-9.7, 0, -41.5), 90)
	statue(Vector3(8.2, 0, -73), 210, &"guard", 1.1)
	info["inscriptions"].append({"pos": Vector3(0, 0.8, -70.2), "title": "Altar of the Vesper Bell",
		"text": "AT EVERY DUSK THE VESPER TOLLS, AND THE DEAD OF OREMUND LIE DOWN.\n\nTHE WARDEN KEEPS THE TONGUE OF THE BELL. THE WARDEN KEEPS THE SILENCE BETWEEN.\n\n(The altar cloth is burned through where something heavy once rested.)"})
	info["enemies"].append({"id": &"nave_vanguard", "data": &"thrall_vanguard", "pos": Vector3(0, 0, -55), "yaw": 180.0,
		"patrol": [Vector3(0, 0, -55), Vector3(0, 0, -44), Vector3(0, 0, -64)]})
	info["enemies"].append({"id": &"nave_thrall", "data": &"hollow_thrall", "pos": Vector3(-7.2, 0, -64), "yaw": 120.0, "patrol": []})
	info["pickups"].append({"id": &"nave_remnant", "item": &"keepers_remnant", "count": 1, "pos": Vector3(-8.5, 0, -37.5)})
	info["pickups"].append({"id": &"nave_vial", "item": &"ashen_vial", "count": 1, "pos": Vector3(3.2, 0.8, -72.8)})
	info["zones"].append({"name": &"nave", "aabb": AABB(Vector3(-10, -2, -75), Vector3(20, 18, 41)), "ambience": &"crypt_loop", "reverb": true})


func _chapel_and_corridor() -> void:
	box(Vector3(10.5, 1, 15), Vector3(16, -0.5, -49), m_floor)
	wall(Vector2(11, -56.5), Vector2(22, -56.5), 8, 1, m_stone)
	wall(Vector2(21.5, -41.5), Vector2(21.5, -57), 8, 1, m_stone)
	wall(Vector2(11, -41.5), Vector2(17.5, -41.5), 8, 1, m_stone)
	box(Vector3(10.5, 0.6, 15), Vector3(16, 8.3, -49), m_stone)
	box(Vector3(2.4, 1.0, 1.0), Vector3(16.3, 0.5, -55.2), m_stone)
	box(Vector3(2.6, 0.1, 1.2), Vector3(16.3, 1.05, -55.2), m_stone, Vector3.ZERO, false)
	candles(Vector3(15.2, 1.1, -55.2), 5)
	bookshelf(Vector3(12.2, 0, -55.7), 180)
	sarcophagus(Vector3(19.4, 0, -47.0), 0, false)
	sarcophagus(Vector3(19.4, 0, -51.6), 0, true)
	candles(Vector3(20.5, 0, -43), 6)
	window(Vector3(21.0, 4.2, -49), -90, 1.6, 3.5, Color(0.6, 0.25, 0.12))
	var chapel_fill := FlickerLight.new()
	chapel_fill.base_energy = 1.4
	chapel_fill.amount = 0.08
	chapel_fill.light_color = Color(1.0, 0.62, 0.35)
	chapel_fill.omni_range = 10.0
	deco.add_child(chapel_fill)
	chapel_fill.position = Vector3(16, 4.5, -50)
	for i in 4:
		box(Vector3(0.9, 0.1, 2.2), Vector3(12.5 + rng.randf_range(-0.3, 0.3), 0.05, -44 - i * 2.8), MaterialLib.cloth(Color(0.25, 0.08, 0.06)), Vector3(0, rng.randf_range(-15, 15), 0), false)
	info["inscriptions"].append({"pos": Vector3(20.6, 0, -51), "title": "Confession, scratched into the wall",
		"text": "I HEARD IT UNDER THE TOLL. NOT THE BELL -- WHAT THE BELL WAS ANSWERING.\nTHE WARDEN HEARD IT TOO. SHE TOLD US TO KEEP OUR DAGGERS CLOSE AND OUR EARS CLOSER."})
	info["pickups"].append({"id": &"chapel_dagger", "item": &"penitent_dagger", "count": 1, "pos": Vector3(16.3, 1.1, -55.0)})
	info["pickups"].append({"id": &"chapel_shards", "item": &"ember_shard", "count": 2, "pos": Vector3(12.2, 0, -43.0)})
	# Penitents' Corridor: chapel south door -> courtyard east gate (shortcut)
	box(Vector3(4.2, 1, 38), Vector3(19.4, -0.5, -23.5), m_floor)
	wall(Vector2(21.8, -4.5), Vector2(21.8, -42), 6, 1, m_wall)
	wall(Vector2(17, -30), Vector2(17, -42), 6, 1, m_wall)
	wall(Vector2(17.4, -4.7), Vector2(22.2, -4.7), 6, 1, m_wall)
	box(Vector3(5.2, 0.5, 38), Vector3(19.4, 6.2, -23.5), m_wall)
	for z in [-14.0, -26.0, -38.0]:
		var l := FlickerLight.new()
		l.base_energy = 1.2
		l.light_color = Color(1.0, 0.55, 0.25)
		l.omni_range = 7.0
		deco.add_child(l)
		l.position = Vector3(21.0, 2.6, z)
		box(Vector3(0.15, 0.5, 0.15), Vector3(21.2, 2.2, z), m_iron, Vector3(0, 0, -20), false)
		fire(Vector3(21.0, 2.55, z), 0.35)
	rubble(Vector3(19.5, 0, -33), 8, 1.0, m_wall)
	weapon_rack(Vector3(21.25, 0, -18), -90)
	for b in [[Vector3(18.3, 0, -14), Breakable.Kind.CRATE], [Vector3(18.4, 0, -15.1), Breakable.Kind.CRATE], [Vector3(20.6, 0, -24), Breakable.Kind.BARREL],
			[Vector3(20.5, 0, -25.1), Breakable.Kind.BARREL], [Vector3(18.2, 0, -36), Breakable.Kind.CRATE]]:
		info["breakables"].append({"id": &"", "kind": b[1], "pos": b[0], "size": Vector3(0.9, 0.9, 0.9) if b[1] == Breakable.Kind.CRATE else Vector3(0.8, 1.1, 0.8), "yaw": rng.randf_range(-20, 20), "embers": 20})
	info["gates"].append({"id": &"courtyard_east", "pos": Vector3(16.75, 0, -8.5), "width": 3.0, "height": 4.4, "side": Vector3(1, 0, 0)})
	info["enemies"].append({"id": &"corridor_thrall", "data": &"hollow_thrall", "pos": Vector3(19.4, 0, -28), "yaw": 0.0, "patrol": []})
	info["pickups"].append({"id": &"corridor_ring", "item": &"ring_of_the_wick", "count": 1, "pos": Vector3(20.6, 0, -6.2)})
	info["zones"].append({"name": &"corridor", "aabb": AABB(Vector3(17, -2, -57), Vector3(5, 10, 53)), "ambience": &"crypt_loop", "reverb": true})


func _ascent_and_belfry() -> void:
	# stair ascent behind the altar dais: y 0.8 -> 4 over z -74.6 -> -83
	wall(Vector2(-3.2, -75.5), Vector2(-3.2, -86), 10, 1, m_stone)
	wall(Vector2(3.2, -75.5), Vector2(3.2, -86), 10, 1, m_stone)
	stairs(Vector3(0, 0.8, -74.6), Vector3(0, 4.0, -83.0), 5.4, m_stone)
	box(Vector3(5.4, 1.0, 3.5), Vector3(0, 3.5, -84.8), m_floor)
	box(Vector3(7.4, 0.6, 11), Vector3(0, 10.2, -80.5), m_stone)
	for z in [-77.5, -81.5]:
		var l := FlickerLight.new()
		l.base_energy = 1.0
		l.light_color = Color(1, 0.55, 0.25)
		l.omni_range = 6.0
		deco.add_child(l)
		l.position = Vector3(2.5, 4.0 + (z + 75.5) * -0.45, z)
	# Belfry: open-air circular platform, radius 16, floor at y 4
	var c := Vector3(0, 4, -101)
	var floor_body := cyl(16.5, 16.5, 1.0, c + Vector3(0, -0.5, 0), m_floor, true, 48)
	floor_body.name = "BelfryFloor"
	var support := cyl(16.0, 14.0, 4.0, c + Vector3(0, -3.0, 0), m_wall, false, 48)
	support.name = "BelfrySupport"
	for i in 28:
		var a := TAU * i / 28.0
		var p := c + Vector3(cos(a) * 16.2, 0, sin(a) * 16.2)
		if absf(rad_to_deg(wrapf(a - PI * 0.5, -PI, PI))) < 10.0:
			continue  # entrance gap (south)
		box(Vector3(3.7, 1.2 if i % 5 != 0 else 0.5, 0.6), p + Vector3(0, 0.6, 0), m_wall, Vector3(0, -rad_to_deg(a) + 90, 0), false)
		invisible_wall(Vector3(3.8, 8, 0.6), p + Vector3(0, 4, 0), Vector3(0, -rad_to_deg(a) + 90, 0))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		if absf(rad_to_deg(wrapf(a - PI * 0.5, -PI, PI))) < 25.0:
			continue
		pillar(c + Vector3(cos(a) * 14.0, 0, sin(a) * 14.0), 8.0 if i % 3 else 4.5, 0.6, m_stone, i % 3 == 0)
	# the Vesper Bell: fallen and cracked behind the arena, and its broken frame
	great_bell(c + Vector3(-4, -0.5, -21), 20, 70, 3.2)
	box(Vector3(0.6, 12, 0.6), c + Vector3(-9, 6, -22), m_wood)
	box(Vector3(0.6, 9, 0.6), c + Vector3(5, 4.5, -22), m_wood, Vector3(0, 0, 12))
	box(Vector3(15, 0.6, 0.6), c + Vector3(-2, 11.5, -22), m_wood, Vector3(0, 0, -6))
	chains(c + Vector3(-2, 11.2, -22), 5.0)
	rubble(c + Vector3(6, 0, -9), 14, 2.5, m_bronze)
	rubble(c + Vector3(-9, 0, 4), 10, 2.0, m_stone)
	great_bell(c + Vector3(10.5, 0, -6), 130, 95, 0.9)
	brazier(c + Vector3(-5, 0, 12.5))
	brazier(c + Vector3(5, 0, 12.5))
	info["inscriptions"].append({"pos": Vector3(-2.4, 4.0, -86.0), "title": "Words above the belfry door",
		"text": "WHEN THE VESPER IS SILENT, THE DEAD DO NOT SLEEP.\nWHEN THE VESPER SPEAKS, SOMETHING BELOW ANSWERS.\nCHOOSE, WARDEN."})
	info["boss"] = {"data": &"calvaine", "center": c, "radius": 15.0,
		"spawn": Transform3D(Basis(Vector3.UP, PI), c + Vector3(0, 0.1, -7)),
		"veil": Vector3(0, 4.0, -85.3), "veil_width": 5.6}
	info["zones"].append({"name": &"belfry", "aabb": AABB(Vector3(-18, 2, -120), Vector3(36, 30, 36)), "ambience": &"wind_loop", "outdoors": true})


func _kill_plane() -> void:
	# a broad catch floor far below the level so nothing falls forever
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var sh := WorldBoundaryShape3D.new()
	cs.shape = sh
	sb.add_child(cs)
	world.add_child(sb)
	sb.position = Vector3(0, -60, 0)
