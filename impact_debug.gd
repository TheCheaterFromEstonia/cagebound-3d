extends RefCounted
## Lightweight debug overlay for a short history of real combat contacts.

const FADE_TICKS := 30.0
const MAX_MARKERS := 6
const PLAYER_TINT := Color("#45d9ff")
const CPU_TINT := Color("#ff6a63")
const BLOCK_TINT := Color("#ffc960")

func draw(canvas: Control, arena: Node3D, font: Font, history: Array) -> void:
	if history.is_empty() or not is_instance_valid(arena):
		return
	var camera := arena.get_viewport().get_camera_3d()
	if camera == null:
		return
	var canvas_from_viewport := canvas.get_global_transform_with_canvas().affine_inverse()
	var current_tick := int(arena.get("sim_tick"))
	var seen: Dictionary = {}
	var label_positions: Array[Vector2] = []
	var drawn := 0
	for item in history:
		if drawn >= MAX_MARKERS:
			break
		if not (item is Dictionary) or not item.has("point"):
			continue
		var point_value: Variant = item.get("point")
		if not (point_value is Vector3):
			continue
		var point: Vector3 = point_value
		if camera.is_position_behind(point):
			continue
		var tick := int(item.get("tick", current_tick))
		var age := maxi(0, current_tick - tick)
		if age >= int(FADE_TICKS):
			continue
		var attacker := str(item.get("attacker", ""))
		var move := str(item.get("move", "strike"))
		var zone := str(item.get("zone", ""))
		var result := str(item.get("result", ""))
		var signature := _signature(tick, attacker, move, zone, result, point)
		if seen.has(signature):
			continue
		seen[signature] = true
		var viewport_pos := camera.unproject_position(point)
		var pos := canvas_from_viewport * viewport_pos
		if not canvas.get_rect().grow(12.0).has_point(pos):
			continue
		var fade := 1.0 - float(age) / FADE_TICKS
		var blocked := result.to_lower().contains("block") or result.to_lower().contains("guard")
		var tint := BLOCK_TINT if blocked else _attacker_tint(attacker)
		tint.a = fade
		_draw_crosshair(canvas, pos, tint, fade)
		_draw_impulse(canvas, camera, canvas_from_viewport, point, item.get("impulse", Vector3.ZERO), tint)
		if font != null:
			var label_text := _label_text(move, float(item.get("damage", 0.0)), blocked)
			var label_pos := _place_label(pos, label_positions, canvas.size)
			label_positions.append(label_pos)
			canvas.draw_string(font, label_pos + Vector2(1.0, 1.0), label_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.02, 0.035, 0.05, fade * 0.88))
			canvas.draw_string(font, label_pos, label_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(tint.r, tint.g, tint.b, fade))
		drawn += 1

func _draw_crosshair(canvas: Control, pos: Vector2, tint: Color, fade: float) -> void:
	var radius := lerpf(8.0, 4.0, 1.0 - fade)
	canvas.draw_arc(pos, radius, 0.0, TAU, 18, tint, 1.5, true)
	canvas.draw_line(pos + Vector2(-radius - 3.0, 0), pos + Vector2(-radius + 1.0, 0), tint, 1.5, true)
	canvas.draw_line(pos + Vector2(radius - 1.0, 0), pos + Vector2(radius + 3.0, 0), tint, 1.5, true)
	canvas.draw_line(pos + Vector2(0, -radius - 3.0), pos + Vector2(0, -radius + 1.0), tint, 1.5, true)
	canvas.draw_line(pos + Vector2(0, radius - 1.0), pos + Vector2(0, radius + 3.0), tint, 1.5, true)
	canvas.draw_circle(pos, 1.5, Color(tint.r, tint.g, tint.b, fade * 0.92))

func _draw_impulse(canvas: Control, camera: Camera3D, canvas_from_viewport: Transform2D,
		point: Vector3, impulse_value: Variant, tint: Color) -> void:
	if not (impulse_value is Vector3):
		return
	var impulse: Vector3 = impulse_value
	if impulse.length_squared() < 0.0001:
		return
	var tip_world := point + impulse.normalized() * 0.44
	if camera.is_position_behind(tip_world):
		return
	var start := canvas_from_viewport * camera.unproject_position(point)
	var tip := canvas_from_viewport * camera.unproject_position(tip_world)
	var axis := tip - start
	if axis.length_squared() < 5.0:
		return
	axis = axis.normalized()
	var side := Vector2(-axis.y, axis.x)
	canvas.draw_line(start, tip, tint, 1.5, true)
	canvas.draw_line(tip, tip - axis * 5.0 + side * 2.8, tint, 1.5, true)
	canvas.draw_line(tip, tip - axis * 5.0 - side * 2.8, tint, 1.5, true)

func _attacker_tint(attacker: String) -> Color:
	var key := attacker.to_lower()
	return PLAYER_TINT if key.contains("player") or key.contains("p1") or key.contains("you") else CPU_TINT

func _label_text(move: String, damage: float, blocked: bool) -> String:
	var move_label := move.replace("_", " ").to_lower()
	var clean_damage := maxf(0.0, damage)
	if blocked:
		var label := "BLOCK / " + move_label
		if clean_damage > 0.05:
			label += "  -%.1f HP" % clean_damage
		return label
	return "-%.1f HP / %s" % [clean_damage, move_label]

func _place_label(pos: Vector2, used: Array[Vector2], canvas_size: Vector2) -> Vector2:
	var candidate := pos + Vector2(12.0, -10.0)
	for used_pos in used:
		if absf(candidate.y - used_pos.y) < 15.0 and absf(candidate.x - used_pos.x) < 150.0:
			candidate.y -= 15.0
	candidate.x = clampf(candidate.x, 6.0, maxf(6.0, canvas_size.x - 156.0))
	candidate.y = clampf(candidate.y, 18.0, maxf(18.0, canvas_size.y - 5.0))
	return candidate

func _signature(tick: int, attacker: String, move: String, zone: String, result: String, point: Vector3) -> String:
	return "%d|%s|%s|%s|%s|%d|%d|%d" % [
		tick, attacker, move, zone, result,
		roundi(point.x * 32.0), roundi(point.y * 32.0), roundi(point.z * 32.0)
	]

