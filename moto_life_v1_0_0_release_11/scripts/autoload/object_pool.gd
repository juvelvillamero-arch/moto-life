extends Node
## Phase 10 Zero-Allocation Object Pooler & MultiMesh Ring-Buffer Manager.
## Pre-allocates reusable Node pools and GPU-batched tire skidmark / dirt track
## MultiMesh ring buffers so racing produces zero runtime heap/node churn on low-spec Android.

var _node_pools: Dictionary = {} # key -> Array[Node]
var _pool_stats: Dictionary = {
	"skid_slots_allocated": 0,
	"skid_writes": 0,
	"node_acquires": 0,
	"node_releases": 0,
}

var _skid_mmi: MultiMeshInstance3D = null
var _skid_mm: MultiMesh = null
var _skid_max: int = 160
var _skid_cursor: int = 0
var _skid_last_pos: Vector3 = Vector3.INF


func prewarm_nodes(pool_key: String, count: int, factory: Callable) -> void:
	if not _node_pools.has(pool_key):
		_node_pools[pool_key] = []
	var bucket: Array = _node_pools[pool_key]
	while bucket.size() < count:
		var inst: Variant = factory.call()
		if inst is Node:
			var n := inst as Node
			if n is Node3D:
				(n as Node3D).visible = false
			bucket.append(n)


func acquire_node(pool_key: String, parent: Node, factory: Callable) -> Node:
	_pool_stats["node_acquires"] = int(_pool_stats["node_acquires"]) + 1
	if not _node_pools.has(pool_key):
		_node_pools[pool_key] = []
	var bucket: Array = _node_pools[pool_key]
	var node: Node = null
	while not bucket.is_empty():
		var cand: Variant = bucket.pop_back()
		if is_instance_valid(cand) and cand is Node:
			node = cand as Node
			break
	if node == null:
		node = factory.call() as Node
	if node != null and parent != null and node.get_parent() != parent:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		parent.add_child(node)
	if node is Node3D:
		(node as Node3D).visible = true
	return node


func release_node(pool_key: String, node: Node) -> void:
	if not is_instance_valid(node):
		return
	_pool_stats["node_releases"] = int(_pool_stats["node_releases"]) + 1
	if node is Node3D:
		(node as Node3D).visible = false
	if not _node_pools.has(pool_key):
		_node_pools[pool_key] = []
	var bucket: Array = _node_pools[pool_key]
	if bucket.size() < 64:
		bucket.append(node)
	else:
		node.queue_free()


func clear_scene_pools() -> void:
	for key in _node_pools.keys():
		var bucket: Array = _node_pools[key]
		for item in bucket:
			if is_instance_valid(item) and item is Node:
				(item as Node).queue_free()
	_node_pools.clear()
	_skid_mmi = null
	_skid_mm = null
	_skid_cursor = 0
	_skid_last_pos = Vector3.INF


func ensure_skidmark_ring(world_parent: Node3D) -> void:
	if world_parent == null:
		return
	if is_instance_valid(_skid_mmi) and _skid_mmi.get_parent() == world_parent:
		return

	var is_low: bool = (GameSettings.graphics_preset == GameSettings.GraphicsPreset.LOW)
	_skid_max = 72 if is_low else 180
	_skid_cursor = 0
	_skid_last_pos = Vector3.INF

	var quad := QuadMesh.new()
	quad.size = Vector2(0.24, 0.72)
	quad.orientation = PlaneMesh.FACE_Y

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.62)
	mat.no_depth_test = false

	_skid_mm = MultiMesh.new()
	_skid_mm.transform_format = MultiMesh.TRANSFORM_3D
	_skid_mm.use_colors = true
	_skid_mm.mesh = quad
	_skid_mm.instance_count = _skid_max

	var hidden_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -500.0, 0.0))
	for i in range(_skid_max):
		_skid_mm.set_instance_transform(i, hidden_xf)
		_skid_mm.set_instance_color(i, Color(0.06, 0.06, 0.07, 0.0))

	_skid_mmi = MultiMeshInstance3D.new()
	_skid_mmi.name = "PooledSkidmarksMM"
	_skid_mmi.multimesh = _skid_mm
	_skid_mmi.material_override = mat
	_skid_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skid_mmi.visibility_range_end = 85.0 if is_low else 140.0
	_skid_mmi.visibility_range_end_margin = 12.0
	world_parent.add_child(_skid_mmi)
	_pool_stats["skid_slots_allocated"] = _skid_max


func stamp_skidmark(world_pos: Vector3, forward_dir: Vector3, surface: String, intensity: float = 0.75) -> void:
	if GameSettings.graphics_preset == GameSettings.GraphicsPreset.LOW:
		return
	if not is_instance_valid(_skid_mmi) or _skid_mm == null:
		return
	if _skid_last_pos != Vector3.INF and world_pos.distance_squared_to(_skid_last_pos) < 0.28:
		return
	_skid_last_pos = world_pos

	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3.FORWARD
	else:
		flat_fwd = flat_fwd.normalized()

	var yaw_basis := Basis.looking_at(flat_fwd, Vector3.UP)
	var xf := Transform3D(yaw_basis, world_pos + Vector3(0.0, 0.024, 0.0))

	var col := Color(0.06, 0.06, 0.07, clampf(intensity, 0.25, 0.85))
	if surface == "dirt":
		col = Color(0.32, 0.20, 0.12, clampf(intensity * 0.9, 0.25, 0.78))
	elif surface == "mud":
		col = Color(0.16, 0.10, 0.06, clampf(intensity, 0.35, 0.88))

	_skid_mm.set_instance_transform(_skid_cursor, xf)
	_skid_mm.set_instance_color(_skid_cursor, col)
	_skid_cursor = (_skid_cursor + 1) % _skid_max
	_pool_stats["skid_writes"] = int(_pool_stats["skid_writes"]) + 1


func get_pool_stats() -> Dictionary:
	return _pool_stats.duplicate()
