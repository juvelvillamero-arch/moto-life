class_name TrackMinimap
extends Control
## Circular MotoGP / Motocross live track minimap rendering the continuous circuit loop,
## jump crest markers, start/finish marker, AI opponent dots, and player dot.

var _world_points: PackedVector2Array = PackedVector2Array()
var _jump_points: PackedVector2Array = PackedVector2Array()
var _is_motocross: bool = false
var _bounds_min: Vector2 = Vector2.ZERO
var _bounds_size: Vector2 = Vector2.ONE
var _racers_2d: Array[Dictionary] = []


func set_track_points(points_3d: Array[Vector3], is_motocross: bool = false, jump_world_pts: Array[Vector3] = []) -> void:
	_world_points.clear()
	_jump_points.clear()
	_is_motocross = is_motocross
	if points_3d.size() < 3:
		queue_redraw()
		return

	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for p3 in points_3d:
		var p := Vector2(p3.x, p3.z)
		_world_points.append(p)
		min_p.x = minf(min_p.x, p.x)
		min_p.y = minf(min_p.y, p.y)
		max_p.x = maxf(max_p.x, p.x)
		max_p.y = maxf(max_p.y, p.y)

	for jp in jump_world_pts:
		_jump_points.append(Vector2(jp.x, jp.z))

	_bounds_min = min_p
	_bounds_size = Vector2(maxf(1.0, max_p.x - min_p.x), maxf(1.0, max_p.y - min_p.y))
	queue_redraw()


func update_racers(racers: Array) -> void:
	_racers_2d.clear()
	for r in racers:
		if r is Dictionary:
			_racers_2d.append(r as Dictionary)
	queue_redraw()


func _to_map(world_xz: Vector2) -> Vector2:
	var pad: float = 16.0
	var inner_w: float = maxf(10.0, size.x - pad * 2.0)
	var inner_h: float = maxf(10.0, size.y - pad * 2.0)
	var scale_f: float = minf(inner_w / _bounds_size.x, inner_h / _bounds_size.y)
	var center_map: Vector2 = size * 0.5
	var center_world: Vector2 = _bounds_min + _bounds_size * 0.5
	return center_map + (world_xz - center_world) * scale_f


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var rad: float = minf(size.x, size.y) * 0.5 - 2.0
	draw_circle(center, rad, Color(0.08, 0.09, 0.12, 0.80))
	draw_arc(center, rad, 0.0, TAU, 48, Color(0.85, 0.58, 0.28, 0.45) if _is_motocross else Color(0.82, 0.86, 0.92, 0.35), 2.0)

	if _world_points.size() < 3:
		return

	var pts := PackedVector2Array()
	for p in _world_points:
		pts.append(_to_map(p))
	pts.append(pts[0])

	var outer_col := Color(0.32, 0.22, 0.14, 0.92) if _is_motocross else Color(0.18, 0.20, 0.24, 0.92)
	var inner_col := Color(0.92, 0.72, 0.46, 0.96) if _is_motocross else Color(0.88, 0.90, 0.94, 0.95)
	draw_polyline(pts, outer_col, 6.2, true)
	draw_polyline(pts, inner_col, 2.6, true)

	for jp in _jump_points:
		draw_circle(_to_map(jp), 3.4, Color(0.98, 0.54, 0.14))

	# Start/Finish white marker
	draw_circle(pts[0], 3.8, Color(1.0, 1.0, 1.0))

	# AI dots first, Player dot on top
	for r in _racers_2d:
		if bool(r.get("is_player", false)):
			continue
		var mp: Vector2 = _to_map(r.get("pos", Vector2.ZERO))
		draw_circle(mp, 4.0, r.get("color", Color(0.25, 0.65, 1.0)))

	for r in _racers_2d:
		if not bool(r.get("is_player", false)):
			continue
		var mp: Vector2 = _to_map(r.get("pos", Vector2.ZERO))
		draw_circle(mp, 6.2, Color(1.0, 1.0, 1.0))
		draw_circle(mp, 4.5, Color(0.96, 0.20, 0.16))
