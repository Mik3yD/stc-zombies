extends RefCounted
## Cuts the level's draw calls (phones slow down badly past a few hundred a frame) by grouping the
## still geometry by square cells of the map, so whole cells off screen are still skipped:
## - Boxes and other shapes built in code are merged into one mesh per material per cell.
## - Imported models used many times (the theatre seats) are drawn as one instanced batch
##   (MultiMesh) per model per cell. They keep their simpler far-away versions (LODs), which
##   merging would throw away.
##
## Only meshes nothing changes later are touched: visible, opaque, not skinned or animated, and
## with no scripted node above them up to the root (doors, barriers, the box, perk machines and the
## like build their parts under their own scripted node, so they stay as they are). Collision is
## untouched: the bodies stay, only their meshes move.

enum { KEEP, MERGE, INSTANCE }

## Debug tally of why meshes were kept as they are (filled when debug_reasons is on).
static var debug_reasons := false
static var reasons := {}


static func _why(reason: String, mi: MeshInstance3D) -> void:
	if debug_reasons:
		var k := "%s / %s" % [reason, mi.get_parent().get_script().resource_path.get_file() if mi.get_parent().get_script() else mi.get_parent().get_class()]
		reasons[k] = reasons.get(k, 0) + 1

## Returns {"merged": meshes merged, "instanced": meshes instanced, "batches": nodes made, "kept": left alone}.
static func batch(root: Node3D, cell := 16.0) -> Dictionary:
	var merge_groups := {}  # "material|cell" -> {"mat", "st"}
	var inst_groups := {}  # "mesh|override|shadow|cell" -> {"mesh", "mat", "shadow", "xfs", "nodes"}
	var merged := 0
	var instanced := 0
	var kept := 0
	var to_free: Array[MeshInstance3D] = []
	var inv := root.global_transform.affine_inverse()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var how := _classify(mi, root)
		if how == KEEP:
			kept += 1
			continue
		var xf := inv * mi.global_transform
		var centre := xf * mi.get_aabb().get_center()
		var key_cell := Vector3i(floori(centre.x / cell), floori(centre.y / (cell * 0.5)), floori(centre.z / cell))
		if how == MERGE:
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(s)
				var key := "%d|%s" % [m.get_instance_id(), key_cell]
				if not merge_groups.has(key):
					merge_groups[key] = {"mat": m, "st": SurfaceTool.new()}
				(merge_groups[key]["st"] as SurfaceTool).append_from(mi.mesh, s, xf)
			merged += 1
			to_free.append(mi)
		else:
			var ov: Material = mi.material_override
			var key := "%d|%d|%d|%s" % [mi.mesh.get_instance_id(), ov.get_instance_id() if ov else 0,
				mi.cast_shadow, key_cell]
			if not inst_groups.has(key):
				inst_groups[key] = {"mesh": mi.mesh, "mat": ov, "shadow": mi.cast_shadow, "xfs": [], "nodes": []}
			inst_groups[key]["xfs"].append(xf)
			inst_groups[key]["nodes"].append(mi)
	var holder := Node3D.new()
	holder.name = "BatchedGeometry"
	root.add_child(holder)
	for g: Dictionary in merge_groups.values():
		var am := (g["st"] as SurfaceTool).commit()
		if am.get_surface_count() == 0:
			continue
		am.surface_set_material(0, g["mat"])
		var out := MeshInstance3D.new()
		out.mesh = am
		holder.add_child(out)
	for g: Dictionary in inst_groups.values():
		var xfs: Array = g["xfs"]
		if xfs.size() < 2:
			kept += 1  # alone in its cell: nothing to gain
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g["mesh"]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = g["mat"]
		mmi.cast_shadow = g["shadow"]
		holder.add_child(mmi)
		instanced += xfs.size()
		to_free.append_array(g["nodes"])
	for mi in to_free:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	return {"merged": merged, "instanced": instanced, "batches": holder.get_child_count(), "kept": kept}


static func _classify(mi: MeshInstance3D, root: Node) -> int:
	if mi.mesh == null or not mi.visible or mi.get_script() != null or mi.skin != null \
			or mi.get_node_or_null(mi.skeleton) is Skeleton3D:
		_why("or miget_node_or_nullmiskeleton is Skele", mi)
		return KEEP
	if mi.get_child_count() > 0 or (mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0):
		_why("if miget_child_count   or mimesh is Arra", mi)
		return KEEP
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		_why("if micast_shadow  GeometryInstanceDSHADO", mi)
		return KEEP
	for s in mi.mesh.get_surface_count():
		var m: Material = mi.get_active_material(s)
		if m == null or (mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES):
			_why("if m  null or mimesh is ArrayMesh and mi", mi)
			return KEEP
		if m is BaseMaterial3D:
			var bm := m as BaseMaterial3D
			if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
				_why("if bmtransparency  BaseMaterialDTRANSPAR", mi)
				return KEEP
		elif not m is ShaderMaterial:
			_why("elif not m is ShaderMaterial", mi)
			return KEEP
	# Nothing scripted, animated or hidden between it and the root.
	var n := mi.get_parent()
	while n != null and n != root:
		if n.get_script() != null:
			_why("scripted ancestor %s (%s)" % [n.get_script().resource_path.get_file(), n.get_class()], mi)
			return KEEP
		if not n.find_children("*", "AnimationPlayer", false, false).is_empty():
			_why("if not nfind_children AnimationPlayer fa", mi)
			return KEEP
		if n is Node3D and not (n as Node3D).visible:
			_why("if n is NodeD and not n as NodeDvisible", mi)
			return KEEP
		if n is CanvasItem or n is Viewport:
			_why("if n is CanvasItem or n is Viewport", mi)
			return KEEP
		n = n.get_parent()
	if n != root:
		_why("if n  root", mi)
		return KEEP
	if mi.mesh.resource_path != "":
		# Imported: instanced as is, unless a surface has its own material on this node.
		for s in mi.mesh.get_surface_count():
			if mi.get_surface_override_material(s) != null:
				_why("if miget_surface_override_materials  nul", mi)
				return KEEP
		return INSTANCE
	return MERGE
