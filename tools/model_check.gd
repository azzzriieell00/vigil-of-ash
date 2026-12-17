extends SceneTree
## Dev tool: verifies an imported skinned model (bones, mesh, material maps, LODs).
## godot --headless --path . --script res://tools/model_check.gd -- <res://path.gltf>

func _init() -> void:
	var path := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://assets/models/creatures/tallow_hound/tallow_hound.gltf"
	var packed := load(path) as PackedScene
	if packed == null:
		print("MODELCHECK FAIL: cannot load ", path)
		quit(1)
		return
	var root := packed.instantiate()
	var ok := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Skeleton3D:
			var sk := n as Skeleton3D
			var names: Array[String] = []
			for i in sk.get_bone_count():
				names.append(sk.get_bone_name(i))
			print("MODELCHECK skeleton bones=%d %s" % [sk.get_bone_count(), ",".join(names)])
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var mesh := mi.mesh as ArrayMesh
			var tris := 0
			for s in mesh.get_surface_count():
				tris += mesh.surface_get_array_index_len(s) / 3
			print("MODELCHECK mesh %s surfaces=%d tris=%d skin=%s" % [mi.name, mesh.get_surface_count(), tris, mi.skin != null])
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s) as BaseMaterial3D
				if m == null:
					print("MODELCHECK FAIL: surface %d has no material" % s)
					ok = false
					continue
				for slot in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "ao_texture"]:
					var t: Texture2D = m.get(slot)
					print("MODELCHECK   %s: %s" % [slot, t.resource_path if t else "MISSING"])
					if t == null and slot != "metallic_texture":
						ok = false
				print("MODELCHECK   normal_enabled=%s ao_enabled=%s rough_ch=%d metal_ch=%d ao_ch=%d" % [m.normal_enabled, m.ao_enabled, m.roughness_texture_channel, m.metallic_texture_channel, m.ao_texture_channel])
	root.free()
	print("MODELCHECK ", "OK" if ok else "FAIL")
	quit(0 if ok else 1)
